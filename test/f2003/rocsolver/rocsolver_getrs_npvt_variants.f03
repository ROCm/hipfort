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
! getrs_npvt in all precisions with 32-bit and 64-bit sizes, single, batched and
! strided batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! A = L*U is given already factored (no pivoting), as getrf_npvt would return it.
! Two systems A_b*x = b_b (A_2 = L*(2*U)) with known x are solved with each of the six
! forms of getrs_npvt for s/d/c/z, and the solutions are compared with x.
!!!!!!!!!!!!!!
!
program rocsolver_getrs_npvt_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_getrs_npvt_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1, batch64 = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    real(c_float), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hX(n,batch), hB(n,batch), hOut(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-3

    ! L is unit lower triangular and U upper triangular. F stores the strictly lower part of L
    ! over U, as getrf_npvt returns the factorization of A = L*U.
    hL = real(reshape(lre, (/n, n/)), c_float)
    hU = real(reshape(ure, (/n, n/)), c_float)
    hX(:,1) = real((/1, 2, 3/), c_float)
    hX(:,2) = real((/-1, 0, 2/), c_float)
    do b = 1, batch
      ! Entry b factors A_b = L*(b*U), with its own right-hand side b_b = A_b*x_b
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hA(:,:,b) = matmul(hL, b * hU)
      hB(:,b) = matmul(hA(:,:,b), hX(:,b))
    end do

    call dalloc(dA, n*n*batch, 4_c_size_t)
    call dalloc(dB, n*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 4_c_size_t)
      call dalloc(pB(b), n, 4_c_size_t)
      call put_s(pA(b), hF(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_s(dA, hF, n*n*batch)

    ! One system, 32-bit then 64-bit sizes
    call put_s(dB, hB, n)
    call rocsolverCheck(rocsolver_sgetrs_npvt(handle, rocblas_operation_none, n, nrhs, dA, n, dB, n))
    call get_s(hOut, dB, n)
    call cmp1_s(hOut(:,1), hX(:,1), tol, "sgetrs_npvt")

    call put_s(dB, hB, n)
    call rocsolverCheck(rocsolver_sgetrs_npvt_64(handle, rocblas_operation_none, n64, nrhs64, dA, n64, dB, n64))
    call get_s(hOut, dB, n)
    call cmp1_s(hOut(:,1), hX(:,1), tol, "sgetrs_npvt_64")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_s(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_sgetrs_npvt_batched(handle, rocblas_operation_none, n, nrhs, dAarr, n, &
                                                       dBarr, n, batch))
    do b = 1, batch
      call get_s(hOut(1,b), pB(b), n)
    end do
    call cmp2_s(hOut, hX, tol, "sgetrs_npvt_batched")

    do b = 1, batch
      call put_s(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_sgetrs_npvt_batched_64(handle, rocblas_operation_none, n64, nrhs64, dAarr, n64, &
                                                          dBarr, n64, batch64))
    do b = 1, batch
      call get_s(hOut(1,b), pB(b), n)
    end do
    call cmp2_s(hOut, hX, tol, "sgetrs_npvt_batched_64")

    ! Strided batched: one buffer per argument
    call put_s(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_sgetrs_npvt_strided_batched(handle, rocblas_operation_none, n, nrhs, dA, n, &
                                                               strideA, dB, n, strideB, batch))
    call get_s(hOut, dB, n*batch)
    call cmp2_s(hOut, hX, tol, "sgetrs_npvt_strided_batched")

    call put_s(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_sgetrs_npvt_strided_batched_64(handle, rocblas_operation_none, n64, nrhs64, &
                                                                  dA, n64, strideA, dB, n64, strideB, batch64))
    call get_s(hOut, dB, n*batch)
    call cmp2_s(hOut, hX, tol, "sgetrs_npvt_strided_batched_64")

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1, batch64 = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    real(c_double), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hX(n,batch), hB(n,batch), hOut(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-10

    ! L is unit lower triangular and U upper triangular. F stores the strictly lower part of L
    ! over U, as getrf_npvt returns the factorization of A = L*U.
    hL = real(reshape(lre, (/n, n/)), c_double)
    hU = real(reshape(ure, (/n, n/)), c_double)
    hX(:,1) = real((/1, 2, 3/), c_double)
    hX(:,2) = real((/-1, 0, 2/), c_double)
    do b = 1, batch
      ! Entry b factors A_b = L*(b*U), with its own right-hand side b_b = A_b*x_b
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hA(:,:,b) = matmul(hL, b * hU)
      hB(:,b) = matmul(hA(:,:,b), hX(:,b))
    end do

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dB, n*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pB(b), n, 8_c_size_t)
      call put_d(pA(b), hF(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_d(dA, hF, n*n*batch)

    ! One system, 32-bit then 64-bit sizes
    call put_d(dB, hB, n)
    call rocsolverCheck(rocsolver_dgetrs_npvt(handle, rocblas_operation_none, n, nrhs, dA, n, dB, n))
    call get_d(hOut, dB, n)
    call cmp1_d(hOut(:,1), hX(:,1), tol, "dgetrs_npvt")

    call put_d(dB, hB, n)
    call rocsolverCheck(rocsolver_dgetrs_npvt_64(handle, rocblas_operation_none, n64, nrhs64, dA, n64, dB, n64))
    call get_d(hOut, dB, n)
    call cmp1_d(hOut(:,1), hX(:,1), tol, "dgetrs_npvt_64")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_d(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_dgetrs_npvt_batched(handle, rocblas_operation_none, n, nrhs, dAarr, n, &
                                                       dBarr, n, batch))
    do b = 1, batch
      call get_d(hOut(1,b), pB(b), n)
    end do
    call cmp2_d(hOut, hX, tol, "dgetrs_npvt_batched")

    do b = 1, batch
      call put_d(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_dgetrs_npvt_batched_64(handle, rocblas_operation_none, n64, nrhs64, dAarr, n64, &
                                                          dBarr, n64, batch64))
    do b = 1, batch
      call get_d(hOut(1,b), pB(b), n)
    end do
    call cmp2_d(hOut, hX, tol, "dgetrs_npvt_batched_64")

    ! Strided batched: one buffer per argument
    call put_d(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_dgetrs_npvt_strided_batched(handle, rocblas_operation_none, n, nrhs, dA, n, &
                                                               strideA, dB, n, strideB, batch))
    call get_d(hOut, dB, n*batch)
    call cmp2_d(hOut, hX, tol, "dgetrs_npvt_strided_batched")

    call put_d(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_dgetrs_npvt_strided_batched_64(handle, rocblas_operation_none, n64, nrhs64, &
                                                                  dA, n64, strideA, dB, n64, strideB, batch64))
    call get_d(hOut, dB, n*batch)
    call cmp2_d(hOut, hX, tol, "dgetrs_npvt_strided_batched_64")

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1, batch64 = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    complex(c_float_complex), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hX(n,batch), hB(n,batch), hOut(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-3

    ! L is unit lower triangular and U upper triangular. F stores the strictly lower part of L
    ! over U, as getrf_npvt returns the factorization of A = L*U.
    hL = cmplx(reshape(lre, (/n, n/)), reshape(lim, (/n, n/)), kind=c_float)
    hU = cmplx(reshape(ure, (/n, n/)), reshape(uim, (/n, n/)), kind=c_float)
    hX(:,1) = cmplx((/1, 2, 3/), (/0, -1, 1/), kind=c_float)
    hX(:,2) = cmplx((/-1, 0, 2/), (/2, 1, 0/), kind=c_float)
    do b = 1, batch
      ! Entry b factors A_b = L*(b*U), with its own right-hand side b_b = A_b*x_b
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hA(:,:,b) = matmul(hL, b * hU)
      hB(:,b) = matmul(hA(:,:,b), hX(:,b))
    end do

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dB, n*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pB(b), n, 8_c_size_t)
      call put_c(pA(b), hF(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_c(dA, hF, n*n*batch)

    ! One system, 32-bit then 64-bit sizes
    call put_c(dB, hB, n)
    call rocsolverCheck(rocsolver_cgetrs_npvt(handle, rocblas_operation_none, n, nrhs, dA, n, dB, n))
    call get_c(hOut, dB, n)
    call cmp1_c(hOut(:,1), hX(:,1), tol, "cgetrs_npvt")

    call put_c(dB, hB, n)
    call rocsolverCheck(rocsolver_cgetrs_npvt_64(handle, rocblas_operation_none, n64, nrhs64, dA, n64, dB, n64))
    call get_c(hOut, dB, n)
    call cmp1_c(hOut(:,1), hX(:,1), tol, "cgetrs_npvt_64")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_c(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_cgetrs_npvt_batched(handle, rocblas_operation_none, n, nrhs, dAarr, n, &
                                                       dBarr, n, batch))
    do b = 1, batch
      call get_c(hOut(1,b), pB(b), n)
    end do
    call cmp2_c(hOut, hX, tol, "cgetrs_npvt_batched")

    do b = 1, batch
      call put_c(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_cgetrs_npvt_batched_64(handle, rocblas_operation_none, n64, nrhs64, dAarr, n64, &
                                                          dBarr, n64, batch64))
    do b = 1, batch
      call get_c(hOut(1,b), pB(b), n)
    end do
    call cmp2_c(hOut, hX, tol, "cgetrs_npvt_batched_64")

    ! Strided batched: one buffer per argument
    call put_c(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_cgetrs_npvt_strided_batched(handle, rocblas_operation_none, n, nrhs, dA, n, &
                                                               strideA, dB, n, strideB, batch))
    call get_c(hOut, dB, n*batch)
    call cmp2_c(hOut, hX, tol, "cgetrs_npvt_strided_batched")

    call put_c(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_cgetrs_npvt_strided_batched_64(handle, rocblas_operation_none, n64, nrhs64, &
                                                                  dA, n64, strideA, dB, n64, strideB, batch64))
    call get_c(hOut, dB, n*batch)
    call cmp2_c(hOut, hX, tol, "cgetrs_npvt_strided_batched_64")

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1, batch64 = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    complex(c_double_complex), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hX(n,batch), hB(n,batch), hOut(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch)
    type(c_ptr) :: dA, dB, dAarr, dBarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-10

    ! L is unit lower triangular and U upper triangular. F stores the strictly lower part of L
    ! over U, as getrf_npvt returns the factorization of A = L*U.
    hL = cmplx(reshape(lre, (/n, n/)), reshape(lim, (/n, n/)), kind=c_double)
    hU = cmplx(reshape(ure, (/n, n/)), reshape(uim, (/n, n/)), kind=c_double)
    hX(:,1) = cmplx((/1, 2, 3/), (/0, -1, 1/), kind=c_double)
    hX(:,2) = cmplx((/-1, 0, 2/), (/2, 1, 0/), kind=c_double)
    do b = 1, batch
      ! Entry b factors A_b = L*(b*U), with its own right-hand side b_b = A_b*x_b
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hA(:,:,b) = matmul(hL, b * hU)
      hB(:,b) = matmul(hA(:,:,b), hX(:,b))
    end do

    call dalloc(dA, n*n*batch, 16_c_size_t)
    call dalloc(dB, n*batch, 16_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 16_c_size_t)
      call dalloc(pB(b), n, 16_c_size_t)
      call put_z(pA(b), hF(1,1,b), n*n)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_z(dA, hF, n*n*batch)

    ! One system, 32-bit then 64-bit sizes
    call put_z(dB, hB, n)
    call rocsolverCheck(rocsolver_zgetrs_npvt(handle, rocblas_operation_none, n, nrhs, dA, n, dB, n))
    call get_z(hOut, dB, n)
    call cmp1_z(hOut(:,1), hX(:,1), tol, "zgetrs_npvt")

    call put_z(dB, hB, n)
    call rocsolverCheck(rocsolver_zgetrs_npvt_64(handle, rocblas_operation_none, n64, nrhs64, dA, n64, dB, n64))
    call get_z(hOut, dB, n)
    call cmp1_z(hOut(:,1), hX(:,1), tol, "zgetrs_npvt_64")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_z(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_zgetrs_npvt_batched(handle, rocblas_operation_none, n, nrhs, dAarr, n, &
                                                       dBarr, n, batch))
    do b = 1, batch
      call get_z(hOut(1,b), pB(b), n)
    end do
    call cmp2_z(hOut, hX, tol, "zgetrs_npvt_batched")

    do b = 1, batch
      call put_z(pB(b), hB(1,b), n)
    end do
    call rocsolverCheck(rocsolver_zgetrs_npvt_batched_64(handle, rocblas_operation_none, n64, nrhs64, dAarr, n64, &
                                                          dBarr, n64, batch64))
    do b = 1, batch
      call get_z(hOut(1,b), pB(b), n)
    end do
    call cmp2_z(hOut, hX, tol, "zgetrs_npvt_batched_64")

    ! Strided batched: one buffer per argument
    call put_z(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_zgetrs_npvt_strided_batched(handle, rocblas_operation_none, n, nrhs, dA, n, &
                                                               strideA, dB, n, strideB, batch))
    call get_z(hOut, dB, n*batch)
    call cmp2_z(hOut, hX, tol, "zgetrs_npvt_strided_batched")

    call put_z(dB, hB, n*batch)
    call rocsolverCheck(rocsolver_zgetrs_npvt_strided_batched_64(handle, rocblas_operation_none, n64, nrhs64, &
                                                                  dA, n64, strideA, dB, n64, strideB, batch64))
    call get_z(hOut, dB, n*batch)
    call cmp2_z(hOut, hX, tol, "zgetrs_npvt_strided_batched_64")

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
  end subroutine run_z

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

end program rocsolver_getrs_npvt_variants
