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
! hipSOLVER compat Cholesky inverse in every precision (Fortran 2003
! interfaces): hipsolver{S,D,C,Z}potri_bufferSize and hipsolver{S,D,C,Z}potri,
! on the factor of hipsolver{S,D,C,Z}potrf.
!
! A is a 3x3 symmetric (Hermitian for C and Z) positive definite matrix stored
! in its lower triangle. After potrf and potri the lower triangle holds
! inv(A); the test rebuilds the upper one and checks A * inv(A) = I. devInfo
! is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_potri_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_potri_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call potri_s(handle)
  call potri_d(handle)
  call potri_c(handle)
  call potri_z(handle)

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

  subroutine potri_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_float), target :: hA(n,n), hInv(n,n)
    real(c_float) :: eye(n,n)
    type(c_ptr) :: dA, dInfo, dWork
    integer(c_int), target :: lw_potrf, lw_potri
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_float)
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_potrf = -1
    lw_potri = -1
    call hipsolverCheck(hipsolverSpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potrf)))
    call hipsolverCheck(hipsolverSpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potri)))
    if (min(lw_potrf, lw_potri) < 0) call fail("hipsolverSpotrf/potri_bufferSize did not set lwork")
    lwork = max(lw_potrf, lw_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))

    call hipsolverCheck(hipsolverSpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSpotrf")
    call hipsolverCheck(hipsolverSpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = (hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-3, "hipsolverSpotri A*inv(A)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potri_s

  subroutine potri_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    real(c_double), target :: hA(n,n), hInv(n,n)
    real(c_double) :: eye(n,n)
    type(c_ptr) :: dA, dInfo, dWork
    integer(c_int), target :: lw_potrf, lw_potri
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_double)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_potrf = -1
    lw_potri = -1
    call hipsolverCheck(hipsolverDpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potrf)))
    call hipsolverCheck(hipsolverDpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potri)))
    if (min(lw_potrf, lw_potri) < 0) call fail("hipsolverDpotrf/potri_bufferSize did not set lwork")
    lwork = max(lw_potrf, lw_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverDpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDpotrf")
    call hipsolverCheck(hipsolverDpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = (hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-9, "hipsolverDpotri A*inv(A)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potri_d

  subroutine potri_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    complex(c_float_complex), target :: hA(n,n), hInv(n,n)
    complex(c_float_complex) :: eye(n,n)
    type(c_ptr) :: dA, dInfo, dWork
    integer(c_int), target :: lw_potrf, lw_potri
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_float)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_potrf = -1
    lw_potri = -1
    call hipsolverCheck(hipsolverCpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potrf)))
    call hipsolverCheck(hipsolverCpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potri)))
    if (min(lw_potrf, lw_potri) < 0) call fail("hipsolverCpotrf/potri_bufferSize did not set lwork")
    lwork = max(lw_potrf, lw_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverCpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCpotrf")
    call hipsolverCheck(hipsolverCpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = conjg(hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-3, "hipsolverCpotri A*inv(A)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potri_c

  subroutine potri_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 3, 1, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 0, 1, 0, -1, 0, 1, 0/), (/n,n/))
    complex(c_double_complex), target :: hA(n,n), hInv(n,n)
    complex(c_double_complex) :: eye(n,n)
    type(c_ptr) :: dA, dInfo, dWork
    integer(c_int), target :: lw_potrf, lw_potri
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_double)
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_potrf = -1
    lw_potri = -1
    call hipsolverCheck(hipsolverZpotrf_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potrf)))
    call hipsolverCheck(hipsolverZpotri_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, c_loc(lw_potri)))
    if (min(lw_potrf, lw_potri) < 0) call fail("hipsolverZpotrf/potri_bufferSize did not set lwork")
    lwork = max(lw_potrf, lw_potri, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

    call hipsolverCheck(hipsolverZpotrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZpotrf")
    call hipsolverCheck(hipsolverZpotri(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZpotri")
    call hipCheck(hipMemcpy(c_loc(hInv(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    do j = 1, n
      do i = 1, j - 1
        hInv(i,j) = conjg(hInv(j,i))
      end do
    end do
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(hA, hInv) - eye)), c_double), 1.0d-9, "hipsolverZpotri A*inv(A)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine potri_z

end program hipsolver_potri_variants
