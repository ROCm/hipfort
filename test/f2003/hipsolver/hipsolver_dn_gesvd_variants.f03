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
! hipSOLVER Dn singular value decompositions in every precision (Fortran 2003
! interfaces), each with its _bufferSize query:
!   hipsolverDn{S,D,C,Z}gesvd                  (U and V**H)
!   hipsolverDn{S,D,C,Z}gesvdj                 (U and V)
!   hipsolverDn{S,D,C,Z}gesvdjBatched
!   hipsolverDn{S,D,C,Z}gesvdaStridedBatched
! and, on the gesvdj parameters, hipsolverDnXgesvdjSetTolerance,
! hipsolverDnXgesvdjSetSortEig, hipsolverDnXgesvdjGetResidual and
! hipsolverDnXgesvdjGetSweeps.
!
! A is a 3x3 signed permutation of diag(3, 2, 1) (with unit complex phases for
! C and Z), so its singular values are 3, 2, 1. Every routine must return them
! in descending order, and A = U diag(S) V**H where vectors are computed. The
! batched routines get A and 2*A. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_gesvd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_gesvd_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call gesvd_s(handle)
  call gesvd_d(handle)
  call gesvd_c(handle)
  call gesvd_z(handle)

  call hipsolverCheck(hipsolverDnDestroy(handle))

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

  subroutine gesvd_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: stride = 9, strideS = 3
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    real(c_float), target :: hA(n,n), hU(n,n), hV(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    real(c_float) :: hS(n,n)
    real(c_float), target :: hW(n), hWb(n,batch)
    real(c_double), target :: residual, hRnrmF(batch)
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dE, dInfo, dWork, params, paramsB
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = real(ar, c_float)
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! gesvd: all of U and V**H
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSgesvd_bufferSize(handle, n, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSgesvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSgesvd(handle, 'A', 'A', n, n, dA, n, dS, dU, n, dV, n, dWork, lwork, dE, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSgesvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-3, "hipsolverDnSgesvd singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), hV) - hA)), c_double), 1.0d-3, "hipsolverDnSgesvd U S V**H")

    ! gesvdj: U and V (not transposed), sorted
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverDnXgesvdjSetTolerance(params, 1.0d-6))
    call hipsolverCheck(hipsolverDnXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnSgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnSgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-3, "hipsolverDnSgesvdj singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), (transpose(hV))) - hA)), c_double), 1.0d-3, &
         "hipsolverDnSgesvdj U S V**H")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverDnXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverDnXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0) call fail("hipsolverDnXgesvdjGetSweeps (S) did not set the sweep count")
    call check_err(residual, 10 * 1.0d-3, "hipsolverDnXgesvdjGetResidual (S)")
    if (residual < 0) call fail("hipsolverDnXgesvdjGetResidual (S) did not set the residual")
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(params))

    ! Batched entries A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), paramsB, batch))
    if (lwork < 0) call fail("hipsolverDnSgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, paramsB, batch))
    call check_info(dInfo, batch, "hipsolverDnSgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-3, &
           "hipsolverDnSgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), (transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-3, "hipsolverDnSgesvdjBatched U S V**H")
    end do

    ! Strided batched approximate SVD of full rank
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSgesvdaStridedBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, &
         dA, n, stride, dS, strideS, dU, n, stride, dV, n, stride, c_loc(lwork), batch))
    if (lwork < 0) call fail("hipsolverDnSgesvdaStridedBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSgesvdaStridedBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, dA, n, stride, &
         dS, strideS, dU, n, stride, dV, n, stride, dWork, lwork, dInfo, c_loc(hRnrmF(1)), batch))
    call check_info(dInfo, batch, "hipsolverDnSgesvdaStridedBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-3, &
           "hipsolverDnSgesvdaStridedBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), (transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-3, "hipsolverDnSgesvdaStridedBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvd_s

  subroutine gesvd_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: stride = 9, strideS = 3
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    real(c_double), target :: hA(n,n), hU(n,n), hV(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    real(c_double) :: hS(n,n)
    real(c_double), target :: hW(n), hWb(n,batch)
    real(c_double), target :: residual, hRnrmF(batch)
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dE, dInfo, dWork, params, paramsB
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = real(ar, c_double)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! gesvd: all of U and V**H
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDgesvd_bufferSize(handle, n, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDgesvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDgesvd(handle, 'A', 'A', n, n, dA, n, dS, dU, n, dV, n, dWork, lwork, dE, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDgesvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-9, "hipsolverDnDgesvd singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), hV) - hA)), c_double), 1.0d-9, "hipsolverDnDgesvd U S V**H")

    ! gesvdj: U and V (not transposed), sorted
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverDnXgesvdjSetTolerance(params, 1.0d-12))
    call hipsolverCheck(hipsolverDnXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnDgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnDgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-9, "hipsolverDnDgesvdj singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), (transpose(hV))) - hA)), c_double), 1.0d-9, &
         "hipsolverDnDgesvdj U S V**H")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverDnXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverDnXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0) call fail("hipsolverDnXgesvdjGetSweeps (D) did not set the sweep count")
    call check_err(residual, 10 * 1.0d-9, "hipsolverDnXgesvdjGetResidual (D)")
    if (residual < 0) call fail("hipsolverDnXgesvdjGetResidual (D) did not set the residual")
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(params))

    ! Batched entries A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), paramsB, batch))
    if (lwork < 0) call fail("hipsolverDnDgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, paramsB, batch))
    call check_info(dInfo, batch, "hipsolverDnDgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-9, &
           "hipsolverDnDgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), (transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-9, "hipsolverDnDgesvdjBatched U S V**H")
    end do

    ! Strided batched approximate SVD of full rank
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDgesvdaStridedBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, &
         dA, n, stride, dS, strideS, dU, n, stride, dV, n, stride, c_loc(lwork), batch))
    if (lwork < 0) call fail("hipsolverDnDgesvdaStridedBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDgesvdaStridedBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, dA, n, stride, &
         dS, strideS, dU, n, stride, dV, n, stride, dWork, lwork, dInfo, c_loc(hRnrmF(1)), batch))
    call check_info(dInfo, batch, "hipsolverDnDgesvdaStridedBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-9, &
           "hipsolverDnDgesvdaStridedBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), (transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-9, "hipsolverDnDgesvdaStridedBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvd_d

  subroutine gesvd_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: stride = 9, strideS = 3
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    complex(c_float_complex), target :: hA(n,n), hU(n,n), hV(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    complex(c_float_complex) :: hS(n,n)
    real(c_float), target :: hW(n), hWb(n,batch)
    real(c_double), target :: residual, hRnrmF(batch)
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dE, dInfo, dWork, params, paramsB
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = cmplx(acr, aci, c_float)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! gesvd: all of U and V**H
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCgesvd_bufferSize(handle, n, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnCgesvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCgesvd(handle, 'A', 'A', n, n, dA, n, dS, dU, n, dV, n, dWork, lwork, dE, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCgesvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-3, "hipsolverDnCgesvd singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), hV) - hA)), c_double), 1.0d-3, "hipsolverDnCgesvd U S V**H")

    ! gesvdj: U and V (not transposed), sorted
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverDnXgesvdjSetTolerance(params, 1.0d-6))
    call hipsolverCheck(hipsolverDnXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnCgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnCgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-3, "hipsolverDnCgesvdj singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), conjg(transpose(hV))) - hA)), c_double), 1.0d-3, &
         "hipsolverDnCgesvdj U S V**H")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverDnXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverDnXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0) call fail("hipsolverDnXgesvdjGetSweeps (C) did not set the sweep count")
    call check_err(residual, 10 * 1.0d-3, "hipsolverDnXgesvdjGetResidual (C)")
    if (residual < 0) call fail("hipsolverDnXgesvdjGetResidual (C) did not set the residual")
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(params))

    ! Batched entries A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), paramsB, batch))
    if (lwork < 0) call fail("hipsolverDnCgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, paramsB, batch))
    call check_info(dInfo, batch, "hipsolverDnCgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-3, &
           "hipsolverDnCgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), conjg(transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-3, "hipsolverDnCgesvdjBatched U S V**H")
    end do

    ! Strided batched approximate SVD of full rank
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCgesvdaStridedBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, &
         dA, n, stride, dS, strideS, dU, n, stride, dV, n, stride, c_loc(lwork), batch))
    if (lwork < 0) call fail("hipsolverDnCgesvdaStridedBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCgesvdaStridedBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, dA, n, stride, &
         dS, strideS, dU, n, stride, dV, n, stride, dWork, lwork, dInfo, c_loc(hRnrmF(1)), batch))
    call check_info(dInfo, batch, "hipsolverDnCgesvdaStridedBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-3, &
           "hipsolverDnCgesvdaStridedBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), conjg(transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-3, "hipsolverDnCgesvdaStridedBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvd_c

  subroutine gesvd_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: stride = 9, strideS = 3
    real(c_double), parameter :: ar(n,n) = reshape((/0, 2, 0, 0, 0, -1, 3, 0, 0/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/0, 0, 0, 0, 0, -1, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, 2, 0, 0, 0, 0, -3, 0, 0/), (/n,n/))
    real(c_double), parameter :: sref(n) = (/3.0d0, 2.0d0, 1.0d0/)
    complex(c_double_complex), target :: hA(n,n), hU(n,n), hV(n,n), hAb(n,n,batch), hUb(n,n,batch), hVb(n,n,batch)
    complex(c_double_complex) :: hS(n,n)
    real(c_double), target :: hW(n), hWb(n,batch)
    real(c_double), target :: residual, hRnrmF(batch)
    integer(c_int), target :: lwork, sweeps
    type(c_ptr) :: dA, dS, dU, dV, dE, dInfo, dWork, params, paramsB
    integer(c_size_t) :: matbytes
    integer :: i, b

    hA = cmplx(acr, aci, c_double)
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dU, matbytes * batch))
    call hipCheck(hipMalloc(dV, matbytes * batch))
    call hipCheck(hipMalloc(dS, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! gesvd: all of U and V**H
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZgesvd_bufferSize(handle, n, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZgesvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZgesvd(handle, 'A', 'A', n, n, dA, n, dS, dU, n, dV, n, dWork, lwork, dE, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZgesvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-9, "hipsolverDnZgesvd singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), hV) - hA)), c_double), 1.0d-9, "hipsolverDnZgesvd U S V**H")

    ! gesvdj: U and V (not transposed), sorted
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(params))
    call hipsolverCheck(hipsolverDnXgesvdjSetTolerance(params, 1.0d-12))
    call hipsolverCheck(hipsolverDnXgesvdjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZgesvdj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, &
         dV, n, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnZgesvdj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZgesvdj(handle, HIPSOLVER_EIG_MODE_VECTOR, 0, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnZgesvdj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dS, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dV, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - sref)), c_double), 1.0d-9, "hipsolverDnZgesvdj singular values")
    hS = 0
    do i = 1, n
      hS(i,i) = hW(i)
    end do
    call check_err(real(maxval(abs(matmul(matmul(hU, hS), conjg(transpose(hV))) - hA)), c_double), 1.0d-9, &
         "hipsolverDnZgesvdj U S V**H")
    residual = -1
    sweeps = -1
    call hipsolverCheck(hipsolverDnXgesvdjGetResidual(handle, params, c_loc(residual)))
    call hipsolverCheck(hipsolverDnXgesvdjGetSweeps(handle, params, c_loc(sweeps)))
    if (sweeps < 0) call fail("hipsolverDnXgesvdjGetSweeps (Z) did not set the sweep count")
    call check_err(residual, 10 * 1.0d-9, "hipsolverDnXgesvdjGetResidual (Z)")
    if (residual < 0) call fail("hipsolverDnXgesvdjGetResidual (Z) did not set the residual")
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(params))

    ! Batched entries A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipsolverCheck(hipsolverDnCreateGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZgesvdjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, &
         dU, n, dV, n, c_loc(lwork), paramsB, batch))
    if (lwork < 0) call fail("hipsolverDnZgesvdjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZgesvdjBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, dA, n, dS, dU, n, dV, n, &
         dWork, lwork, dInfo, paramsB, batch))
    call check_info(dInfo, batch, "hipsolverDnZgesvdjBatched")
    call hipCheck(hipFree(dWork))
    call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(paramsB))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-9, &
           "hipsolverDnZgesvdjBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), conjg(transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-9, "hipsolverDnZgesvdjBatched U S V**H")
    end do

    ! Strided batched approximate SVD of full rank
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZgesvdaStridedBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, &
         dA, n, stride, dS, strideS, dU, n, stride, dV, n, stride, c_loc(lwork), batch))
    if (lwork < 0) call fail("hipsolverDnZgesvdaStridedBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZgesvdaStridedBatched(handle, HIPSOLVER_EIG_MODE_VECTOR, n, n, n, dA, n, stride, &
         dS, strideS, dU, n, stride, dV, n, stride, dWork, lwork, dInfo, c_loc(hRnrmF(1)), batch))
    call check_info(dInfo, batch, "hipsolverDnZgesvdaStridedBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dS, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hUb(1,1,1)), dU, matbytes * batch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hVb(1,1,1)), dV, matbytes * batch, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * sref)), c_double), 1.0d-9, &
           "hipsolverDnZgesvdaStridedBatched singular values")
      hS = 0
      do i = 1, n
        hS(i,i) = hWb(i,b)
      end do
      call check_err(real(maxval(abs(matmul(matmul(hUb(:,:,b), hS), conjg(transpose(hVb(:,:,b)))) - hAb(:,:,b))), &
           c_double), 1.0d-9, "hipsolverDnZgesvdaStridedBatched U S V**H")
    end do

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dU))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dS))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dInfo))
  end subroutine gesvd_z

end program hipsolver_dn_gesvd_variants
