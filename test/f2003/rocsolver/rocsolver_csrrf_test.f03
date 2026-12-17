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
! rocSOLVER sparse refactorization (csrrf) in single and double precision on a
! 3x3 tridiagonal pattern in CSR format (0-based indices, P = Q = identity):
! sumlu bundles L and U into T = (L - I) + U and splitlu splits it back, then in
! LU mode analysis, refactlu of 2 A and solve, and in Cholesky mode (set with
! rocsolver_set_rfinfo_mode) analysis, refactchol of 4 A and solve. Every CSR
! array, factor value and solution is checked on the host. rocSOLVER needs
! rocSPARSE for the rfinfo: when it cannot load it the test exits with code 77,
! which CTest reports as skipped.
!!!!!!!!!!!!!!
!
program rocsolver_csrrf_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: n = 3
  integer(c_int), parameter :: nrhs = 1
  integer(c_int), parameter :: ldb = 3
  integer(c_int), parameter :: nnzL = 5
  integer(c_int), parameter :: nnzU = 5
  integer(c_int), parameter :: nnzT = 7
  integer(c_int), parameter :: nnzA = 7
  integer(c_int), parameter :: nnzC = 5
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_csrrf_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    type(c_ptr) :: dptrL, dindL, dvalL, dptrU, dindU, dvalU, dptrT, dindT, dvalT
    type(c_ptr) :: dptrA, dindA, dvalA, dptrC, dindC, dvalC, dpivP, dpivQ, dB, rfinfo
    real(c_float), target :: hval(10), hB(n)
    integer(c_int64_t) :: iv(10)
    integer(kind(rocblas_status_success)) :: status
    real(c_double), parameter :: x(3) = [1.0_c_double, 2.0_c_double, 3.0_c_double]
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    ! L = [[1, 0, 0], [1, 1, 0], [0, 1, 1]] and U = [[2, 1, 0], [0, 2, 1], [0, 0, 2]] in CSR (0-based),
    ! T = (L - I) + U = [[2, 1, 0], [1, 2, 1], [0, 1, 2]] and A = L * U = [[2, 1, 0], [2, 3, 1], [0, 2, 3]]
    ! share the tridiagonal pattern. The Cholesky case uses C, the lower
    ! triangle of the factor [[2, 0, 0], [1, 2, 0], [0, 1, 2]].
    call hipCheck(hipMalloc(dptrL, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindL, int(10, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrU, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindU, int(nnzT, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrT, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindT, int(nnzT, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrA, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindA, int(nnzA, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrC, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindC, int(nnzC, c_size_t) * 4))
    call hipCheck(hipMalloc(dpivP, int(n, c_size_t) * 4))
    call hipCheck(hipMalloc(dpivQ, int(n, c_size_t) * 4))
    call hipCheck(hipMalloc(dvalL, int(10, c_size_t) * 4))
    call hipCheck(hipMalloc(dvalU, int(nnzT, c_size_t) * 4))
    call hipCheck(hipMalloc(dvalT, int(nnzT, c_size_t) * 4))
    call hipCheck(hipMalloc(dvalA, int(nnzA, c_size_t) * 4))
    call hipCheck(hipMalloc(dvalC, int(nnzC, c_size_t) * 4))
    call hipCheck(hipMalloc(dB, int(n, c_size_t) * 4))
    call put_ints(dptrL, n + 1, .false., int([0, 1, 3, 5], c_int64_t))
    call put_ints(dindL, nnzL, .false., int([0, 0, 1, 1, 2], c_int64_t))
    call put_ints(dptrU, n + 1, .false., int([0, 2, 4, 5], c_int64_t))
    call put_ints(dindU, nnzU, .false., int([0, 1, 1, 2, 2], c_int64_t))
    call put_ints(dptrA, n + 1, .false., int([0, 2, 5, 7], c_int64_t))
    call put_ints(dindA, nnzA, .false., int([0, 1, 0, 1, 2, 1, 2], c_int64_t))
    call put_ints(dptrC, n + 1, .false., int([0, 1, 3, 5], c_int64_t))
    call put_ints(dindC, nnzC, .false., int([0, 0, 1, 1, 2], c_int64_t))
    call put_ints(dpivP, n, .false., int([0, 1, 2], c_int64_t))
    call put_ints(dpivQ, n, .false., int([0, 1, 2], c_int64_t))
    hval(1:nnzL) = [1, 1, 1, 1, 1]
    call hipCheck(hipMemcpy(dvalL, c_loc(hval(1)), int(nnzL, c_size_t) * 4, hipMemcpyHostToDevice))
    hval(1:nnzU) = [2, 1, 2, 1, 2]
    call hipCheck(hipMemcpy(dvalU, c_loc(hval(1)), int(nnzU, c_size_t) * 4, hipMemcpyHostToDevice))

    ! rocsolver_scsrrf_sumlu: T (poisoned first, it is output only) = (L - I) + U
    call poison(dptrT, int(n + 1, c_size_t) * 4)
    call poison(dindT, int(nnzT, c_size_t) * 4)
    call poison(dvalT, int(nnzT, c_size_t) * 4)
    call rocsolverCheck(rocsolver_scsrrf_sumlu(handle, n, nnzL, dptrL, dindL, dvalL, nnzU, dptrU, &
         dindU, dvalU, dptrT, dindT, dvalT))
    call get_ints(dptrT, n + 1, .false., iv)
    call same_ints(iv, int([0, 2, 5, 7], c_int64_t), n + 1, "rocsolver_scsrrf_sumlu ptrT")
    call get_ints(dindT, nnzT, .false., iv)
    call same_ints(iv, int([0, 1, 0, 1, 2, 1, 2], c_int64_t), nnzT, "rocsolver_scsrrf_sumlu indT")
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalT, int(nnzT, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzT), kind=c_double), cmplx([2, 1, 1, 2, 1, 1, 2], kind=c_double), nnzT, tol, &
         "rocsolver_scsrrf_sumlu valT")

    ! rocsolver_scsrrf_splitlu: back to L and U. Poison them first: they still hold
    ! the very values uploaded for sumlu, so a call that does not write them would pass
    call poison(dptrL, int(n + 1, c_size_t) * 4)
    call poison(dindL, int(10, c_size_t) * 4)
    call poison(dvalL, int(10, c_size_t) * 4)
    call poison(dptrU, int(n + 1, c_size_t) * 4)
    call poison(dindU, int(nnzT, c_size_t) * 4)
    call poison(dvalU, int(nnzT, c_size_t) * 4)
    call rocsolverCheck(rocsolver_scsrrf_splitlu(handle, n, nnzT, dptrT, dindT, dvalT, dptrL, dindL, &
         dvalL, dptrU, dindU, dvalU))
    call get_ints(dptrL, n + 1, .false., iv)
    call same_ints(iv, int([0, 1, 3, 5], c_int64_t), n + 1, "rocsolver_scsrrf_splitlu ptrL")
    call get_ints(dindL, nnzL, .false., iv)
    call same_ints(iv, int([0, 0, 1, 1, 2], c_int64_t), nnzL, "rocsolver_scsrrf_splitlu indL")
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalL, int(nnzL, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzL), kind=c_double), cmplx([1, 1, 1, 1, 1], kind=c_double), nnzL, tol, &
         "rocsolver_scsrrf_splitlu valL")
    call get_ints(dptrU, n + 1, .false., iv)
    call same_ints(iv, int([0, 2, 4, 5], c_int64_t), n + 1, "rocsolver_scsrrf_splitlu ptrU")
    call get_ints(dindU, nnzU, .false., iv)
    call same_ints(iv, int([0, 1, 1, 2, 2], c_int64_t), nnzU, "rocsolver_scsrrf_splitlu indU")
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalU, int(nnzU, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzU), kind=c_double), cmplx([2, 1, 2, 1, 2], kind=c_double), nnzU, tol, &
         "rocsolver_scsrrf_splitlu valU")

    ! The refactorization needs rocSPARSE: skip (77) when rocSOLVER cannot load it
    status = rocsolver_create_rfinfo(rfinfo, handle)
    if (status == rocblas_status_not_implemented) then
      write(*,*) "SKIPPED: this rocSOLVER cannot load rocSPARSE, rfinfo not available"
      call exit(77)
    end if
    call rocsolverCheck(status)

    ! rocsolver_scsrrf_analysis of M = A with its factors T, then rocsolver_scsrrf_refactlu
    ! of 2 A: the new bundle is (L - I) + 2 U
    hval(1:nnzA) = [2, 1, 2, 3, 1, 2, 3]
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 4, hipMemcpyHostToDevice))
    hB = 0
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 4, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_scsrrf_analysis(handle, n, nrhs, nnzA, dptrA, dindA, dvalA, nnzT, &
         dptrT, dindT, dvalT, dpivP, dpivQ, dB, ldb, rfinfo))
    hval(1:nnzA) = 2 * hval(1:nnzA)
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 4, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_scsrrf_refactlu(handle, n, nnzA, dptrA, dindA, dvalA, nnzT, dptrT, &
         dindT, dvalT, dpivP, dpivQ, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalT, int(nnzT, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzT), kind=c_double), cmplx([4, 2, 1, 4, 2, 1, 4], kind=c_double), nnzT, tol, &
         "rocsolver_scsrrf_refactlu valT")

    ! rocsolver_scsrrf_solve: 2 A * x = b with x = (1, 2, 3)
    hB = [8, 22, 26]
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 4, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_scsrrf_solve(handle, n, nrhs, nnzT, dptrT, dindT, dvalT, dpivP, &
         dpivQ, dB, ldb, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hB, kind=c_double), cmplx(x, kind=c_double), n, tol, "rocsolver_scsrrf_solve (LU)")
    call rocsolverCheck(rocsolver_destroy_rfinfo(rfinfo))

    ! Cholesky mode: M = A = [[4, 2, 0], [2, 5, 2], [0, 2, 5]] (full pattern) with the lower
    ! factor C, then rocsolver_scsrrf_refactchol of 4 A: the new factor is 2 C
    call rocsolverCheck(rocsolver_create_rfinfo(rfinfo, handle))
    call rocsolverCheck(rocsolver_set_rfinfo_mode(rfinfo, rocsolver_rfinfo_mode_cholesky))
    hval(1:nnzA) = [4, 2, 2, 5, 2, 2, 5]
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 4, hipMemcpyHostToDevice))
    hval(1:nnzC) = [2, 1, 2, 1, 2]
    call hipCheck(hipMemcpy(dvalC, c_loc(hval(1)), int(nnzC, c_size_t) * 4, hipMemcpyHostToDevice))
    hB = 0
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 4, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_scsrrf_analysis(handle, n, nrhs, nnzA, dptrA, dindA, dvalA, nnzC, &
         dptrC, dindC, dvalC, dpivP, dpivQ, dB, ldb, rfinfo))
    hval(1:nnzA) = [16, 8, 8, 20, 8, 8, 20]
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 4, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_scsrrf_refactchol(handle, n, nnzA, dptrA, dindA, dvalA, nnzC, dptrC, &
         dindC, dvalC, dpivQ, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalC, int(nnzC, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzC), kind=c_double), cmplx([4, 2, 4, 2, 4], kind=c_double), nnzC, tol, &
         "rocsolver_scsrrf_refactchol valT")

    ! rocsolver_scsrrf_solve in Cholesky mode: 4 A * x = b with x = (1, 2, 3)
    hB = [32, 72, 76]
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 4, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_scsrrf_solve(handle, n, nrhs, nnzC, dptrC, dindC, dvalC, dpivP, &
         dpivQ, dB, ldb, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n, c_size_t) * 4, hipMemcpyDeviceToHost))
    call expect(cmplx(hB, kind=c_double), cmplx(x, kind=c_double), n, tol, "rocsolver_scsrrf_solve (Cholesky)")
    call rocsolverCheck(rocsolver_destroy_rfinfo(rfinfo))

    call hipCheck(hipFree(dptrL))
    call hipCheck(hipFree(dindL))
    call hipCheck(hipFree(dvalL))
    call hipCheck(hipFree(dptrU))
    call hipCheck(hipFree(dindU))
    call hipCheck(hipFree(dvalU))
    call hipCheck(hipFree(dptrT))
    call hipCheck(hipFree(dindT))
    call hipCheck(hipFree(dvalT))
    call hipCheck(hipFree(dptrA))
    call hipCheck(hipFree(dindA))
    call hipCheck(hipFree(dvalA))
    call hipCheck(hipFree(dptrC))
    call hipCheck(hipFree(dindC))
    call hipCheck(hipFree(dvalC))
    call hipCheck(hipFree(dpivP))
    call hipCheck(hipFree(dpivQ))
    call hipCheck(hipFree(dB))
  end subroutine run_s

  subroutine run_d()
    type(c_ptr) :: dptrL, dindL, dvalL, dptrU, dindU, dvalU, dptrT, dindT, dvalT
    type(c_ptr) :: dptrA, dindA, dvalA, dptrC, dindC, dvalC, dpivP, dpivQ, dB, rfinfo
    real(c_double), target :: hval(10), hB(n)
    integer(c_int64_t) :: iv(10)
    integer(kind(rocblas_status_success)) :: status
    real(c_double), parameter :: x(3) = [1.0_c_double, 2.0_c_double, 3.0_c_double]
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    ! L = [[1, 0, 0], [1, 1, 0], [0, 1, 1]] and U = [[2, 1, 0], [0, 2, 1], [0, 0, 2]] in CSR (0-based),
    ! T = (L - I) + U = [[2, 1, 0], [1, 2, 1], [0, 1, 2]] and A = L * U = [[2, 1, 0], [2, 3, 1], [0, 2, 3]]
    ! share the tridiagonal pattern. The Cholesky case uses C, the lower
    ! triangle of the factor [[2, 0, 0], [1, 2, 0], [0, 1, 2]].
    call hipCheck(hipMalloc(dptrL, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindL, int(10, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrU, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindU, int(nnzT, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrT, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindT, int(nnzT, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrA, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindA, int(nnzA, c_size_t) * 4))
    call hipCheck(hipMalloc(dptrC, int(n + 1, c_size_t) * 4))
    call hipCheck(hipMalloc(dindC, int(nnzC, c_size_t) * 4))
    call hipCheck(hipMalloc(dpivP, int(n, c_size_t) * 4))
    call hipCheck(hipMalloc(dpivQ, int(n, c_size_t) * 4))
    call hipCheck(hipMalloc(dvalL, int(10, c_size_t) * 8))
    call hipCheck(hipMalloc(dvalU, int(nnzT, c_size_t) * 8))
    call hipCheck(hipMalloc(dvalT, int(nnzT, c_size_t) * 8))
    call hipCheck(hipMalloc(dvalA, int(nnzA, c_size_t) * 8))
    call hipCheck(hipMalloc(dvalC, int(nnzC, c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(n, c_size_t) * 8))
    call put_ints(dptrL, n + 1, .false., int([0, 1, 3, 5], c_int64_t))
    call put_ints(dindL, nnzL, .false., int([0, 0, 1, 1, 2], c_int64_t))
    call put_ints(dptrU, n + 1, .false., int([0, 2, 4, 5], c_int64_t))
    call put_ints(dindU, nnzU, .false., int([0, 1, 1, 2, 2], c_int64_t))
    call put_ints(dptrA, n + 1, .false., int([0, 2, 5, 7], c_int64_t))
    call put_ints(dindA, nnzA, .false., int([0, 1, 0, 1, 2, 1, 2], c_int64_t))
    call put_ints(dptrC, n + 1, .false., int([0, 1, 3, 5], c_int64_t))
    call put_ints(dindC, nnzC, .false., int([0, 0, 1, 1, 2], c_int64_t))
    call put_ints(dpivP, n, .false., int([0, 1, 2], c_int64_t))
    call put_ints(dpivQ, n, .false., int([0, 1, 2], c_int64_t))
    hval(1:nnzL) = [1, 1, 1, 1, 1]
    call hipCheck(hipMemcpy(dvalL, c_loc(hval(1)), int(nnzL, c_size_t) * 8, hipMemcpyHostToDevice))
    hval(1:nnzU) = [2, 1, 2, 1, 2]
    call hipCheck(hipMemcpy(dvalU, c_loc(hval(1)), int(nnzU, c_size_t) * 8, hipMemcpyHostToDevice))

    ! rocsolver_dcsrrf_sumlu: T (poisoned first, it is output only) = (L - I) + U
    call poison(dptrT, int(n + 1, c_size_t) * 4)
    call poison(dindT, int(nnzT, c_size_t) * 4)
    call poison(dvalT, int(nnzT, c_size_t) * 8)
    call rocsolverCheck(rocsolver_dcsrrf_sumlu(handle, n, nnzL, dptrL, dindL, dvalL, nnzU, dptrU, &
         dindU, dvalU, dptrT, dindT, dvalT))
    call get_ints(dptrT, n + 1, .false., iv)
    call same_ints(iv, int([0, 2, 5, 7], c_int64_t), n + 1, "rocsolver_dcsrrf_sumlu ptrT")
    call get_ints(dindT, nnzT, .false., iv)
    call same_ints(iv, int([0, 1, 0, 1, 2, 1, 2], c_int64_t), nnzT, "rocsolver_dcsrrf_sumlu indT")
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalT, int(nnzT, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzT), kind=c_double), cmplx([2, 1, 1, 2, 1, 1, 2], kind=c_double), nnzT, tol, &
         "rocsolver_dcsrrf_sumlu valT")

    ! rocsolver_dcsrrf_splitlu: back to L and U. Poison them first: they still hold
    ! the very values uploaded for sumlu, so a call that does not write them would pass
    call poison(dptrL, int(n + 1, c_size_t) * 4)
    call poison(dindL, int(10, c_size_t) * 4)
    call poison(dvalL, int(10, c_size_t) * 8)
    call poison(dptrU, int(n + 1, c_size_t) * 4)
    call poison(dindU, int(nnzT, c_size_t) * 4)
    call poison(dvalU, int(nnzT, c_size_t) * 8)
    call rocsolverCheck(rocsolver_dcsrrf_splitlu(handle, n, nnzT, dptrT, dindT, dvalT, dptrL, dindL, &
         dvalL, dptrU, dindU, dvalU))
    call get_ints(dptrL, n + 1, .false., iv)
    call same_ints(iv, int([0, 1, 3, 5], c_int64_t), n + 1, "rocsolver_dcsrrf_splitlu ptrL")
    call get_ints(dindL, nnzL, .false., iv)
    call same_ints(iv, int([0, 0, 1, 1, 2], c_int64_t), nnzL, "rocsolver_dcsrrf_splitlu indL")
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalL, int(nnzL, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzL), kind=c_double), cmplx([1, 1, 1, 1, 1], kind=c_double), nnzL, tol, &
         "rocsolver_dcsrrf_splitlu valL")
    call get_ints(dptrU, n + 1, .false., iv)
    call same_ints(iv, int([0, 2, 4, 5], c_int64_t), n + 1, "rocsolver_dcsrrf_splitlu ptrU")
    call get_ints(dindU, nnzU, .false., iv)
    call same_ints(iv, int([0, 1, 1, 2, 2], c_int64_t), nnzU, "rocsolver_dcsrrf_splitlu indU")
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalU, int(nnzU, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzU), kind=c_double), cmplx([2, 1, 2, 1, 2], kind=c_double), nnzU, tol, &
         "rocsolver_dcsrrf_splitlu valU")

    ! The refactorization needs rocSPARSE: skip (77) when rocSOLVER cannot load it
    status = rocsolver_create_rfinfo(rfinfo, handle)
    if (status == rocblas_status_not_implemented) then
      write(*,*) "SKIPPED: this rocSOLVER cannot load rocSPARSE, rfinfo not available"
      call exit(77)
    end if
    call rocsolverCheck(status)

    ! rocsolver_dcsrrf_analysis of M = A with its factors T, then rocsolver_dcsrrf_refactlu
    ! of 2 A: the new bundle is (L - I) + 2 U
    hval(1:nnzA) = [2, 1, 2, 3, 1, 2, 3]
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 8, hipMemcpyHostToDevice))
    hB = 0
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 8, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dcsrrf_analysis(handle, n, nrhs, nnzA, dptrA, dindA, dvalA, nnzT, &
         dptrT, dindT, dvalT, dpivP, dpivQ, dB, ldb, rfinfo))
    hval(1:nnzA) = 2 * hval(1:nnzA)
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 8, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dcsrrf_refactlu(handle, n, nnzA, dptrA, dindA, dvalA, nnzT, dptrT, &
         dindT, dvalT, dpivP, dpivQ, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalT, int(nnzT, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzT), kind=c_double), cmplx([4, 2, 1, 4, 2, 1, 4], kind=c_double), nnzT, tol, &
         "rocsolver_dcsrrf_refactlu valT")

    ! rocsolver_dcsrrf_solve: 2 A * x = b with x = (1, 2, 3)
    hB = [8, 22, 26]
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 8, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dcsrrf_solve(handle, n, nrhs, nnzT, dptrT, dindT, dvalT, dpivP, &
         dpivQ, dB, ldb, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hB, kind=c_double), cmplx(x, kind=c_double), n, tol, "rocsolver_dcsrrf_solve (LU)")
    call rocsolverCheck(rocsolver_destroy_rfinfo(rfinfo))

    ! Cholesky mode: M = A = [[4, 2, 0], [2, 5, 2], [0, 2, 5]] (full pattern) with the lower
    ! factor C, then rocsolver_dcsrrf_refactchol of 4 A: the new factor is 2 C
    call rocsolverCheck(rocsolver_create_rfinfo(rfinfo, handle))
    call rocsolverCheck(rocsolver_set_rfinfo_mode(rfinfo, rocsolver_rfinfo_mode_cholesky))
    hval(1:nnzA) = [4, 2, 2, 5, 2, 2, 5]
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 8, hipMemcpyHostToDevice))
    hval(1:nnzC) = [2, 1, 2, 1, 2]
    call hipCheck(hipMemcpy(dvalC, c_loc(hval(1)), int(nnzC, c_size_t) * 8, hipMemcpyHostToDevice))
    hB = 0
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 8, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dcsrrf_analysis(handle, n, nrhs, nnzA, dptrA, dindA, dvalA, nnzC, &
         dptrC, dindC, dvalC, dpivP, dpivQ, dB, ldb, rfinfo))
    hval(1:nnzA) = [16, 8, 8, 20, 8, 8, 20]
    call hipCheck(hipMemcpy(dvalA, c_loc(hval(1)), int(nnzA, c_size_t) * 8, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dcsrrf_refactchol(handle, n, nnzA, dptrA, dindA, dvalA, nnzC, dptrC, &
         dindC, dvalC, dpivQ, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hval(1)), dvalC, int(nnzC, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hval(1:nnzC), kind=c_double), cmplx([4, 2, 4, 2, 4], kind=c_double), nnzC, tol, &
         "rocsolver_dcsrrf_refactchol valT")

    ! rocsolver_dcsrrf_solve in Cholesky mode: 4 A * x = b with x = (1, 2, 3)
    hB = [32, 72, 76]
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n, c_size_t) * 8, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dcsrrf_solve(handle, n, nrhs, nnzC, dptrC, dindC, dvalC, dpivP, &
         dpivQ, dB, ldb, rfinfo))
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n, c_size_t) * 8, hipMemcpyDeviceToHost))
    call expect(cmplx(hB, kind=c_double), cmplx(x, kind=c_double), n, tol, "rocsolver_dcsrrf_solve (Cholesky)")
    call rocsolverCheck(rocsolver_destroy_rfinfo(rfinfo))

    call hipCheck(hipFree(dptrL))
    call hipCheck(hipFree(dindL))
    call hipCheck(hipFree(dvalL))
    call hipCheck(hipFree(dptrU))
    call hipCheck(hipFree(dindU))
    call hipCheck(hipFree(dvalU))
    call hipCheck(hipFree(dptrT))
    call hipCheck(hipFree(dindT))
    call hipCheck(hipFree(dvalT))
    call hipCheck(hipFree(dptrA))
    call hipCheck(hipFree(dindA))
    call hipCheck(hipFree(dvalA))
    call hipCheck(hipFree(dptrC))
    call hipCheck(hipFree(dindC))
    call hipCheck(hipFree(dvalC))
    call hipCheck(hipFree(dpivP))
    call hipCheck(hipFree(dpivQ))
    call hipCheck(hipFree(dB))
  end subroutine run_d

  ! Copy one matrix per batch entry to the device. mode 0: the plain routine,
  ! only entry 1 into dS. mode 1: the batched routine, entry k into its own
  ! allocation dP(k). mode 2: the strided routine, all entries back to back in dS.
  subroutine up(mode, h, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: h(nbatch), dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 0) then
      call hipCheck(hipMemcpy(dS, h(1), bytes, hipMemcpyHostToDevice))
    else if (mode == 1) then
      do k = 1, nbatch
        call hipCheck(hipMemcpy(dP(k), h(k), bytes, hipMemcpyHostToDevice))
      end do
    else
      call hipCheck(hipMemcpy(dS, h(1), bytes * nbatch, hipMemcpyHostToDevice))
    end if
  end subroutine up

  ! Copy the matrices back to the host, same layouts as up
  subroutine down(mode, h, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: h(nbatch), dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 0) then
      call hipCheck(hipMemcpy(h(1), dS, bytes, hipMemcpyDeviceToHost))
    else if (mode == 1) then
      do k = 1, nbatch
        call hipCheck(hipMemcpy(h(k), dP(k), bytes, hipMemcpyDeviceToHost))
      end do
    else
      call hipCheck(hipMemcpy(h(1), dS, bytes * nbatch, hipMemcpyDeviceToHost))
    end if
  end subroutine down

  ! One device allocation per batch entry and the device array of their addresses
  subroutine mkptrs(dP, dArr, bytes)
    type(c_ptr), target, intent(inout) :: dP(nbatch)
    type(c_ptr), intent(inout) :: dArr
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    do k = 1, nbatch
      call hipCheck(hipMalloc(dP(k), bytes))
    end do
    call hipCheck(hipMalloc(dArr, c_sizeof(c_null_ptr) * nbatch))
    call hipCheck(hipMemcpy(dArr, c_loc(dP(1)), c_sizeof(c_null_ptr) * nbatch, hipMemcpyHostToDevice))
  end subroutine mkptrs

  subroutine freeptrs(dP, dArr)
    type(c_ptr), intent(inout) :: dP(nbatch), dArr
    integer :: k
    do k = 1, nbatch
      call hipCheck(hipFree(dP(k)))
    end do
    call hipCheck(hipFree(dArr))
  end subroutine freeptrs

  ! Fill bytes of device memory with 0xFF bytes: NaN for the values and -1 for
  ! the indices, so an output the routine did not write fails its check
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, bytes))
  end subroutine poison

  ! Read cnt integers (int32, or int64 for the _64 routines) from the device
  subroutine get_ints(d, cnt, is64, vals)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    integer(c_int64_t), intent(out) :: vals(cnt)
    integer(c_int), target :: i4(cnt)
    integer(c_int64_t), target :: i8(cnt)
    if (is64) then
      call hipCheck(hipMemcpy(c_loc(i8(1)), d, int(cnt, c_size_t) * 8, hipMemcpyDeviceToHost))
      vals = i8
    else
      call hipCheck(hipMemcpy(c_loc(i4(1)), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
      vals = int(i4, c_int64_t)
    end if
  end subroutine get_ints

  ! Write cnt integers (int32, or int64 for the _64 routines) to the device
  subroutine put_ints(d, cnt, is64, vals)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    integer(c_int64_t), intent(in) :: vals(cnt)
    integer(c_int), target :: i4(cnt)
    integer(c_int64_t), target :: i8(cnt)
    if (is64) then
      i8 = vals
      call hipCheck(hipMemcpy(d, c_loc(i8(1)), int(cnt, c_size_t) * 8, hipMemcpyHostToDevice))
    else
      i4 = int(vals, c_int)
      call hipCheck(hipMemcpy(d, c_loc(i4(1)), int(cnt, c_size_t) * 4, hipMemcpyHostToDevice))
    end if
  end subroutine put_ints

  ! The info values rocSOLVER wrote on the device must all be 0
  subroutine check_info(d, cnt, is64, what)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    character(len=*), intent(in) :: what
    integer(c_int64_t) :: vals(cnt)
    call get_ints(d, cnt, is64, vals)
    if (any(vals /= 0)) then
      write(*,*) "FAILED! ", what, " info = ", vals
      call exit(1)
    end if
  end subroutine check_info

  ! got must match ref within tol times the largest entry of ref (at least 1)
  subroutine expect(got, ref, cnt, tol, what)
    integer, intent(in) :: cnt
    complex(c_double), intent(in) :: got(cnt), ref(cnt)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: scale
    integer :: i
    scale = max(1.0_c_double, maxval(abs(ref)))
    do i = 1, cnt
      if (.not. (abs(got(i) - ref(i)) <= tol * scale)) then
        write(*,*) "FAILED! ", what, " entry ", i, " got ", got(i), " expected ", ref(i)
        call exit(1)
      end if
    end do
  end subroutine expect

  ! The integers rocSOLVER wrote must be exactly the expected ones
  subroutine same_ints(got, ref, cnt, what)
    integer, intent(in) :: cnt
    integer(c_int64_t), intent(in) :: got(cnt), ref(cnt)
    character(len=*), intent(in) :: what
    if (any(got /= ref)) then
      write(*,*) "FAILED! ", what, " = ", got, " expected ", ref
      call exit(1)
    end if
  end subroutine same_ints

end program rocsolver_csrrf_test
