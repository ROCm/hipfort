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
! hipSOLVER Dn symmetric indefinite factorization in every precision (Fortran
! 2003 interfaces): hipsolverDn{S,D,C,Z}sytrf_bufferSize and
! hipsolverDn{S,D,C,Z}sytrf, plus the 64-bit hipsolverDnXsytrs_bufferSize and
! hipsolverDnXsytrs on each factor.
!
! A is a diagonally dominant 3x3 tridiagonal matrix (complex symmetric, not
! Hermitian, for C and Z). Bunch-Kaufman then takes 1x1 pivots without
! interchanges, so sytrf must return ipiv = (1, 2, 3) and a factor with
! L D L**T = A. Xsytrs then solves A x = b with b = A * x_ref from the factor.
! devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_sytrf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_sytrf_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call sytrf_s(handle)
  call sytrf_d(handle)
  call sytrf_c(handle)
  call sytrf_z(handle)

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

  subroutine sytrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(n,n), hF(n,n), hB(n), hX(n)
    real(c_float) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    integer(c_int64_t), target :: hIpiv64(n)
    integer(c_int8_t), allocatable, target :: hWork(:)
    type(c_ptr) :: dA, dB, dIpiv, dIpiv64, dInfo, dWork, dWork64, hWorkPtr
    integer(c_int), target :: lwork
    integer(c_size_t), target :: lwDevice, lwHost
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_float)
    hX = real(xr, c_float)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv64, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnSsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverDnSsytrf pivots are not (1, 2, 3)")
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
         "hipsolverDnSsytrf L D L**T")

    ! Solve with the 64-bit API, which takes 64-bit pivots
    hIpiv64 = int(hIpiv, c_int64_t)
    call hipCheck(hipMemcpy(dIpiv64, c_loc(hIpiv64(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    lwDevice = 0
    lwHost = 0
    call hipsolverCheck(hipsolverDnXsytrs_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_R_32F, dA, n64, &
         dIpiv64, HIP_R_32F, dB, n64, c_loc(lwDevice), c_loc(lwHost)))
    call hipCheck(hipMalloc(dWork64, max(lwDevice, 1_c_size_t)))
    hWorkPtr = c_null_ptr
    if (lwHost > 0) then
      allocate(hWork(lwHost))
      hWorkPtr = c_loc(hWork(1))
    end if
    call hipsolverCheck(hipsolverDnXsytrs(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_R_32F, dA, n64, dIpiv64, &
         HIP_R_32F, dB, n64, dWork64, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXsytrs (S)")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverDnXsytrs (S) solution")

    if (allocated(hWork)) deallocate(hWork)
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dIpiv64))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dWork64))
  end subroutine sytrf_s

  subroutine sytrf_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_double), target :: hA(n,n), hF(n,n), hB(n), hX(n)
    real(c_double) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    integer(c_int64_t), target :: hIpiv64(n)
    integer(c_int8_t), allocatable, target :: hWork(:)
    type(c_ptr) :: dA, dB, dIpiv, dIpiv64, dInfo, dWork, dWork64, hWorkPtr
    integer(c_int), target :: lwork
    integer(c_size_t), target :: lwDevice, lwHost
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_double)
    hX = real(xr, c_double)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv64, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnDsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverDnDsytrf pivots are not (1, 2, 3)")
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
         "hipsolverDnDsytrf L D L**T")

    ! Solve with the 64-bit API, which takes 64-bit pivots
    hIpiv64 = int(hIpiv, c_int64_t)
    call hipCheck(hipMemcpy(dIpiv64, c_loc(hIpiv64(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    lwDevice = 0
    lwHost = 0
    call hipsolverCheck(hipsolverDnXsytrs_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_R_64F, dA, n64, &
         dIpiv64, HIP_R_64F, dB, n64, c_loc(lwDevice), c_loc(lwHost)))
    call hipCheck(hipMalloc(dWork64, max(lwDevice, 1_c_size_t)))
    hWorkPtr = c_null_ptr
    if (lwHost > 0) then
      allocate(hWork(lwHost))
      hWorkPtr = c_loc(hWork(1))
    end if
    call hipsolverCheck(hipsolverDnXsytrs(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_R_64F, dA, n64, dIpiv64, &
         HIP_R_64F, dB, n64, dWork64, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXsytrs (D)")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverDnXsytrs (D) solution")

    if (allocated(hWork)) deallocate(hWork)
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dIpiv64))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dWork64))
  end subroutine sytrf_d

  subroutine sytrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(n,n), hF(n,n), hB(n), hX(n)
    complex(c_float_complex) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    integer(c_int64_t), target :: hIpiv64(n)
    integer(c_int8_t), allocatable, target :: hWork(:)
    type(c_ptr) :: dA, dB, dIpiv, dIpiv64, dInfo, dWork, dWork64, hWorkPtr
    integer(c_int), target :: lwork
    integer(c_size_t), target :: lwDevice, lwHost
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_float)
    hX = cmplx(xr, xi, c_float)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv64, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnCsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnCsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverDnCsytrf pivots are not (1, 2, 3)")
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
         "hipsolverDnCsytrf L D L**T")

    ! Solve with the 64-bit API, which takes 64-bit pivots
    hIpiv64 = int(hIpiv, c_int64_t)
    call hipCheck(hipMemcpy(dIpiv64, c_loc(hIpiv64(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    lwDevice = 0
    lwHost = 0
    call hipsolverCheck(hipsolverDnXsytrs_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_C_32F, dA, n64, &
         dIpiv64, HIP_C_32F, dB, n64, c_loc(lwDevice), c_loc(lwHost)))
    call hipCheck(hipMalloc(dWork64, max(lwDevice, 1_c_size_t)))
    hWorkPtr = c_null_ptr
    if (lwHost > 0) then
      allocate(hWork(lwHost))
      hWorkPtr = c_loc(hWork(1))
    end if
    call hipsolverCheck(hipsolverDnXsytrs(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_C_32F, dA, n64, dIpiv64, &
         HIP_C_32F, dB, n64, dWork64, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXsytrs (C)")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverDnXsytrs (C) solution")

    if (allocated(hWork)) deallocate(hWork)
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dIpiv64))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dWork64))
  end subroutine sytrf_c

  subroutine sytrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    integer(c_int64_t), parameter :: n64 = 3, nrhs64 = 1
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 0, 1, 4, 1, 0, 1, 4/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, 0, 0, 1, 0, 0, 0, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(n,n), hF(n,n), hB(n), hX(n)
    complex(c_double_complex) :: hL(n,n), hD(n,n)
    integer(c_int), target :: hIpiv(n)
    integer(c_int64_t), target :: hIpiv64(n)
    integer(c_int8_t), allocatable, target :: hWork(:)
    type(c_ptr) :: dA, dB, dIpiv, dIpiv64, dInfo, dWork, dWork64, hWorkPtr
    integer(c_int), target :: lwork
    integer(c_size_t), target :: lwDevice, lwHost
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_double)
    hX = cmplx(xr, xi, c_double)
    hB = matmul(hA, hX)
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv64, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 16, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnZsytrf_bufferSize(handle, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZsytrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZsytrf(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dIpiv, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZsytrf")

    call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hIpiv(i) /= i) call fail("hipsolverDnZsytrf pivots are not (1, 2, 3)")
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
         "hipsolverDnZsytrf L D L**T")

    ! Solve with the 64-bit API, which takes 64-bit pivots
    hIpiv64 = int(hIpiv, c_int64_t)
    call hipCheck(hipMemcpy(dIpiv64, c_loc(hIpiv64(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    lwDevice = 0
    lwHost = 0
    call hipsolverCheck(hipsolverDnXsytrs_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_C_64F, dA, n64, &
         dIpiv64, HIP_C_64F, dB, n64, c_loc(lwDevice), c_loc(lwHost)))
    call hipCheck(hipMalloc(dWork64, max(lwDevice, 1_c_size_t)))
    hWorkPtr = c_null_ptr
    if (lwHost > 0) then
      allocate(hWork(lwHost))
      hWorkPtr = c_loc(hWork(1))
    end if
    call hipsolverCheck(hipsolverDnXsytrs(handle, HIPSOLVER_FILL_MODE_LOWER, n64, nrhs64, HIP_C_64F, dA, n64, dIpiv64, &
         HIP_C_64F, dB, n64, dWork64, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXsytrs (Z)")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverDnXsytrs (Z) solution")

    if (allocated(hWork)) deallocate(hWork)
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dIpiv64))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
    call hipCheck(hipFree(dWork64))
  end subroutine sytrf_z

end program hipsolver_dn_sytrf_variants
