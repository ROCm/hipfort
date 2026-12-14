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
! hipSOLVER Dn out-of-place linear and least-squares solvers in every
! precision (Fortran 2003 interfaces): hipsolverDn{SS,DD,CC,ZZ}gesv and
! hipsolverDn{SS,DD,CC,ZZ}gels with their _bufferSize queries.
!
! gesv solves a nonsingular 3x3 system and gels a consistent overdetermined
! 4x3 one; in both b = A * x_ref, so the solution X written out of place must
! equal x_ref. The workspace sizes are in bytes. devInfo is checked after every
! call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_gesv_gels_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_gesv_gels_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call gesv_s(handle)
  call gesv_d(handle)
  call gesv_c(handle)
  call gesv_z(handle)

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

  subroutine gesv_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, m = 4, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: lr(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: li(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(n,n), hL(m,n), hB(m), hX(n), hXout(n)
    type(c_ptr) :: dA, dB, dX, dIpiv, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: niters

    hA = real(ar, c_float)
    hL = real(lr, c_float)
    hX = real(xr, c_float)
    call hipCheck(hipMalloc(dA, int(m*n,c_size_t) * 4))
    call hipCheck(hipMalloc(dB, int(m,c_size_t) * 4))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Square system
    hB(1:n) = matmul(hA, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnSSgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnSSgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnSSgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverDnSSgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 4, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnSSgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnSSgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnSSgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverDnSSgels solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine gesv_s

  subroutine gesv_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, m = 4, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: lr(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: li(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_double), target :: hA(n,n), hL(m,n), hB(m), hX(n), hXout(n)
    type(c_ptr) :: dA, dB, dX, dIpiv, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: niters

    hA = real(ar, c_double)
    hL = real(lr, c_double)
    hX = real(xr, c_double)
    call hipCheck(hipMalloc(dA, int(m*n,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(m,c_size_t) * 8))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Square system
    hB(1:n) = matmul(hA, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnDDgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnDDgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnDDgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverDnDDgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 8, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnDDgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnDDgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnDDgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverDnDDgels solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine gesv_d

  subroutine gesv_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, m = 4, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: lr(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: li(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(n,n), hL(m,n), hB(m), hX(n), hXout(n)
    type(c_ptr) :: dA, dB, dX, dIpiv, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: niters

    hA = cmplx(ar, ai, c_float)
    hL = cmplx(lr, li, c_float)
    hX = cmplx(xr, xi, c_float)
    call hipCheck(hipMalloc(dA, int(m*n,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(m,c_size_t) * 8))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Square system
    hB(1:n) = matmul(hA, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnCCgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnCCgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnCCgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverDnCCgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 8, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnCCgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnCCgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnCCgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverDnCCgels solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine gesv_c

  subroutine gesv_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, m = 4, nrhs = 1
    real(c_double), parameter :: ar(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/1, 0, -1, 0, 2, 1, 1, -1, 1/), (/n,n/))
    real(c_double), parameter :: lr(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: li(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(n,n), hL(m,n), hB(m), hX(n), hXout(n)
    type(c_ptr) :: dA, dB, dX, dIpiv, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: niters

    hA = cmplx(ar, ai, c_double)
    hL = cmplx(lr, li, c_double)
    hX = cmplx(xr, xi, c_double)
    call hipCheck(hipMalloc(dA, int(m*n,c_size_t) * 16))
    call hipCheck(hipMalloc(dB, int(m,c_size_t) * 16))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Square system
    hB(1:n) = matmul(hA, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 16, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 16, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnZZgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnZZgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnZZgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverDnZZgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 16, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 16, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDnZZgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_null_ptr, &
         c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDnZZgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDnZZgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverDnZZgels solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine gesv_z

end program hipsolver_dn_gesv_gels_variants
