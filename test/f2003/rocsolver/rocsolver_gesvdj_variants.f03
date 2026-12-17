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
! rocSOLVER gesvdj: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! One-sided Jacobi SVD without singular vectors on two 3x3
! matrices with known singular values (lda = 4). The singular values, written to
! device memory with info, are checked on the host in descending order.
!!!!!!!!!!!!!!
!
program rocsolver_gesvdj_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: m = 3
  integer(c_int), parameter :: n = 3
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: ldu = 4
  integer(c_int), parameter :: ldv = 4
  integer(c_int), parameter :: strideA = 12
  integer(c_int), parameter :: strideS = 3
  integer(c_int), parameter :: strideU = 12
  integer(c_int), parameter :: strideV = 12
  integer(c_int), parameter :: strideE = 2
  integer(c_int), parameter :: batch = 2
  integer(c_int), parameter :: max_sweeps = 100
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideS_8 = strideS
  integer(c_int64_t), parameter :: strideU_8 = strideU
  integer(c_int64_t), parameter :: strideV_8 = strideV
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_gesvdj_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch)
    real(c_double) :: sref(n,nbatch)
    type(c_ptr) :: dInfo, dSweeps
    real(c_float), target :: hS(n,nbatch)
    type(c_ptr) :: dS
    real(c_float), target :: hU(ldu*n,nbatch)
    type(c_ptr) :: dU
    real(c_float), target :: hV(ldv*n,nbatch)
    type(c_ptr) :: dV
    real(c_float), target :: hres(1,nbatch)
    type(c_ptr) :: dres
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_svd(Aref, sref, .false.)
    hA = real(Aref, c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dS, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dU, int(ldu*n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dV, int(ldv*n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dres, int(1, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dSweeps, 8_c_size_t * nbatch))

    ! rocsolver_sgesvdj_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_sgesvdj_batched(handle, rocblas_svect_none, rocblas_svect_none, m, n, &
         dAarr, lda, 0.0_c_float, dres, max_sweeps, dSweeps, dS, strideS_8, dU, ldu, strideU_8, dV, &
         ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgesvdj_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_sgesvdj_batched")
    end do

    ! rocsolver_sgesvdj_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_sgesvdj_strided_batched(handle, rocblas_svect_none, &
         rocblas_svect_none, m, n, dA, lda, strideA_8, 0.0_c_float, dres, max_sweeps, dSweeps, dS, &
         strideS_8, dU, ldu, strideU_8, dV, ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgesvdj_strided_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_sgesvdj_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dres))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dSweeps))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch)
    real(c_double) :: sref(n,nbatch)
    type(c_ptr) :: dInfo, dSweeps
    real(c_double), target :: hS(n,nbatch)
    type(c_ptr) :: dS
    real(c_double), target :: hU(ldu*n,nbatch)
    type(c_ptr) :: dU
    real(c_double), target :: hV(ldv*n,nbatch)
    type(c_ptr) :: dV
    real(c_double), target :: hres(1,nbatch)
    type(c_ptr) :: dres
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_svd(Aref, sref, .false.)
    hA = real(Aref, c_double)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dS, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dU, int(ldu*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dV, int(ldv*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dres, int(1, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dSweeps, 8_c_size_t * nbatch))

    ! rocsolver_dgesvdj_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_dgesvdj_batched(handle, rocblas_svect_none, rocblas_svect_none, m, n, &
         dAarr, lda, 0.0_c_double, dres, max_sweeps, dSweeps, dS, strideS_8, dU, ldu, strideU_8, dV, &
         ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgesvdj_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_dgesvdj_batched")
    end do

    ! rocsolver_dgesvdj_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_dgesvdj_strided_batched(handle, rocblas_svect_none, &
         rocblas_svect_none, m, n, dA, lda, strideA_8, 0.0_c_double, dres, max_sweeps, dSweeps, dS, &
         strideS_8, dU, ldu, strideU_8, dV, ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgesvdj_strided_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_dgesvdj_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dres))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dSweeps))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch)
    real(c_double) :: sref(n,nbatch)
    type(c_ptr) :: dInfo, dSweeps
    real(c_float), target :: hS(n,nbatch)
    type(c_ptr) :: dS
    complex(c_float_complex), target :: hU(ldu*n,nbatch)
    type(c_ptr) :: dU
    complex(c_float_complex), target :: hV(ldv*n,nbatch)
    type(c_ptr) :: dV
    real(c_float), target :: hres(1,nbatch)
    type(c_ptr) :: dres
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_svd(Aref, sref, .true.)
    hA = cmplx(Aref, kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dS, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dU, int(ldu*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dV, int(ldv*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dres, int(1, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dSweeps, 8_c_size_t * nbatch))

    ! rocsolver_cgesvdj_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cgesvdj_batched(handle, rocblas_svect_none, rocblas_svect_none, m, n, &
         dAarr, lda, 0.0_c_float, dres, max_sweeps, dSweeps, dS, strideS_8, dU, ldu, strideU_8, dV, &
         ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgesvdj_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_cgesvdj_batched")
    end do

    ! rocsolver_cgesvdj_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cgesvdj_strided_batched(handle, rocblas_svect_none, &
         rocblas_svect_none, m, n, dA, lda, strideA_8, 0.0_c_float, dres, max_sweeps, dSweeps, dS, &
         strideS_8, dU, ldu, strideU_8, dV, ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgesvdj_strided_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_cgesvdj_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dres))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dSweeps))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch)
    real(c_double) :: sref(n,nbatch)
    type(c_ptr) :: dInfo, dSweeps
    real(c_double), target :: hS(n,nbatch)
    type(c_ptr) :: dS
    complex(c_double_complex), target :: hU(ldu*n,nbatch)
    type(c_ptr) :: dU
    complex(c_double_complex), target :: hV(ldv*n,nbatch)
    type(c_ptr) :: dV
    real(c_double), target :: hres(1,nbatch)
    type(c_ptr) :: dres
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_svd(Aref, sref, .true.)
    hA = cmplx(Aref, kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dS, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dU, int(ldu*n, c_size_t) * 16 * nbatch))
    call hipCheck(hipMalloc(dV, int(ldv*n, c_size_t) * 16 * nbatch))
    call hipCheck(hipMalloc(dres, int(1, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dSweeps, 8_c_size_t * nbatch))

    ! rocsolver_zgesvdj_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zgesvdj_batched(handle, rocblas_svect_none, rocblas_svect_none, m, n, &
         dAarr, lda, 0.0_c_double, dres, max_sweeps, dSweeps, dS, strideS_8, dU, ldu, strideU_8, dV, &
         ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgesvdj_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_zgesvdj_batched")
    end do

    ! rocsolver_zgesvdj_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dS, int(n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zgesvdj_strided_batched(handle, rocblas_svect_none, &
         rocblas_svect_none, m, n, dA, lda, strideA_8, 0.0_c_double, dres, max_sweeps, dSweeps, dS, &
         strideS_8, dU, ldu, strideU_8, dV, ldv, strideV_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgesvdj_strided_batched")
    call hipCheck(hipMemcpy(c_loc(hS(1,1)), dS, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    do k = 1, nbatch
      call expect(cmplx(hS(:,k), kind=c_double), cmplx(sref(:,k), kind=c_double), n, tol, "rocsolver_zgesvdj_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dres))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dSweeps))
  end subroutine run_z

  ! Copy one matrix per batch entry to the device. mode 0: the plain routine,
  ! only entry 1 into dS. mode 1: the batched routine, entry k into its own
  ! allocation dP(k). mode 2: the strided routine, all entries back to back in dS.
  subroutine up(mode, h, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: h(nbatch), dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 0) then
      call hipCheck(hipMemcpy(dS, h(1), bytes, hipMemcpyHostToDevice))
    else if (mode == 1) then
      do k = 1, nbatch
        call hipCheck(hipMemcpy(dP(k), h(k), bytes, hipMemcpyHostToDevice))
      end do
    else
      call hipCheck(hipMemcpy(dS, h(1), bytes * nbatch, hipMemcpyHostToDevice))
    end if
  end subroutine up

  ! Copy the matrices back to the host, same layouts as up
  subroutine down(mode, h, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: h(nbatch), dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 0) then
      call hipCheck(hipMemcpy(h(1), dS, bytes, hipMemcpyDeviceToHost))
    else if (mode == 1) then
      do k = 1, nbatch
        call hipCheck(hipMemcpy(h(k), dP(k), bytes, hipMemcpyDeviceToHost))
      end do
    else
      call hipCheck(hipMemcpy(h(1), dS, bytes * nbatch, hipMemcpyDeviceToHost))
    end if
  end subroutine down

  ! One device allocation per batch entry and the device array of their addresses
  subroutine mkptrs(dP, dArr, bytes)
    type(c_ptr), target, intent(inout) :: dP(nbatch)
    type(c_ptr), intent(inout) :: dArr
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    do k = 1, nbatch
      call hipCheck(hipMalloc(dP(k), bytes))
    end do
    call hipCheck(hipMalloc(dArr, c_sizeof(c_null_ptr) * nbatch))
    call hipCheck(hipMemcpy(dArr, c_loc(dP(1)), c_sizeof(c_null_ptr) * nbatch, hipMemcpyHostToDevice))
  end subroutine mkptrs

  subroutine freeptrs(dP, dArr)
    type(c_ptr), intent(inout) :: dP(nbatch), dArr
    integer :: k
    do k = 1, nbatch
      call hipCheck(hipFree(dP(k)))
    end do
    call hipCheck(hipFree(dArr))
  end subroutine freeptrs

  ! Fill a device buffer with 0xFF bytes before a call: NaN for the floating point
  ! outputs and -1 for the integer ones, so a variant that writes nothing fails
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, -1, bytes))
  end subroutine poison

  ! Read cnt integers (int32, or int64 for the _64 routines) from the device
  subroutine get_ints(d, cnt, is64, vals)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    integer(c_int64_t), intent(out) :: vals(cnt)
    integer(c_int), target :: i4(cnt)
    integer(c_int64_t), target :: i8(cnt)
    if (is64) then
      call hipCheck(hipMemcpy(c_loc(i8(1)), d, int(cnt, c_size_t) * 8, hipMemcpyDeviceToHost))
      vals = i8
    else
      call hipCheck(hipMemcpy(c_loc(i4(1)), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
      vals = int(i4, c_int64_t)
    end if
  end subroutine get_ints

  ! Write cnt integers (int32, or int64 for the _64 routines) to the device
  subroutine put_ints(d, cnt, is64, vals)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    integer(c_int64_t), intent(in) :: vals(cnt)
    integer(c_int), target :: i4(cnt)
    integer(c_int64_t), target :: i8(cnt)
    if (is64) then
      i8 = vals
      call hipCheck(hipMemcpy(d, c_loc(i8(1)), int(cnt, c_size_t) * 8, hipMemcpyHostToDevice))
    else
      i4 = int(vals, c_int)
      call hipCheck(hipMemcpy(d, c_loc(i4(1)), int(cnt, c_size_t) * 4, hipMemcpyHostToDevice))
    end if
  end subroutine put_ints

  ! The info values rocSOLVER wrote on the device must all be 0
  subroutine check_info(d, cnt, is64, what)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    character(len=*), intent(in) :: what
    integer(c_int64_t) :: vals(cnt)
    call get_ints(d, cnt, is64, vals)
    if (any(vals /= 0)) then
      write(*,*) "FAILED! ", what, " info = ", vals
      call exit(1)
    end if
  end subroutine check_info

  ! got must match ref within tol times the largest entry of ref (at least 1).
  ! Written so that a NaN also fails.
  subroutine expect(got, ref, cnt, tol, what)
    integer, intent(in) :: cnt
    complex(c_double), intent(in) :: got(cnt), ref(cnt)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: scale
    integer :: i
    scale = max(1.0_c_double, maxval(abs(ref)))
    do i = 1, cnt
      if (.not. (abs(got(i) - ref(i)) <= tol * scale)) then
        write(*,*) "FAILED! ", what, " entry ", i, " got ", got(i), " expected ", ref(i)
        call exit(1)
      end if
    end do
  end subroutine expect

  ! A = Q * diag(3, 2, 1) * W with Q and W orthogonal (products of plane rotations
  ! by 3-4-5 angles), so its singular values are 3, 2, 1 while its columns are not
  ! orthogonal and Jacobi has rotations to do.
  ! The complex precisions use (1 + i) * A (singular values times sqrt(2)) and
  ! entry 2 is twice entry 1.
  subroutine make_svd(Aref, sref, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch)
    real(c_double), intent(out) :: sref(n,nbatch)
    logical, intent(in) :: cplx
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        2.104_c_double, -0.672_c_double, -0.48_c_double, 0.96_c_double, 0.72_c_double, 0.8_c_double, &
        0.672_c_double, -2.496_c_double, 0.36_c_double &
        ], [3,3])
    sref(:,1) = [3.0_c_double, 2.0_c_double, 1.0_c_double]
    if (cplx) then
      Aref(:,:,1) = Aref(:,:,1) * (1.0_c_double, 1.0_c_double)
      sref(:,1) = sref(:,1) * sqrt(2.0_c_double)
    end if
    Aref(:,:,2) = 2.0_c_double * Aref(:,:,1)
    sref(:,2) = 2.0_c_double * sref(:,1)
  end subroutine make_svd

end program rocsolver_gesvdj_variants
