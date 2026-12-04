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
! rocSOLVER geblttrf_npvt and geblttrs_npvt: every precision and variant (plain,
! batched, strided_batched and interleaved_batched with unit increments) of the
! block tridiagonal LU factorization without pivoting, each followed by the solve
! of the same variant on the factors it returned. M = [[B1, C1], [A1, B2]] with 2x2
! blocks (two batch entries), and the solution of M * x = M * xs must be xs. info
! lives in device memory.
!!!!!!!!!!!!!!
!
program rocsolver_geblttrf_npvt_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: nb = 2
  integer(c_int), parameter :: nblocks = 2
  integer(c_int), parameter :: nrhs = 1
  integer(c_int), parameter :: lda = 2
  integer(c_int), parameter :: ldb = 2
  integer(c_int), parameter :: ldc = 2
  integer(c_int), parameter :: ldx = 2
  integer(c_int), parameter :: nca = 2
  integer(c_int), parameter :: ncb = 4
  integer(c_int), parameter :: strideA = 4
  integer(c_int), parameter :: strideB = 8
  integer(c_int), parameter :: strideC = 4
  integer(c_int), parameter :: strideX = 4
  integer(c_int), parameter :: inc = 1
  integer(c_int), parameter :: batch = 2
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideB_8 = strideB
  integer(c_int64_t), parameter :: strideC_8 = strideC
  integer(c_int64_t), parameter :: strideX_8 = strideX
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_geblttrf_npvt_test' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: hA(lda,nca,nbatch), hAo(lda,nca,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_float), target :: hB(ldb,ncb,nbatch), hBo(ldb,ncb,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    real(c_float), target :: hC(ldc,nca,nbatch), hCo(ldc,nca,nbatch)
    type(c_ptr), target :: pC(nbatch)
    type(c_ptr) :: hCp(nbatch), hCop(nbatch), dC, dCarr
    integer(c_size_t) :: Cbytes
    real(c_float), target :: hX(ldx,nblocks,nbatch), hXo(ldx,nblocks,nbatch)
    type(c_ptr), target :: pX(nbatch)
    type(c_ptr) :: hXp(nbatch), hXop(nbatch), dX, dXarr
    integer(c_size_t) :: Xbytes
    complex(c_double) :: Ar(lda,nca,nbatch), Br(ldb,ncb,nbatch), Cr(ldc,nca,nbatch)
    complex(c_double) :: M(4,4), xs(4), Xr(ldx,nblocks,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_blocks(Ar, Br, Cr, xs, .false.)
    ! M = [[B1, C1], [A1, B2]], right-hand side M * xs, block i of X in column i
    do k = 1, nbatch
      M = (0.0_c_double, 0.0_c_double)
      M(1:2,1:2) = Br(:,1:2,k)
      M(3:4,3:4) = Br(:,3:4,k)
      M(3:4,1:2) = Ar(:,1:2,k)
      M(1:2,3:4) = Cr(:,1:2,k)
      Xr(:,:,k) = reshape(matmul(M, xs), [ldx, nblocks])
    end do
    hA = real(Ar, c_float)
    hB = real(Br, c_float)
    hC = real(Cr, c_float)
    hX = real(Xr, c_float)
    Abytes = int(lda, c_size_t) * int(nca, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(ncb, c_size_t) * 4
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    Cbytes = int(ldc, c_size_t) * int(nca, c_size_t) * 4
    call hipCheck(hipMalloc(dC, Cbytes * nbatch))
    call mkptrs(pC, dCarr, Cbytes)
    hCo = hC
    do k = 1, nbatch
      hCp(k) = c_loc(hC(1,1,k))
      hCop(k) = c_loc(hCo(1,1,k))
    end do
    Xbytes = int(ldx, c_size_t) * int(nblocks, c_size_t) * 4
    call hipCheck(hipMalloc(dX, Xbytes * nbatch))
    call mkptrs(pX, dXarr, Xbytes)
    hXo = hX
    do k = 1, nbatch
      hXp(k) = c_loc(hX(1,1,k))
      hXop(k) = c_loc(hXo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_sgeblttrf_npvt + rocsolver_sgeblttrs_npvt
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call up(0, hCp, dC, pC, Cbytes)
    call up(0, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_sgeblttrf_npvt(handle, nb, nblocks, dA, lda, dB, ldb, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_sgeblttrf_npvt")
    call rocsolverCheck(rocsolver_sgeblttrs_npvt(handle, nb, nblocks, nrhs, dA, lda, dB, ldb, dC, ldc, &
         dX, ldx))
    call down(0, hXop, dX, pX, Xbytes)
    do k = 1, 1
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_sgeblttrs_npvt")
    end do

    ! rocsolver_sgeblttrf_npvt_batched + rocsolver_sgeblttrs_npvt_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call up(1, hCp, dC, pC, Cbytes)
    call up(1, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_sgeblttrf_npvt_batched(handle, nb, nblocks, dAarr, lda, dBarr, ldb, &
         dCarr, ldc, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgeblttrf_npvt_batched")
    call rocsolverCheck(rocsolver_sgeblttrs_npvt_batched(handle, nb, nblocks, nrhs, dAarr, lda, dBarr, &
         ldb, dCarr, ldc, dXarr, ldx, batch))
    call down(1, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_sgeblttrs_npvt_batched")
    end do

    ! rocsolver_sgeblttrf_npvt_strided_batched + rocsolver_sgeblttrs_npvt_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_sgeblttrf_npvt_strided_batched(handle, nb, nblocks, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgeblttrf_npvt_strided_batched")
    call rocsolverCheck(rocsolver_sgeblttrs_npvt_strided_batched(handle, nb, nblocks, nrhs, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dX, ldx, strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_sgeblttrs_npvt_strided_batched")
    end do

    ! rocsolver_sgeblttrf_npvt_interleaved_batched + rocsolver_sgeblttrs_npvt_interleaved_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_sgeblttrf_npvt_interleaved_batched(handle, nb, nblocks, dA, inc, lda, &
         strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgeblttrf_npvt_interleaved_batched")
    call rocsolverCheck(rocsolver_sgeblttrs_npvt_interleaved_batched(handle, nb, nblocks, nrhs, dA, &
         inc, lda, strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dX, inc, ldx, &
         strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_sgeblttrs_npvt_interleaved_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dC))
    call freeptrs(pC, dCarr)
    call hipCheck(hipFree(dX))
    call freeptrs(pX, dXarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,nca,nbatch), hAo(lda,nca,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_double), target :: hB(ldb,ncb,nbatch), hBo(ldb,ncb,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    real(c_double), target :: hC(ldc,nca,nbatch), hCo(ldc,nca,nbatch)
    type(c_ptr), target :: pC(nbatch)
    type(c_ptr) :: hCp(nbatch), hCop(nbatch), dC, dCarr
    integer(c_size_t) :: Cbytes
    real(c_double), target :: hX(ldx,nblocks,nbatch), hXo(ldx,nblocks,nbatch)
    type(c_ptr), target :: pX(nbatch)
    type(c_ptr) :: hXp(nbatch), hXop(nbatch), dX, dXarr
    integer(c_size_t) :: Xbytes
    complex(c_double) :: Ar(lda,nca,nbatch), Br(ldb,ncb,nbatch), Cr(ldc,nca,nbatch)
    complex(c_double) :: M(4,4), xs(4), Xr(ldx,nblocks,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_blocks(Ar, Br, Cr, xs, .false.)
    ! M = [[B1, C1], [A1, B2]], right-hand side M * xs, block i of X in column i
    do k = 1, nbatch
      M = (0.0_c_double, 0.0_c_double)
      M(1:2,1:2) = Br(:,1:2,k)
      M(3:4,3:4) = Br(:,3:4,k)
      M(3:4,1:2) = Ar(:,1:2,k)
      M(1:2,3:4) = Cr(:,1:2,k)
      Xr(:,:,k) = reshape(matmul(M, xs), [ldx, nblocks])
    end do
    hA = real(Ar, c_double)
    hB = real(Br, c_double)
    hC = real(Cr, c_double)
    hX = real(Xr, c_double)
    Abytes = int(lda, c_size_t) * int(nca, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(ncb, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    Cbytes = int(ldc, c_size_t) * int(nca, c_size_t) * 8
    call hipCheck(hipMalloc(dC, Cbytes * nbatch))
    call mkptrs(pC, dCarr, Cbytes)
    hCo = hC
    do k = 1, nbatch
      hCp(k) = c_loc(hC(1,1,k))
      hCop(k) = c_loc(hCo(1,1,k))
    end do
    Xbytes = int(ldx, c_size_t) * int(nblocks, c_size_t) * 8
    call hipCheck(hipMalloc(dX, Xbytes * nbatch))
    call mkptrs(pX, dXarr, Xbytes)
    hXo = hX
    do k = 1, nbatch
      hXp(k) = c_loc(hX(1,1,k))
      hXop(k) = c_loc(hXo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_dgeblttrf_npvt + rocsolver_dgeblttrs_npvt
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call up(0, hCp, dC, pC, Cbytes)
    call up(0, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_dgeblttrf_npvt(handle, nb, nblocks, dA, lda, dB, ldb, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_dgeblttrf_npvt")
    call rocsolverCheck(rocsolver_dgeblttrs_npvt(handle, nb, nblocks, nrhs, dA, lda, dB, ldb, dC, ldc, &
         dX, ldx))
    call down(0, hXop, dX, pX, Xbytes)
    do k = 1, 1
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_dgeblttrs_npvt")
    end do

    ! rocsolver_dgeblttrf_npvt_batched + rocsolver_dgeblttrs_npvt_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call up(1, hCp, dC, pC, Cbytes)
    call up(1, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_dgeblttrf_npvt_batched(handle, nb, nblocks, dAarr, lda, dBarr, ldb, &
         dCarr, ldc, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgeblttrf_npvt_batched")
    call rocsolverCheck(rocsolver_dgeblttrs_npvt_batched(handle, nb, nblocks, nrhs, dAarr, lda, dBarr, &
         ldb, dCarr, ldc, dXarr, ldx, batch))
    call down(1, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_dgeblttrs_npvt_batched")
    end do

    ! rocsolver_dgeblttrf_npvt_strided_batched + rocsolver_dgeblttrs_npvt_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_dgeblttrf_npvt_strided_batched(handle, nb, nblocks, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgeblttrf_npvt_strided_batched")
    call rocsolverCheck(rocsolver_dgeblttrs_npvt_strided_batched(handle, nb, nblocks, nrhs, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dX, ldx, strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_dgeblttrs_npvt_strided_batched")
    end do

    ! rocsolver_dgeblttrf_npvt_interleaved_batched + rocsolver_dgeblttrs_npvt_interleaved_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_dgeblttrf_npvt_interleaved_batched(handle, nb, nblocks, dA, inc, lda, &
         strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgeblttrf_npvt_interleaved_batched")
    call rocsolverCheck(rocsolver_dgeblttrs_npvt_interleaved_batched(handle, nb, nblocks, nrhs, dA, &
         inc, lda, strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dX, inc, ldx, &
         strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_dgeblttrs_npvt_interleaved_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dC))
    call freeptrs(pC, dCarr)
    call hipCheck(hipFree(dX))
    call freeptrs(pX, dXarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,nca,nbatch), hAo(lda,nca,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_float_complex), target :: hB(ldb,ncb,nbatch), hBo(ldb,ncb,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_float_complex), target :: hC(ldc,nca,nbatch), hCo(ldc,nca,nbatch)
    type(c_ptr), target :: pC(nbatch)
    type(c_ptr) :: hCp(nbatch), hCop(nbatch), dC, dCarr
    integer(c_size_t) :: Cbytes
    complex(c_float_complex), target :: hX(ldx,nblocks,nbatch), hXo(ldx,nblocks,nbatch)
    type(c_ptr), target :: pX(nbatch)
    type(c_ptr) :: hXp(nbatch), hXop(nbatch), dX, dXarr
    integer(c_size_t) :: Xbytes
    complex(c_double) :: Ar(lda,nca,nbatch), Br(ldb,ncb,nbatch), Cr(ldc,nca,nbatch)
    complex(c_double) :: M(4,4), xs(4), Xr(ldx,nblocks,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_blocks(Ar, Br, Cr, xs, .true.)
    ! M = [[B1, C1], [A1, B2]], right-hand side M * xs, block i of X in column i
    do k = 1, nbatch
      M = (0.0_c_double, 0.0_c_double)
      M(1:2,1:2) = Br(:,1:2,k)
      M(3:4,3:4) = Br(:,3:4,k)
      M(3:4,1:2) = Ar(:,1:2,k)
      M(1:2,3:4) = Cr(:,1:2,k)
      Xr(:,:,k) = reshape(matmul(M, xs), [ldx, nblocks])
    end do
    hA = cmplx(Ar, kind=c_float_complex)
    hB = cmplx(Br, kind=c_float_complex)
    hC = cmplx(Cr, kind=c_float_complex)
    hX = cmplx(Xr, kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(nca, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(ncb, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    Cbytes = int(ldc, c_size_t) * int(nca, c_size_t) * 8
    call hipCheck(hipMalloc(dC, Cbytes * nbatch))
    call mkptrs(pC, dCarr, Cbytes)
    hCo = hC
    do k = 1, nbatch
      hCp(k) = c_loc(hC(1,1,k))
      hCop(k) = c_loc(hCo(1,1,k))
    end do
    Xbytes = int(ldx, c_size_t) * int(nblocks, c_size_t) * 8
    call hipCheck(hipMalloc(dX, Xbytes * nbatch))
    call mkptrs(pX, dXarr, Xbytes)
    hXo = hX
    do k = 1, nbatch
      hXp(k) = c_loc(hX(1,1,k))
      hXop(k) = c_loc(hXo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_cgeblttrf_npvt + rocsolver_cgeblttrs_npvt
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call up(0, hCp, dC, pC, Cbytes)
    call up(0, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_cgeblttrf_npvt(handle, nb, nblocks, dA, lda, dB, ldb, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_cgeblttrf_npvt")
    call rocsolverCheck(rocsolver_cgeblttrs_npvt(handle, nb, nblocks, nrhs, dA, lda, dB, ldb, dC, ldc, &
         dX, ldx))
    call down(0, hXop, dX, pX, Xbytes)
    do k = 1, 1
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_cgeblttrs_npvt")
    end do

    ! rocsolver_cgeblttrf_npvt_batched + rocsolver_cgeblttrs_npvt_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call up(1, hCp, dC, pC, Cbytes)
    call up(1, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_cgeblttrf_npvt_batched(handle, nb, nblocks, dAarr, lda, dBarr, ldb, &
         dCarr, ldc, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgeblttrf_npvt_batched")
    call rocsolverCheck(rocsolver_cgeblttrs_npvt_batched(handle, nb, nblocks, nrhs, dAarr, lda, dBarr, &
         ldb, dCarr, ldc, dXarr, ldx, batch))
    call down(1, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_cgeblttrs_npvt_batched")
    end do

    ! rocsolver_cgeblttrf_npvt_strided_batched + rocsolver_cgeblttrs_npvt_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_cgeblttrf_npvt_strided_batched(handle, nb, nblocks, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgeblttrf_npvt_strided_batched")
    call rocsolverCheck(rocsolver_cgeblttrs_npvt_strided_batched(handle, nb, nblocks, nrhs, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dX, ldx, strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_cgeblttrs_npvt_strided_batched")
    end do

    ! rocsolver_cgeblttrf_npvt_interleaved_batched + rocsolver_cgeblttrs_npvt_interleaved_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_cgeblttrf_npvt_interleaved_batched(handle, nb, nblocks, dA, inc, lda, &
         strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgeblttrf_npvt_interleaved_batched")
    call rocsolverCheck(rocsolver_cgeblttrs_npvt_interleaved_batched(handle, nb, nblocks, nrhs, dA, &
         inc, lda, strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dX, inc, ldx, &
         strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_cgeblttrs_npvt_interleaved_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dC))
    call freeptrs(pC, dCarr)
    call hipCheck(hipFree(dX))
    call freeptrs(pX, dXarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,nca,nbatch), hAo(lda,nca,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double_complex), target :: hB(ldb,ncb,nbatch), hBo(ldb,ncb,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double_complex), target :: hC(ldc,nca,nbatch), hCo(ldc,nca,nbatch)
    type(c_ptr), target :: pC(nbatch)
    type(c_ptr) :: hCp(nbatch), hCop(nbatch), dC, dCarr
    integer(c_size_t) :: Cbytes
    complex(c_double_complex), target :: hX(ldx,nblocks,nbatch), hXo(ldx,nblocks,nbatch)
    type(c_ptr), target :: pX(nbatch)
    type(c_ptr) :: hXp(nbatch), hXop(nbatch), dX, dXarr
    integer(c_size_t) :: Xbytes
    complex(c_double) :: Ar(lda,nca,nbatch), Br(ldb,ncb,nbatch), Cr(ldc,nca,nbatch)
    complex(c_double) :: M(4,4), xs(4), Xr(ldx,nblocks,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_blocks(Ar, Br, Cr, xs, .true.)
    ! M = [[B1, C1], [A1, B2]], right-hand side M * xs, block i of X in column i
    do k = 1, nbatch
      M = (0.0_c_double, 0.0_c_double)
      M(1:2,1:2) = Br(:,1:2,k)
      M(3:4,3:4) = Br(:,3:4,k)
      M(3:4,1:2) = Ar(:,1:2,k)
      M(1:2,3:4) = Cr(:,1:2,k)
      Xr(:,:,k) = reshape(matmul(M, xs), [ldx, nblocks])
    end do
    hA = cmplx(Ar, kind=c_double_complex)
    hB = cmplx(Br, kind=c_double_complex)
    hC = cmplx(Cr, kind=c_double_complex)
    hX = cmplx(Xr, kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(nca, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    Bbytes = int(ldb, c_size_t) * int(ncb, c_size_t) * 16
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    Cbytes = int(ldc, c_size_t) * int(nca, c_size_t) * 16
    call hipCheck(hipMalloc(dC, Cbytes * nbatch))
    call mkptrs(pC, dCarr, Cbytes)
    hCo = hC
    do k = 1, nbatch
      hCp(k) = c_loc(hC(1,1,k))
      hCop(k) = c_loc(hCo(1,1,k))
    end do
    Xbytes = int(ldx, c_size_t) * int(nblocks, c_size_t) * 16
    call hipCheck(hipMalloc(dX, Xbytes * nbatch))
    call mkptrs(pX, dXarr, Xbytes)
    hXo = hX
    do k = 1, nbatch
      hXp(k) = c_loc(hX(1,1,k))
      hXop(k) = c_loc(hXo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_zgeblttrf_npvt + rocsolver_zgeblttrs_npvt
    call up(0, hAp, dA, pA, Abytes)
    call up(0, hBp, dB, pB, Bbytes)
    call up(0, hCp, dC, pC, Cbytes)
    call up(0, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_zgeblttrf_npvt(handle, nb, nblocks, dA, lda, dB, ldb, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zgeblttrf_npvt")
    call rocsolverCheck(rocsolver_zgeblttrs_npvt(handle, nb, nblocks, nrhs, dA, lda, dB, ldb, dC, ldc, &
         dX, ldx))
    call down(0, hXop, dX, pX, Xbytes)
    do k = 1, 1
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_zgeblttrs_npvt")
    end do

    ! rocsolver_zgeblttrf_npvt_batched + rocsolver_zgeblttrs_npvt_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call up(1, hCp, dC, pC, Cbytes)
    call up(1, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_zgeblttrf_npvt_batched(handle, nb, nblocks, dAarr, lda, dBarr, ldb, &
         dCarr, ldc, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgeblttrf_npvt_batched")
    call rocsolverCheck(rocsolver_zgeblttrs_npvt_batched(handle, nb, nblocks, nrhs, dAarr, lda, dBarr, &
         ldb, dCarr, ldc, dXarr, ldx, batch))
    call down(1, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_zgeblttrs_npvt_batched")
    end do

    ! rocsolver_zgeblttrf_npvt_strided_batched + rocsolver_zgeblttrs_npvt_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_zgeblttrf_npvt_strided_batched(handle, nb, nblocks, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgeblttrf_npvt_strided_batched")
    call rocsolverCheck(rocsolver_zgeblttrs_npvt_strided_batched(handle, nb, nblocks, nrhs, dA, lda, &
         strideA_8, dB, ldb, strideB_8, dC, ldc, strideC_8, dX, ldx, strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_zgeblttrs_npvt_strided_batched")
    end do

    ! rocsolver_zgeblttrf_npvt_interleaved_batched + rocsolver_zgeblttrs_npvt_interleaved_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call up(2, hCp, dC, pC, Cbytes)
    call up(2, hXp, dX, pX, Xbytes)
    call rocsolverCheck(rocsolver_zgeblttrf_npvt_interleaved_batched(handle, nb, nblocks, dA, inc, lda, &
         strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgeblttrf_npvt_interleaved_batched")
    call rocsolverCheck(rocsolver_zgeblttrs_npvt_interleaved_batched(handle, nb, nblocks, nrhs, dA, &
         inc, lda, strideA_8, dB, inc, ldb, strideB_8, dC, inc, ldc, strideC_8, dX, inc, ldx, &
         strideX_8, batch))
    call down(2, hXop, dX, pX, Xbytes)
    do k = 1, nbatch
      call expect(cmplx(hXo(:,:,k), kind=c_double), xs, 4, tol, "rocsolver_zgeblttrs_npvt_interleaved_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dC))
    call freeptrs(pC, dCarr)
    call hipCheck(hipFree(dX))
    call freeptrs(pX, dXarr)
    call hipCheck(hipFree(dInfo))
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

  ! Blocks of the 4x4 block tridiagonal matrix M = [[B1, C1], [A1, B2]] (nb = 2,
  ! nblocks = 2) and its solution xs. Entry 2 adds 2 to the diagonal of B. The
  ! complex precisions add an imaginary part to B and xs.
  subroutine make_blocks(Ar, Br, Cr, xs, cplx)
    complex(c_double), intent(out) :: Ar(lda,nca,nbatch), Br(ldb,ncb,nbatch), Cr(ldc,nca,nbatch), xs(4)
    logical, intent(in) :: cplx
    integer :: i
    Ar(:,:,1) = reshape([(1.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
                         (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double)], [2,2])
    Cr(:,:,1) = reshape([(1.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), &
                         (2.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double)], [2,2])
    Br(:,:,1) = reshape([(4.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
                         (1.0_c_double, 0.0_c_double), (5.0_c_double, 0.0_c_double), &
                         (6.0_c_double, 0.0_c_double), (2.0_c_double, 0.0_c_double), &
                         (1.0_c_double, 0.0_c_double), (4.0_c_double, 0.0_c_double)], [2,4])
    xs = [(1.0_c_double, 0.0_c_double), (2.0_c_double, 0.0_c_double), (-1.0_c_double, 0.0_c_double), &
          (1.0_c_double, 0.0_c_double)]
    if (cplx) then
      Br(1,1,1) = Br(1,1,1) + (0.0_c_double, 1.0_c_double)
      Br(2,4,1) = Br(2,4,1) + (0.0_c_double, -1.0_c_double)
      Br(1,2,1) = Br(1,2,1) + (0.0_c_double, 1.0_c_double)
      xs = xs + [(0.0_c_double, 1.0_c_double), (0.0_c_double, 0.0_c_double), (0.0_c_double, 2.0_c_double), &
                 (0.0_c_double, -1.0_c_double)]
    end if
    Ar(:,:,2) = Ar(:,:,1)
    Cr(:,:,2) = Cr(:,:,1)
    Br(:,:,2) = Br(:,:,1)
    do i = 1, nb
      Br(i,i,2) = Br(i,i,2) + 2.0_c_double
      Br(i,nb+i,2) = Br(i,nb+i,2) + 2.0_c_double
    end do
  end subroutine make_blocks

end program rocsolver_geblttrf_npvt_test
