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
! getri_outofplace and getri_npvt_outofplace in all precisions, single, batched
! and strided batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! The LU factors of two 3x3 matrices are given directly, with pivot vectors that
! swap rows (getri_outofplace) or read without pivoting (getri_npvt_outofplace).
! Every form writes the inverse to a separate matrix C, checked with A*C = I.
!!!!!!!!!!!!!!
!
program rocsolver_getri_outofplace_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_getri_outofplace_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int64_t), parameter :: strideA = n*n, strideP = n, strideC = n*n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    real(c_float), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hAn(n,n,batch), hC(n,n,batch)
    real(c_float) :: row(n)
    integer(c_int), target :: hIpiv(n,batch)
    type(c_ptr), target :: pA(batch), pC(batch)
    type(c_ptr) :: dA, dC, dIpiv, dInfo, dAarr, dCarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-3

    hL = real(reshape(lre, (/n, n/)), c_float)
    hU = real(reshape(ure, (/n, n/)), c_float)
    hIpiv(:,1) = (/2, 2, 3/)
    hIpiv(:,2) = (/1, 3, 3/)
    do b = 1, batch
      ! Entry b stores the strictly lower part of L over b*U. Without pivoting it is the
      ! factorization of L*(b*U), and with the pivots ipiv the one of P^T*L*(b*U).
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hAn(:,:,b) = matmul(hL, b * hU)
      hA(:,:,b) = hAn(:,:,b)
      do i = n, 1, -1
        row = hA(i,:,b)
        hA(i,:,b) = hA(hIpiv(i,b),:,b)
        hA(hIpiv(i,b),:,b) = row
      end do
    end do

    call dalloc(dA, n*n*batch, 4_c_size_t)
    call dalloc(dC, n*n*batch, 4_c_size_t)
    call dalloc(dIpiv, n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 4_c_size_t)
      call dalloc(pC(b), n*n, 4_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dCarr, pC, batch)
    call put_i(dIpiv, hIpiv, n*batch)

    ! getri_outofplace: C = inv(A) from the LU factors and the pivots
    call put_s(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_sgetri_outofplace(handle, n, dA, n, dIpiv, dC, n, dInfo))
    call check_info(dInfo, 1, "sgetri_outofplace")
    call get_s(hC, dC, n*n)
    call check_inv_s(hA(:,:,1), hC(:,:,1), tol, "sgetri_outofplace")

    do b = 1, batch
      call put_s(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_sgetri_outofplace_batched(handle, n, dAarr, n, dIpiv, strideP, dCarr, n, &
                                                             dInfo, batch))
    call check_info(dInfo, batch, "sgetri_outofplace_batched")
    do b = 1, batch
      call get_s(hC(1,1,b), pC(b), n*n)
      call check_inv_s(hA(:,:,b), hC(:,:,b), tol, "sgetri_outofplace_batched")
    end do

    call put_s(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_sgetri_outofplace_strided_batched(handle, n, dA, n, strideA, dIpiv, strideP, &
                                                                     dC, n, strideC, dInfo, batch))
    call check_info(dInfo, batch, "sgetri_outofplace_strided_batched")
    call get_s(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_s(hA(:,:,b), hC(:,:,b), tol, "sgetri_outofplace_strided_batched")
    end do

    ! getri_npvt_outofplace: the same factors read as a factorization without pivoting
    call put_s(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_sgetri_npvt_outofplace(handle, n, dA, n, dC, n, dInfo))
    call check_info(dInfo, 1, "sgetri_npvt_outofplace")
    call get_s(hC, dC, n*n)
    call check_inv_s(hAn(:,:,1), hC(:,:,1), tol, "sgetri_npvt_outofplace")

    do b = 1, batch
      call put_s(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_sgetri_npvt_outofplace_batched(handle, n, dAarr, n, dCarr, n, dInfo, batch))
    call check_info(dInfo, batch, "sgetri_npvt_outofplace_batched")
    do b = 1, batch
      call get_s(hC(1,1,b), pC(b), n*n)
      call check_inv_s(hAn(:,:,b), hC(:,:,b), tol, "sgetri_npvt_outofplace_batched")
    end do

    call put_s(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_sgetri_npvt_outofplace_strided_batched(handle, n, dA, n, strideA, dC, n, strideC, &
                                                                          dInfo, batch))
    call check_info(dInfo, batch, "sgetri_npvt_outofplace_strided_batched")
    call get_s(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_s(hAn(:,:,b), hC(:,:,b), tol, "sgetri_npvt_outofplace_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pC(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dCarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine check_inv_s(A, C, tol, what)
    ! A*C = I
    real(c_float), intent(in) :: A(:,:), C(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float) :: G(size(A,1), size(A,1))
    integer :: i
    G = matmul(A, C)
    do i = 1, size(A,1)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what)
  end subroutine check_inv_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideP = n, strideC = n*n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    real(c_double), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hAn(n,n,batch), hC(n,n,batch)
    real(c_double) :: row(n)
    integer(c_int), target :: hIpiv(n,batch)
    type(c_ptr), target :: pA(batch), pC(batch)
    type(c_ptr) :: dA, dC, dIpiv, dInfo, dAarr, dCarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-10

    hL = real(reshape(lre, (/n, n/)), c_double)
    hU = real(reshape(ure, (/n, n/)), c_double)
    hIpiv(:,1) = (/2, 2, 3/)
    hIpiv(:,2) = (/1, 3, 3/)
    do b = 1, batch
      ! Entry b stores the strictly lower part of L over b*U. Without pivoting it is the
      ! factorization of L*(b*U), and with the pivots ipiv the one of P^T*L*(b*U).
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hAn(:,:,b) = matmul(hL, b * hU)
      hA(:,:,b) = hAn(:,:,b)
      do i = n, 1, -1
        row = hA(i,:,b)
        hA(i,:,b) = hA(hIpiv(i,b),:,b)
        hA(hIpiv(i,b),:,b) = row
      end do
    end do

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dC, n*n*batch, 8_c_size_t)
    call dalloc(dIpiv, n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pC(b), n*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dCarr, pC, batch)
    call put_i(dIpiv, hIpiv, n*batch)

    ! getri_outofplace: C = inv(A) from the LU factors and the pivots
    call put_d(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_dgetri_outofplace(handle, n, dA, n, dIpiv, dC, n, dInfo))
    call check_info(dInfo, 1, "dgetri_outofplace")
    call get_d(hC, dC, n*n)
    call check_inv_d(hA(:,:,1), hC(:,:,1), tol, "dgetri_outofplace")

    do b = 1, batch
      call put_d(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_dgetri_outofplace_batched(handle, n, dAarr, n, dIpiv, strideP, dCarr, n, &
                                                             dInfo, batch))
    call check_info(dInfo, batch, "dgetri_outofplace_batched")
    do b = 1, batch
      call get_d(hC(1,1,b), pC(b), n*n)
      call check_inv_d(hA(:,:,b), hC(:,:,b), tol, "dgetri_outofplace_batched")
    end do

    call put_d(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_dgetri_outofplace_strided_batched(handle, n, dA, n, strideA, dIpiv, strideP, &
                                                                     dC, n, strideC, dInfo, batch))
    call check_info(dInfo, batch, "dgetri_outofplace_strided_batched")
    call get_d(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_d(hA(:,:,b), hC(:,:,b), tol, "dgetri_outofplace_strided_batched")
    end do

    ! getri_npvt_outofplace: the same factors read as a factorization without pivoting
    call put_d(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_dgetri_npvt_outofplace(handle, n, dA, n, dC, n, dInfo))
    call check_info(dInfo, 1, "dgetri_npvt_outofplace")
    call get_d(hC, dC, n*n)
    call check_inv_d(hAn(:,:,1), hC(:,:,1), tol, "dgetri_npvt_outofplace")

    do b = 1, batch
      call put_d(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_dgetri_npvt_outofplace_batched(handle, n, dAarr, n, dCarr, n, dInfo, batch))
    call check_info(dInfo, batch, "dgetri_npvt_outofplace_batched")
    do b = 1, batch
      call get_d(hC(1,1,b), pC(b), n*n)
      call check_inv_d(hAn(:,:,b), hC(:,:,b), tol, "dgetri_npvt_outofplace_batched")
    end do

    call put_d(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_dgetri_npvt_outofplace_strided_batched(handle, n, dA, n, strideA, dC, n, strideC, &
                                                                          dInfo, batch))
    call check_info(dInfo, batch, "dgetri_npvt_outofplace_strided_batched")
    call get_d(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_d(hAn(:,:,b), hC(:,:,b), tol, "dgetri_npvt_outofplace_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pC(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dCarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_d

  subroutine check_inv_d(A, C, tol, what)
    ! A*C = I
    real(c_double), intent(in) :: A(:,:), C(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: G(size(A,1), size(A,1))
    integer :: i
    G = matmul(A, C)
    do i = 1, size(A,1)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what)
  end subroutine check_inv_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideP = n, strideC = n*n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    complex(c_float_complex), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hAn(n,n,batch), hC(n,n,batch)
    complex(c_float_complex) :: row(n)
    integer(c_int), target :: hIpiv(n,batch)
    type(c_ptr), target :: pA(batch), pC(batch)
    type(c_ptr) :: dA, dC, dIpiv, dInfo, dAarr, dCarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-3

    hL = cmplx(reshape(lre, (/n, n/)), reshape(lim, (/n, n/)), kind=c_float)
    hU = cmplx(reshape(ure, (/n, n/)), reshape(uim, (/n, n/)), kind=c_float)
    hIpiv(:,1) = (/2, 2, 3/)
    hIpiv(:,2) = (/1, 3, 3/)
    do b = 1, batch
      ! Entry b stores the strictly lower part of L over b*U. Without pivoting it is the
      ! factorization of L*(b*U), and with the pivots ipiv the one of P^T*L*(b*U).
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hAn(:,:,b) = matmul(hL, b * hU)
      hA(:,:,b) = hAn(:,:,b)
      do i = n, 1, -1
        row = hA(i,:,b)
        hA(i,:,b) = hA(hIpiv(i,b),:,b)
        hA(hIpiv(i,b),:,b) = row
      end do
    end do

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dC, n*n*batch, 8_c_size_t)
    call dalloc(dIpiv, n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pC(b), n*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dCarr, pC, batch)
    call put_i(dIpiv, hIpiv, n*batch)

    ! getri_outofplace: C = inv(A) from the LU factors and the pivots
    call put_c(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_cgetri_outofplace(handle, n, dA, n, dIpiv, dC, n, dInfo))
    call check_info(dInfo, 1, "cgetri_outofplace")
    call get_c(hC, dC, n*n)
    call check_inv_c(hA(:,:,1), hC(:,:,1), tol, "cgetri_outofplace")

    do b = 1, batch
      call put_c(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_cgetri_outofplace_batched(handle, n, dAarr, n, dIpiv, strideP, dCarr, n, &
                                                             dInfo, batch))
    call check_info(dInfo, batch, "cgetri_outofplace_batched")
    do b = 1, batch
      call get_c(hC(1,1,b), pC(b), n*n)
      call check_inv_c(hA(:,:,b), hC(:,:,b), tol, "cgetri_outofplace_batched")
    end do

    call put_c(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_cgetri_outofplace_strided_batched(handle, n, dA, n, strideA, dIpiv, strideP, &
                                                                     dC, n, strideC, dInfo, batch))
    call check_info(dInfo, batch, "cgetri_outofplace_strided_batched")
    call get_c(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_c(hA(:,:,b), hC(:,:,b), tol, "cgetri_outofplace_strided_batched")
    end do

    ! getri_npvt_outofplace: the same factors read as a factorization without pivoting
    call put_c(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_cgetri_npvt_outofplace(handle, n, dA, n, dC, n, dInfo))
    call check_info(dInfo, 1, "cgetri_npvt_outofplace")
    call get_c(hC, dC, n*n)
    call check_inv_c(hAn(:,:,1), hC(:,:,1), tol, "cgetri_npvt_outofplace")

    do b = 1, batch
      call put_c(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_cgetri_npvt_outofplace_batched(handle, n, dAarr, n, dCarr, n, dInfo, batch))
    call check_info(dInfo, batch, "cgetri_npvt_outofplace_batched")
    do b = 1, batch
      call get_c(hC(1,1,b), pC(b), n*n)
      call check_inv_c(hAn(:,:,b), hC(:,:,b), tol, "cgetri_npvt_outofplace_batched")
    end do

    call put_c(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_cgetri_npvt_outofplace_strided_batched(handle, n, dA, n, strideA, dC, n, strideC, &
                                                                          dInfo, batch))
    call check_info(dInfo, batch, "cgetri_npvt_outofplace_strided_batched")
    call get_c(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_c(hAn(:,:,b), hC(:,:,b), tol, "cgetri_npvt_outofplace_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pC(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dCarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine check_inv_c(A, C, tol, what)
    ! A*C = I
    complex(c_float_complex), intent(in) :: A(:,:), C(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex) :: G(size(A,1), size(A,1))
    integer :: i
    G = matmul(A, C)
    do i = 1, size(A,1)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what)
  end subroutine check_inv_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideP = n, strideC = n*n
    integer, parameter :: lre(9) = (/1, 1, 2, 0, 1, 1, 0, 0, 1/), lim(9) = (/0, 1, -1, 0, 0, 1, 0, 0, 0/)
    integer, parameter :: ure(9) = (/2, 0, 0, 1, 3, 0, -1, 1, 4/), uim(9) = (/1, 0, 0, 2, -1, 0, 0, 1, 1/)
    complex(c_double_complex), target :: hL(n,n), hU(n,n), hF(n,n,batch), hA(n,n,batch), hAn(n,n,batch), hC(n,n,batch)
    complex(c_double_complex) :: row(n)
    integer(c_int), target :: hIpiv(n,batch)
    type(c_ptr), target :: pA(batch), pC(batch)
    type(c_ptr) :: dA, dC, dIpiv, dInfo, dAarr, dCarr
    integer :: b, i, j
    real(c_double), parameter :: tol = 1.0d-10

    hL = cmplx(reshape(lre, (/n, n/)), reshape(lim, (/n, n/)), kind=c_double)
    hU = cmplx(reshape(ure, (/n, n/)), reshape(uim, (/n, n/)), kind=c_double)
    hIpiv(:,1) = (/2, 2, 3/)
    hIpiv(:,2) = (/1, 3, 3/)
    do b = 1, batch
      ! Entry b stores the strictly lower part of L over b*U. Without pivoting it is the
      ! factorization of L*(b*U), and with the pivots ipiv the one of P^T*L*(b*U).
      hF(:,:,b) = b * hU
      do j = 1, n
        do i = j + 1, n
          hF(i,j,b) = hL(i,j)
        end do
      end do
      hAn(:,:,b) = matmul(hL, b * hU)
      hA(:,:,b) = hAn(:,:,b)
      do i = n, 1, -1
        row = hA(i,:,b)
        hA(i,:,b) = hA(hIpiv(i,b),:,b)
        hA(hIpiv(i,b),:,b) = row
      end do
    end do

    call dalloc(dA, n*n*batch, 16_c_size_t)
    call dalloc(dC, n*n*batch, 16_c_size_t)
    call dalloc(dIpiv, n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 16_c_size_t)
      call dalloc(pC(b), n*n, 16_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dCarr, pC, batch)
    call put_i(dIpiv, hIpiv, n*batch)

    ! getri_outofplace: C = inv(A) from the LU factors and the pivots
    call put_z(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_zgetri_outofplace(handle, n, dA, n, dIpiv, dC, n, dInfo))
    call check_info(dInfo, 1, "zgetri_outofplace")
    call get_z(hC, dC, n*n)
    call check_inv_z(hA(:,:,1), hC(:,:,1), tol, "zgetri_outofplace")

    do b = 1, batch
      call put_z(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_zgetri_outofplace_batched(handle, n, dAarr, n, dIpiv, strideP, dCarr, n, &
                                                             dInfo, batch))
    call check_info(dInfo, batch, "zgetri_outofplace_batched")
    do b = 1, batch
      call get_z(hC(1,1,b), pC(b), n*n)
      call check_inv_z(hA(:,:,b), hC(:,:,b), tol, "zgetri_outofplace_batched")
    end do

    call put_z(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_zgetri_outofplace_strided_batched(handle, n, dA, n, strideA, dIpiv, strideP, &
                                                                     dC, n, strideC, dInfo, batch))
    call check_info(dInfo, batch, "zgetri_outofplace_strided_batched")
    call get_z(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_z(hA(:,:,b), hC(:,:,b), tol, "zgetri_outofplace_strided_batched")
    end do

    ! getri_npvt_outofplace: the same factors read as a factorization without pivoting
    call put_z(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_zgetri_npvt_outofplace(handle, n, dA, n, dC, n, dInfo))
    call check_info(dInfo, 1, "zgetri_npvt_outofplace")
    call get_z(hC, dC, n*n)
    call check_inv_z(hAn(:,:,1), hC(:,:,1), tol, "zgetri_npvt_outofplace")

    do b = 1, batch
      call put_z(pA(b), hF(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_zgetri_npvt_outofplace_batched(handle, n, dAarr, n, dCarr, n, dInfo, batch))
    call check_info(dInfo, batch, "zgetri_npvt_outofplace_batched")
    do b = 1, batch
      call get_z(hC(1,1,b), pC(b), n*n)
      call check_inv_z(hAn(:,:,b), hC(:,:,b), tol, "zgetri_npvt_outofplace_batched")
    end do

    call put_z(dA, hF, n*n*batch)
    call rocsolverCheck(rocsolver_zgetri_npvt_outofplace_strided_batched(handle, n, dA, n, strideA, dC, n, strideC, &
                                                                          dInfo, batch))
    call check_info(dInfo, batch, "zgetri_npvt_outofplace_strided_batched")
    call get_z(hC, dC, n*n*batch)
    do b = 1, batch
      call check_inv_z(hAn(:,:,b), hC(:,:,b), tol, "zgetri_npvt_outofplace_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pC(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dCarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_z

  subroutine check_inv_z(A, C, tol, what)
    ! A*C = I
    complex(c_double_complex), intent(in) :: A(:,:), C(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex) :: G(size(A,1), size(A,1))
    integer :: i
    G = matmul(A, C)
    do i = 1, size(A,1)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what)
  end subroutine check_inv_z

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

end program rocsolver_getri_outofplace_variants
