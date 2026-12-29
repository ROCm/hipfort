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

!!!!!!!!!!!!!!
! sytd2 (s/d), hetd2 and hetrd (c/z), single, batched and strided batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! Tridiagonal reduction (upper) of two Hermitian 4x4 matrices, the second twice
! the first. T = Q^H*A*Q with Q*e_n = e_n is unique up to the signs of E: D and |E|
! are checked against a host Householder reduction of A. D, E and tau are
! poisoned before every call.
!!!!!!!!!!!!!!
!
program rocsolver_sytd2_hetd2_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sytd2_hetd2_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: n = 4, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideD = n, strideE = n - 1, strideP = n - 1
    integer, parameter :: are(16) = (/4, 1, 0, 2, 1, 3, 1, 0, 0, 1, 5, 1, 2, 0, 1, 6/)
    integer, parameter :: aim(16) = (/0, -1, 2, 0, 1, 0, -1, 1, -2, 1, 0, -1, 0, -1, 1, 0/)
    real(c_float), target :: hA(n,n,batch)
    real(c_float), target :: hD(n,batch), hE(n-1,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dD, dE, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! Hermitian (real symmetric for s/d) 4x4 matrix, the second entry is twice the first
    hA(:,:,1) = real(reshape(are, (/n, n/)), c_float)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, n*n*batch, 4_c_size_t)
    call dalloc(dD, n*batch, 4_c_size_t)
    call dalloc(dE, (n - 1)*batch, 4_c_size_t)
    call dalloc(dTau, (n - 1)*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 4_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! sytd2: one matrix
    call put_s(dA, hA, n*n)
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_ssytd2(handle, rocblas_fill_upper, n, dA, n, dD, dE, dTau))
    call getr_s(hD, dD, n)
    call getr_s(hE, dE, n - 1)
    call check_trd_s(hA(:,:,1), hD(:,1), hE(:,1), tol, "ssytd2")

    ! sytd2_batched: device array of device pointers
    do b = 1, batch
      call put_s(pA(b), hA(1,1,b), n*n)
    end do
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_ssytd2_batched(handle, rocblas_fill_upper, n, dAarr, n, dD, strideD, dE, strideE, &
                                                   dTau, strideP, batch))
    call getr_s(hD, dD, n*batch)
    call getr_s(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_s(hA(:,:,b), hD(:,b), hE(:,b), tol, "ssytd2_batched")
    end do

    ! sytd2_strided_batched
    call put_s(dA, hA, n*n*batch)
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_ssytd2_strided_batched(handle, rocblas_fill_upper, n, dA, n, strideA, dD, strideD, &
                                                           dE, strideE, dTau, strideP, batch))
    call getr_s(hD, dD, n*batch)
    call getr_s(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_s(hA(:,:,b), hD(:,b), hE(:,b), tol, "ssytd2_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
  end subroutine run_s

  subroutine check_trd_s(A, D, E, tol, what)
    real(c_float), intent(in) :: A(:,:)
    real(c_float), intent(in) :: D(:), E(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_trd(cmplx(A, kind=c_double), real(D, c_double), real(E, c_double), tol, what)
  end subroutine check_trd_s

  subroutine run_d()
    integer(c_int), parameter :: n = 4, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideD = n, strideE = n - 1, strideP = n - 1
    integer, parameter :: are(16) = (/4, 1, 0, 2, 1, 3, 1, 0, 0, 1, 5, 1, 2, 0, 1, 6/)
    integer, parameter :: aim(16) = (/0, -1, 2, 0, 1, 0, -1, 1, -2, 1, 0, -1, 0, -1, 1, 0/)
    real(c_double), target :: hA(n,n,batch)
    real(c_double), target :: hD(n,batch), hE(n-1,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dD, dE, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! Hermitian (real symmetric for s/d) 4x4 matrix, the second entry is twice the first
    hA(:,:,1) = real(reshape(are, (/n, n/)), c_double)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dD, n*batch, 8_c_size_t)
    call dalloc(dE, (n - 1)*batch, 8_c_size_t)
    call dalloc(dTau, (n - 1)*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! sytd2: one matrix
    call put_d(dA, hA, n*n)
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_dsytd2(handle, rocblas_fill_upper, n, dA, n, dD, dE, dTau))
    call getr_d(hD, dD, n)
    call getr_d(hE, dE, n - 1)
    call check_trd_d(hA(:,:,1), hD(:,1), hE(:,1), tol, "dsytd2")

    ! sytd2_batched: device array of device pointers
    do b = 1, batch
      call put_d(pA(b), hA(1,1,b), n*n)
    end do
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_dsytd2_batched(handle, rocblas_fill_upper, n, dAarr, n, dD, strideD, dE, strideE, &
                                                   dTau, strideP, batch))
    call getr_d(hD, dD, n*batch)
    call getr_d(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_d(hA(:,:,b), hD(:,b), hE(:,b), tol, "dsytd2_batched")
    end do

    ! sytd2_strided_batched
    call put_d(dA, hA, n*n*batch)
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_dsytd2_strided_batched(handle, rocblas_fill_upper, n, dA, n, strideA, dD, strideD, &
                                                           dE, strideE, dTau, strideP, batch))
    call getr_d(hD, dD, n*batch)
    call getr_d(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_d(hA(:,:,b), hD(:,b), hE(:,b), tol, "dsytd2_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
  end subroutine run_d

  subroutine check_trd_d(A, D, E, tol, what)
    real(c_double), intent(in) :: A(:,:)
    real(c_double), intent(in) :: D(:), E(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_trd(cmplx(A, kind=c_double), real(D, c_double), real(E, c_double), tol, what)
  end subroutine check_trd_d

  subroutine run_c()
    integer(c_int), parameter :: n = 4, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideD = n, strideE = n - 1, strideP = n - 1
    integer, parameter :: are(16) = (/4, 1, 0, 2, 1, 3, 1, 0, 0, 1, 5, 1, 2, 0, 1, 6/)
    integer, parameter :: aim(16) = (/0, -1, 2, 0, 1, 0, -1, 1, -2, 1, 0, -1, 0, -1, 1, 0/)
    complex(c_float_complex), target :: hA(n,n,batch)
    real(c_float), target :: hD(n,batch), hE(n-1,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dD, dE, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! Hermitian (real symmetric for s/d) 4x4 matrix, the second entry is twice the first
    hA(:,:,1) = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_float)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dD, n*batch, 4_c_size_t)
    call dalloc(dE, (n - 1)*batch, 4_c_size_t)
    call dalloc(dTau, (n - 1)*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! hetd2: one matrix
    call put_c(dA, hA, n*n)
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_chetd2(handle, rocblas_fill_upper, n, dA, n, dD, dE, dTau))
    call getr_s(hD, dD, n)
    call getr_s(hE, dE, n - 1)
    call check_trd_c(hA(:,:,1), hD(:,1), hE(:,1), tol, "chetd2")

    ! hetd2_batched: device array of device pointers
    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), n*n)
    end do
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_chetd2_batched(handle, rocblas_fill_upper, n, dAarr, n, dD, strideD, dE, strideE, &
                                                   dTau, strideP, batch))
    call getr_s(hD, dD, n*batch)
    call getr_s(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_c(hA(:,:,b), hD(:,b), hE(:,b), tol, "chetd2_batched")
    end do

    ! hetd2_strided_batched
    call put_c(dA, hA, n*n*batch)
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_chetd2_strided_batched(handle, rocblas_fill_upper, n, dA, n, strideA, dD, strideD, &
                                                           dE, strideE, dTau, strideP, batch))
    call getr_s(hD, dD, n*batch)
    call getr_s(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_c(hA(:,:,b), hD(:,b), hE(:,b), tol, "chetd2_strided_batched")
    end do

    ! hetrd: one matrix
    call put_c(dA, hA, n*n)
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_chetrd(handle, rocblas_fill_upper, n, dA, n, dD, dE, dTau))
    call getr_s(hD, dD, n)
    call getr_s(hE, dE, n - 1)
    call check_trd_c(hA(:,:,1), hD(:,1), hE(:,1), tol, "chetrd")

    ! hetrd_batched: device array of device pointers
    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), n*n)
    end do
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_chetrd_batched(handle, rocblas_fill_upper, n, dAarr, n, dD, strideD, dE, strideE, &
                                                   dTau, strideP, batch))
    call getr_s(hD, dD, n*batch)
    call getr_s(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_c(hA(:,:,b), hD(:,b), hE(:,b), tol, "chetrd_batched")
    end do

    ! hetrd_strided_batched
    call put_c(dA, hA, n*n*batch)
    call poison(dD, n*batch, 4_c_size_t)
    call poison(dE, (n - 1)*batch, 4_c_size_t)
    call poison(dTau, (n - 1)*batch, 8_c_size_t)
    call rocsolverCheck(rocsolver_chetrd_strided_batched(handle, rocblas_fill_upper, n, dA, n, strideA, dD, strideD, &
                                                           dE, strideE, dTau, strideP, batch))
    call getr_s(hD, dD, n*batch)
    call getr_s(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_c(hA(:,:,b), hD(:,b), hE(:,b), tol, "chetrd_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
  end subroutine run_c

  subroutine check_trd_c(A, D, E, tol, what)
    complex(c_float_complex), intent(in) :: A(:,:)
    real(c_float), intent(in) :: D(:), E(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_trd(cmplx(A, kind=c_double), real(D, c_double), real(E, c_double), tol, what)
  end subroutine check_trd_c

  subroutine run_z()
    integer(c_int), parameter :: n = 4, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideD = n, strideE = n - 1, strideP = n - 1
    integer, parameter :: are(16) = (/4, 1, 0, 2, 1, 3, 1, 0, 0, 1, 5, 1, 2, 0, 1, 6/)
    integer, parameter :: aim(16) = (/0, -1, 2, 0, 1, 0, -1, 1, -2, 1, 0, -1, 0, -1, 1, 0/)
    complex(c_double_complex), target :: hA(n,n,batch)
    real(c_double), target :: hD(n,batch), hE(n-1,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dD, dE, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! Hermitian (real symmetric for s/d) 4x4 matrix, the second entry is twice the first
    hA(:,:,1) = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_double)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, n*n*batch, 16_c_size_t)
    call dalloc(dD, n*batch, 8_c_size_t)
    call dalloc(dE, (n - 1)*batch, 8_c_size_t)
    call dalloc(dTau, (n - 1)*batch, 16_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 16_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! hetd2: one matrix
    call put_z(dA, hA, n*n)
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 16_c_size_t)
    call rocsolverCheck(rocsolver_zhetd2(handle, rocblas_fill_upper, n, dA, n, dD, dE, dTau))
    call getr_d(hD, dD, n)
    call getr_d(hE, dE, n - 1)
    call check_trd_z(hA(:,:,1), hD(:,1), hE(:,1), tol, "zhetd2")

    ! hetd2_batched: device array of device pointers
    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), n*n)
    end do
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 16_c_size_t)
    call rocsolverCheck(rocsolver_zhetd2_batched(handle, rocblas_fill_upper, n, dAarr, n, dD, strideD, dE, strideE, &
                                                   dTau, strideP, batch))
    call getr_d(hD, dD, n*batch)
    call getr_d(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_z(hA(:,:,b), hD(:,b), hE(:,b), tol, "zhetd2_batched")
    end do

    ! hetd2_strided_batched
    call put_z(dA, hA, n*n*batch)
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 16_c_size_t)
    call rocsolverCheck(rocsolver_zhetd2_strided_batched(handle, rocblas_fill_upper, n, dA, n, strideA, dD, strideD, &
                                                           dE, strideE, dTau, strideP, batch))
    call getr_d(hD, dD, n*batch)
    call getr_d(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_z(hA(:,:,b), hD(:,b), hE(:,b), tol, "zhetd2_strided_batched")
    end do

    ! hetrd: one matrix
    call put_z(dA, hA, n*n)
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 16_c_size_t)
    call rocsolverCheck(rocsolver_zhetrd(handle, rocblas_fill_upper, n, dA, n, dD, dE, dTau))
    call getr_d(hD, dD, n)
    call getr_d(hE, dE, n - 1)
    call check_trd_z(hA(:,:,1), hD(:,1), hE(:,1), tol, "zhetrd")

    ! hetrd_batched: device array of device pointers
    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), n*n)
    end do
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 16_c_size_t)
    call rocsolverCheck(rocsolver_zhetrd_batched(handle, rocblas_fill_upper, n, dAarr, n, dD, strideD, dE, strideE, &
                                                   dTau, strideP, batch))
    call getr_d(hD, dD, n*batch)
    call getr_d(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_z(hA(:,:,b), hD(:,b), hE(:,b), tol, "zhetrd_batched")
    end do

    ! hetrd_strided_batched
    call put_z(dA, hA, n*n*batch)
    call poison(dD, n*batch, 8_c_size_t)
    call poison(dE, (n - 1)*batch, 8_c_size_t)
    call poison(dTau, (n - 1)*batch, 16_c_size_t)
    call rocsolverCheck(rocsolver_zhetrd_strided_batched(handle, rocblas_fill_upper, n, dA, n, strideA, dD, strideD, &
                                                           dE, strideE, dTau, strideP, batch))
    call getr_d(hD, dD, n*batch)
    call getr_d(hE, dE, (n - 1)*batch)
    do b = 1, batch
      call check_trd_z(hA(:,:,b), hD(:,b), hE(:,b), tol, "zhetrd_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
  end subroutine run_z

  subroutine check_trd_z(A, D, E, tol, what)
    complex(c_double_complex), intent(in) :: A(:,:)
    real(c_double), intent(in) :: D(:), E(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_trd(cmplx(A, kind=c_double), real(D, c_double), real(E, c_double), tol, what)
  end subroutine check_trd_z

  ! D must match the host reference tridiagonalization of A (uplo upper) and E
  ! its off-diagonal up to sign, each relative to its own largest reference entry
  subroutine check_trd(A, D, E, tol, what)
    complex(c_double), intent(in) :: A(:,:)
    real(c_double), intent(in) :: D(:), E(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: Dref(size(A,1)), Eref(size(A,1) - 1), sD, sE
    integer :: i
    call trd_ref(A, size(A,1), .true., Dref, Eref)
    sD = max(1.0_c_double, maxval(abs(Dref)))
    sE = max(1.0_c_double, maxval(Eref))
    do i = 1, size(A,1)
      call check_err(abs(D(i) - Dref(i)) / sD, tol, what // " D")
    end do
    do i = 1, size(A,1) - 1
      call check_err(abs(abs(E(i)) - Eref(i)) / sE, tol, what // " |E|")
    end do
  end subroutine check_trd

  ! Host reference of the Householder reduction of the Hermitian A to the
  ! tridiagonal T = Q^H * A * Q, LAPACK convention: uplo upper annihilates from
  ! the last column (Q * e_n = e_n), lower from the first (Q * e_1 = e_1). With
  ! that column of Q fixed, D is unique and E is unique up to sign: E = |E|.
  subroutine trd_ref(A, nn, upper, D, E)
    integer, intent(in) :: nn
    complex(c_double), intent(in) :: A(nn,nn)
    logical, intent(in) :: upper
    real(c_double), intent(out) :: D(nn), E(nn-1)
    complex(c_double) :: W(nn,nn), v(nn), H(nn,nn), beta
    real(c_double) :: nx
    integer :: i, j, l, lo, hi, t, m
    W = A
    E = 0
    do j = 1, nn - 1
      ! reflector on rows lo:hi of column i + 1 (upper) or i (lower), mapping
      ! them onto row t
      if (upper) then
        i = nn - j
        lo = 1
        hi = i
        t = i
        v(lo:hi) = W(lo:hi,i+1)
      else
        i = j
        lo = i + 1
        hi = nn
        t = i + 1
        v(lo:hi) = W(lo:hi,i)
      end if
      m = hi - lo + 1
      nx = sqrt(sum(abs(v(lo:hi))**2))
      E(i) = nx
      if (nx == 0) cycle
      beta = -nx
      if (abs(v(t)) > 0) beta = -nx * v(t) / abs(v(t))
      v(t) = v(t) - beta
      H(1:m,1:m) = -2 / sum(abs(v(lo:hi))**2) * &
          matmul(reshape(v(lo:hi), [m,1]), reshape(conjg(v(lo:hi)), [1,m]))
      do l = 1, m
        H(l,l) = H(l,l) + 1
      end do
      W(lo:hi,lo:hi) = matmul(H(1:m,1:m), matmul(W(lo:hi,lo:hi), H(1:m,1:m)))
    end do
    do i = 1, nn
      D(i) = real(W(i,i), c_double)
    end do
  end subroutine trd_ref

  subroutine put_s(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_s

  subroutine get_s(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_s

  subroutine cmp1_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_s

  subroutine cmp2_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_s

  subroutine check_orth_s(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    real(c_float), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(transpose(Q), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_s

  subroutine put_d(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_d

  subroutine get_d(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_d

  subroutine cmp1_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_d

  subroutine cmp2_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_d

  subroutine check_orth_d(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    real(c_double), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(transpose(Q), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_d

  subroutine put_c(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    complex(c_float_complex), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_c

  subroutine get_c(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    complex(c_float_complex), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_c

  subroutine cmp1_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_c

  subroutine cmp2_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_c

  subroutine check_orth_c(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    complex(c_float_complex), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(conjg(transpose(Q)), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_c

  subroutine put_z(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    complex(c_double_complex), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 16_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_z

  subroutine get_z(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    complex(c_double_complex), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 16_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_z

  subroutine cmp1_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_z

  subroutine cmp2_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_z

  subroutine check_orth_z(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    complex(c_double_complex), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(conjg(transpose(Q)), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_z

  subroutine putr_s(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4_c_size_t, hipMemcpyHostToDevice))
  end subroutine putr_s

  subroutine getr_s(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4_c_size_t, hipMemcpyDeviceToHost))
  end subroutine getr_s

  subroutine putr_d(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine putr_d

  subroutine getr_d(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine getr_d

  subroutine check_err(err, tol, what)
    real(c_double), intent(in) :: err, tol
    character(len=*), intent(in) :: what
    ! written so that a NaN error also fails
    if (.not. (err <= tol)) then
      write(*,*) "FAILED! ", what, " error = ", err, " tolerance = ", tol
      call exit(1)
    end if
  end subroutine check_err

  subroutine check_ival(d, cnt, expected, what)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt, expected
    character(len=*), intent(in) :: what
    integer(c_int), target :: h(cnt)
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
    if (any(h /= expected)) then
      write(*,*) "FAILED! ", what, " = ", h, " expected ", expected
      call exit(1)
    end if
  end subroutine check_ival

  subroutine check_info(d, cnt, what)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    call check_ival(d, cnt, 0, what // " info")
  end subroutine check_info

  subroutine dalloc(d, cnt, bytes)
    type(c_ptr), intent(inout) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMalloc(d, int(cnt, c_size_t) * bytes))
  end subroutine dalloc

  ! Fill an output buffer with 0xFF bytes before a call (NaN for floats, -1 for
  ! integers), so a call that does not write it cannot pass on stale results
  subroutine poison(d, cnt, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, int(cnt, c_size_t) * bytes))
  end subroutine poison

  subroutine put_ptrs(d, h, cnt)
    type(c_ptr), intent(inout) :: d
    integer(c_int), intent(in) :: cnt
    type(c_ptr), target, intent(in) :: h(cnt)
    call hipCheck(hipMalloc(d, int(cnt, c_size_t) * c_sizeof(c_null_ptr)))
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * c_sizeof(c_null_ptr), hipMemcpyHostToDevice))
  end subroutine put_ptrs

  subroutine put_i(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_int), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4, hipMemcpyHostToDevice))
  end subroutine put_i

  subroutine get_i(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    integer(c_int), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
  end subroutine get_i

end program rocsolver_sytd2_hetd2_variants
