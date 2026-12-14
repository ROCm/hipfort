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
! rocSOLVER larft: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Triangular factor T of a block of k = 3 Householder reflectors of order 4
! (forward, column-wise, ldv = 4, ldt = 3). The upper triangle of T is checked
! against the recurrence T(i,i) = tau(i),
! T(1:i-1,i) = -tau(i) * T(1:i-1,1:i-1) * V(:,1:i-1)^H * V(:,i) evaluated on the host.
!!!!!!!!!!!!!!
!
program rocsolver_larft_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: nv = 4
  integer(c_int), parameter :: kr = 3
  integer(c_int), parameter :: ldv = 4
  integer(c_int), parameter :: ldt = 3
  integer(c_int), parameter :: batch = 2
  integer(c_int64_t), parameter :: nv_8 = nv
  integer(c_int64_t), parameter :: kr_8 = kr
  integer(c_int64_t), parameter :: ldv_8 = ldv
  integer(c_int64_t), parameter :: ldt_8 = ldt
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_larft_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: hV(ldv,kr,nbatch), hVo(ldv,kr,nbatch)
    type(c_ptr), target :: pV(nbatch)
    type(c_ptr) :: hVp(nbatch), hVop(nbatch), dV, dVarr
    integer(c_size_t) :: Vbytes
    real(c_float), target :: hT(ldt,kr,nbatch), hTo(ldt,kr,nbatch)
    type(c_ptr), target :: pT(nbatch)
    type(c_ptr) :: hTp(nbatch), hTop(nbatch), dT, dTarr
    integer(c_size_t) :: Tbytes
    real(c_float), target :: htau(kr,nbatch)
    type(c_ptr) :: dtau
    complex(c_double) :: Vr(nv,kr), taur(kr), Tr(kr,kr), w(kr), got(kr,kr)
    integer :: i, j
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    Vr = reshape([ &
        (1.0_c_double, 0.0_c_double), (0.3_c_double, 0.1_c_double), (0.2_c_double, 0.0_c_double), &
        (0.1_c_double, -0.2_c_double), &
        (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (0.4_c_double, 0.3_c_double), &
        (0.2_c_double, 0.0_c_double), &
        (0.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
        (0.5_c_double, -0.1_c_double)], [nv,kr])
    taur = [(1.5_c_double, 0.2_c_double), (1.2_c_double, -0.3_c_double), (1.8_c_double, 0.1_c_double)]
    Vr = cmplx(real(Vr), 0.0_c_double, kind=c_double)
    taur = cmplx(real(taur), 0.0_c_double, kind=c_double)
    ! T upper triangular: T(i,i) = tau(i),
    ! T(1:i-1,i) = -tau(i) * T(1:i-1,1:i-1) * V(:,1:i-1)^H * V(:,i)
    Tr = (0.0_c_double, 0.0_c_double)
    do i = 1, kr
      Tr(i,i) = taur(i)
      if (i > 1) then
        w(1:i-1) = matmul(conjg(transpose(Vr(:,1:i-1))), Vr(:,i))
        Tr(1:i-1,i) = -taur(i) * matmul(Tr(1:i-1,1:i-1), w(1:i-1))
      end if
    end do
    do k = 1, nbatch
      hV(:,:,k) = real(Vr, c_float)
      htau(:,k) = real(taur, c_float)
    end do
    hT = real((0.0_c_double, 0.0_c_double), c_float)
    Vbytes = int(ldv, c_size_t) * int(kr, c_size_t) * 4
    call hipCheck(hipMalloc(dV, Vbytes * nbatch))
    call mkptrs(pV, dVarr, Vbytes)
    hVo = hV
    do k = 1, nbatch
      hVp(k) = c_loc(hV(1,1,k))
      hVop(k) = c_loc(hVo(1,1,k))
    end do
    Tbytes = int(ldt, c_size_t) * int(kr, c_size_t) * 4
    call hipCheck(hipMalloc(dT, Tbytes * nbatch))
    call mkptrs(pT, dTarr, Tbytes)
    hTo = hT
    do k = 1, nbatch
      hTp(k) = c_loc(hT(1,1,k))
      hTop(k) = c_loc(hTo(1,1,k))
    end do
    call hipCheck(hipMalloc(dtau, int(kr, c_size_t) * 4 * nbatch))
    call hipCheck(hipMemcpy(dtau, c_loc(htau(1,1)), int(kr, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_slarft
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_slarft(handle, rocblas_forward_direction, rocblas_column_wise, nv, &
         kr, dV, ldv, dtau, dT, ldt))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_slarft")

    ! rocsolver_slarft_64
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_slarft_64(handle, rocblas_forward_direction, rocblas_column_wise, &
         nv_8, kr_8, dV, ldv_8, dtau, dT, ldt_8))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_slarft_64")

    call hipCheck(hipFree(dV))
    call freeptrs(pV, dVarr)
    call hipCheck(hipFree(dT))
    call freeptrs(pT, dTarr)
    call hipCheck(hipFree(dtau))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hV(ldv,kr,nbatch), hVo(ldv,kr,nbatch)
    type(c_ptr), target :: pV(nbatch)
    type(c_ptr) :: hVp(nbatch), hVop(nbatch), dV, dVarr
    integer(c_size_t) :: Vbytes
    real(c_double), target :: hT(ldt,kr,nbatch), hTo(ldt,kr,nbatch)
    type(c_ptr), target :: pT(nbatch)
    type(c_ptr) :: hTp(nbatch), hTop(nbatch), dT, dTarr
    integer(c_size_t) :: Tbytes
    real(c_double), target :: htau(kr,nbatch)
    type(c_ptr) :: dtau
    complex(c_double) :: Vr(nv,kr), taur(kr), Tr(kr,kr), w(kr), got(kr,kr)
    integer :: i, j
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    Vr = reshape([ &
        (1.0_c_double, 0.0_c_double), (0.3_c_double, 0.1_c_double), (0.2_c_double, 0.0_c_double), &
        (0.1_c_double, -0.2_c_double), &
        (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (0.4_c_double, 0.3_c_double), &
        (0.2_c_double, 0.0_c_double), &
        (0.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
        (0.5_c_double, -0.1_c_double)], [nv,kr])
    taur = [(1.5_c_double, 0.2_c_double), (1.2_c_double, -0.3_c_double), (1.8_c_double, 0.1_c_double)]
    Vr = cmplx(real(Vr), 0.0_c_double, kind=c_double)
    taur = cmplx(real(taur), 0.0_c_double, kind=c_double)
    ! T upper triangular: T(i,i) = tau(i),
    ! T(1:i-1,i) = -tau(i) * T(1:i-1,1:i-1) * V(:,1:i-1)^H * V(:,i)
    Tr = (0.0_c_double, 0.0_c_double)
    do i = 1, kr
      Tr(i,i) = taur(i)
      if (i > 1) then
        w(1:i-1) = matmul(conjg(transpose(Vr(:,1:i-1))), Vr(:,i))
        Tr(1:i-1,i) = -taur(i) * matmul(Tr(1:i-1,1:i-1), w(1:i-1))
      end if
    end do
    do k = 1, nbatch
      hV(:,:,k) = real(Vr, c_double)
      htau(:,k) = real(taur, c_double)
    end do
    hT = real((0.0_c_double, 0.0_c_double), c_double)
    Vbytes = int(ldv, c_size_t) * int(kr, c_size_t) * 8
    call hipCheck(hipMalloc(dV, Vbytes * nbatch))
    call mkptrs(pV, dVarr, Vbytes)
    hVo = hV
    do k = 1, nbatch
      hVp(k) = c_loc(hV(1,1,k))
      hVop(k) = c_loc(hVo(1,1,k))
    end do
    Tbytes = int(ldt, c_size_t) * int(kr, c_size_t) * 8
    call hipCheck(hipMalloc(dT, Tbytes * nbatch))
    call mkptrs(pT, dTarr, Tbytes)
    hTo = hT
    do k = 1, nbatch
      hTp(k) = c_loc(hT(1,1,k))
      hTop(k) = c_loc(hTo(1,1,k))
    end do
    call hipCheck(hipMalloc(dtau, int(kr, c_size_t) * 8 * nbatch))
    call hipCheck(hipMemcpy(dtau, c_loc(htau(1,1)), int(kr, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_dlarft_64
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_dlarft_64(handle, rocblas_forward_direction, rocblas_column_wise, &
         nv_8, kr_8, dV, ldv_8, dtau, dT, ldt_8))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_dlarft_64")

    call hipCheck(hipFree(dV))
    call freeptrs(pV, dVarr)
    call hipCheck(hipFree(dT))
    call freeptrs(pT, dTarr)
    call hipCheck(hipFree(dtau))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hV(ldv,kr,nbatch), hVo(ldv,kr,nbatch)
    type(c_ptr), target :: pV(nbatch)
    type(c_ptr) :: hVp(nbatch), hVop(nbatch), dV, dVarr
    integer(c_size_t) :: Vbytes
    complex(c_float_complex), target :: hT(ldt,kr,nbatch), hTo(ldt,kr,nbatch)
    type(c_ptr), target :: pT(nbatch)
    type(c_ptr) :: hTp(nbatch), hTop(nbatch), dT, dTarr
    integer(c_size_t) :: Tbytes
    complex(c_float_complex), target :: htau(kr,nbatch)
    type(c_ptr) :: dtau
    complex(c_double) :: Vr(nv,kr), taur(kr), Tr(kr,kr), w(kr), got(kr,kr)
    integer :: i, j
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    Vr = reshape([ &
        (1.0_c_double, 0.0_c_double), (0.3_c_double, 0.1_c_double), (0.2_c_double, 0.0_c_double), &
        (0.1_c_double, -0.2_c_double), &
        (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (0.4_c_double, 0.3_c_double), &
        (0.2_c_double, 0.0_c_double), &
        (0.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
        (0.5_c_double, -0.1_c_double)], [nv,kr])
    taur = [(1.5_c_double, 0.2_c_double), (1.2_c_double, -0.3_c_double), (1.8_c_double, 0.1_c_double)]
    ! T upper triangular: T(i,i) = tau(i),
    ! T(1:i-1,i) = -tau(i) * T(1:i-1,1:i-1) * V(:,1:i-1)^H * V(:,i)
    Tr = (0.0_c_double, 0.0_c_double)
    do i = 1, kr
      Tr(i,i) = taur(i)
      if (i > 1) then
        w(1:i-1) = matmul(conjg(transpose(Vr(:,1:i-1))), Vr(:,i))
        Tr(1:i-1,i) = -taur(i) * matmul(Tr(1:i-1,1:i-1), w(1:i-1))
      end if
    end do
    do k = 1, nbatch
      hV(:,:,k) = cmplx(Vr, kind=c_float_complex)
      htau(:,k) = cmplx(taur, kind=c_float_complex)
    end do
    hT = cmplx((0.0_c_double, 0.0_c_double), kind=c_float_complex)
    Vbytes = int(ldv, c_size_t) * int(kr, c_size_t) * 8
    call hipCheck(hipMalloc(dV, Vbytes * nbatch))
    call mkptrs(pV, dVarr, Vbytes)
    hVo = hV
    do k = 1, nbatch
      hVp(k) = c_loc(hV(1,1,k))
      hVop(k) = c_loc(hVo(1,1,k))
    end do
    Tbytes = int(ldt, c_size_t) * int(kr, c_size_t) * 8
    call hipCheck(hipMalloc(dT, Tbytes * nbatch))
    call mkptrs(pT, dTarr, Tbytes)
    hTo = hT
    do k = 1, nbatch
      hTp(k) = c_loc(hT(1,1,k))
      hTop(k) = c_loc(hTo(1,1,k))
    end do
    call hipCheck(hipMalloc(dtau, int(kr, c_size_t) * 8 * nbatch))
    call hipCheck(hipMemcpy(dtau, c_loc(htau(1,1)), int(kr, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_clarft
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_clarft(handle, rocblas_forward_direction, rocblas_column_wise, nv, &
         kr, dV, ldv, dtau, dT, ldt))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_clarft")

    ! rocsolver_clarft_64
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_clarft_64(handle, rocblas_forward_direction, rocblas_column_wise, &
         nv_8, kr_8, dV, ldv_8, dtau, dT, ldt_8))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_clarft_64")

    call hipCheck(hipFree(dV))
    call freeptrs(pV, dVarr)
    call hipCheck(hipFree(dT))
    call freeptrs(pT, dTarr)
    call hipCheck(hipFree(dtau))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hV(ldv,kr,nbatch), hVo(ldv,kr,nbatch)
    type(c_ptr), target :: pV(nbatch)
    type(c_ptr) :: hVp(nbatch), hVop(nbatch), dV, dVarr
    integer(c_size_t) :: Vbytes
    complex(c_double_complex), target :: hT(ldt,kr,nbatch), hTo(ldt,kr,nbatch)
    type(c_ptr), target :: pT(nbatch)
    type(c_ptr) :: hTp(nbatch), hTop(nbatch), dT, dTarr
    integer(c_size_t) :: Tbytes
    complex(c_double_complex), target :: htau(kr,nbatch)
    type(c_ptr) :: dtau
    complex(c_double) :: Vr(nv,kr), taur(kr), Tr(kr,kr), w(kr), got(kr,kr)
    integer :: i, j
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    Vr = reshape([ &
        (1.0_c_double, 0.0_c_double), (0.3_c_double, 0.1_c_double), (0.2_c_double, 0.0_c_double), &
        (0.1_c_double, -0.2_c_double), &
        (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (0.4_c_double, 0.3_c_double), &
        (0.2_c_double, 0.0_c_double), &
        (0.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
        (0.5_c_double, -0.1_c_double)], [nv,kr])
    taur = [(1.5_c_double, 0.2_c_double), (1.2_c_double, -0.3_c_double), (1.8_c_double, 0.1_c_double)]
    ! T upper triangular: T(i,i) = tau(i),
    ! T(1:i-1,i) = -tau(i) * T(1:i-1,1:i-1) * V(:,1:i-1)^H * V(:,i)
    Tr = (0.0_c_double, 0.0_c_double)
    do i = 1, kr
      Tr(i,i) = taur(i)
      if (i > 1) then
        w(1:i-1) = matmul(conjg(transpose(Vr(:,1:i-1))), Vr(:,i))
        Tr(1:i-1,i) = -taur(i) * matmul(Tr(1:i-1,1:i-1), w(1:i-1))
      end if
    end do
    do k = 1, nbatch
      hV(:,:,k) = cmplx(Vr, kind=c_double_complex)
      htau(:,k) = cmplx(taur, kind=c_double_complex)
    end do
    hT = cmplx((0.0_c_double, 0.0_c_double), kind=c_double_complex)
    Vbytes = int(ldv, c_size_t) * int(kr, c_size_t) * 16
    call hipCheck(hipMalloc(dV, Vbytes * nbatch))
    call mkptrs(pV, dVarr, Vbytes)
    hVo = hV
    do k = 1, nbatch
      hVp(k) = c_loc(hV(1,1,k))
      hVop(k) = c_loc(hVo(1,1,k))
    end do
    Tbytes = int(ldt, c_size_t) * int(kr, c_size_t) * 16
    call hipCheck(hipMalloc(dT, Tbytes * nbatch))
    call mkptrs(pT, dTarr, Tbytes)
    hTo = hT
    do k = 1, nbatch
      hTp(k) = c_loc(hT(1,1,k))
      hTop(k) = c_loc(hTo(1,1,k))
    end do
    call hipCheck(hipMalloc(dtau, int(kr, c_size_t) * 16 * nbatch))
    call hipCheck(hipMemcpy(dtau, c_loc(htau(1,1)), int(kr, c_size_t) * 16 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_zlarft
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_zlarft(handle, rocblas_forward_direction, rocblas_column_wise, nv, &
         kr, dV, ldv, dtau, dT, ldt))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_zlarft")

    ! rocsolver_zlarft_64
    call up(0, hVp, dV, pV, Vbytes)
    call up(0, hTp, dT, pT, Tbytes)
    call rocsolverCheck(rocsolver_zlarft_64(handle, rocblas_forward_direction, rocblas_column_wise, &
         nv_8, kr_8, dV, ldv_8, dtau, dT, ldt_8))
    call down(0, hTop, dT, pT, Tbytes)
    got = (0.0_c_double, 0.0_c_double)
    do j = 1, kr
      got(1:j,j) = cmplx(hTo(1:j,j,1), kind=c_double)
    end do
    call expect(got, Tr, kr*kr, tol, "rocsolver_zlarft_64")

    call hipCheck(hipFree(dV))
    call freeptrs(pV, dVarr)
    call hipCheck(hipFree(dT))
    call freeptrs(pT, dTarr)
    call hipCheck(hipFree(dtau))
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


end program rocsolver_larft_variants
