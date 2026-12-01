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
! hipSOLVER compat out-of-place linear and least-squares solvers in every
! precision (Fortran 2003 interfaces): hipsolver{SS,DD,CC,ZZ}gesv and
! hipsolver{SS,DD,CC,ZZ}gels with their _bufferSize queries.
!
! gesv solves a nonsingular 3x3 system and gels a consistent overdetermined
! 4x3 one; in both b = A * x_ref, so the solution X written out of place must
! equal x_ref. The workspace sizes are in bytes. devInfo is checked after every
! call. The compat size queries take no workspace argument, unlike cuSOLVER's:
! the test is ROCm only.
!!!!!!!!!!!!!!
!
program hipsolver_gesv_gels_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_gesv_gels_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call gesv_s(handle)
  call gesv_d(handle)
  call gesv_c(handle)
  call gesv_z(handle)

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
    call hipsolverCheck(hipsolverSSgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverSSgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverSSgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverSSgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 4, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverSSgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverSSgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverSSgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverSSgels solution")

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
    call hipsolverCheck(hipsolverDDgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDDgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDDgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverDDgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 8, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverDDgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverDDgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverDDgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverDDgels solution")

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
    call hipsolverCheck(hipsolverCCgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverCCgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverCCgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverCCgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 8, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverCCgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverCCgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverCCgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-3, "hipsolverCCgels solution")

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
    call hipsolverCheck(hipsolverZZgesv_bufferSize(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverZZgesv(handle, n, nrhs, dA, n, dIpiv, dB, n, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverZZgesv")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverZZgesv solution")

    ! Overdetermined consistent system
    hB = matmul(hL, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hL(1,1)), int(m*n,c_size_t) * 16, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(m,c_size_t) * 16, hipMemcpyHostToDevice))
    lwork = 0
    call hipsolverCheck(hipsolverZZgels_bufferSize(handle, m, n, nrhs, dA, m, dB, m, dX, n, c_loc(lwork)))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    niters = 0
    call hipsolverCheck(hipsolverZZgels(handle, m, n, nrhs, dA, m, dB, m, dX, n, dWork, lwork, &
         c_loc(niters), dInfo))
    call check_info(dInfo, 1, "hipsolverZZgels")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hXout(1)), dX, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hXout - hX)), c_double), 1.0d-9, "hipsolverZZgels solution")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine gesv_z

end program hipsolver_gesv_gels_variants
