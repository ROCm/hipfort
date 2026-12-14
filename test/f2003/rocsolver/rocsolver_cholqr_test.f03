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
! rocSOLVER cholqr: every precision and variant (plain, _64, batched,
! strided_batched and their _64 forms) of the CholeskyQR factorization A = H * W
! on two well conditioned 4x3 matrices, lda = 4, ldw = 3, with no shift and one
! Cholesky factorization (CholeskyQR1). nr, on the device and int64 for the _64
! routines, must be n. H^H * H = I and H * W = A are checked on the host.
!!!!!!!!!!!!!!
!
program rocsolver_cholqr_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: m = 4
  integer(c_int), parameter :: n = 3
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: ldw = 3
  integer(c_int), parameter :: strideA = 12
  integer(c_int), parameter :: strideW = 9
  integer(c_int), parameter :: batch = 2
  integer(c_int64_t), parameter :: m_8 = m
  integer(c_int64_t), parameter :: n_8 = n
  integer(c_int64_t), parameter :: lda_8 = lda
  integer(c_int64_t), parameter :: ldw_8 = ldw
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideW_8 = strideW
  integer(c_int64_t), parameter :: batch_8 = batch
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_cholqr_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    real(c_float), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_float), target :: hW(ldw,n,nbatch), hWo(ldw,n,nbatch)
    type(c_ptr), target :: pW(nbatch)
    type(c_ptr) :: hWp(nbatch), hWop(nbatch), dW, dWarr
    integer(c_size_t) :: Wbytes
    real(c_float), target :: hsigma(1,nbatch)
    type(c_ptr) :: dsigma
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: nr(nbatch)
    type(c_ptr) :: dNr
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, .false.)
    hA = real(Aref, c_float)
    hW = real((0.0_c_double, 0.0_c_double), c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Wbytes = int(ldw, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dW, Wbytes * nbatch))
    call mkptrs(pW, dWarr, Wbytes)
    hWo = hW
    do k = 1, nbatch
      hWp(k) = c_loc(hW(1,1,k))
      hWop(k) = c_loc(hWo(1,1,k))
    end do
    call hipCheck(hipMalloc(dsigma, int(1, c_size_t) * 4 * nbatch))
    hsigma = 0
    call hipCheck(hipMemcpy(dsigma, c_loc(hsigma(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dNr, 8_c_size_t * nbatch))

    ! rocsolver_scholqr
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_scholqr(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, dA, lda, &
         dW, ldw, dsigma, dNr))
    call get_ints(dNr, 1, .false., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_scholqr nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_scholqr")

    ! rocsolver_scholqr_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_scholqr_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, n_8, &
         dA, lda_8, dW, ldw_8, dsigma, dNr))
    call get_ints(dNr, 1, .true., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_scholqr_64 nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_scholqr_64")

    ! rocsolver_scholqr_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_scholqr_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, &
         dAarr, lda, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_scholqr_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_scholqr_batched")

    ! rocsolver_scholqr_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_scholqr_batched_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, &
         n_8, dAarr, lda_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_scholqr_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_scholqr_batched_64")

    ! rocsolver_scholqr_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_scholqr_strided_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, &
         m, n, dA, lda, strideA_8, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_scholqr_strided_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_scholqr_strided_batched")

    ! rocsolver_scholqr_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_scholqr_strided_batched_64(handle, rocsolver_cholqr_shift_none, &
         1_c_int, m_8, n_8, dA, lda_8, strideA_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_scholqr_strided_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_scholqr_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dW))
    call freeptrs(pW, dWarr)
    call hipCheck(hipFree(dsigma))
    call hipCheck(hipFree(dNr))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_double), target :: hW(ldw,n,nbatch), hWo(ldw,n,nbatch)
    type(c_ptr), target :: pW(nbatch)
    type(c_ptr) :: hWp(nbatch), hWop(nbatch), dW, dWarr
    integer(c_size_t) :: Wbytes
    real(c_double), target :: hsigma(1,nbatch)
    type(c_ptr) :: dsigma
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: nr(nbatch)
    type(c_ptr) :: dNr
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, .false.)
    hA = real(Aref, c_double)
    hW = real((0.0_c_double, 0.0_c_double), c_double)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Wbytes = int(ldw, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dW, Wbytes * nbatch))
    call mkptrs(pW, dWarr, Wbytes)
    hWo = hW
    do k = 1, nbatch
      hWp(k) = c_loc(hW(1,1,k))
      hWop(k) = c_loc(hWo(1,1,k))
    end do
    call hipCheck(hipMalloc(dsigma, int(1, c_size_t) * 8 * nbatch))
    hsigma = 0
    call hipCheck(hipMemcpy(dsigma, c_loc(hsigma(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dNr, 8_c_size_t * nbatch))

    ! rocsolver_dcholqr
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_dcholqr(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, dA, lda, &
         dW, ldw, dsigma, dNr))
    call get_ints(dNr, 1, .false., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_dcholqr nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_dcholqr")

    ! rocsolver_dcholqr_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_dcholqr_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, n_8, &
         dA, lda_8, dW, ldw_8, dsigma, dNr))
    call get_ints(dNr, 1, .true., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_dcholqr_64 nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_dcholqr_64")

    ! rocsolver_dcholqr_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_dcholqr_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, &
         dAarr, lda, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_dcholqr_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_dcholqr_batched")

    ! rocsolver_dcholqr_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_dcholqr_batched_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, &
         n_8, dAarr, lda_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_dcholqr_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_dcholqr_batched_64")

    ! rocsolver_dcholqr_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_dcholqr_strided_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, &
         m, n, dA, lda, strideA_8, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_dcholqr_strided_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_dcholqr_strided_batched")

    ! rocsolver_dcholqr_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_dcholqr_strided_batched_64(handle, rocsolver_cholqr_shift_none, &
         1_c_int, m_8, n_8, dA, lda_8, strideA_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_dcholqr_strided_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_dcholqr_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dW))
    call freeptrs(pW, dWarr)
    call hipCheck(hipFree(dsigma))
    call hipCheck(hipFree(dNr))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_float_complex), target :: hW(ldw,n,nbatch), hWo(ldw,n,nbatch)
    type(c_ptr), target :: pW(nbatch)
    type(c_ptr) :: hWp(nbatch), hWop(nbatch), dW, dWarr
    integer(c_size_t) :: Wbytes
    real(c_float), target :: hsigma(1,nbatch)
    type(c_ptr) :: dsigma
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: nr(nbatch)
    type(c_ptr) :: dNr
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, .true.)
    hA = cmplx(Aref, kind=c_float_complex)
    hW = cmplx((0.0_c_double, 0.0_c_double), kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Wbytes = int(ldw, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dW, Wbytes * nbatch))
    call mkptrs(pW, dWarr, Wbytes)
    hWo = hW
    do k = 1, nbatch
      hWp(k) = c_loc(hW(1,1,k))
      hWop(k) = c_loc(hWo(1,1,k))
    end do
    call hipCheck(hipMalloc(dsigma, int(1, c_size_t) * 4 * nbatch))
    hsigma = 0
    call hipCheck(hipMemcpy(dsigma, c_loc(hsigma(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dNr, 8_c_size_t * nbatch))

    ! rocsolver_ccholqr
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_ccholqr(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, dA, lda, &
         dW, ldw, dsigma, dNr))
    call get_ints(dNr, 1, .false., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_ccholqr nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_ccholqr")

    ! rocsolver_ccholqr_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_ccholqr_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, n_8, &
         dA, lda_8, dW, ldw_8, dsigma, dNr))
    call get_ints(dNr, 1, .true., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_ccholqr_64 nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_ccholqr_64")

    ! rocsolver_ccholqr_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_ccholqr_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, &
         dAarr, lda, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_ccholqr_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_ccholqr_batched")

    ! rocsolver_ccholqr_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_ccholqr_batched_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, &
         n_8, dAarr, lda_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_ccholqr_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_ccholqr_batched_64")

    ! rocsolver_ccholqr_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_ccholqr_strided_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, &
         m, n, dA, lda, strideA_8, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_ccholqr_strided_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_ccholqr_strided_batched")

    ! rocsolver_ccholqr_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_ccholqr_strided_batched_64(handle, rocsolver_cholqr_shift_none, &
         1_c_int, m_8, n_8, dA, lda_8, strideA_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_ccholqr_strided_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_ccholqr_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dW))
    call freeptrs(pW, dWarr)
    call hipCheck(hipFree(dsigma))
    call hipCheck(hipFree(dNr))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double_complex), target :: hW(ldw,n,nbatch), hWo(ldw,n,nbatch)
    type(c_ptr), target :: pW(nbatch)
    type(c_ptr) :: hWp(nbatch), hWop(nbatch), dW, dWarr
    integer(c_size_t) :: Wbytes
    real(c_double), target :: hsigma(1,nbatch)
    type(c_ptr) :: dsigma
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: nr(nbatch)
    type(c_ptr) :: dNr
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, .true.)
    hA = cmplx(Aref, kind=c_double_complex)
    hW = cmplx((0.0_c_double, 0.0_c_double), kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Wbytes = int(ldw, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dW, Wbytes * nbatch))
    call mkptrs(pW, dWarr, Wbytes)
    hWo = hW
    do k = 1, nbatch
      hWp(k) = c_loc(hW(1,1,k))
      hWop(k) = c_loc(hWo(1,1,k))
    end do
    call hipCheck(hipMalloc(dsigma, int(1, c_size_t) * 8 * nbatch))
    hsigma = 0
    call hipCheck(hipMemcpy(dsigma, c_loc(hsigma(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dNr, 8_c_size_t * nbatch))

    ! rocsolver_zcholqr
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_zcholqr(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, dA, lda, &
         dW, ldw, dsigma, dNr))
    call get_ints(dNr, 1, .false., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_zcholqr nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_zcholqr")

    ! rocsolver_zcholqr_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_zcholqr_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, n_8, &
         dA, lda_8, dW, ldw_8, dsigma, dNr))
    call get_ints(dNr, 1, .true., nr)
    if (any(nr(1:1) /= n)) then
      write(*,*) "FAILED! rocsolver_zcholqr_64 nr = ", nr(1:1)
      call exit(1)
    end if
    call down(0, hAop, dA, pA, Abytes)
    call down(0, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), 1, &
         tol, "rocsolver_zcholqr_64")

    ! rocsolver_zcholqr_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_zcholqr_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, m, n, &
         dAarr, lda, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_zcholqr_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_zcholqr_batched")

    ! rocsolver_zcholqr_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_zcholqr_batched_64(handle, rocsolver_cholqr_shift_none, 1_c_int, m_8, &
         n_8, dAarr, lda_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_zcholqr_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(1, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_zcholqr_batched_64")

    ! rocsolver_zcholqr_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_zcholqr_strided_batched(handle, rocsolver_cholqr_shift_none, 1_c_int, &
         m, n, dA, lda, strideA_8, dW, ldw, strideW_8, dsigma, dNr, batch))
    call get_ints(dNr, nbatch, .false., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_zcholqr_strided_batched nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_zcholqr_strided_batched")

    ! rocsolver_zcholqr_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hWp, dW, pW, Wbytes)
    call rocsolverCheck(rocsolver_zcholqr_strided_batched_64(handle, rocsolver_cholqr_shift_none, &
         1_c_int, m_8, n_8, dA, lda_8, strideA_8, dW, ldw_8, strideW_8, dsigma, dNr, batch_8))
    call get_ints(dNr, nbatch, .true., nr)
    if (any(nr(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_zcholqr_strided_batched_64 nr = ", nr(1:nbatch)
      call exit(1)
    end if
    call down(2, hAop, dA, pA, Abytes)
    call down(2, hWop, dW, pW, Wbytes)
    call check_hw(Aref, cmplx(hAo, kind=c_double), cmplx(hWo, kind=c_double), nbatch, &
         tol, "rocsolver_zcholqr_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dW))
    call freeptrs(pW, dWarr)
    call hipCheck(hipFree(dsigma))
    call hipCheck(hipFree(dNr))
  end subroutine run_z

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
      if (abs(got(i) - ref(i)) > tol * scale) then
        write(*,*) "FAILED! ", what, " entry ", i, " got ", got(i), " expected ", ref(i)
        call exit(1)
      end if
    end do
  end subroutine expect

  ! Entry 1 is the matrix below, entry 2 the same plus 2 on the diagonal.
  ! The complex precisions add an imaginary part.
  subroutine make_a(Aref, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch)
    logical, intent(in) :: cplx
    integer :: i
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:4,1:3,1) = reshape([ &
        2.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double, 3.0_c_double, &
        1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 4.0_c_double, 1.0_c_double &
        ], [4,3])
    if (cplx) then
      Aref(1:4,1:3,1) = Aref(1:4,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, &
          0.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double &
          ], [4,3])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, min(m, n)
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
  end subroutine make_a

  ! H has orthonormal columns and H * W = A, W the upper triangle of the output W
  subroutine check_hw(Aref, F, Fw, cnt, tol, what)
    complex(c_double), intent(in) :: Aref(lda,n,nbatch), F(lda,n,nbatch), Fw(ldw,n,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double) :: H(m,n), Wk(n,n), Id(n,n)
    integer :: j, k
    Id = (0.0_c_double, 0.0_c_double)
    do j = 1, n
      Id(j,j) = (1.0_c_double, 0.0_c_double)
    end do
    do k = 1, cnt
      H = F(1:m,1:n,k)
      Wk = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        Wk(1:j,j) = Fw(1:j,j,k)
      end do
      call expect(matmul(conjg(transpose(H)), H), Id, n*n, tol, what)
      call expect(matmul(H, Wk), Aref(1:m,1:n,k), m*n, tol, what)
    end do
  end subroutine check_hw

end program rocsolver_cholqr_test
