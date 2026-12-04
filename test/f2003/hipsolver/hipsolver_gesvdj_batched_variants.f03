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
! hipSOLVER compat batched Jacobi SVD in every precision (Fortran 2003
! interfaces): hipsolver{S,D,C,Z}gesvdjBatched_bufferSize and
! hipsolver{S,D,C,Z}gesvdjBatched, plus the gesvdj parameter routines
! hipsolverXgesvdjSetTolerance, hipsolverXgesvdjSetMaxSweeps,
! hipsolverXgesvdjSetSortEig, hipsolverXgesvdjGetResidual and
! hipsolverXgesvdjGetSweeps around a hipsolver{S,D,C,Z}gesvdj call.
!
! A is a 3x3 signed permutation of diag(3, 2, 1) (unit complex phases for C
! and Z), so its singular values are 3, 2, 1. gesvdj and the batched routine
! (on A and 2*A) must return them in descending order with A = U diag(S) V**H.
! The residual must be small and the sweep count at least 0 and at most the
! maximum set. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_gesvdj_batched_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_gesvdj_batched_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call gesvdj_s(handle)
  call gesvdj_d(handle)
  call gesvdj_c(handle)
  call gesvdj_z(handle)

  call hipsolverCheck(hipsolverDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

  ! Copies n devInfo entries back and fails unless all are zero.
  subroutine check_info(dInfo, n, what)
    type(c_ptr), intent(in) :: dInfo
    integer, intent(in) :: n
    character(len=*), intent(in) :: what
    integer(c_int), target :: hInfo(n)
    hInfo = -1
    call hipCheck(hipMemcpy(c_loc(hInfo(1)), dInfo, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    if (any(hInfo /= 0)) then
      write(*,*) "FAILED! ", what, ": devInfo = ", hInfo
      call exit(1)
    end if
  end subroutine check_info

  ! Fails if err exceeds tol.
  subroutine check_err(err, tol, what)
    real(c_double), intent(in) :: err, tol
    character(len=*), intent(in) :: what
    if (.not. (err <= tol)) then
      write(*,*) "FAILED! ", what, ": error = ", err
      call exit(1)
    end if
  end subroutine check_err

  subroutine gesvdj_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2, maxsweeps = 50
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    real(c_float), target :: hA(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    real(c_float) :: hS(n,n)
    real(c_float), target :: hWb(n,batch)
    real(c_double), target :: residual
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = real(ar, c_float)
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Non-batched gesvdj, then read back its convergence data
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverXgesvdjSetTolerance(params, 1.0d-6))
    call hipsolverCheck(hipsolverXgesvdjSetMaxSweeps(params, maxsweeps))
    call hipsolverCheck(hipsolverXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverSgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverSgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverSgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverSgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hWb(:,1) - sref)), c_double), 1.0d-3, "hipsolverSgesvdj singular values")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0 .or. sweeps > maxsweeps) call fail("hipsolverXgesvdjGetSweeps (S): sweep count out of range")
    if (residual < 0) call fail("hipsolverXgesvdjGetResidual (S) did not set the residual")
    call check_err(residual, 10 * 1.0d-3, "hipsolverXgesvdjGetResidual (S)")
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))

    ! Batched, with default parameters (sorted)
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverSgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverSgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverSgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverSgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-3, &
           "hipsolverSgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), (transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-3, "hipsolverSgesvdjBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvdj_s

  subroutine gesvdj_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2, maxsweeps = 50
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    real(c_double), target :: hA(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    real(c_double) :: hS(n,n)
    real(c_double), target :: hWb(n,batch)
    real(c_double), target :: residual
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = real(ar, c_double)
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Non-batched gesvdj, then read back its convergence data
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverXgesvdjSetTolerance(params, 1.0d-12))
    call hipsolverCheck(hipsolverXgesvdjSetMaxSweeps(params, maxsweeps))
    call hipsolverCheck(hipsolverXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hWb(:,1) - sref)), c_double), 1.0d-9, "hipsolverDgesvdj singular values")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0 .or. sweeps > maxsweeps) call fail("hipsolverXgesvdjGetSweeps (D): sweep count out of range")
    if (residual < 0) call fail("hipsolverXgesvdjGetResidual (D) did not set the residual")
    call check_err(residual, 10 * 1.0d-9, "hipsolverXgesvdjGetResidual (D)")
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))

    ! Batched, with default parameters (sorted)
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverDgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverDgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-9, &
           "hipsolverDgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), (transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-9, "hipsolverDgesvdjBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvdj_d

  subroutine gesvdj_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2, maxsweeps = 50
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    complex(c_float_complex), target :: hA(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    complex(c_float_complex) :: hS(n,n)
    real(c_float), target :: hWb(n,batch)
    real(c_double), target :: residual
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = cmplx(acr, aci, c_float)
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Non-batched gesvdj, then read back its convergence data
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverXgesvdjSetTolerance(params, 1.0d-6))
    call hipsolverCheck(hipsolverXgesvdjSetMaxSweeps(params, maxsweeps))
    call hipsolverCheck(hipsolverXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverCgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverCgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverCgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverCgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hWb(:,1) - sref)), c_double), 1.0d-3, "hipsolverCgesvdj singular values")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0 .or. sweeps > maxsweeps) call fail("hipsolverXgesvdjGetSweeps (C): sweep count out of range")
    if (residual < 0) call fail("hipsolverXgesvdjGetResidual (C) did not set the residual")
    call check_err(residual, 10 * 1.0d-3, "hipsolverXgesvdjGetResidual (C)")
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))

    ! Batched, with default parameters (sorted)
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverCgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverCgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverCgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverCgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-3, &
           "hipsolverCgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), conjg(transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-3, "hipsolverCgesvdjBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvdj_c

  subroutine gesvdj_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2, maxsweeps = 50
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    complex(c_double_complex), target :: hA(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    complex(c_double_complex) :: hS(n,n)
    real(c_double), target :: hWb(n,batch)
    real(c_double), target :: residual
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = cmplx(acr, aci, c_double)
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Non-batched gesvdj, then read back its convergence data
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverXgesvdjSetTolerance(params, 1.0d-12))
    call hipsolverCheck(hipsolverXgesvdjSetMaxSweeps(params, maxsweeps))
    call hipsolverCheck(hipsolverXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverZgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverZgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverZgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverZgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hWb(:,1) - sref)), c_double), 1.0d-9, "hipsolverZgesvdj singular values")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0 .or. sweeps > maxsweeps) call fail("hipsolverXgesvdjGetSweeps (Z): sweep count out of range")
    if (residual < 0) call fail("hipsolverXgesvdjGetResidual (Z) did not set the residual")
    call check_err(residual, 10 * 1.0d-9, "hipsolverXgesvdjGetResidual (Z)")
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))

    ! Batched, with default parameters (sorted)
    call hipsolverCheck(hipsolverCreateGesvdjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverZgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverZgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverZgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverZgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDestroyGesvdjInfo(params))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-9, &
           "hipsolverZgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), conjg(transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-9, "hipsolverZgesvdjBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvdj_z

end program hipsolver_gesvdj_batched_variants
