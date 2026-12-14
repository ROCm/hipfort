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
! hipSOLVER compat batched Cholesky solve in every precision (Fortran 2003
! interfaces): hipsolver{S,D,C,Z}potrsBatched_bufferSize and
! hipsolver{S,D,C,Z}potrsBatched, on the factors of
! hipsolver{S,D,C,Z}potrfBatched.
!
! The batch holds A and 2*A, A a 3x3 symmetric (Hermitian for C and Z)
! positive definite matrix, with right-hand sides b = A * x_ref and
! 2 * A * x_ref; both solutions must equal x_ref. A and B are device arrays of
! device pointers. These hipSOLVER routines take a workspace cuSOLVER's do
! not: the test is ROCm only.
!!!!!!!!!!!!!!
!
program hipsolver_potrs_batched_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_potrs_batched_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call potrs_s(handle)
  call potrs_d(handle)
  call potrs_c(handle)
  call potrs_z(handle)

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

  subroutine potrs_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dAarray, dBarray, dInfo, dWork
    integer(c_int), target :: lw_trf, lw_trs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: b

    hA = real(ar, c_float)
    hX = real(xr, c_float)
    matbytes = int(n*n,c_size_t) * 4
    vecbytes = int(n,c_size_t) * 4
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    lw_trf = -1
    lw_trs = -1
    call hipsolverCheck(hipsolverSpotrfBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, &
         c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverSpotrsBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, c_loc(lw_trs), batch))
    if (min(lw_trf, lw_trs) < 0) call fail("hipsolverSpotrf/potrsBatched_bufferSize did not set lwork")
    lwork = max(lw_trf, lw_trs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))

    call hipsolverCheck(hipsolverSpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dWork, lwork, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverSpotrfBatched")
    call hipsolverCheck(hipsolverSpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, dBarray, n, &
         dWork, lwork, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverSpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-3, "hipsolverSpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrs_s

  subroutine potrs_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_double), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dAarray, dBarray, dInfo, dWork
    integer(c_int), target :: lw_trf, lw_trs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: b

    hA = real(ar, c_double)
    hX = real(xr, c_double)
    matbytes = int(n*n,c_size_t) * 8
    vecbytes = int(n,c_size_t) * 8
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    lw_trf = -1
    lw_trs = -1
    call hipsolverCheck(hipsolverDpotrfBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, &
         c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverDpotrsBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, c_loc(lw_trs), batch))
    if (min(lw_trf, lw_trs) < 0) call fail("hipsolverDpotrf/potrsBatched_bufferSize did not set lwork")
    lwork = max(lw_trf, lw_trs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverDpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dWork, lwork, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverDpotrfBatched")
    call hipsolverCheck(hipsolverDpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, dBarray, n, &
         dWork, lwork, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverDpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-9, "hipsolverDpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrs_d

  subroutine potrs_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dAarray, dBarray, dInfo, dWork
    integer(c_int), target :: lw_trf, lw_trs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: b

    hA = cmplx(ar, ai, c_float)
    hX = cmplx(xr, xi, c_float)
    matbytes = int(n*n,c_size_t) * 8
    vecbytes = int(n,c_size_t) * 8
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    lw_trf = -1
    lw_trs = -1
    call hipsolverCheck(hipsolverCpotrfBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, &
         c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverCpotrsBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, c_loc(lw_trs), batch))
    if (min(lw_trf, lw_trs) < 0) call fail("hipsolverCpotrf/potrsBatched_bufferSize did not set lwork")
    lwork = max(lw_trf, lw_trs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverCpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dWork, lwork, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverCpotrfBatched")
    call hipsolverCheck(hipsolverCpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, dBarray, n, &
         dWork, lwork, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverCpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-3, "hipsolverCpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrs_c

  subroutine potrs_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(n,n), hX(n), hAb(n,n,batch), hBb(n,batch)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dAarray, dBarray, dInfo, dWork
    integer(c_int), target :: lw_trf, lw_trs
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: b

    hA = cmplx(ar, ai, c_double)
    hX = cmplx(xr, xi, c_double)
    matbytes = int(n*n,c_size_t) * 16
    vecbytes = int(n,c_size_t) * 16
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hBb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostB(b), vecbytes))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostB(b), c_loc(hBb(1,b)), vecbytes, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dBarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dBarray, c_loc(hostB(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    lw_trf = -1
    lw_trs = -1
    call hipsolverCheck(hipsolverZpotrfBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, &
         c_loc(lw_trf), batch))
    call hipsolverCheck(hipsolverZpotrsBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, c_loc(lw_trs), batch))
    if (min(lw_trf, lw_trs) < 0) call fail("hipsolverZpotrf/potrsBatched_bufferSize did not set lwork")
    lwork = max(lw_trf, lw_trs, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

    call hipsolverCheck(hipsolverZpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dWork, lwork, &
         dInfo, batch))
    call check_info(dInfo, batch, "hipsolverZpotrfBatched")
    call hipsolverCheck(hipsolverZpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, dBarray, n, &
         dWork, lwork, dInfo, batch))
    call check_info(dInfo, batch, "hipsolverZpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-9, "hipsolverZpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrs_z

end program hipsolver_potrs_batched_variants
