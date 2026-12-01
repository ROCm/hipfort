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
! hipSOLVER Dn LU in every precision (Fortran 2003 interfaces):
! hipsolverDn{S,D,C,Z}getrf_bufferSize, hipsolverDn{S,D,C,Z}getrf and
! hipsolverDn{S,D,C,Z}getrs.
!
! Factorizes one nonsingular 3x3 matrix (complex entries for C and Z) with
! partial pivoting, then solves A x = b with b = A * x_ref. Checks devInfo after
! each call and x against x_ref.
!!!!!!!!!!!!!!
!
program hipsolver_dn_getrf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_getrf_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call getrf_s(handle)
  call getrf_d(handle)
  call getrf_c(handle)
  call getrf_z(handle)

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

  subroutine getrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(n,n), hB(n), hX(n)
    type(c_ptr) :: dA, dB, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork

    hA = real(ar, c_float)
    hX = real(xr, c_float)
    hB = matmul(hA, hX)

    call hipCheck(hipMalloc(dA, int(n*n,c_size_t) * 4))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnSgetrf_bufferSize(handle, n, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSgetrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))

    call hipsolverCheck(hipsolverDnSgetrf(handle, n, n, dA, n, dWork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSgetrf")
    call hipsolverCheck(hipsolverDnSgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSgetrs")

    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverDnSgetrs solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine getrf_s

  subroutine getrf_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_double), target :: hA(n,n), hB(n), hX(n)
    type(c_ptr) :: dA, dB, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork

    hA = real(ar, c_double)
    hX = real(xr, c_double)
    hB = matmul(hA, hX)

    call hipCheck(hipMalloc(dA, int(n*n,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnDgetrf_bufferSize(handle, n, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDgetrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))

    call hipsolverCheck(hipsolverDnDgetrf(handle, n, n, dA, n, dWork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDgetrf")
    call hipsolverCheck(hipsolverDnDgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDgetrs")

    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverDnDgetrs solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine getrf_d

  subroutine getrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(n,n), hB(n), hX(n)
    type(c_ptr) :: dA, dB, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork

    hA = cmplx(ar, ai, c_float)
    hX = cmplx(xr, xi, c_float)
    hB = matmul(hA, hX)

    call hipCheck(hipMalloc(dA, int(n*n,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnCgetrf_bufferSize(handle, n, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnCgetrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))

    call hipsolverCheck(hipsolverDnCgetrf(handle, n, n, dA, n, dWork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCgetrf")
    call hipsolverCheck(hipsolverDnCgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCgetrs")

    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-3, "hipsolverDnCgetrs solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine getrf_c

  subroutine getrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(n,n), hB(n), hX(n)
    type(c_ptr) :: dA, dB, dIpiv, dInfo, dWork
    integer(c_int), target :: lwork

    hA = cmplx(ar, ai, c_double)
    hX = cmplx(xr, xi, c_double)
    hB = matmul(hA, hX)

    call hipCheck(hipMalloc(dA, int(n*n,c_size_t) * 16))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 16, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 16, hipMemcpyHostToDevice))

    lwork = -1
    call hipsolverCheck(hipsolverDnZgetrf_bufferSize(handle, n, n, dA, n, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZgetrf_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))

    call hipsolverCheck(hipsolverDnZgetrf(handle, n, n, dA, n, dWork, dIpiv, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZgetrf")
    call hipsolverCheck(hipsolverDnZgetrs(handle, HIPSOLVER_OP_N, n, nrhs, dA, n, dIpiv, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZgetrs")

    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hB - hX)), c_double), 1.0d-9, "hipsolverDnZgetrs solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine getrf_z

end program hipsolver_dn_getrf_variants
