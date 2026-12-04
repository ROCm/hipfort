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
! hipSOLVER Dn Cholesky in every precision (Fortran 2003 interfaces):
! hipsolverDn{S,D,C,Z}potrf_bufferSize, potrf, potrs, potri_bufferSize, potri,
! potrfBatched and potrsBatched.
!
! A is a 3x3 symmetric (Hermitian for C and Z) positive definite matrix stored
! in its lower triangle. potrf factorizes it, potrs solves A x = b with
! b = A * x_ref, and potri turns the factor into inv(A), checked through
! A * inv(A) = I. The batched pair factorizes A and 2*A and solves both systems
! with the same x_ref. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_potrf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_potrf_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call potrf_s(handle)
  call potrf_d(handle)
  call potrf_c(handle)
  call potrf_z(handle)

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

  subroutine potrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(n,n), hB(n), hX(n), hInv(n,n), hAb(n,n,batch), hBb(n,batch)
    real(c_float) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dA, dB, dInfo, dWork, dAarray, dBarray, dInfoB
    integer(c_int), target :: lwork, lwork_potri
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: i, j, b

    hA = real(ar, c_float)
    hX = real(xr, c_float)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 4
    vecbytes = int(n,c_size_t) * 4
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)

    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))

    lwork = -1
    lwork_potri = -1
    call hipsolverCheck(hipsolverDnSpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lwork)))
    call hipsolverCheck(hipsolverDnSpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         c_loc(lwork_potri)))
    if (lwork < 0 .or. lwork_potri < 0) call fail("hipsolverDnSpotrf/potri_bufferSize did not set lwork")
    lwork = max(lwork, lwork_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))

    ! Factorize, solve, then invert from the same factor
    call hipsolverCheck(hipsolverDnSpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSpotrf")
    call hipsolverCheck(hipsolverDnSpotrs(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dA, n, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSpotrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverDnSpotrs solution")

    call hipsolverCheck(hipsolverDnSpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    ! Only the lower triangle holds inv(A): rebuild the upper one by symmetry
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = (hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-3, "hipsolverDnSpotri A*inv(A)")

    ! Batched: entry b holds b*A and b*A*x_ref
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
    call hipCheck(hipMalloc(dInfoB, int(batch,c_size_t) * 4))

    call hipsolverCheck(hipsolverDnSpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dInfoB, batch))
    call check_info(dInfoB, batch, "hipsolverDnSpotrfBatched")
    ! potrsBatched reports a single info (cuSOLVER writes one entry)
    call hipsolverCheck(hipsolverDnSpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, dInfoB, batch))
    call check_info(dInfoB, 1, "hipsolverDnSpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-3, "hipsolverDnSpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfoB))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrf_s

  subroutine potrf_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_double), target :: hA(n,n), hB(n), hX(n), hInv(n,n), hAb(n,n,batch), hBb(n,batch)
    real(c_double) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dA, dB, dInfo, dWork, dAarray, dBarray, dInfoB
    integer(c_int), target :: lwork, lwork_potri
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: i, j, b

    hA = real(ar, c_double)
    hX = real(xr, c_double)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 8
    vecbytes = int(n,c_size_t) * 8
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)

    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))

    lwork = -1
    lwork_potri = -1
    call hipsolverCheck(hipsolverDnDpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lwork)))
    call hipsolverCheck(hipsolverDnDpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         c_loc(lwork_potri)))
    if (lwork < 0 .or. lwork_potri < 0) call fail("hipsolverDnDpotrf/potri_bufferSize did not set lwork")
    lwork = max(lwork, lwork_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    ! Factorize, solve, then invert from the same factor
    call hipsolverCheck(hipsolverDnDpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDpotrf")
    call hipsolverCheck(hipsolverDnDpotrs(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dA, n, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDpotrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverDnDpotrs solution")

    call hipsolverCheck(hipsolverDnDpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    ! Only the lower triangle holds inv(A): rebuild the upper one by symmetry
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = (hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-9, "hipsolverDnDpotri A*inv(A)")

    ! Batched: entry b holds b*A and b*A*x_ref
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
    call hipCheck(hipMalloc(dInfoB, int(batch,c_size_t) * 4))

    call hipsolverCheck(hipsolverDnDpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dInfoB, batch))
    call check_info(dInfoB, batch, "hipsolverDnDpotrfBatched")
    ! potrsBatched reports a single info (cuSOLVER writes one entry)
    call hipsolverCheck(hipsolverDnDpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, dInfoB, batch))
    call check_info(dInfoB, 1, "hipsolverDnDpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-9, "hipsolverDnDpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfoB))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrf_d

  subroutine potrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(n,n), hB(n), hX(n), hInv(n,n), hAb(n,n,batch), hBb(n,batch)
    complex(c_float_complex) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dA, dB, dInfo, dWork, dAarray, dBarray, dInfoB
    integer(c_int), target :: lwork, lwork_potri
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: i, j, b

    hA = cmplx(ar, ai, c_float)
    hX = cmplx(xr, xi, c_float)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 8
    vecbytes = int(n,c_size_t) * 8
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)

    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))

    lwork = -1
    lwork_potri = -1
    call hipsolverCheck(hipsolverDnCpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lwork)))
    call hipsolverCheck(hipsolverDnCpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         c_loc(lwork_potri)))
    if (lwork < 0 .or. lwork_potri < 0) call fail("hipsolverDnCpotrf/potri_bufferSize did not set lwork")
    lwork = max(lwork, lwork_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    ! Factorize, solve, then invert from the same factor
    call hipsolverCheck(hipsolverDnCpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCpotrf")
    call hipsolverCheck(hipsolverDnCpotrs(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dA, n, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCpotrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverDnCpotrs solution")

    call hipsolverCheck(hipsolverDnCpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    ! Only the lower triangle holds inv(A): rebuild the upper one by symmetry
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = conjg(hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-3, "hipsolverDnCpotri A*inv(A)")

    ! Batched: entry b holds b*A and b*A*x_ref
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
    call hipCheck(hipMalloc(dInfoB, int(batch,c_size_t) * 4))

    call hipsolverCheck(hipsolverDnCpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dInfoB, batch))
    call check_info(dInfoB, batch, "hipsolverDnCpotrfBatched")
    ! potrsBatched reports a single info (cuSOLVER writes one entry)
    call hipsolverCheck(hipsolverDnCpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, dInfoB, batch))
    call check_info(dInfoB, 1, "hipsolverDnCpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-3, "hipsolverDnCpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfoB))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrf_c

  subroutine potrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(n,n), hB(n), hX(n), hInv(n,n), hAb(n,n,batch), hBb(n,batch)
    complex(c_double_complex) :: eye(n,n)
    type(c_ptr), target :: hostA(batch), hostB(batch)
    type(c_ptr) :: dA, dB, dInfo, dWork, dAarray, dBarray, dInfoB
    integer(c_int), target :: lwork, lwork_potri
    integer(c_size_t) :: matbytes, vecbytes, ptrbytes
    integer :: i, j, b

    hA = cmplx(ar, ai, c_double)
    hX = cmplx(xr, xi, c_double)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 16
    vecbytes = int(n,c_size_t) * 16
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)

    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, vecbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), vecbytes, hipMemcpyHostToDevice))

    lwork = -1
    lwork_potri = -1
    call hipsolverCheck(hipsolverDnZpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lwork)))
    call hipsolverCheck(hipsolverDnZpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         c_loc(lwork_potri)))
    if (lwork < 0 .or. lwork_potri < 0) call fail("hipsolverDnZpotrf/potri_bufferSize did not set lwork")
    lwork = max(lwork, lwork_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

    ! Factorize, solve, then invert from the same factor
    call hipsolverCheck(hipsolverDnZpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZpotrf")
    call hipsolverCheck(hipsolverDnZpotrs(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dA, n, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZpotrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, vecbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverDnZpotrs solution")

    call hipsolverCheck(hipsolverDnZpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    ! Only the lower triangle holds inv(A): rebuild the upper one by symmetry
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = conjg(hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-9, "hipsolverDnZpotri A*inv(A)")

    ! Batched: entry b holds b*A and b*A*x_ref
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
    call hipCheck(hipMalloc(dInfoB, int(batch,c_size_t) * 4))

    call hipsolverCheck(hipsolverDnZpotrfBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, dAarray, n, dInfoB, batch))
    call check_info(dInfoB, batch, "hipsolverDnZpotrfBatched")
    ! potrsBatched reports a single info (cuSOLVER writes one entry)
    call hipsolverCheck(hipsolverDnZpotrsBatched(handle, HIPSOLVER_FILL_MODE_LOWER, n, nrhs, dAarray, n, &
         dBarray, n, dInfoB, batch))
    call check_info(dInfoB, 1, "hipsolverDnZpotrsBatched")
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hBb(1,b)), hostB(b), vecbytes, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hBb(:,b) - hX)), c_double), 1.0d-9, "hipsolverDnZpotrsBatched solution")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostB(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dBarray))
    call hipCheck(hipFree(dInfoB))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potrf_z

end program hipsolver_dn_potrf_variants
