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

! Calls every precision and form of hipblasXspr (s, d, c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64) on a 3 x 3 matrix in upper
! packed storage, A := A + alpha*x*x**T, and checks A on the host.

program spr_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'spr_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    logical :: k_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_float), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSspr", &
      "hipblasSspr_64", &
      "hipblasSsprBatched", &
      "hipblasSsprBatched_64", &
      "hipblasSsprStridedBatched", &
      "hipblasSsprStridedBatched_64"]
    alpha = real(2, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i, wp)
      end do
      do l = 1, 6
        h_A(l,b) = real(l+b, wp)
      end do
      do j = 1, 3
        h_A(j+j*(j-1)/2,b) = real(j+b+1, wp)
      end do
    end do
    e_x = h_x
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+j*(j-1)/2,b) = h_A(i+j*(j-1)/2,b) + alpha*h_x(i,b)*h_x(j,b)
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
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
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
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasSspr(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_A))
      case (2)
        call hipblasCheck(hipblasSspr_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_A))
      case (3)
        call hipblasCheck(hipblasSsprBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, 1, &
             d_A_p, batch_count))
      case (4)
        call hipblasCheck(hipblasSsprBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_A_p, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasSsprStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_A, 6_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasSsprStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_A, 6_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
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
    real(c_double), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    logical :: k_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_double), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDspr", &
      "hipblasDspr_64", &
      "hipblasDsprBatched", &
      "hipblasDsprBatched_64", &
      "hipblasDsprStridedBatched", &
      "hipblasDsprStridedBatched_64"]
    alpha = real(2, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i, wp)
      end do
      do l = 1, 6
        h_A(l,b) = real(l+b, wp)
      end do
      do j = 1, 3
        h_A(j+j*(j-1)/2,b) = real(j+b+1, wp)
      end do
    end do
    e_x = h_x
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+j*(j-1)/2,b) = h_A(i+j*(j-1)/2,b) + alpha*h_x(i,b)*h_x(j,b)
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
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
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
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDspr(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_A))
      case (2)
        call hipblasCheck(hipblasDspr_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_A))
      case (3)
        call hipblasCheck(hipblasDsprBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, 1, &
             d_A_p, batch_count))
      case (4)
        call hipblasCheck(hipblasDsprBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_A_p, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDsprStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_A, 6_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDsprStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_A, 6_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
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
    complex(c_float_complex), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    logical :: k_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_float_complex), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCspr", &
      "hipblasCspr_64", &
      "hipblasCsprBatched", &
      "hipblasCsprBatched_64", &
      "hipblasCsprStridedBatched", &
      "hipblasCsprStridedBatched_64"]
    alpha = cmplx(2, 1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = cmplx(i, b-i, wp)
      end do
      do l = 1, 6
        h_A(l,b) = cmplx(l+b, 2-l, wp)
      end do
      do j = 1, 3
        h_A(j+j*(j-1)/2,b) = cmplx(j+b+1, -1, wp)
      end do
    end do
    e_x = h_x
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+j*(j-1)/2,b) = h_A(i+j*(j-1)/2,b) + alpha*h_x(i,b)*h_x(j,b)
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
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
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
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCspr(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_A))
      case (2)
        call hipblasCheck(hipblasCspr_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_A))
      case (3)
        call hipblasCheck(hipblasCsprBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, 1, &
             d_A_p, batch_count))
      case (4)
        call hipblasCheck(hipblasCsprBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_A_p, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasCsprStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_A, 6_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasCsprStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_A, 6_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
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
    complex(c_double_complex), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    logical :: k_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_double_complex), target :: alpha
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZspr", &
      "hipblasZspr_64", &
      "hipblasZsprBatched", &
      "hipblasZsprBatched_64", &
      "hipblasZsprStridedBatched", &
      "hipblasZsprStridedBatched_64"]
    alpha = cmplx(2, 1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = cmplx(i, b-i, wp)
      end do
      do l = 1, 6
        h_A(l,b) = cmplx(l+b, 2-l, wp)
      end do
      do j = 1, 3
        h_A(j+j*(j-1)/2,b) = cmplx(j+b+1, -1, wp)
      end do
    end do
    e_x = h_x
    e_A = h_A
    k_A = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          e_A(i+j*(j-1)/2,b) = h_A(i+j*(j-1)/2,b) + alpha*h_x(i,b)*h_x(j,b)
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
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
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
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZspr(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x, 1, d_A))
      case (2)
        call hipblasCheck(hipblasZspr_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, c_loc(alpha), &
             d_x, 1_c_int64_t, d_A))
      case (3)
        call hipblasCheck(hipblasZsprBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), d_x_p, 1, &
             d_A_p, batch_count))
      case (4)
        call hipblasCheck(hipblasZsprBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x_p, 1_c_int64_t, d_A_p, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasZsprStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, 3, c_loc(alpha), &
             d_x, 1, 3_c_int64_t, d_A, 6_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasZsprStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, &
             c_loc(alpha), d_x, 1_c_int64_t, 3_c_int64_t, d_A, 6_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_A(1,b)), d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_A), d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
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
    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
  end subroutine run_z

end program spr_variants
