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
! sygs2 and sygst (s/d), hegs2 and hegst (c/z), single, batched and strided
! batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! Reduction of the generalized eigenproblem A*x = w*B*x (itype ax, upper) to
! standard form for two Hermitian 3x3 matrices, the second twice the first, with
! B = U^H*U given by its Cholesky factor U. The upper triangle of the result must
! be U^-H*A*U^-1, computed on the host with the exact inverse of U.
!!!!!!!!!!!!!!
!
program rocsolver_sygst_hegst_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sygst_hegst_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    real(c_float), target :: hA(n,n,batch), hB(n,n,batch), hOut(n,n,batch), hE(n,n,batch)
    real(c_float) :: hUinv(n,n)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! A Hermitian (real symmetric for s/d), the second entry twice the first. B holds the
    ! Cholesky factor U of the metric (upper, B = U^H*U) and U^-1 is exact in binary.
    hA(:,:,1) = real(reshape(are, (/n, n/)), c_float)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = reshape((/1, 0, 0, 1, 2, 0, 0, 1, 4/), (/n, n/))
    hB(:,:,2) = hB(:,:,1)
    hUinv = reshape((/1.0, 0.0, 0.0, -0.5, 0.5, 0.0, 0.125, -0.125, 0.25/), (/n, n/))
    ! itype ax, upper: A is replaced by U^-H * A * U^-1
    do b = 1, batch
      hE(:,:,b) = matmul(transpose(hUinv), matmul(hA(:,:,b), hUinv))
    end do

    call dalloc(dA, n*n*batch, 4_c_size_t)
    call dalloc(dB, n*n*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 4_c_size_t)
      call dalloc(pB(b), n*n, 4_c_size_t)
      call put_s(pB(b), hB(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_s(dB, hB, n*n*batch)

    ! sygs2: one matrix
    call put_s(dA, hA, n*n)
    call rocsolverCheck(rocsolver_ssygs2(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_s(hOut, dA, n*n)
    call check_upper_s(hOut(:,:,1), hE(:,:,1), tol, "ssygs2")

    ! sygs2_batched: device arrays of device pointers
    do b = 1, batch
      call put_s(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_ssygs2_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_s(hOut(1,1,b), pA(b), n*n)
      call check_upper_s(hOut(:,:,b), hE(:,:,b), tol, "ssygs2_batched")
    end do

    ! sygs2_strided_batched
    call put_s(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_ssygs2_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_s(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_s(hOut(:,:,b), hE(:,:,b), tol, "ssygs2_strided_batched")
    end do

    ! sygst: one matrix
    call put_s(dA, hA, n*n)
    call rocsolverCheck(rocsolver_ssygst(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_s(hOut, dA, n*n)
    call check_upper_s(hOut(:,:,1), hE(:,:,1), tol, "ssygst")

    ! sygst_batched: device arrays of device pointers
    do b = 1, batch
      call put_s(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_ssygst_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_s(hOut(1,1,b), pA(b), n*n)
      call check_upper_s(hOut(:,:,b), hE(:,:,b), tol, "ssygst_batched")
    end do

    ! sygst_strided_batched
    call put_s(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_ssygst_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_s(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_s(hOut(:,:,b), hE(:,:,b), tol, "ssygst_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_s

  subroutine check_upper_s(got, want, tol, what)
    ! Compare the upper triangles, the only part written
    real(c_float), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    integer :: i, j
    err = 0
    do j = 1, size(want,2)
      do i = 1, j
        err = max(err, real(abs(got(i,j) - want(i,j)), c_double))
      end do
    end do
    call check_err(err / real(maxval(abs(want)), c_double), tol, what)
  end subroutine check_upper_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    real(c_double), target :: hA(n,n,batch), hB(n,n,batch), hOut(n,n,batch), hE(n,n,batch)
    real(c_double) :: hUinv(n,n)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! A Hermitian (real symmetric for s/d), the second entry twice the first. B holds the
    ! Cholesky factor U of the metric (upper, B = U^H*U) and U^-1 is exact in binary.
    hA(:,:,1) = real(reshape(are, (/n, n/)), c_double)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = reshape((/1, 0, 0, 1, 2, 0, 0, 1, 4/), (/n, n/))
    hB(:,:,2) = hB(:,:,1)
    hUinv = reshape((/1.0, 0.0, 0.0, -0.5, 0.5, 0.0, 0.125, -0.125, 0.25/), (/n, n/))
    ! itype ax, upper: A is replaced by U^-H * A * U^-1
    do b = 1, batch
      hE(:,:,b) = matmul(transpose(hUinv), matmul(hA(:,:,b), hUinv))
    end do

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dB, n*n*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pB(b), n*n, 8_c_size_t)
      call put_d(pB(b), hB(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_d(dB, hB, n*n*batch)

    ! sygs2: one matrix
    call put_d(dA, hA, n*n)
    call rocsolverCheck(rocsolver_dsygs2(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_d(hOut, dA, n*n)
    call check_upper_d(hOut(:,:,1), hE(:,:,1), tol, "dsygs2")

    ! sygs2_batched: device arrays of device pointers
    do b = 1, batch
      call put_d(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_dsygs2_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_d(hOut(1,1,b), pA(b), n*n)
      call check_upper_d(hOut(:,:,b), hE(:,:,b), tol, "dsygs2_batched")
    end do

    ! sygs2_strided_batched
    call put_d(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_dsygs2_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_d(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_d(hOut(:,:,b), hE(:,:,b), tol, "dsygs2_strided_batched")
    end do

    ! sygst: one matrix
    call put_d(dA, hA, n*n)
    call rocsolverCheck(rocsolver_dsygst(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_d(hOut, dA, n*n)
    call check_upper_d(hOut(:,:,1), hE(:,:,1), tol, "dsygst")

    ! sygst_batched: device arrays of device pointers
    do b = 1, batch
      call put_d(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_dsygst_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_d(hOut(1,1,b), pA(b), n*n)
      call check_upper_d(hOut(:,:,b), hE(:,:,b), tol, "dsygst_batched")
    end do

    ! sygst_strided_batched
    call put_d(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_dsygst_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_d(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_d(hOut(:,:,b), hE(:,:,b), tol, "dsygst_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_d

  subroutine check_upper_d(got, want, tol, what)
    ! Compare the upper triangles, the only part written
    real(c_double), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    integer :: i, j
    err = 0
    do j = 1, size(want,2)
      do i = 1, j
        err = max(err, real(abs(got(i,j) - want(i,j)), c_double))
      end do
    end do
    call check_err(err / real(maxval(abs(want)), c_double), tol, what)
  end subroutine check_upper_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    complex(c_float_complex), target :: hA(n,n,batch), hB(n,n,batch), hOut(n,n,batch), hE(n,n,batch)
    complex(c_float_complex) :: hUinv(n,n)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! A Hermitian (real symmetric for s/d), the second entry twice the first. B holds the
    ! Cholesky factor U of the metric (upper, B = U^H*U) and U^-1 is exact in binary.
    hA(:,:,1) = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_float)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = reshape((/1, 0, 0, 1, 2, 0, 0, 1, 4/), (/n, n/))
    hB(:,:,2) = hB(:,:,1)
    hUinv = reshape((/1.0, 0.0, 0.0, -0.5, 0.5, 0.0, 0.125, -0.125, 0.25/), (/n, n/))
    ! itype ax, upper: A is replaced by U^-H * A * U^-1
    do b = 1, batch
      hE(:,:,b) = matmul(conjg(transpose(hUinv)), matmul(hA(:,:,b), hUinv))
    end do

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dB, n*n*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pB(b), n*n, 8_c_size_t)
      call put_c(pB(b), hB(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_c(dB, hB, n*n*batch)

    ! hegs2: one matrix
    call put_c(dA, hA, n*n)
    call rocsolverCheck(rocsolver_chegs2(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_c(hOut, dA, n*n)
    call check_upper_c(hOut(:,:,1), hE(:,:,1), tol, "chegs2")

    ! hegs2_batched: device arrays of device pointers
    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_chegs2_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_c(hOut(1,1,b), pA(b), n*n)
      call check_upper_c(hOut(:,:,b), hE(:,:,b), tol, "chegs2_batched")
    end do

    ! hegs2_strided_batched
    call put_c(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_chegs2_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_c(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_c(hOut(:,:,b), hE(:,:,b), tol, "chegs2_strided_batched")
    end do

    ! hegst: one matrix
    call put_c(dA, hA, n*n)
    call rocsolverCheck(rocsolver_chegst(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_c(hOut, dA, n*n)
    call check_upper_c(hOut(:,:,1), hE(:,:,1), tol, "chegst")

    ! hegst_batched: device arrays of device pointers
    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_chegst_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_c(hOut(1,1,b), pA(b), n*n)
      call check_upper_c(hOut(:,:,b), hE(:,:,b), tol, "chegst_batched")
    end do

    ! hegst_strided_batched
    call put_c(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_chegst_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_c(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_c(hOut(:,:,b), hE(:,:,b), tol, "chegst_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_c

  subroutine check_upper_c(got, want, tol, what)
    ! Compare the upper triangles, the only part written
    complex(c_float_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    integer :: i, j
    err = 0
    do j = 1, size(want,2)
      do i = 1, j
        err = max(err, real(abs(got(i,j) - want(i,j)), c_double))
      end do
    end do
    call check_err(err / real(maxval(abs(want)), c_double), tol, what)
  end subroutine check_upper_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    complex(c_double_complex), target :: hA(n,n,batch), hB(n,n,batch), hOut(n,n,batch), hE(n,n,batch)
    complex(c_double_complex) :: hUinv(n,n)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! A Hermitian (real symmetric for s/d), the second entry twice the first. B holds the
    ! Cholesky factor U of the metric (upper, B = U^H*U) and U^-1 is exact in binary.
    hA(:,:,1) = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_double)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = reshape((/1, 0, 0, 1, 2, 0, 0, 1, 4/), (/n, n/))
    hB(:,:,2) = hB(:,:,1)
    hUinv = reshape((/1.0, 0.0, 0.0, -0.5, 0.5, 0.0, 0.125, -0.125, 0.25/), (/n, n/))
    ! itype ax, upper: A is replaced by U^-H * A * U^-1
    do b = 1, batch
      hE(:,:,b) = matmul(conjg(transpose(hUinv)), matmul(hA(:,:,b), hUinv))
    end do

    call dalloc(dA, n*n*batch, 16_c_size_t)
    call dalloc(dB, n*n*batch, 16_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 16_c_size_t)
      call dalloc(pB(b), n*n, 16_c_size_t)
      call put_z(pB(b), hB(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_z(dB, hB, n*n*batch)

    ! hegs2: one matrix
    call put_z(dA, hA, n*n)
    call rocsolverCheck(rocsolver_zhegs2(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_z(hOut, dA, n*n)
    call check_upper_z(hOut(:,:,1), hE(:,:,1), tol, "zhegs2")

    ! hegs2_batched: device arrays of device pointers
    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_zhegs2_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_z(hOut(1,1,b), pA(b), n*n)
      call check_upper_z(hOut(:,:,b), hE(:,:,b), tol, "zhegs2_batched")
    end do

    ! hegs2_strided_batched
    call put_z(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_zhegs2_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_z(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_z(hOut(:,:,b), hE(:,:,b), tol, "zhegs2_strided_batched")
    end do

    ! hegst: one matrix
    call put_z(dA, hA, n*n)
    call rocsolverCheck(rocsolver_zhegst(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, dB, n))
    call get_z(hOut, dA, n*n)
    call check_upper_z(hOut(:,:,1), hE(:,:,1), tol, "zhegst")

    ! hegst_batched: device arrays of device pointers
    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_zhegst_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dAarr, n, &
                                                   dBarr, n, batch))
    do b = 1, batch
      call get_z(hOut(1,1,b), pA(b), n*n)
      call check_upper_z(hOut(:,:,b), hE(:,:,b), tol, "zhegst_batched")
    end do

    ! hegst_strided_batched
    call put_z(dA, hA, n*n*batch)
    call rocsolverCheck(rocsolver_zhegst_strided_batched(handle, rocblas_eform_ax, rocblas_fill_upper, n, dA, n, &
                                                           strideA, dB, n, strideB, batch))
    call get_z(hOut, dA, n*n*batch)
    do b = 1, batch
      call check_upper_z(hOut(:,:,b), hE(:,:,b), tol, "zhegst_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_z

  subroutine check_upper_z(got, want, tol, what)
    ! Compare the upper triangles, the only part written
    complex(c_double_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    integer :: i, j
    err = 0
    do j = 1, size(want,2)
      do i = 1, j
        err = max(err, real(abs(got(i,j) - want(i,j)), c_double))
      end do
    end do
    call check_err(err / real(maxval(abs(want)), c_double), tol, what)
  end subroutine check_upper_z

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

end program rocsolver_sygst_hegst_variants
