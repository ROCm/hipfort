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
! hipSOLVER sparse direct solvers, Fortran 2003 interfaces:
! hipsolverSp{S,D}csrlsvchol (device data), hipsolverSp{S,D}csrlsvcholHost
! (host data) and hipsolverSp{D,Z}csrlsvqr (device data).
!
! A is a 3x3 CSR matrix with a general hipSPARSE descriptor: symmetric positive
! definite, both triangles stored, for the Cholesky solvers, and the same with
! i added to the diagonal for the complex QR solver. Every solver must return
! x = x_ref for b = A * x_ref and singularity = -1. On ROCm hipsolverSpCreate
! returns HIPSOLVER_STATUS_NOT_SUPPORTED when hipSOLVER cannot load rocSPARSE
! or CHOLMOD; the test then exits with code 77 (skipped).
!!!!!!!!!!!!!!
!
program hipsolver_sp_csrlsv_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsparse
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  type(c_ptr) :: descr = c_null_ptr
  integer(c_int) :: status

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_sp_csrlsv_test' (Fortran 2003 interfaces) - "

  status = hipsolverSpCreate(handle)
  if (status == HIPSOLVER_STATUS_NOT_SUPPORTED) then
    write(*,*) "SKIPPED: this hipSOLVER has no sparse support"
    call exit(77)
  end if
  call hipsolverCheck(status)
  call hipsparseCheck(hipsparseCreateMatDescr(descr))
  call chol_s(handle)
  call chol_d(handle)
  call qr_d(handle)
  call qr_z(handle)

  call hipsparseCheck(hipsparseDestroyMatDescr(descr))
  call hipsolverCheck(hipsolverSpDestroy(handle))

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

  subroutine chol_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nnz = 7
    integer(c_int), target :: hAp(n+1) = (/0, 2, 5, 7/), hAi(nnz) = (/0, 1, 0, 1, 2, 1, 2/)
    real(c_double), parameter :: vr(nnz) = (/4, 1, 1, 3, 1, 1, 2/), br(n) = (/6, 10, 8/)
    real(c_double), parameter :: xref(n) = (/1.0d0, 2.0d0, 3.0d0/)
    real(c_float), target :: hAx(nnz), hB(n), hX(n)
    integer(c_int), target :: singularity
    type(c_ptr) :: dAp, dAi, dAx, dB, dX

    hAx = real(vr, c_float)
    hB = real(br, c_float)

    ! Host data
    hX = 0
    singularity = -2
    call hipsolverCheck(hipsolverSpScsrlsvcholHost(handle, n, nnz, descr, c_loc(hAx(1)), c_loc(hAp(1)), &
         c_loc(hAi(1)), c_loc(hB(1)), real(0, c_float), 0, c_loc(hX(1)), c_loc(singularity)))
    if (singularity /= -1) call fail("hipsolverSpScsrlsvcholHost reported a singular matrix")
    call check_err(real(maxval(abs(hX - xref)), c_double), 1.0d-3, "hipsolverSpScsrlsvcholHost solution")

    ! Device data
    call hipCheck(hipMalloc(dAp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dAi, int(nnz,c_size_t) * 4))
    call hipCheck(hipMalloc(dAx, int(nnz,c_size_t) * 4))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 4))
    call hipCheck(hipMemcpy(dAp, c_loc(hAp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAi, c_loc(hAi(1)), int(nnz,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAx, c_loc(hAx(1)), int(nnz,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))
    singularity = -2
    call hipsolverCheck(hipsolverSpScsrlsvchol(handle, n, nnz, descr, dAx, dAp, dAi, dB, real(0, c_float), 0, dX, &
         c_loc(singularity)))
    if (singularity /= -1) call fail("hipsolverSpScsrlsvchol reported a singular matrix")
    hX = 0
    call hipCheck(hipMemcpy(c_loc(hX(1)), dX, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hX - xref)), c_double), 1.0d-3, "hipsolverSpScsrlsvchol solution")

    call hipCheck(hipFree(dAp))
    call hipCheck(hipFree(dAi))
    call hipCheck(hipFree(dAx))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
  end subroutine chol_s

  subroutine chol_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nnz = 7
    integer(c_int), target :: hAp(n+1) = (/0, 2, 5, 7/), hAi(nnz) = (/0, 1, 0, 1, 2, 1, 2/)
    real(c_double), parameter :: vr(nnz) = (/4, 1, 1, 3, 1, 1, 2/), br(n) = (/6, 10, 8/)
    real(c_double), parameter :: xref(n) = (/1.0d0, 2.0d0, 3.0d0/)
    real(c_double), target :: hAx(nnz), hB(n), hX(n)
    integer(c_int), target :: singularity
    type(c_ptr) :: dAp, dAi, dAx, dB, dX

    hAx = real(vr, c_double)
    hB = real(br, c_double)

    ! Host data
    hX = 0
    singularity = -2
    call hipsolverCheck(hipsolverSpDcsrlsvcholHost(handle, n, nnz, descr, c_loc(hAx(1)), c_loc(hAp(1)), &
         c_loc(hAi(1)), c_loc(hB(1)), real(0, c_double), 0, c_loc(hX(1)), c_loc(singularity)))
    if (singularity /= -1) call fail("hipsolverSpDcsrlsvcholHost reported a singular matrix")
    call check_err(real(maxval(abs(hX - xref)), c_double), 1.0d-9, "hipsolverSpDcsrlsvcholHost solution")

    ! Device data
    call hipCheck(hipMalloc(dAp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dAi, int(nnz,c_size_t) * 4))
    call hipCheck(hipMalloc(dAx, int(nnz,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 8))
    call hipCheck(hipMemcpy(dAp, c_loc(hAp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAi, c_loc(hAi(1)), int(nnz,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAx, c_loc(hAx(1)), int(nnz,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    singularity = -2
    call hipsolverCheck(hipsolverSpDcsrlsvchol(handle, n, nnz, descr, dAx, dAp, dAi, dB, real(0, c_double), 0, dX, &
         c_loc(singularity)))
    if (singularity /= -1) call fail("hipsolverSpDcsrlsvchol reported a singular matrix")
    hX = 0
    call hipCheck(hipMemcpy(c_loc(hX(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hX - xref)), c_double), 1.0d-9, "hipsolverSpDcsrlsvchol solution")

    call hipCheck(hipFree(dAp))
    call hipCheck(hipFree(dAi))
    call hipCheck(hipFree(dAx))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
  end subroutine chol_d

  subroutine qr_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nnz = 7
    integer(c_int), target :: hAp(n+1) = (/0, 2, 5, 7/), hAi(nnz) = (/0, 1, 0, 1, 2, 1, 2/)
    real(c_double), parameter :: vr(nnz) = (/4, 1, 1, 3, 1, 1, 2/), vi(nnz) = (/1, 0, 0, 1, 0, 0, 1/)
    real(c_double), parameter :: br(n) = (/6, 10, 8/), bi(n) = (/1, 2, 3/)
    real(c_double), parameter :: xref(n) = (/1.0d0, 2.0d0, 3.0d0/)
    real(c_double), target :: hAx(nnz), hB(n), hX(n)
    integer(c_int), target :: singularity
    type(c_ptr) :: dAp, dAi, dAx, dB, dX

    hAx = real(vr, c_double)
    hB = real(br, c_double)
    call hipCheck(hipMalloc(dAp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dAi, int(nnz,c_size_t) * 4))
    call hipCheck(hipMalloc(dAx, int(nnz,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 8))
    call hipCheck(hipMemcpy(dAp, c_loc(hAp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAi, c_loc(hAi(1)), int(nnz,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAx, c_loc(hAx(1)), int(nnz,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    singularity = -2
    call hipsolverCheck(hipsolverSpDcsrlsvqr(handle, n, nnz, descr, dAx, dAp, dAi, dB, 0.0d0, 0, dX, &
         c_loc(singularity)))
    if (singularity /= -1) call fail("hipsolverSpDcsrlsvqr reported a singular matrix")
    hX = 0
    call hipCheck(hipMemcpy(c_loc(hX(1)), dX, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hX - xref)), c_double), 1.0d-9, "hipsolverSpDcsrlsvqr solution")

    call hipCheck(hipFree(dAp))
    call hipCheck(hipFree(dAi))
    call hipCheck(hipFree(dAx))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
  end subroutine qr_d

  subroutine qr_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nnz = 7
    integer(c_int), target :: hAp(n+1) = (/0, 2, 5, 7/), hAi(nnz) = (/0, 1, 0, 1, 2, 1, 2/)
    real(c_double), parameter :: vr(nnz) = (/4, 1, 1, 3, 1, 1, 2/), vi(nnz) = (/1, 0, 0, 1, 0, 0, 1/)
    real(c_double), parameter :: br(n) = (/6, 10, 8/), bi(n) = (/1, 2, 3/)
    real(c_double), parameter :: xref(n) = (/1.0d0, 2.0d0, 3.0d0/)
    complex(c_double_complex), target :: hAx(nnz), hB(n), hX(n)
    integer(c_int), target :: singularity
    type(c_ptr) :: dAp, dAi, dAx, dB, dX

    hAx = cmplx(vr, vi, c_double)
    hB = cmplx(br, bi, c_double)
    call hipCheck(hipMalloc(dAp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dAi, int(nnz,c_size_t) * 4))
    call hipCheck(hipMalloc(dAx, int(nnz,c_size_t) * 16))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 16))
    call hipCheck(hipMemcpy(dAp, c_loc(hAp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAi, c_loc(hAi(1)), int(nnz,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAx, c_loc(hAx(1)), int(nnz,c_size_t) * 16, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 16, hipMemcpyHostToDevice))
    singularity = -2
    call hipsolverCheck(hipsolverSpZcsrlsvqr(handle, n, nnz, descr, dAx, dAp, dAi, dB, 0.0d0, 0, dX, &
         c_loc(singularity)))
    if (singularity /= -1) call fail("hipsolverSpZcsrlsvqr reported a singular matrix")
    hX = 0
    call hipCheck(hipMemcpy(c_loc(hX(1)), dX, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hX - xref)), c_double), 1.0d-9, "hipsolverSpZcsrlsvqr solution")

    call hipCheck(hipFree(dAp))
    call hipCheck(hipFree(dAi))
    call hipCheck(hipFree(dAx))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dX))
  end subroutine qr_z

end program hipsolver_sp_csrlsv_test
