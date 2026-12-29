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
! gesvdx in all precisions, single, batched and strided batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! Singular value decomposition with srange all (nsv must be min(m,n)) and singular
! vectors U and V^H, of two full rank 4x3 matrices, the second twice the first.
! U*diag(S)*V^H must rebuild A, U must have orthonormal columns and S must decrease.
!!!!!!!!!!!!!!
!
program rocsolver_gesvdx_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_gesvdx_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 4, n = 3, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideS = k, strideU = m*k, strideV = k*n, strideF = k
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    real(c_float), target :: hA(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dAarr, dNsv, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! Full rank 4x3 matrix, the second entry twice the first
    hA(:,:,1) = real(reshape(are, (/m, n/)), c_float)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 4_c_size_t)
    call dalloc(dS, k*batch, 4_c_size_t)
    call dalloc(dU, m*k*batch, 4_c_size_t)
    call dalloc(dV, k*n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dNsv, batch, 4_c_size_t)
    call dalloc(dIfail, k*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 4_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! One matrix, singular vectors U (m x k) and V^H (k x n)
    call put_s(dA, hA, m*n)
    call poison(dS, k*batch, 4_c_size_t)
    call poison(dU, m*k*batch, 4_c_size_t)
    call poison(dV, k*n*batch, 4_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_sgesvdx(handle, rocblas_svect_singular, rocblas_svect_singular, rocblas_srange_all, &
        m, n, dA, m, 0.0_c_float, 1.0_c_float, 1, k, dNsv, dS, dU, m, dV, k, dIfail, dInfo))
    call fetch_s(1, "sgesvdx", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Batched: A as a device array of device pointers, S, U and V strided
    do b = 1, batch
      call put_s(pA(b), hA(1,1,b), m*n)
    end do
    call poison(dS, k*batch, 4_c_size_t)
    call poison(dU, m*k*batch, 4_c_size_t)
    call poison(dV, k*n*batch, 4_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_sgesvdx_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dAarr, m, 0.0_c_float, 1.0_c_float, 1, k, dNsv, dS, strideS, dU, m, strideU, dV, k, &
        strideV, dIfail, strideF, dInfo, batch))
    call fetch_s(batch, "sgesvdx_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Strided batched
    call put_s(dA, hA, m*n*batch)
    call poison(dS, k*batch, 4_c_size_t)
    call poison(dU, m*k*batch, 4_c_size_t)
    call poison(dV, k*n*batch, 4_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_sgesvdx_strided_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dA, m, strideA, 0.0_c_float, 1.0_c_float, 1, k, dNsv, dS, strideS, dU, m, strideU, &
        dV, k, strideV, dIfail, strideF, dInfo, batch))
    call fetch_s(batch, "sgesvdx_strided_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNsv))
    call hipCheck(hipFree(dIfail))
  end subroutine run_s

  subroutine fetch_s(cnt, what, hA, dS, dU, dV, dInfo, tol, dNsv)
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    real(c_float), intent(in) :: hA(:,:,:)
    type(c_ptr), intent(in) :: dS, dU, dV, dInfo, dNsv
    real(c_double), intent(in) :: tol
    real(c_float), target :: hU(size(hA,1), size(hA,2), cnt), hV(size(hA,2), size(hA,2), cnt)
    real(c_float), target :: hS(size(hA,2), cnt)
    integer(c_int) :: m, k
    integer :: b
    m = size(hA,1)
    k = size(hA,2)
    call check_info(dInfo, cnt, what)
    call check_ival(dNsv, cnt, k, what // " nsv")
    call getr_s(hS, dS, k*cnt)
    call get_s(hU, dU, m*k*cnt)
    call get_s(hV, dV, k*k*cnt)
    do b = 1, cnt
      call check_svd_s(hA(:,:,b), hS(:,b), hU(:,:,b), hV(:,:,b), tol, what)
    end do
  end subroutine fetch_s

  subroutine run_d()
    integer(c_int), parameter :: m = 4, n = 3, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideS = k, strideU = m*k, strideV = k*n, strideF = k
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    real(c_double), target :: hA(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dAarr, dNsv, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! Full rank 4x3 matrix, the second entry twice the first
    hA(:,:,1) = real(reshape(are, (/m, n/)), c_double)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 8_c_size_t)
    call dalloc(dS, k*batch, 8_c_size_t)
    call dalloc(dU, m*k*batch, 8_c_size_t)
    call dalloc(dV, k*n*batch, 8_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dNsv, batch, 4_c_size_t)
    call dalloc(dIfail, k*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! One matrix, singular vectors U (m x k) and V^H (k x n)
    call put_d(dA, hA, m*n)
    call poison(dS, k*batch, 8_c_size_t)
    call poison(dU, m*k*batch, 8_c_size_t)
    call poison(dV, k*n*batch, 8_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_dgesvdx(handle, rocblas_svect_singular, rocblas_svect_singular, rocblas_srange_all, &
        m, n, dA, m, 0.0_c_double, 1.0_c_double, 1, k, dNsv, dS, dU, m, dV, k, dIfail, dInfo))
    call fetch_d(1, "dgesvdx", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Batched: A as a device array of device pointers, S, U and V strided
    do b = 1, batch
      call put_d(pA(b), hA(1,1,b), m*n)
    end do
    call poison(dS, k*batch, 8_c_size_t)
    call poison(dU, m*k*batch, 8_c_size_t)
    call poison(dV, k*n*batch, 8_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_dgesvdx_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dAarr, m, 0.0_c_double, 1.0_c_double, 1, k, dNsv, dS, strideS, dU, m, strideU, dV, &
        k, strideV, dIfail, strideF, dInfo, batch))
    call fetch_d(batch, "dgesvdx_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Strided batched
    call put_d(dA, hA, m*n*batch)
    call poison(dS, k*batch, 8_c_size_t)
    call poison(dU, m*k*batch, 8_c_size_t)
    call poison(dV, k*n*batch, 8_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_dgesvdx_strided_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dA, m, strideA, 0.0_c_double, 1.0_c_double, 1, k, dNsv, dS, strideS, dU, m, strideU, &
        dV, k, strideV, dIfail, strideF, dInfo, batch))
    call fetch_d(batch, "dgesvdx_strided_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNsv))
    call hipCheck(hipFree(dIfail))
  end subroutine run_d

  subroutine fetch_d(cnt, what, hA, dS, dU, dV, dInfo, tol, dNsv)
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    real(c_double), intent(in) :: hA(:,:,:)
    type(c_ptr), intent(in) :: dS, dU, dV, dInfo, dNsv
    real(c_double), intent(in) :: tol
    real(c_double), target :: hU(size(hA,1), size(hA,2), cnt), hV(size(hA,2), size(hA,2), cnt)
    real(c_double), target :: hS(size(hA,2), cnt)
    integer(c_int) :: m, k
    integer :: b
    m = size(hA,1)
    k = size(hA,2)
    call check_info(dInfo, cnt, what)
    call check_ival(dNsv, cnt, k, what // " nsv")
    call getr_d(hS, dS, k*cnt)
    call get_d(hU, dU, m*k*cnt)
    call get_d(hV, dV, k*k*cnt)
    do b = 1, cnt
      call check_svd_d(hA(:,:,b), hS(:,b), hU(:,:,b), hV(:,:,b), tol, what)
    end do
  end subroutine fetch_d

  subroutine run_c()
    integer(c_int), parameter :: m = 4, n = 3, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideS = k, strideU = m*k, strideV = k*n, strideF = k
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    complex(c_float_complex), target :: hA(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dAarr, dNsv, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! Full rank 4x3 matrix, the second entry twice the first
    hA(:,:,1) = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_float)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 8_c_size_t)
    call dalloc(dS, k*batch, 4_c_size_t)
    call dalloc(dU, m*k*batch, 8_c_size_t)
    call dalloc(dV, k*n*batch, 8_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dNsv, batch, 4_c_size_t)
    call dalloc(dIfail, k*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! One matrix, singular vectors U (m x k) and V^H (k x n)
    call put_c(dA, hA, m*n)
    call poison(dS, k*batch, 4_c_size_t)
    call poison(dU, m*k*batch, 8_c_size_t)
    call poison(dV, k*n*batch, 8_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_cgesvdx(handle, rocblas_svect_singular, rocblas_svect_singular, rocblas_srange_all, &
        m, n, dA, m, 0.0_c_float, 1.0_c_float, 1, k, dNsv, dS, dU, m, dV, k, dIfail, dInfo))
    call fetch_c(1, "cgesvdx", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Batched: A as a device array of device pointers, S, U and V strided
    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), m*n)
    end do
    call poison(dS, k*batch, 4_c_size_t)
    call poison(dU, m*k*batch, 8_c_size_t)
    call poison(dV, k*n*batch, 8_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_cgesvdx_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dAarr, m, 0.0_c_float, 1.0_c_float, 1, k, dNsv, dS, strideS, dU, m, strideU, dV, k, &
        strideV, dIfail, strideF, dInfo, batch))
    call fetch_c(batch, "cgesvdx_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Strided batched
    call put_c(dA, hA, m*n*batch)
    call poison(dS, k*batch, 4_c_size_t)
    call poison(dU, m*k*batch, 8_c_size_t)
    call poison(dV, k*n*batch, 8_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_cgesvdx_strided_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dA, m, strideA, 0.0_c_float, 1.0_c_float, 1, k, dNsv, dS, strideS, dU, m, strideU, &
        dV, k, strideV, dIfail, strideF, dInfo, batch))
    call fetch_c(batch, "cgesvdx_strided_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNsv))
    call hipCheck(hipFree(dIfail))
  end subroutine run_c

  subroutine fetch_c(cnt, what, hA, dS, dU, dV, dInfo, tol, dNsv)
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    complex(c_float_complex), intent(in) :: hA(:,:,:)
    type(c_ptr), intent(in) :: dS, dU, dV, dInfo, dNsv
    real(c_double), intent(in) :: tol
    complex(c_float_complex), target :: hU(size(hA,1), size(hA,2), cnt), hV(size(hA,2), size(hA,2), cnt)
    real(c_float), target :: hS(size(hA,2), cnt)
    integer(c_int) :: m, k
    integer :: b
    m = size(hA,1)
    k = size(hA,2)
    call check_info(dInfo, cnt, what)
    call check_ival(dNsv, cnt, k, what // " nsv")
    call getr_s(hS, dS, k*cnt)
    call get_c(hU, dU, m*k*cnt)
    call get_c(hV, dV, k*k*cnt)
    do b = 1, cnt
      call check_svd_c(hA(:,:,b), hS(:,b), hU(:,:,b), hV(:,:,b), tol, what)
    end do
  end subroutine fetch_c

  subroutine run_z()
    integer(c_int), parameter :: m = 4, n = 3, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideS = k, strideU = m*k, strideV = k*n, strideF = k
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    complex(c_double_complex), target :: hA(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dAarr, dNsv, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! Full rank 4x3 matrix, the second entry twice the first
    hA(:,:,1) = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_double)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 16_c_size_t)
    call dalloc(dS, k*batch, 8_c_size_t)
    call dalloc(dU, m*k*batch, 16_c_size_t)
    call dalloc(dV, k*n*batch, 16_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dNsv, batch, 4_c_size_t)
    call dalloc(dIfail, k*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 16_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    ! One matrix, singular vectors U (m x k) and V^H (k x n)
    call put_z(dA, hA, m*n)
    call poison(dS, k*batch, 8_c_size_t)
    call poison(dU, m*k*batch, 16_c_size_t)
    call poison(dV, k*n*batch, 16_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_zgesvdx(handle, rocblas_svect_singular, rocblas_svect_singular, rocblas_srange_all, &
        m, n, dA, m, 0.0_c_double, 1.0_c_double, 1, k, dNsv, dS, dU, m, dV, k, dIfail, dInfo))
    call fetch_z(1, "zgesvdx", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Batched: A as a device array of device pointers, S, U and V strided
    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), m*n)
    end do
    call poison(dS, k*batch, 8_c_size_t)
    call poison(dU, m*k*batch, 16_c_size_t)
    call poison(dV, k*n*batch, 16_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_zgesvdx_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dAarr, m, 0.0_c_double, 1.0_c_double, 1, k, dNsv, dS, strideS, dU, m, strideU, dV, &
        k, strideV, dIfail, strideF, dInfo, batch))
    call fetch_z(batch, "zgesvdx_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    ! Strided batched
    call put_z(dA, hA, m*n*batch)
    call poison(dS, k*batch, 8_c_size_t)
    call poison(dU, m*k*batch, 16_c_size_t)
    call poison(dV, k*n*batch, 16_c_size_t)
    call poison(dInfo, batch, 4_c_size_t)
    call poison(dNsv, batch, 4_c_size_t)
    call rocsolverCheck(rocsolver_zgesvdx_strided_batched(handle, rocblas_svect_singular, rocblas_svect_singular, &
        rocblas_srange_all, m, n, dA, m, strideA, 0.0_c_double, 1.0_c_double, 1, k, dNsv, dS, strideS, dU, m, strideU, &
        dV, k, strideV, dIfail, strideF, dInfo, batch))
    call fetch_z(batch, "zgesvdx_strided_batched", hA, dS, dU, dV, dInfo, tol, dNsv)

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNsv))
    call hipCheck(hipFree(dIfail))
  end subroutine run_z

  subroutine fetch_z(cnt, what, hA, dS, dU, dV, dInfo, tol, dNsv)
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    complex(c_double_complex), intent(in) :: hA(:,:,:)
    type(c_ptr), intent(in) :: dS, dU, dV, dInfo, dNsv
    real(c_double), intent(in) :: tol
    complex(c_double_complex), target :: hU(size(hA,1), size(hA,2), cnt), hV(size(hA,2), size(hA,2), cnt)
    real(c_double), target :: hS(size(hA,2), cnt)
    integer(c_int) :: m, k
    integer :: b
    m = size(hA,1)
    k = size(hA,2)
    call check_info(dInfo, cnt, what)
    call check_ival(dNsv, cnt, k, what // " nsv")
    call getr_d(hS, dS, k*cnt)
    call get_z(hU, dU, m*k*cnt)
    call get_z(hV, dV, k*k*cnt)
    do b = 1, cnt
      call check_svd_z(hA(:,:,b), hS(:,b), hU(:,:,b), hV(:,:,b), tol, what)
    end do
  end subroutine fetch_z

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
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_s

  subroutine cmp2_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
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
    call check_finite(all(abs(G) <= huge(1.0_c_double)), what // " orthonormality")
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_s

  subroutine check_svd_s(A, S, U, V, tol, what)
    ! A = U*diag(S)*V with V holding V^H, U^H*U = I and S in decreasing order
    real(c_float), intent(in) :: A(:,:), U(:,:), V(:,:)
    real(c_float), intent(in) :: S(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float) :: US(size(U,1), size(U,2))
    integer :: j
    do j = 1, size(S)
      US(:,j) = U(:,j) * S(j)
      if (j > 1) call check_err(real(max(0.0_c_float, S(j) - S(j-1)), c_double), tol, what // " ordering")
    end do
    call cmp2_s(matmul(US, V), A, tol, what // " reconstruction")
    call check_orth_s(U, tol, what // " U")
  end subroutine check_svd_s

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
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_d

  subroutine cmp2_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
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
    call check_finite(all(abs(G) <= huge(1.0_c_double)), what // " orthonormality")
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_d

  subroutine check_svd_d(A, S, U, V, tol, what)
    ! A = U*diag(S)*V with V holding V^H, U^H*U = I and S in decreasing order
    real(c_double), intent(in) :: A(:,:), U(:,:), V(:,:)
    real(c_double), intent(in) :: S(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: US(size(U,1), size(U,2))
    integer :: j
    do j = 1, size(S)
      US(:,j) = U(:,j) * S(j)
      if (j > 1) call check_err(real(max(0.0_c_double, S(j) - S(j-1)), c_double), tol, what // " ordering")
    end do
    call cmp2_d(matmul(US, V), A, tol, what // " reconstruction")
    call check_orth_d(U, tol, what // " U")
  end subroutine check_svd_d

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
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_c

  subroutine cmp2_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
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
    call check_finite(all(abs(G) <= huge(1.0_c_double)), what // " orthonormality")
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_c

  subroutine check_svd_c(A, S, U, V, tol, what)
    ! A = U*diag(S)*V with V holding V^H, U^H*U = I and S in decreasing order
    complex(c_float_complex), intent(in) :: A(:,:), U(:,:), V(:,:)
    real(c_float), intent(in) :: S(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex) :: US(size(U,1), size(U,2))
    integer :: j
    do j = 1, size(S)
      US(:,j) = U(:,j) * S(j)
      if (j > 1) call check_err(real(max(0.0_c_float, S(j) - S(j-1)), c_double), tol, what // " ordering")
    end do
    call cmp2_c(matmul(US, V), A, tol, what // " reconstruction")
    call check_orth_c(U, tol, what // " U")
  end subroutine check_svd_c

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
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_z

  subroutine cmp2_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_finite(all(abs(got - want) <= huge(1.0_c_double)), what)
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
    call check_finite(all(abs(G) <= huge(1.0_c_double)), what // " orthonormality")
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_z

  subroutine check_svd_z(A, S, U, V, tol, what)
    ! A = U*diag(S)*V with V holding V^H, U^H*U = I and S in decreasing order
    complex(c_double_complex), intent(in) :: A(:,:), U(:,:), V(:,:)
    real(c_double), intent(in) :: S(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex) :: US(size(U,1), size(U,2))
    integer :: j
    do j = 1, size(S)
      US(:,j) = U(:,j) * S(j)
      if (j > 1) call check_err(real(max(0.0_c_double, S(j) - S(j-1)), c_double), tol, what // " ordering")
    end do
    call cmp2_z(matmul(US, V), A, tol, what // " reconstruction")
    call check_orth_z(U, tol, what // " U")
  end subroutine check_svd_z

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

  subroutine poison(d, cnt, bytes)
    ! Fill a device buffer with 0xFF bytes before a call: NaN for the floating point
    ! outputs and -1 for the integer ones, so a variant that writes nothing fails
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, -1, int(cnt, c_size_t) * bytes))
  end subroutine poison

  subroutine check_finite(ok, what)
    ! maxval may skip NaN entries: fail on any NaN or infinity first
    logical, intent(in) :: ok
    character(len=*), intent(in) :: what
    if (.not. ok) then
      write(*,*) "FAILED! ", what, " is not finite"
      call exit(1)
    end if
  end subroutine check_finite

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

end program rocsolver_gesvdx_variants
