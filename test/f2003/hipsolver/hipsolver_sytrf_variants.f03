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
! hipSOLVER compat symmetric indefinite factorization in every precision
! (Fortran 2003 interfaces): hipsolver{S,D,C,Z}sytrf_bufferSize and
! hipsolver{S,D,C,Z}sytrf.
!
! A is a diagonally dominant 3x3 tridiagonal matrix (complex symmetric, not
! Hermitian, for C and Z). Bunch-Kaufman then takes 1x1 pivots without
! interchanges, so sytrf must return ipiv = (1, 2, 3) and a factor with
! L D L**T = A. devInfo is checked.
!!!!!!!!!!!!!!
!
program hipsolver_sytrf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_sytrf_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call sytrf_s(handle)
  call sytrf_d(handle)
  call sytrf_c(handle)
  call sytrf_z(handle)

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

  subroutine sytrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    real(c_float), target :: hA(n,n), hF(n,n)
    real(c_float) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    type(c_ptr) :: dA, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_float)
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverSsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverSsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverSsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverSsytrf pivots are not (1, 2, 3)")
    end do
    hL = 0
    hD = 0
    do j = 1, n
      hL(j,j) = 1
      hD(j,j) = hF(j,j)
      do i = j + 1, n
        hL(i,j) = hF(i,j)
      end do
    end do
    call check_err(real(maxval(abs(matmul(matmul(hL, hD), transpose(hL)) - hA)), c_double), 1.0d-3, &
         "hipsolverSsytrf L D L**T")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrf_s

  subroutine sytrf_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    real(c_double), target :: hA(n,n), hF(n,n)
    real(c_double) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    type(c_ptr) :: dA, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_double)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverDsytrf pivots are not (1, 2, 3)")
    end do
    hL = 0
    hD = 0
    do j = 1, n
      hL(j,j) = 1
      hD(j,j) = hF(j,j)
      do i = j + 1, n
        hL(i,j) = hF(i,j)
      end do
    end do
    call check_err(real(maxval(abs(matmul(matmul(hL, hD), transpose(hL)) - hA)), c_double), 1.0d-9, &
         "hipsolverDsytrf L D L**T")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrf_d

  subroutine sytrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    complex(c_float_complex), target :: hA(n,n), hF(n,n)
    complex(c_float_complex) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    type(c_ptr) :: dA, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_float)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverCsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverCsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverCsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverCsytrf pivots are not (1, 2, 3)")
    end do
    hL = 0
    hD = 0
    do j = 1, n
      hL(j,j) = 1
      hD(j,j) = hF(j,j)
      do i = j + 1, n
        hL(i,j) = hF(i,j)
      end do
    end do
    call check_err(real(maxval(abs(matmul(matmul(hL, hD), transpose(hL)) - hA)), c_double), 1.0d-3, &
         "hipsolverCsytrf L D L**T")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrf_c

  subroutine sytrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    complex(c_double_complex), target :: hA(n,n), hF(n,n)
    complex(c_double_complex) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    type(c_ptr) :: dA, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_double)
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverZsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverZsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverZsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverZsytrf pivots are not (1, 2, 3)")
    end do
    hL = 0
    hD = 0
    do j = 1, n
      hL(j,j) = 1
      hD(j,j) = hF(j,j)
      do i = j + 1, n
        hL(i,j) = hF(i,j)
      end do
    end do
    call check_err(real(maxval(abs(matmul(matmul(hL, hD), transpose(hL)) - hA)), c_double), 1.0d-9, &
         "hipsolverZsytrf L D L**T")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrf_z

end program hipsolver_sytrf_variants
