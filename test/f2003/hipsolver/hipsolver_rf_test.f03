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
! hipSOLVER refactorization (Rf) workflow, Fortran 2003 interfaces:
! hipsolverRfSetupHost, hipsolverRfSetupDevice, hipsolverRfAnalyze,
! hipsolverRfRefactor, hipsolverRfSolve, hipsolverRfResetValues,
! hipsolverRfExtractBundledFactorsHost, hipsolverRfExtractSplitFactorsHost,
! hipsolverRfAccessBundledFactorsDevice and the setters hipsolverRfSetAlgs,
! hipsolverRfSetMatrixFormat, hipsolverRfSetNumericProperties and
! hipsolverRfSetResetValuesFastMode.
!
! A = L U is a 3x3 sparse CSR matrix with the integer factors
! L = [1 0 0; 1 1 0; 0 1 1] (unit diagonal stored) and U = [2 1 0; 0 2 1; 0 0 2],
! P = Q = identity. After setup, analysis and refactorization, the solve of
! A x = b with b = A * x_ref must give x_ref; the bundled factor L + U - I and
! the split factors read back on the host and on the device must match the
! known values. ResetValues with 2*A followed by a refactorization must then
! give x_ref / 2. A second handle repeats the solve after hipsolverRfSetupDevice.
! The setters are called with the default values; on ROCm they return
! HIPSOLVER_STATUS_NOT_SUPPORTED, which is accepted, and on success the getters
! must read the values back (except the algorithms: hipsolverRfGet_Algs has no
! CUDA binding).
!!!!!!!!!!!!!!
!
program hipsolver_rf_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_rf_test' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverRfCreate(handle))
  call rf_d(handle)

  call hipsolverCheck(hipsolverRfDestroy(handle))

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


  ! Solves A x = A * x_ref (x_ref = (1, 2, 3), A the original matrix) in place
  ! and compares with xexp.
  subroutine rf_solve(rf, dP, dQ, dTemp, dX, xexp, what)
    type(c_ptr), intent(in) :: rf, dP, dQ, dTemp, dX
    real(c_double), intent(in) :: xexp(3)
    character(len=*), intent(in) :: what
    real(c_double), target :: hX(3)
    hX = (/4.0d0, 11.0d0, 13.0d0/)
    call hipCheck(hipMemcpy(dX, c_loc(hX(1)), 24_c_size_t, hipMemcpyHostToDevice))
    call hipsolverCheck(hipsolverRfSolve(rf, dP, dQ, 1, dTemp, 3, dX, 3))
    call hipCheck(hipMemcpy(c_loc(hX(1)), dX, 24_c_size_t, hipMemcpyDeviceToHost))
    call check_err(maxval(abs(hX - xexp)), 1.0d-9, what)
  end subroutine rf_solve

  ! Expands a 3x3 zero-based CSR matrix.
  subroutine csr_to_dense(rowptr, colind, val, dense)
    integer(c_int), intent(in) :: rowptr(:), colind(:)
    real(c_double), intent(in) :: val(:)
    real(c_double), intent(out) :: dense(3,3)
    integer :: i, k
    dense = 0
    do i = 1, 3
      do k = rowptr(i) + 1, rowptr(i+1)
        dense(i, colind(k) + 1) = val(k)
      end do
    end do
  end subroutine csr_to_dense

  ! Accepts success or, as on ROCm, HIPSOLVER_STATUS_NOT_SUPPORTED.
  subroutine check_set(status, what)
    integer(c_int), intent(in) :: status
    character(len=*), intent(in) :: what
    if (status /= HIPSOLVER_STATUS_SUCCESS .and. status /= HIPSOLVER_STATUS_NOT_SUPPORTED) then
      write(*,*) "FAILED! ", what, " returned status ", status
      call exit(1)
    end if
  end subroutine check_set

  subroutine rf_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nnzA = 7, nnzL = 5, nnzU = 5
    integer(c_int), target :: hAp(n+1) = (/0, 2, 5, 7/), hAi(nnzA) = (/0, 1, 0, 1, 2, 1, 2/)
    real(c_double), target :: hAx(nnzA) = (/2, 1, 2, 3, 1, 2, 3/), hAx2(nnzA)
    integer(c_int), target :: hLp(n+1) = (/0, 1, 3, 5/), hLi(nnzL) = (/0, 0, 1, 1, 2/)
    real(c_double), target :: hLx(nnzL) = (/1, 1, 1, 1, 1/)
    integer(c_int), target :: hUp(n+1) = (/0, 2, 4, 5/), hUi(nnzU) = (/0, 1, 1, 2, 2/)
    real(c_double), target :: hUx(nnzU) = (/2, 1, 2, 1, 2/)
    integer(c_int), target :: hP(n) = (/0, 1, 2/), hQ(n) = (/0, 1, 2/)
    real(c_double), parameter :: lref(n,n) = reshape((/1, 1, 0, 0, 1, 1, 0, 0, 1/), (/n,n/))
    real(c_double), parameter :: uref(n,n) = reshape((/2, 0, 0, 1, 2, 0, 0, 1, 2/), (/n,n/))
    real(c_double), parameter :: xref(n) = (/1.0d0, 2.0d0, 3.0d0/)
    real(c_double), target :: hDense(n,n)
    integer(c_int), target :: nnzM, nnzL2, nnzU2, hMp(n+1)
    integer(c_int), allocatable, target :: hMi(:)
    real(c_double), allocatable, target :: hMx(:)
    type(c_ptr) :: pMp, pMi, pMx, pLp, pLi, pLx, pUp, pUi, pUx
    integer(c_int), pointer :: fp(:), fi(:)
    real(c_double), pointer :: fx(:)
    type(c_ptr) :: dAp, dAi, dAx, dLp, dLi, dLx, dUp, dUi, dUx, dP, dQ, dX, dTemp, rf2
    integer(c_int) :: status, ifmt, idiag, ifast
    integer :: i
    real(c_double) :: zero, boost
    real(c_double) :: mref(n,n)

    mref = lref + uref
    do i = 1, n
      mref(i,i) = mref(i,i) - 1
    end do

    call hipCheck(hipMalloc(dAp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dAi, int(nnzA,c_size_t) * 4))
    call hipCheck(hipMalloc(dAx, int(nnzA,c_size_t) * 8))
    call hipCheck(hipMalloc(dLp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dLi, int(nnzL,c_size_t) * 4))
    call hipCheck(hipMalloc(dLx, int(nnzL,c_size_t) * 8))
    call hipCheck(hipMalloc(dUp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dUi, int(nnzU,c_size_t) * 4))
    call hipCheck(hipMalloc(dUx, int(nnzU,c_size_t) * 8))
    call hipCheck(hipMalloc(dP, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dQ, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTemp, int(n,c_size_t) * 8))
    call hipCheck(hipMemcpy(dAp, c_loc(hAp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAi, c_loc(hAi(1)), int(nnzA,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dLp, c_loc(hLp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dLi, c_loc(hLi(1)), int(nnzL,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dLx, c_loc(hLx(1)), int(nnzL,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dUp, c_loc(hUp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dUi, c_loc(hUi(1)), int(nnzU,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dUx, c_loc(hUx(1)), int(nnzU,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dP, c_loc(hP(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dQ, c_loc(hQ(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))

    ! Setup from host arrays, analysis, refactorization and solve
    call hipsolverCheck(hipsolverRfSetupHost(n, nnzA, c_loc(hAp(1)), c_loc(hAi(1)), c_loc(hAx(1)), nnzL, &
         c_loc(hLp(1)), c_loc(hLi(1)), c_loc(hLx(1)), nnzU, c_loc(hUp(1)), c_loc(hUi(1)), c_loc(hUx(1)), &
         c_loc(hP(1)), c_loc(hQ(1)), handle))
    call hipsolverCheck(hipsolverRfAnalyze(handle))
    call hipsolverCheck(hipsolverRfRefactor(handle))
    call rf_solve(handle, dP, dQ, dTemp, dX, xref, "hipsolverRfSolve")

    ! Bundled factor M = L + U - I on the host
    nnzM = -1
    call hipsolverCheck(hipsolverRfExtractBundledFactorsHost(handle, c_loc(nnzM), pMp, pMi, pMx))
    if (nnzM /= nnzA) call fail("hipsolverRfExtractBundledFactorsHost: wrong nnzM")
    call c_f_pointer(pMp, fp, (/n+1/))
    call c_f_pointer(pMi, fi, (/nnzM/))
    call c_f_pointer(pMx, fx, (/nnzM/))
    call csr_to_dense(fp, fi, fx, hDense)
    call check_err(maxval(abs(hDense - mref)), 1.0d-9, "hipsolverRfExtractBundledFactorsHost M")

    ! Split factors on the host: the unit diagonal of L may or may not be stored
    nnzL2 = -1
    nnzU2 = -1
    call hipsolverCheck(hipsolverRfExtractSplitFactorsHost(handle, c_loc(nnzL2), pLp, pLi, pLx, c_loc(nnzU2), &
         pUp, pUi, pUx))
    if (nnzU2 /= nnzU .or. (nnzL2 /= nnzL .and. nnzL2 /= nnzL - n)) &
      call fail("hipsolverRfExtractSplitFactorsHost: wrong nnzL or nnzU")
    call c_f_pointer(pLp, fp, (/n+1/))
    call c_f_pointer(pLi, fi, (/nnzL2/))
    call c_f_pointer(pLx, fx, (/nnzL2/))
    call csr_to_dense(fp, fi, fx, hDense)
    do i = 1, n
      if (hDense(i,i) == 0) hDense(i,i) = 1
    end do
    call check_err(maxval(abs(hDense - lref)), 1.0d-9, "hipsolverRfExtractSplitFactorsHost L")
    call c_f_pointer(pUp, fp, (/n+1/))
    call c_f_pointer(pUi, fi, (/nnzU2/))
    call c_f_pointer(pUx, fx, (/nnzU2/))
    call csr_to_dense(fp, fi, fx, hDense)
    call check_err(maxval(abs(hDense - uref)), 1.0d-9, "hipsolverRfExtractSplitFactorsHost U")

    ! Bundled factor on the device
    nnzM = -1
    call hipsolverCheck(hipsolverRfAccessBundledFactorsDevice(handle, c_loc(nnzM), pMp, pMi, pMx))
    if (nnzM /= nnzA) call fail("hipsolverRfAccessBundledFactorsDevice: wrong nnzM")
    allocate(hMi(nnzM), hMx(nnzM))
    call hipCheck(hipMemcpy(c_loc(hMp(1)), pMp, int(n+1,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hMi(1)), pMi, int(nnzM,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hMx(1)), pMx, int(nnzM,c_size_t) * 8, hipMemcpyDeviceToHost))
    call csr_to_dense(hMp, hMi, hMx, hDense)
    call check_err(maxval(abs(hDense - mref)), 1.0d-9, "hipsolverRfAccessBundledFactorsDevice M")
    deallocate(hMi, hMx)

    ! New values 2*A on the device, same pattern
    hAx2 = 2 * hAx
    call hipCheck(hipMemcpy(dAx, c_loc(hAx2(1)), int(nnzA,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipsolverCheck(hipsolverRfResetValues(n, nnzA, dAp, dAi, dAx, dP, dQ, handle))
    call hipsolverCheck(hipsolverRfRefactor(handle))
    call rf_solve(handle, dP, dQ, dTemp, dX, xref / 2, "hipsolverRfSolve after hipsolverRfResetValues")

    ! Second handle: setters with the defaults, then setup from device arrays
    call hipsolverCheck(hipsolverRfCreate(rf2))
    status = hipsolverRfSetMatrixFormat(rf2, HIPSOLVERRF_MATRIX_FORMAT_CSR, HIPSOLVERRF_UNIT_DIAGONAL_STORED_L)
    call check_set(status, "hipsolverRfSetMatrixFormat")
    if (status == HIPSOLVER_STATUS_SUCCESS) then
      call hipsolverCheck(hipsolverRfGetMatrixFormat(rf2, ifmt, idiag))
      if (ifmt /= HIPSOLVERRF_MATRIX_FORMAT_CSR .or. idiag /= HIPSOLVERRF_UNIT_DIAGONAL_STORED_L) &
        call fail("hipsolverRfSetMatrixFormat: value not read back")
    end if
    status = hipsolverRfSetNumericProperties(rf2, 0.0d0, 0.0d0)
    call check_set(status, "hipsolverRfSetNumericProperties")
    if (status == HIPSOLVER_STATUS_SUCCESS) then
      call hipsolverCheck(hipsolverRfGetNumericProperties(rf2, zero, boost))
      if (zero /= 0.0d0 .or. boost /= 0.0d0) call fail("hipsolverRfSetNumericProperties: value not read back")
    end if
    status = hipsolverRfSetResetValuesFastMode(rf2, HIPSOLVERRF_RESET_VALUES_FAST_MODE_OFF)
    call check_set(status, "hipsolverRfSetResetValuesFastMode")
    if (status == HIPSOLVER_STATUS_SUCCESS) then
      call hipsolverCheck(hipsolverRfGetResetValuesFastMode(rf2, ifast))
      if (ifast /= HIPSOLVERRF_RESET_VALUES_FAST_MODE_OFF) call fail("hipsolverRfSetResetValuesFastMode: value not read back")
    end if
    ! hipsolverRfGet_Algs has no CUDA binding, so the algorithms are not read back
    status = hipsolverRfSetAlgs(rf2, HIPSOLVERRF_FACTORIZATION_ALG0, HIPSOLVERRF_TRIANGULAR_SOLVE_ALG1)
    call check_set(status, "hipsolverRfSetAlgs")
    call hipCheck(hipMemcpy(dAx, c_loc(hAx(1)), int(nnzA,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipsolverCheck(hipsolverRfSetupDevice(n, nnzA, dAp, dAi, dAx, nnzL, dLp, dLi, dLx, nnzU, dUp, dUi, dUx, &
         dP, dQ, rf2))
    call hipsolverCheck(hipsolverRfAnalyze(rf2))
    call hipsolverCheck(hipsolverRfRefactor(rf2))
    call rf_solve(rf2, dP, dQ, dTemp, dX, xref, "hipsolverRfSolve after hipsolverRfSetupDevice")
    call hipsolverCheck(hipsolverRfDestroy(rf2))

    call hipCheck(hipFree(dAp))
    call hipCheck(hipFree(dAi))
    call hipCheck(hipFree(dAx))
    call hipCheck(hipFree(dLp))
    call hipCheck(hipFree(dLi))
    call hipCheck(hipFree(dLx))
    call hipCheck(hipFree(dUp))
    call hipCheck(hipFree(dUi))
    call hipCheck(hipFree(dUx))
    call hipCheck(hipFree(dP))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dTemp))
  end subroutine rf_d

end program hipsolver_rf_test
