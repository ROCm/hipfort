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
! hipSOLVER batched refactorization entry points, Fortran 2003 interfaces:
! hipsolverRfBatchSetupHost, hipsolverRfBatchAnalyze, hipsolverRfBatchRefactor,
! hipsolverRfBatchResetValues, hipsolverRfBatchSolve and
! hipsolverRfBatchZeroPivot.
!
! hipSOLVER on ROCm does not implement the batched Rf API: every one of these
! routines returns HIPSOLVER_STATUS_NOT_SUPPORTED. The test calls each with a
! valid batch of one 3x3 system (A = L U, P = Q = identity, as in
! hipsolver_rf_test) and checks for exactly that status, so it is ROCm only.
!!!!!!!!!!!!!!
!
program hipsolver_rf_batch_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_rf_batch_test' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverRfCreate(handle))
  call rfbatch_d(handle)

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


  subroutine expect_ns(status, what)
    integer(c_int), intent(in) :: status
    character(len=*), intent(in) :: what
    if (status /= HIPSOLVER_STATUS_NOT_SUPPORTED) then
      write(*,*) "FAILED! ", what, " returned ", status, " instead of HIPSOLVER_STATUS_NOT_SUPPORTED"
      call exit(1)
    end if
  end subroutine expect_ns

  subroutine rfbatch_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, nnzA = 7, nnzL = 5, nnzU = 5, batch = 1
    integer(c_int), target :: hAp(n+1) = (/0, 2, 5, 7/), hAi(nnzA) = (/0, 1, 0, 1, 2, 1, 2/)
    real(c_double), target :: hAx(nnzA) = (/2, 1, 2, 3, 1, 2, 3/)
    integer(c_int), target :: hLp(n+1) = (/0, 1, 3, 5/), hLi(nnzL) = (/0, 0, 1, 1, 2/)
    real(c_double), target :: hLx(nnzL) = (/1, 1, 1, 1, 1/)
    integer(c_int), target :: hUp(n+1) = (/0, 2, 4, 5/), hUi(nnzU) = (/0, 1, 1, 2, 2/)
    real(c_double), target :: hUx(nnzU) = (/2, 1, 2, 1, 2/)
    integer(c_int), target :: hP(n) = (/0, 1, 2/), hQ(n) = (/0, 1, 2/)
    real(c_double), target :: hX(n) = (/4, 11, 13/)
    type(c_ptr), target :: hValArray(batch), dValArray(batch), dXArray(batch)
    integer(c_int), target :: position(batch)
    type(c_ptr) :: dAp, dAi, dAx, dP, dQ, dX, dTemp

    call hipCheck(hipMalloc(dAp, int(n+1,c_size_t) * 4))
    call hipCheck(hipMalloc(dAi, int(nnzA,c_size_t) * 4))
    call hipCheck(hipMalloc(dAx, int(nnzA,c_size_t) * 8))
    call hipCheck(hipMalloc(dP, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dQ, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dX, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTemp, int(2*n*batch,c_size_t) * 8))
    call hipCheck(hipMemcpy(dAp, c_loc(hAp(1)), int(n+1,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAi, c_loc(hAi(1)), int(nnzA,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dAx, c_loc(hAx(1)), int(nnzA,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dP, c_loc(hP(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dQ, c_loc(hQ(1)), int(n,c_size_t) * 4, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dX, c_loc(hX(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    hValArray(1) = c_loc(hAx(1))
    dValArray(1) = dAx
    dXArray(1) = dX

    call expect_ns(hipsolverRfBatchSetupHost(batch, n, nnzA, c_loc(hAp(1)), c_loc(hAi(1)), c_loc(hValArray(1)), &
         nnzL, c_loc(hLp(1)), c_loc(hLi(1)), c_loc(hLx(1)), nnzU, c_loc(hUp(1)), c_loc(hUi(1)), c_loc(hUx(1)), &
         c_loc(hP(1)), c_loc(hQ(1)), handle), "hipsolverRfBatchSetupHost")
    call expect_ns(hipsolverRfBatchAnalyze(handle), "hipsolverRfBatchAnalyze")
    call expect_ns(hipsolverRfBatchRefactor(handle), "hipsolverRfBatchRefactor")
    call expect_ns(hipsolverRfBatchResetValues(batch, n, nnzA, dAp, dAi, c_loc(dValArray(1)), dP, dQ, handle), &
         "hipsolverRfBatchResetValues")
    call expect_ns(hipsolverRfBatchSolve(handle, dP, dQ, 1, dTemp, n, c_loc(dXArray(1)), n), "hipsolverRfBatchSolve")
    position = -2
    call expect_ns(hipsolverRfBatchZeroPivot(handle, c_loc(position(1))), "hipsolverRfBatchZeroPivot")

    call hipCheck(hipFree(dAp))
    call hipCheck(hipFree(dAi))
    call hipCheck(hipFree(dAx))
    call hipCheck(hipFree(dP))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dTemp))
  end subroutine rfbatch_d

end program hipsolver_rf_batch_test
