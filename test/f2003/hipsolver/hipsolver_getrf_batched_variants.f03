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
! hipSOLVER compat LU routines in single and complex precisions (Fortran 2003
! interfaces), with their _bufferSize queries:
!   hipsolver{S,C,Z}getrfBatched, hipsolver{S,C,Z}getrsBatched,
!   hipsolver{S,C,Z}getriBatched and hipsolver{S,C,Z}getrs.
!
! The batched routines factorize A and 2*A (3x3, complex entries for C and Z)
! with pivots strideP apart, solve A x = b with b = A * x_ref for both entries,
! and invert them out of place; the test checks x and A * inv(A) = I. getrs
! then solves with the factor of hipsolver{S,C,Z}getrf. hipSOLVER-only
! routines: the test is ROCm only.
!!!!!!!!!!!!!!
!
program hipsolver_getrf_batched_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_getrf_batched_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call getrf_s(handle)
  call getrf_c(handle)
  call getrf_z(handle)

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

  subroutine getrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2, strideP = 3
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch), hC(n,n), hB(n)
    real(c_float) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch), hostC(batch)
    type(c_ptr) :: dAarray, dBarray, dCarray, dIpiv, dInfo, dWork, dA, dB
    integer(c_size_t), target :: lw_trf, lw_trs, lw_tri
    integer(c_int), target :: hInfo, lw_getrf, lw_getrs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes, lwbytes
    integer :: i, b

    hA = real(ar, c_float)
    hX = real(xr, c_float)
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 4
    vecbytes = int(n,c_size_t) * 4
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMalloc(hostC(b), matbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMalloc(dCarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dCarray, c_loc(hostC(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dIpiv, int(strideP*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! One workspace (bytes) for the three batched routines
    lw_trf = 0
    lw_trs = 0
    lw_tri = 0
    call hipsolverCheck(hipsolverSgetrfBatched_bufferSize(handle, n, n, dAarray, n, strideP, c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverSgetrsBatched_bufferSize(handle, HIPSOLVER_OP_N, n, nrhs, dAarray, n, dIpiv, &
         strideP, dBarray, n, c_loc(lw_trs), batch))
    call hipsolverCheck(hipsolverSgetriBatched_bufferSize(handle, n, dAarray, n, dIpiv, strideP, dCarray, n, &
         c_loc(lw_tri), batch))
    lwbytes = max(lw_trf, lw_trs, lw_tri, 1_c_size_t)
    call hipCheck(hipMalloc(dWork, lwbytes))

    call hipsolverCheck(hipsolverSgetrfBatched(handle, n, n, dAarray, n, dWork, lwbytes, dIpiv, strideP, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverSgetrfBatched")
    hInfo = -1
    call hipsolverCheck(hipsolverSgetrsBatched(handle, HIPSOLVER_OP_N, n, nrhs, dAarray, n, dIpiv, strideP, &
         dBarray, n, dWork, lwbytes, c_loc(hInfo), batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverSgetrsBatched: nonzero info")
    call hipsolverCheck(hipsolverSgetriBatched(handle, n, dAarray, n, dIpiv, strideP, dCarray, n, dWork, lwbytes, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverSgetriBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-3, "hipsolverSgetrsBatched solution")
      call hipCheck(hipMemcpy(c_loc(hC(1,1)), hostC(b), matbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(matmul(hAb(:,:,b), hC) - eye)), c_double), 1.0d-3, &
           "hipsolverSgetriBatched A*inv(A)")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
      call hipCheck(hipFree(hostC(b)))
    end do
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dCarray))

    ! Non-batched solve with the factor of getrf
    hB = matmul(hA, hX)
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))
    lw_getrf = -1
    lw_getrs = -1
    call hipsolverCheck(hipsolverSgetrf_bufferSize(handle, n, n, dA, n, c_loc(lw_getrf)))
    call hipsolverCheck(hipsolverSgetrs_bufferSize(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, &
         c_loc(lw_getrs)))
    if (min(lw_getrf, lw_getrs) < 0) call fail("hipsolverSgetrf/getrs_bufferSize did not set lwork")
    lwork = max(lw_getrf, lw_getrs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))
    call hipsolverCheck(hipsolverSgetrf(handle, n, n, dA, n, dWork, lwork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverSgetrf")
    call hipsolverCheck(hipsolverSgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSgetrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverSgetrs solution")

    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine getrf_s

  subroutine getrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2, strideP = 3
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch), hC(n,n), hB(n)
    complex(c_float_complex) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch), hostC(batch)
    type(c_ptr) :: dAarray, dBarray, dCarray, dIpiv, dInfo, dWork, dA, dB
    integer(c_size_t), target :: lw_trf, lw_trs, lw_tri
    integer(c_int), target :: hInfo, lw_getrf, lw_getrs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes, lwbytes
    integer :: i, b

    hA = cmplx(ar, ai, c_float)
    hX = cmplx(xr, xi, c_float)
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 8
    vecbytes = int(n,c_size_t) * 8
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMalloc(hostC(b), matbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMalloc(dCarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dCarray, c_loc(hostC(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dIpiv, int(strideP*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! One workspace (bytes) for the three batched routines
    lw_trf = 0
    lw_trs = 0
    lw_tri = 0
    call hipsolverCheck(hipsolverCgetrfBatched_bufferSize(handle, n, n, dAarray, n, strideP, c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverCgetrsBatched_bufferSize(handle, HIPSOLVER_OP_N, n, nrhs, dAarray, n, dIpiv, &
         strideP, dBarray, n, c_loc(lw_trs), batch))
    call hipsolverCheck(hipsolverCgetriBatched_bufferSize(handle, n, dAarray, n, dIpiv, strideP, dCarray, n, &
         c_loc(lw_tri), batch))
    lwbytes = max(lw_trf, lw_trs, lw_tri, 1_c_size_t)
    call hipCheck(hipMalloc(dWork, lwbytes))

    call hipsolverCheck(hipsolverCgetrfBatched(handle, n, n, dAarray, n, dWork, lwbytes, dIpiv, strideP, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverCgetrfBatched")
    hInfo = -1
    call hipsolverCheck(hipsolverCgetrsBatched(handle, HIPSOLVER_OP_N, n, nrhs, dAarray, n, dIpiv, strideP, &
         dBarray, n, dWork, lwbytes, c_loc(hInfo), batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverCgetrsBatched: nonzero info")
    call hipsolverCheck(hipsolverCgetriBatched(handle, n, dAarray, n, dIpiv, strideP, dCarray, n, dWork, lwbytes, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverCgetriBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-3, "hipsolverCgetrsBatched solution")
      call hipCheck(hipMemcpy(c_loc(hC(1,1)), hostC(b), matbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(matmul(hAb(:,:,b), hC) - eye)), c_double), 1.0d-3, &
           "hipsolverCgetriBatched A*inv(A)")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
      call hipCheck(hipFree(hostC(b)))
    end do
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dCarray))

    ! Non-batched solve with the factor of getrf
    hB = matmul(hA, hX)
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))
    lw_getrf = -1
    lw_getrs = -1
    call hipsolverCheck(hipsolverCgetrf_bufferSize(handle, n, n, dA, n, c_loc(lw_getrf)))
    call hipsolverCheck(hipsolverCgetrs_bufferSize(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, &
         c_loc(lw_getrs)))
    if (min(lw_getrf, lw_getrs) < 0) call fail("hipsolverCgetrf/getrs_bufferSize did not set lwork")
    lwork = max(lw_getrf, lw_getrs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))
    call hipsolverCheck(hipsolverCgetrf(handle, n, n, dA, n, dWork, lwork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverCgetrf")
    call hipsolverCheck(hipsolverCgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCgetrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverCgetrs solution")

    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine getrf_c

  subroutine getrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2, strideP = 3
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch), hC(n,n), hB(n)
    complex(c_double_complex) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch), hostC(batch)
    type(c_ptr) :: dAarray, dBarray, dCarray, dIpiv, dInfo, dWork, dA, dB
    integer(c_size_t), target :: lw_trf, lw_trs, lw_tri
    integer(c_int), target :: hInfo, lw_getrf, lw_getrs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes, lwbytes
    integer :: i, b

    hA = cmplx(ar, ai, c_double)
    hX = cmplx(xr, xi, c_double)
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 16
    vecbytes = int(n,c_size_t) * 16
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMalloc(hostC(b), matbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMalloc(dCarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dCarray, c_loc(hostC(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dIpiv, int(strideP*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! One workspace (bytes) for the three batched routines
    lw_trf = 0
    lw_trs = 0
    lw_tri = 0
    call hipsolverCheck(hipsolverZgetrfBatched_bufferSize(handle, n, n, dAarray, n, strideP, c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverZgetrsBatched_bufferSize(handle, HIPSOLVER_OP_N, n, nrhs, dAarray, n, dIpiv, &
         strideP, dBarray, n, c_loc(lw_trs), batch))
    call hipsolverCheck(hipsolverZgetriBatched_bufferSize(handle, n, dAarray, n, dIpiv, strideP, dCarray, n, &
         c_loc(lw_tri), batch))
    lwbytes = max(lw_trf, lw_trs, lw_tri, 1_c_size_t)
    call hipCheck(hipMalloc(dWork, lwbytes))

    call hipsolverCheck(hipsolverZgetrfBatched(handle, n, n, dAarray, n, dWork, lwbytes, dIpiv, strideP, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverZgetrfBatched")
    hInfo = -1
    call hipsolverCheck(hipsolverZgetrsBatched(handle, HIPSOLVER_OP_N, n, nrhs, dAarray, n, dIpiv, strideP, &
         dBarray, n, dWork, lwbytes, c_loc(hInfo), batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverZgetrsBatched: nonzero info")
    call hipsolverCheck(hipsolverZgetriBatched(handle, n, dAarray, n, dIpiv, strideP, dCarray, n, dWork, lwbytes, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverZgetriBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-9, "hipsolverZgetrsBatched solution")
      call hipCheck(hipMemcpy(c_loc(hC(1,1)), hostC(b), matbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(matmul(hAb(:,:,b), hC) - eye)), c_double), 1.0d-9, &
           "hipsolverZgetriBatched A*inv(A)")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
      call hipCheck(hipFree(hostC(b)))
    end do
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dCarray))

    ! Non-batched solve with the factor of getrf
    hB = matmul(hA, hX)
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))
    lw_getrf = -1
    lw_getrs = -1
    call hipsolverCheck(hipsolverZgetrf_bufferSize(handle, n, n, dA, n, c_loc(lw_getrf)))
    call hipsolverCheck(hipsolverZgetrs_bufferSize(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, &
         c_loc(lw_getrs)))
    if (min(lw_getrf, lw_getrs) < 0) call fail("hipsolverZgetrf/getrs_bufferSize did not set lwork")
    lwork = max(lw_getrf, lw_getrs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))
    call hipsolverCheck(hipsolverZgetrf(handle, n, n, dA, n, dWork, lwork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverZgetrf")
    call hipsolverCheck(hipsolverZgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZgetrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverZgetrs solution")

    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine getrf_z

end program hipsolver_getrf_batched_variants
