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
! rocSOLVER sytrs: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Each call solves A * X = B from given Bunch-Kaufman factors (uplo upper) with
! interchanges and, in entry 1, a 2x2 pivot block (a different ipiv per entry):
! A = U * D * U^T rebuilt on the host, complex symmetric for c and z, on two 3x3
! matrices (lda = 4), and is checked on the host against the known solution X
! (2 right-hand sides, ldb = 4).
! ipiv lives in device memory, int64 for the _64 routines.
! Before rocSOLVER 3.39 (ROCm 10.3), SYTRS2, which sytrs uses when
! nrhs >= ceil(n/2), applies the interchanges of ipiv in the wrong order and
! gives entry 2 a permuted solution (fixed by ROCm/rocm-libraries#11516): the
! test stops with 77 there, which CTest reports as skipped.
!!!!!!!!!!!!!!
!
program rocsolver_sytrs_variants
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
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: strideA = 12
  integer(c_int), parameter :: strideP = 3
  integer(c_int), parameter :: batch = 2
  integer(c_int), parameter :: nrhs = 2
  integer(c_int), parameter :: ldb = 4
  integer(c_int), parameter :: strideB = 8
  integer(c_int64_t), parameter :: n_8 = n
  integer(c_int64_t), parameter :: lda_8 = lda
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideP_8 = strideP
  integer(c_int64_t), parameter :: batch_8 = batch
  integer(c_int64_t), parameter :: nrhs_8 = nrhs
  integer(c_int64_t), parameter :: ldb_8 = ldb
  integer(c_int64_t), parameter :: strideB_8 = strideB
  ! ipiv of the two factors (LAPACK sytrf convention): entry 1 has a 1x1 block
  ! at 1 and a 2x2 block at 2:3 with rows 2 and 1 interchanged, entry 2 three
  ! 1x1 blocks with rows 3 and 2, then 2 and 1 interchanged
  integer(c_int64_t), parameter :: pivref(n*nbatch) = [1_c_int64_t, -1_c_int64_t, -1_c_int64_t, &
      1_c_int64_t, 1_c_int64_t, 2_c_int64_t]
  type(c_ptr) :: handle = c_null_ptr
  character(kind=c_char), target :: vbuf(128)
  integer :: vmajor, vminor

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sytrs_variants' (Fortran 2003 interfaces) - "

  call rocsolverCheck(rocsolver_get_version_string(c_loc(vbuf), int(size(vbuf), c_size_t)))
  call version_of(vbuf, vmajor, vminor)
  if (vmajor < 3 .or. (vmajor == 3 .and. vminor < 39)) then
     write(*,"(a,i0,a,i0,a)") "SKIPPED (rocSOLVER ", vmajor, ".", vminor, &
         " predates the SYTRS2 interchange fix of 3.39)"
     stop 77
  end if

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  ! Major and minor version from rocSOLVER's version string ("3.39.0.xxxx-...")
  subroutine version_of(b, major, minor)
    character(kind=c_char), intent(in) :: b(:)
    integer, intent(out) :: major, minor
    character(len=size(b)) :: v
    integer :: i, d1, d2
    v = " "
    do i = 1, size(b)
      if (b(i) == c_null_char) exit
      v(i:i) = b(i)
    end do
    d1 = index(v, ".")
    d2 = d1 + index(v(d1+1:), ".")
    read(v(1:d1-1), *) major
    read(v(d1+1:d2-1), *) minor
  end subroutine version_of

  subroutine run_s()
    real(c_float), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    real(c_float), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: X(n,nrhs), Bref(ldb,nrhs,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, Ao, .false.)
    hA = real(Aref, c_float)
    call make_x(X, .false.)
    Bref = (0.0_c_double, 0.0_c_double)
    do k = 1, nbatch
      Bref(1:n,:,k) = matmul(Ao(:,:,k), X)
    end do
    hB = real(Bref, c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 4
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))
    piv = pivref

    ! rocsolver_ssytrs_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * 1, .true., piv)
    call rocsolverCheck(rocsolver_ssytrs_64(handle, rocblas_fill_upper, n_8, nrhs_8, dA, lda_8, dIpiv, &
         dB, ldb_8))
    call down(0, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), 1, tol, "rocsolver_ssytrs_64")

    ! rocsolver_ssytrs_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_ssytrs_batched(handle, rocblas_fill_upper, n, nrhs, dAarr, lda, &
         dIpiv, strideP_8, dBarr, ldb, batch))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_ssytrs_batched")

    ! rocsolver_ssytrs_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_ssytrs_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, dAarr, &
         lda_8, dIpiv, strideP_8, dBarr, ldb_8, batch_8))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_ssytrs_batched_64")

    ! rocsolver_ssytrs_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_ssytrs_strided_batched(handle, rocblas_fill_upper, n, nrhs, dA, lda, &
         strideA_8, dIpiv, strideP_8, dB, ldb, strideB_8, batch))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_ssytrs_strided_batched")

    ! rocsolver_ssytrs_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_ssytrs_strided_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, &
         dA, lda_8, strideA_8, dIpiv, strideP_8, dB, ldb_8, strideB_8, batch_8))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_ssytrs_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dIpiv))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    real(c_double), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: X(n,nrhs), Bref(ldb,nrhs,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, Ao, .false.)
    hA = real(Aref, c_double)
    call make_x(X, .false.)
    Bref = (0.0_c_double, 0.0_c_double)
    do k = 1, nbatch
      Bref(1:n,:,k) = matmul(Ao(:,:,k), X)
    end do
    hB = real(Bref, c_double)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))
    piv = pivref

    ! rocsolver_dsytrs_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * 1, .true., piv)
    call rocsolverCheck(rocsolver_dsytrs_64(handle, rocblas_fill_upper, n_8, nrhs_8, dA, lda_8, dIpiv, &
         dB, ldb_8))
    call down(0, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), 1, tol, "rocsolver_dsytrs_64")

    ! rocsolver_dsytrs_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_dsytrs_batched(handle, rocblas_fill_upper, n, nrhs, dAarr, lda, &
         dIpiv, strideP_8, dBarr, ldb, batch))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_dsytrs_batched")

    ! rocsolver_dsytrs_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_dsytrs_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, dAarr, &
         lda_8, dIpiv, strideP_8, dBarr, ldb_8, batch_8))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_dsytrs_batched_64")

    ! rocsolver_dsytrs_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_dsytrs_strided_batched(handle, rocblas_fill_upper, n, nrhs, dA, lda, &
         strideA_8, dIpiv, strideP_8, dB, ldb, strideB_8, batch))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_dsytrs_strided_batched")

    ! rocsolver_dsytrs_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_dsytrs_strided_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, &
         dA, lda_8, strideA_8, dIpiv, strideP_8, dB, ldb_8, strideB_8, batch_8))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_dsytrs_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dIpiv))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    complex(c_float_complex), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: X(n,nrhs), Bref(ldb,nrhs,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, Ao, .true.)
    hA = cmplx(Aref, kind=c_float_complex)
    call make_x(X, .true.)
    Bref = (0.0_c_double, 0.0_c_double)
    do k = 1, nbatch
      Bref(1:n,:,k) = matmul(Ao(:,:,k), X)
    end do
    hB = cmplx(Bref, kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))
    piv = pivref

    ! rocsolver_csytrs_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * 1, .true., piv)
    call rocsolverCheck(rocsolver_csytrs_64(handle, rocblas_fill_upper, n_8, nrhs_8, dA, lda_8, dIpiv, &
         dB, ldb_8))
    call down(0, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), 1, tol, "rocsolver_csytrs_64")

    ! rocsolver_csytrs_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_csytrs_batched(handle, rocblas_fill_upper, n, nrhs, dAarr, lda, &
         dIpiv, strideP_8, dBarr, ldb, batch))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_csytrs_batched")

    ! rocsolver_csytrs_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_csytrs_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, dAarr, &
         lda_8, dIpiv, strideP_8, dBarr, ldb_8, batch_8))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_csytrs_batched_64")

    ! rocsolver_csytrs_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_csytrs_strided_batched(handle, rocblas_fill_upper, n, nrhs, dA, lda, &
         strideA_8, dIpiv, strideP_8, dB, ldb, strideB_8, batch))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_csytrs_strided_batched")

    ! rocsolver_csytrs_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_csytrs_strided_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, &
         dA, lda_8, strideA_8, dIpiv, strideP_8, dB, ldb_8, strideB_8, batch_8))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_csytrs_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dIpiv))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    complex(c_double_complex), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: X(n,nrhs), Bref(ldb,nrhs,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, Ao, .true.)
    hA = cmplx(Aref, kind=c_double_complex)
    call make_x(X, .true.)
    Bref = (0.0_c_double, 0.0_c_double)
    do k = 1, nbatch
      Bref(1:n,:,k) = matmul(Ao(:,:,k), X)
    end do
    hB = cmplx(Bref, kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 16
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))
    piv = pivref

    ! rocsolver_zsytrs_64
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * 1, .true., piv)
    call rocsolverCheck(rocsolver_zsytrs_64(handle, rocblas_fill_upper, n_8, nrhs_8, dA, lda_8, dIpiv, &
         dB, ldb_8))
    call down(0, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), 1, tol, "rocsolver_zsytrs_64")

    ! rocsolver_zsytrs_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_zsytrs_batched(handle, rocblas_fill_upper, n, nrhs, dAarr, lda, &
         dIpiv, strideP_8, dBarr, ldb, batch))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_zsytrs_batched")

    ! rocsolver_zsytrs_batched_64
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_zsytrs_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, dAarr, &
         lda_8, dIpiv, strideP_8, dBarr, ldb_8, batch_8))
    call down(1, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_zsytrs_batched_64")

    ! rocsolver_zsytrs_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call rocsolverCheck(rocsolver_zsytrs_strided_batched(handle, rocblas_fill_upper, n, nrhs, dA, lda, &
         strideA_8, dIpiv, strideP_8, dB, ldb, strideB_8, batch))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_zsytrs_strided_batched")

    ! rocsolver_zsytrs_strided_batched_64
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call put_ints(dIpiv, n * nbatch, .true., piv)
    call rocsolverCheck(rocsolver_zsytrs_strided_batched_64(handle, rocblas_fill_upper, n_8, nrhs_8, &
         dA, lda_8, strideA_8, dIpiv, strideP_8, dB, ldb_8, strideB_8, batch_8))
    call down(2, hBop, dB, pB, Bbytes)
    call check_x(X, cmplx(hBo, kind=c_double), nbatch, tol, "rocsolver_zsytrs_strided_batched_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dIpiv))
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
      if (.not. (abs(got(i) - ref(i)) <= tol * scale)) then
        write(*,*) "FAILED! ", what, " entry ", i, " got ", got(i), " expected ", ref(i)
        call exit(1)
      end if
    end do
  end subroutine expect

  ! Aref holds the Bunch-Kaufman factors (uplo upper) that go with pivref, the
  ! complex precisions add an imaginary part. Ao is the matrix A they stand for,
  ! A = U * D * U^T rebuilt with the pivots.
  subroutine make_a(Aref, Ao, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    logical, intent(in) :: cplx
    logical :: ok
    integer :: k
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        2.0_c_double, 0.0_c_double, 0.0_c_double, 0.5_c_double, 1.0_c_double, 0.0_c_double, &
        -1.0_c_double, 3.0_c_double, -2.0_c_double &
        ], [3,3])
    Aref(1:3,1:3,2) = reshape([ &
        3.0_c_double, 0.0_c_double, 0.0_c_double, -0.5_c_double, -2.0_c_double, 0.0_c_double, &
        1.0_c_double, 0.25_c_double, 4.0_c_double &
        ], [3,3])
    if (cplx) then
      do k = 1, nbatch
        Aref(1:3,1:3,k) = Aref(1:3,1:3,k) + (0.0_c_double, 1.0_c_double) * reshape([ &
            0.5_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 0.5_c_double, 0.0_c_double, &
            0.0_c_double, -1.0_c_double, 1.0_c_double &
            ], [3,3])
      end do
    end if
    do k = 1, nbatch
      call rebuild(Aref(1:n,1:n,k), pivref(n*(k-1)+1:n*k), Ao(:,:,k), ok)
    end do
  end subroutine make_a

  ! A = U * D * U^T rebuilt on the host from a Bunch-Kaufman factor F (uplo upper)
  ! and its ipiv, LAPACK sytrf convention (1-based): going from k = n down,
  ! ipiv(k) > 0 is a 1x1 block with rows k and ipiv(k) interchanged, and
  ! ipiv(k-1) = ipiv(k) < 0 a 2x2 block (k-1:k) with rows k-1 and -ipiv(k)
  ! interchanged. U = P(n) * U(n) * ... * P(k) * U(k) * ..., U(k) the identity
  ! with F(1:k-s,k-s+1:k) above the block. ok is false for an invalid ipiv.
  subroutine rebuild(F, piv, A, ok)
    complex(c_double), intent(in) :: F(n,n)
    integer(c_int64_t), intent(in) :: piv(n)
    complex(c_double), intent(out) :: A(n,n)
    logical, intent(out) :: ok
    complex(c_double) :: Uk(n,n), tmp(n)
    integer :: kb(n), ks(n), kp(n), nb, k, s, b, i, p
    ok = .false.
    A = (0.0_c_double, 0.0_c_double)
    nb = 0
    k = n
    do while (k >= 1)
      nb = nb + 1
      kb(nb) = k
      if (piv(k) > 0) then
        if (piv(k) > k) return
        ks(nb) = 1
        kp(nb) = int(piv(k))
      else
        if (k < 2 .or. piv(k) == 0 .or. piv(k-1) /= piv(k) .or. -piv(k) > k - 1) return
        ks(nb) = 2
        kp(nb) = int(-piv(k))
      end if
      k = k - ks(nb)
    end do
    do b = 1, nb
      k = kb(b)
      s = ks(b)
      A(k-s+1:k,k-s+1:k) = F(k-s+1:k,k-s+1:k)
      A(k,k-s+1) = F(k-s+1,k)
    end do
    do b = nb, 1, -1
      k = kb(b)
      s = ks(b)
      Uk = (0.0_c_double, 0.0_c_double)
      do i = 1, n
        Uk(i,i) = (1.0_c_double, 0.0_c_double)
      end do
      Uk(1:k-s,k-s+1:k) = F(1:k-s,k-s+1:k)
      A = matmul(matmul(Uk, A), transpose(Uk))
      i = k - s + 1
      p = kp(b)
      if (p /= i) then
        tmp = A(i,:)
        A(i,:) = A(p,:)
        A(p,:) = tmp
        tmp = A(:,i)
        A(:,i) = A(:,p)
        A(:,p) = tmp
      end if
    end do
    ok = .true.
  end subroutine rebuild

  subroutine make_x(X, cplx)
    complex(c_double), intent(out) :: X(n,nrhs)
    logical, intent(in) :: cplx
    X(1:3,1:2) = reshape([ &
        1.0_c_double, -1.0_c_double, 2.0_c_double, 2.0_c_double, 0.0_c_double, 1.0_c_double &
        ], [3,2])
    if (cplx) then
      X(1:3,1:2) = X(1:3,1:2) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double &
          ], [3,2])
    end if
  end subroutine make_x

  ! The solution of every entry must be X
  subroutine check_x(X, F, cnt, tol, what)
    complex(c_double), intent(in) :: X(n,nrhs), F(ldb,nrhs,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    integer :: k
    do k = 1, cnt
      call expect(F(1:n,:,k), X, n*nrhs, tol, what)
    end do
  end subroutine check_x

end program rocsolver_sytrs_variants
