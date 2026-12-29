!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! Copyright (C) 2026 Advanced Micro Devices, Inc. All rights reserved.
!
! SPDX-License-Identifier: MIT
!
! Permission is hereby granted, free of charge, to any person obtaining a copy
! of this software and associated documentation files (the "Software"), to deal
! in the Software without restriction, including without limitation the rights
! to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
! copies of the Software, and to permit persons to whom the Software is
! furnished to do so, subject to the following conditions:
!
! The above copyright notice and this permission notice shall be included in
! all copies or substantial portions of the Software.
!
! THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
! IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
! FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
! AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
! LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
! OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
! THE SOFTWARE.
!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

! Calls every precision and form of hipblasXsyr2 (s, d, c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64) on a 3 x 3 problem with
! lda = 4, A := A + alpha*(x*y**T + y*x**T), updating the upper triangle only,
! and checks all of A on the host (the strict lower triangle and the padding
! row must be left untouched).

program syr2_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'syr2_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_x(3,batch_count), r_x(3,batch_count), e_x(3,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_float), target :: h_y(3,batch_count), r_y(3,batch_count), e_y(3,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    real(c_float), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    logical :: k_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_float), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSsyr2", &
      "hipblasSsyr2_64", &
      "hipblasSsyr2Batched", &
      "hipblasSsyr2Batched_64", &
      "hipblasSsyr2StridedBatched", &
      "hipblasSsyr2StridedBatched_64"]
    alpha = real(2, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i, wp)
      end do
      do i = 1, 3
        h_y(i,b) = real(b+1, wp)
      end do
      do j = 1, 3
        do i = 1, 4
          if (i < j) then
            h_A(i+(j-1)*4,b) = real(i+2*j-b, wp)
          else if (i == j) then
            h_A(i+(j-1)*4,b) = real(j+b, wp)
          else
            h_A(i+(j-1)*4,b) = real(99, wp)
          end if
        end do
      end do
    end do
    e_x = h_x
    e_y = h_y
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+(j-1)*4,b) = h_A(i+(j-1)*4,b) + alpha*(h_x(i,b)*h_y(j,b) + h_y(i,b)*h_x(j,b))
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(3,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y, int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y_b(b), int(3,c_size_t)*c_sizeof(h_y(1,1))))
    end do
    call hipCheck(hipMalloc(d_y_p, int(batch_count,c_size_t)*c_sizeof(d_y_b(1))))
    call hipCheck(hipMemcpy(d_y_p, c_loc(d_y_b), int(batch_count,c_size_t)*c_sizeof(d_y_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(3,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y_b(b), c_loc(h_y(1,b)), int(3,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasSsyr2(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_y, 1, &
             d_A, 4))
      case (2)
        call hipblasCheck(hipblasSsyr2_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        call hipblasCheck(hipblasSsyr2Batched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, &
             1, d_y_p, 1, d_A_p, 4, batch_count))
      case (4)
        call hipblasCheck(hipblasSsyr2Batched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_y_p, 1_c_int64_t, d_A_p, 4_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasSsyr2StridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_y, 1, 3_c_int64_t, d_A, 4, 12_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasSsyr2StridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_y, 1_c_int64_t, 3_c_int64_t, d_A, &
             4_c_int64_t, 12_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 12
          if (k_A(i,b) .and. abs(r_A(i,b) - e_A(i,b)) > tol*max(1.0_wp, abs(e_A(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": AP(", i, ") of batch entry", b, &
                       " is", r_A(i,b), " instead of", e_A(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
    call hipCheck(hipFree(d_y))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y_b(b)))
    end do
    call hipCheck(hipFree(d_y_p))
    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_x(3,batch_count), r_x(3,batch_count), e_x(3,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_double), target :: h_y(3,batch_count), r_y(3,batch_count), e_y(3,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    real(c_double), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    logical :: k_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_double), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDsyr2", &
      "hipblasDsyr2_64", &
      "hipblasDsyr2Batched", &
      "hipblasDsyr2Batched_64", &
      "hipblasDsyr2StridedBatched", &
      "hipblasDsyr2StridedBatched_64"]
    alpha = real(2, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i, wp)
      end do
      do i = 1, 3
        h_y(i,b) = real(b+1, wp)
      end do
      do j = 1, 3
        do i = 1, 4
          if (i < j) then
            h_A(i+(j-1)*4,b) = real(i+2*j-b, wp)
          else if (i == j) then
            h_A(i+(j-1)*4,b) = real(j+b, wp)
          else
            h_A(i+(j-1)*4,b) = real(99, wp)
          end if
        end do
      end do
    end do
    e_x = h_x
    e_y = h_y
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+(j-1)*4,b) = h_A(i+(j-1)*4,b) + alpha*(h_x(i,b)*h_y(j,b) + h_y(i,b)*h_x(j,b))
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(3,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y, int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y_b(b), int(3,c_size_t)*c_sizeof(h_y(1,1))))
    end do
    call hipCheck(hipMalloc(d_y_p, int(batch_count,c_size_t)*c_sizeof(d_y_b(1))))
    call hipCheck(hipMemcpy(d_y_p, c_loc(d_y_b), int(batch_count,c_size_t)*c_sizeof(d_y_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(3,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y_b(b), c_loc(h_y(1,b)), int(3,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDsyr2(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_y, 1, &
             d_A, 4))
      case (2)
        call hipblasCheck(hipblasDsyr2_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        call hipblasCheck(hipblasDsyr2Batched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, &
             1, d_y_p, 1, d_A_p, 4, batch_count))
      case (4)
        call hipblasCheck(hipblasDsyr2Batched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_y_p, 1_c_int64_t, d_A_p, 4_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDsyr2StridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_y, 1, 3_c_int64_t, d_A, 4, 12_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDsyr2StridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_y, 1_c_int64_t, 3_c_int64_t, d_A, &
             4_c_int64_t, 12_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 12
          if (k_A(i,b) .and. abs(r_A(i,b) - e_A(i,b)) > tol*max(1.0_wp, abs(e_A(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": AP(", i, ") of batch entry", b, &
                       " is", r_A(i,b), " instead of", e_A(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
    call hipCheck(hipFree(d_y))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y_b(b)))
    end do
    call hipCheck(hipFree(d_y_p))
    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_x(3,batch_count), r_x(3,batch_count), e_x(3,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    complex(c_float_complex), target :: h_y(3,batch_count), r_y(3,batch_count), e_y(3,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    complex(c_float_complex), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    logical :: k_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_float_complex), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCsyr2", &
      "hipblasCsyr2_64", &
      "hipblasCsyr2Batched", &
      "hipblasCsyr2Batched_64", &
      "hipblasCsyr2StridedBatched", &
      "hipblasCsyr2StridedBatched_64"]
    alpha = cmplx(2, 1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = cmplx(i, b-i, wp)
      end do
      do i = 1, 3
        h_y(i,b) = cmplx(b+1, i, wp)
      end do
      do j = 1, 3
        do i = 1, 4
          if (i < j) then
            h_A(i+(j-1)*4,b) = cmplx(i+2*j-b, b-i, wp)
          else if (i == j) then
            h_A(i+(j-1)*4,b) = cmplx(j+b, 1, wp)
          else
            h_A(i+(j-1)*4,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
    end do
    e_x = h_x
    e_y = h_y
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+(j-1)*4,b) = h_A(i+(j-1)*4,b) + alpha*(h_x(i,b)*h_y(j,b) + h_y(i,b)*h_x(j,b))
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(3,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y, int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y_b(b), int(3,c_size_t)*c_sizeof(h_y(1,1))))
    end do
    call hipCheck(hipMalloc(d_y_p, int(batch_count,c_size_t)*c_sizeof(d_y_b(1))))
    call hipCheck(hipMemcpy(d_y_p, c_loc(d_y_b), int(batch_count,c_size_t)*c_sizeof(d_y_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(3,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y_b(b), c_loc(h_y(1,b)), int(3,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCsyr2(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_y, 1, &
             d_A, 4))
      case (2)
        call hipblasCheck(hipblasCsyr2_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        call hipblasCheck(hipblasCsyr2Batched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, &
             1, d_y_p, 1, d_A_p, 4, batch_count))
      case (4)
        call hipblasCheck(hipblasCsyr2Batched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_y_p, 1_c_int64_t, d_A_p, 4_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasCsyr2StridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_y, 1, 3_c_int64_t, d_A, 4, 12_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasCsyr2StridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_y, 1_c_int64_t, 3_c_int64_t, d_A, &
             4_c_int64_t, 12_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 12
          if (k_A(i,b) .and. abs(r_A(i,b) - e_A(i,b)) > tol*max(1.0_wp, abs(e_A(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": AP(", i, ") of batch entry", b, &
                       " is", r_A(i,b), " instead of", e_A(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
    call hipCheck(hipFree(d_y))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y_b(b)))
    end do
    call hipCheck(hipFree(d_y_p))
    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_x(3,batch_count), r_x(3,batch_count), e_x(3,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    complex(c_double_complex), target :: h_y(3,batch_count), r_y(3,batch_count), e_y(3,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    complex(c_double_complex), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    logical :: k_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_double_complex), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZsyr2", &
      "hipblasZsyr2_64", &
      "hipblasZsyr2Batched", &
      "hipblasZsyr2Batched_64", &
      "hipblasZsyr2StridedBatched", &
      "hipblasZsyr2StridedBatched_64"]
    alpha = cmplx(2, 1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = cmplx(i, b-i, wp)
      end do
      do i = 1, 3
        h_y(i,b) = cmplx(b+1, i, wp)
      end do
      do j = 1, 3
        do i = 1, 4
          if (i < j) then
            h_A(i+(j-1)*4,b) = cmplx(i+2*j-b, b-i, wp)
          else if (i == j) then
            h_A(i+(j-1)*4,b) = cmplx(j+b, 1, wp)
          else
            h_A(i+(j-1)*4,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
    end do
    e_x = h_x
    e_y = h_y
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+(j-1)*4,b) = h_A(i+(j-1)*4,b) + alpha*(h_x(i,b)*h_y(j,b) + h_y(i,b)*h_x(j,b))
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(3,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y, int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y_b(b), int(3,c_size_t)*c_sizeof(h_y(1,1))))
    end do
    call hipCheck(hipMalloc(d_y_p, int(batch_count,c_size_t)*c_sizeof(d_y_b(1))))
    call hipCheck(hipMemcpy(d_y_p, c_loc(d_y_b), int(batch_count,c_size_t)*c_sizeof(d_y_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(3,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y_b(b), c_loc(h_y(1,b)), int(3,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZsyr2(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_y, 1, &
             d_A, 4))
      case (2)
        call hipblasCheck(hipblasZsyr2_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        call hipblasCheck(hipblasZsyr2Batched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, &
             1, d_y_p, 1, d_A_p, 4, batch_count))
      case (4)
        call hipblasCheck(hipblasZsyr2Batched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_y_p, 1_c_int64_t, d_A_p, 4_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasZsyr2StridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_y, 1, 3_c_int64_t, d_A, 4, 12_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasZsyr2StridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_y, 1_c_int64_t, 3_c_int64_t, d_A, &
             4_c_int64_t, 12_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 12
          if (k_A(i,b) .and. abs(r_A(i,b) - e_A(i,b)) > tol*max(1.0_wp, abs(e_A(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": AP(", i, ") of batch entry", b, &
                       " is", r_A(i,b), " instead of", e_A(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
    call hipCheck(hipFree(d_y))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y_b(b)))
    end do
    call hipCheck(hipFree(d_y_p))
    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
  end subroutine run_z

end program syr2_variants
