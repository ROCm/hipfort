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

! Calls every precision and form of hipblasXsyr2k (s, d, c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64) with n = 3, k = 2:
! C := alpha*(A*B**T + B*A**T) + beta*C,
! upper triangle of C, no transpose. Checks all of C on the host (the strict
! lower triangle must be left untouched).

program syr2k_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'syr2k_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_float), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    real(c_float), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    real(c_float) :: A2(3,2), B2(3,2), W2(3,3)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSsyr2k", &
      "hipblasSsyr2k_64", &
      "hipblasSsyr2kBatched", &
      "hipblasSsyr2kBatched_64", &
      "hipblasSsyr2kStridedBatched", &
      "hipblasSsyr2kStridedBatched_64"]
    alpha = real(1, wp)
    beta = real(2, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 6
        h_A(i,b) = real(i+b, wp)
      end do
      do i = 1, 6
        h_B(i,b) = real(b-i, wp)
      end do
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_C(i+(j-1)*3,b) = real(i+2*j-b, wp)
          else if (i == j) then
            h_C(i+(j-1)*3,b) = real(j+b, wp)
          else
            h_C(i+(j-1)*3,b) = real(99, wp)
          end if
        end do
      end do
    end do
    e_A = h_A
    e_B = h_B
    e_C = h_C
    k_C = .true.
    do b = 1, batch_count
      A2 = reshape(h_A(:,b), [3,2])
      B2 = reshape(h_B(:,b), [3,2])
      W2 = alpha*(matmul(A2, transpose(B2)) + matmul(B2, transpose(A2)))
      do j = 1, 3
        do i = 1, j
          e_C(i+(j-1)*3,b) = W2(i,j) + beta*h_C(i+(j-1)*3,b)
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasSsyr2k(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A, 3, d_B, 3, c_loc(beta), d_C, 3))
      case (2)
        call hipblasCheck(hipblasSsyr2k_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3_c_int64_t, &
             2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, d_B, 3_c_int64_t, c_loc(beta), d_C, 3_c_int64_t))
      case (3)
        call hipblasCheck(hipblasSsyr2kBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A_p, 3, d_B_p, 3, c_loc(beta), d_C_p, 3, batch_count))
      case (4)
        call hipblasCheck(hipblasSsyr2kBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A_p, 3_c_int64_t, d_B_p, 3_c_int64_t, &
             c_loc(beta), d_C_p, 3_c_int64_t, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasSsyr2kStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, &
             2, c_loc(alpha), d_A, 3, 6_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(beta), d_C, 3, &
             9_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasSsyr2kStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, 6_c_int64_t, d_B, 3_c_int64_t, &
             6_c_int64_t, c_loc(beta), d_C, 3_c_int64_t, 9_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": CP(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_double), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    real(c_double), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    real(c_double), target :: alpha
    real(c_double), target :: beta
    real(c_double) :: A2(3,2), B2(3,2), W2(3,3)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDsyr2k", &
      "hipblasDsyr2k_64", &
      "hipblasDsyr2kBatched", &
      "hipblasDsyr2kBatched_64", &
      "hipblasDsyr2kStridedBatched", &
      "hipblasDsyr2kStridedBatched_64"]
    alpha = real(1, wp)
    beta = real(2, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 6
        h_A(i,b) = real(i+b, wp)
      end do
      do i = 1, 6
        h_B(i,b) = real(b-i, wp)
      end do
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_C(i+(j-1)*3,b) = real(i+2*j-b, wp)
          else if (i == j) then
            h_C(i+(j-1)*3,b) = real(j+b, wp)
          else
            h_C(i+(j-1)*3,b) = real(99, wp)
          end if
        end do
      end do
    end do
    e_A = h_A
    e_B = h_B
    e_C = h_C
    k_C = .true.
    do b = 1, batch_count
      A2 = reshape(h_A(:,b), [3,2])
      B2 = reshape(h_B(:,b), [3,2])
      W2 = alpha*(matmul(A2, transpose(B2)) + matmul(B2, transpose(A2)))
      do j = 1, 3
        do i = 1, j
          e_C(i+(j-1)*3,b) = W2(i,j) + beta*h_C(i+(j-1)*3,b)
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDsyr2k(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A, 3, d_B, 3, c_loc(beta), d_C, 3))
      case (2)
        call hipblasCheck(hipblasDsyr2k_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3_c_int64_t, &
             2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, d_B, 3_c_int64_t, c_loc(beta), d_C, 3_c_int64_t))
      case (3)
        call hipblasCheck(hipblasDsyr2kBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A_p, 3, d_B_p, 3, c_loc(beta), d_C_p, 3, batch_count))
      case (4)
        call hipblasCheck(hipblasDsyr2kBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A_p, 3_c_int64_t, d_B_p, 3_c_int64_t, &
             c_loc(beta), d_C_p, 3_c_int64_t, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDsyr2kStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, &
             2, c_loc(alpha), d_A, 3, 6_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(beta), d_C, 3, &
             9_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDsyr2kStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, 6_c_int64_t, d_B, 3_c_int64_t, &
             6_c_int64_t, c_loc(beta), d_C, 3_c_int64_t, 9_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": CP(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_float_complex), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    complex(c_float_complex), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    complex(c_float_complex), target :: alpha
    complex(c_float_complex), target :: beta
    complex(c_float_complex) :: A2(3,2), B2(3,2), W2(3,3)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCsyr2k", &
      "hipblasCsyr2k_64", &
      "hipblasCsyr2kBatched", &
      "hipblasCsyr2kBatched_64", &
      "hipblasCsyr2kStridedBatched", &
      "hipblasCsyr2kStridedBatched_64"]
    alpha = cmplx(1, 2, wp)
    beta = cmplx(2, -1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 6
        h_A(i,b) = cmplx(i+b, 2-i, wp)
      end do
      do i = 1, 6
        h_B(i,b) = cmplx(b-i, i, wp)
      end do
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_C(i+(j-1)*3,b) = cmplx(i+2*j-b, b-i, wp)
          else if (i == j) then
            h_C(i+(j-1)*3,b) = cmplx(j+b, 1, wp)
          else
            h_C(i+(j-1)*3,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
    end do
    e_A = h_A
    e_B = h_B
    e_C = h_C
    k_C = .true.
    do b = 1, batch_count
      A2 = reshape(h_A(:,b), [3,2])
      B2 = reshape(h_B(:,b), [3,2])
      W2 = alpha*(matmul(A2, transpose(B2)) + matmul(B2, transpose(A2)))
      do j = 1, 3
        do i = 1, j
          e_C(i+(j-1)*3,b) = W2(i,j) + beta*h_C(i+(j-1)*3,b)
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCsyr2k(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A, 3, d_B, 3, c_loc(beta), d_C, 3))
      case (2)
        call hipblasCheck(hipblasCsyr2k_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3_c_int64_t, &
             2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, d_B, 3_c_int64_t, c_loc(beta), d_C, 3_c_int64_t))
      case (3)
        call hipblasCheck(hipblasCsyr2kBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A_p, 3, d_B_p, 3, c_loc(beta), d_C_p, 3, batch_count))
      case (4)
        call hipblasCheck(hipblasCsyr2kBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A_p, 3_c_int64_t, d_B_p, 3_c_int64_t, &
             c_loc(beta), d_C_p, 3_c_int64_t, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasCsyr2kStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, &
             2, c_loc(alpha), d_A, 3, 6_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(beta), d_C, 3, &
             9_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasCsyr2kStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, 6_c_int64_t, d_B, 3_c_int64_t, &
             6_c_int64_t, c_loc(beta), d_C, 3_c_int64_t, 9_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": CP(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_A(6,batch_count), r_A(6,batch_count), e_A(6,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_double_complex), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    complex(c_double_complex), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    complex(c_double_complex), target :: alpha
    complex(c_double_complex), target :: beta
    complex(c_double_complex) :: A2(3,2), B2(3,2), W2(3,3)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZsyr2k", &
      "hipblasZsyr2k_64", &
      "hipblasZsyr2kBatched", &
      "hipblasZsyr2kBatched_64", &
      "hipblasZsyr2kStridedBatched", &
      "hipblasZsyr2kStridedBatched_64"]
    alpha = cmplx(1, 2, wp)
    beta = cmplx(2, -1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 6
        h_A(i,b) = cmplx(i+b, 2-i, wp)
      end do
      do i = 1, 6
        h_B(i,b) = cmplx(b-i, i, wp)
      end do
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_C(i+(j-1)*3,b) = cmplx(i+2*j-b, b-i, wp)
          else if (i == j) then
            h_C(i+(j-1)*3,b) = cmplx(j+b, 1, wp)
          else
            h_C(i+(j-1)*3,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
    end do
    e_A = h_A
    e_B = h_B
    e_C = h_C
    k_C = .true.
    do b = 1, batch_count
      A2 = reshape(h_A(:,b), [3,2])
      B2 = reshape(h_B(:,b), [3,2])
      W2 = alpha*(matmul(A2, transpose(B2)) + matmul(B2, transpose(A2)))
      do j = 1, 3
        do i = 1, j
          e_C(i+(j-1)*3,b) = W2(i,j) + beta*h_C(i+(j-1)*3,b)
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(6,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(6*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(6,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZsyr2k(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A, 3, d_B, 3, c_loc(beta), d_C, 3))
      case (2)
        call hipblasCheck(hipblasZsyr2k_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3_c_int64_t, &
             2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, d_B, 3_c_int64_t, c_loc(beta), d_C, 3_c_int64_t))
      case (3)
        call hipblasCheck(hipblasZsyr2kBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, 2, &
             c_loc(alpha), d_A_p, 3, d_B_p, 3, c_loc(beta), d_C_p, 3, batch_count))
      case (4)
        call hipblasCheck(hipblasZsyr2kBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A_p, 3_c_int64_t, d_B_p, 3_c_int64_t, &
             c_loc(beta), d_C_p, 3_c_int64_t, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasZsyr2kStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, 3, &
             2, c_loc(alpha), d_A, 3, 6_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(beta), d_C, 3, &
             9_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasZsyr2kStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, 6_c_int64_t, d_B, 3_c_int64_t, &
             6_c_int64_t, c_loc(beta), d_C, 3_c_int64_t, 9_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": CP(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
  end subroutine run_z

end program syr2k_variants
