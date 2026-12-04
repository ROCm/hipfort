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
! rocSOLVER bdsqr: every precision.
! Singular values of the upper bidiagonal matrix with D = (3, 2, 1) and E = (1, 1)
! (no vectors: nv = nu = nc = 0). They are checked on the host through
! sum s^2 = ||B||_F^2, prod s = |det B| and the descending order. info lives in
! device memory.
!!!!!!!!!!!!!!
!
program rocsolver_bdsqr_test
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
  integer(c_int), parameter :: nz = 1
  integer(c_int), parameter :: ldz = 6
  integer(c_int), parameter :: il = 1
  integer(c_int), parameter :: iu = 3
  integer(c_int), parameter :: batch = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_bdsqr_test' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    real(c_float), target :: hZ(ldz*n,nbatch)
    type(c_ptr) :: dZ
    type(c_ptr) :: dInfo
    complex(c_double) :: got(3), ref(3)
    real(c_double) :: s(n)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dZ, int(ldz*n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    ! sum of the squared singular values = ||B||_F^2 = 9 + 4 + 1 + 1 + 1 = 16,
    ! their product = |det B| = 3 * 2 * 1 = 6, the largest is the first
    ref = [(16.0_c_double, 0.0_c_double), (6.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double)]

    ! rocsolver_sbdsqr
    hD = 0
    hE = 0
    hD(:,1) = [3, 2, 1]
    hE(1:2,1) = [1, 1]
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_sbdsqr(handle, rocblas_fill_upper, n, 0_c_int, 0_c_int, 0_c_int, dD, &
         dE, dZ, nz, dZ, nz, dZ, nz, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_sbdsqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    s = real(hD(:,1), c_double)
    got = [cmplx(sum(s**2), kind=c_double), cmplx(product(s), kind=c_double), &
           cmplx(merge(1.0_c_double, 0.0_c_double, s(1) >= s(2) .and. s(2) >= s(3) .and. s(3) > 0), &
                 kind=c_double)]
    call expect(got, ref, 3, tol, "rocsolver_sbdsqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_double), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    real(c_double), target :: hZ(ldz*n,nbatch)
    type(c_ptr) :: dZ
    type(c_ptr) :: dInfo
    complex(c_double) :: got(3), ref(3)
    real(c_double) :: s(n)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dZ, int(ldz*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    ! sum of the squared singular values = ||B||_F^2 = 9 + 4 + 1 + 1 + 1 = 16,
    ! their product = |det B| = 3 * 2 * 1 = 6, the largest is the first
    ref = [(16.0_c_double, 0.0_c_double), (6.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double)]

    ! rocsolver_dbdsqr
    hD = 0
    hE = 0
    hD(:,1) = [3, 2, 1]
    hE(1:2,1) = [1, 1]
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_dbdsqr(handle, rocblas_fill_upper, n, 0_c_int, 0_c_int, 0_c_int, dD, &
         dE, dZ, nz, dZ, nz, dZ, nz, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_dbdsqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    s = real(hD(:,1), c_double)
    got = [cmplx(sum(s**2), kind=c_double), cmplx(product(s), kind=c_double), &
           cmplx(merge(1.0_c_double, 0.0_c_double, s(1) >= s(2) .and. s(2) >= s(3) .and. s(3) > 0), &
                 kind=c_double)]
    call expect(got, ref, 3, tol, "rocsolver_dbdsqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dInfo))
  end subroutine run_d

  subroutine run_c()
    real(c_float), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    complex(c_float_complex), target :: hZ(ldz*n,nbatch)
    type(c_ptr) :: dZ
    type(c_ptr) :: dInfo
    complex(c_double) :: got(3), ref(3)
    real(c_double) :: s(n)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dZ, int(ldz*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    ! sum of the squared singular values = ||B||_F^2 = 9 + 4 + 1 + 1 + 1 = 16,
    ! their product = |det B| = 3 * 2 * 1 = 6, the largest is the first
    ref = [(16.0_c_double, 0.0_c_double), (6.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double)]

    ! rocsolver_cbdsqr
    hD = 0
    hE = 0
    hD(:,1) = [3, 2, 1]
    hE(1:2,1) = [1, 1]
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_cbdsqr(handle, rocblas_fill_upper, n, 0_c_int, 0_c_int, 0_c_int, dD, &
         dE, dZ, nz, dZ, nz, dZ, nz, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_cbdsqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    s = real(hD(:,1), c_double)
    got = [cmplx(sum(s**2), kind=c_double), cmplx(product(s), kind=c_double), &
           cmplx(merge(1.0_c_double, 0.0_c_double, s(1) >= s(2) .and. s(2) >= s(3) .and. s(3) > 0), &
                 kind=c_double)]
    call expect(got, ref, 3, tol, "rocsolver_cbdsqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine run_z()
    real(c_double), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_double), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    complex(c_double_complex), target :: hZ(ldz*n,nbatch)
    type(c_ptr) :: dZ
    type(c_ptr) :: dInfo
    complex(c_double) :: got(3), ref(3)
    real(c_double) :: s(n)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dZ, int(ldz*n, c_size_t) * 16 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    ! sum of the squared singular values = ||B||_F^2 = 9 + 4 + 1 + 1 + 1 = 16,
    ! their product = |det B| = 3 * 2 * 1 = 6, the largest is the first
    ref = [(16.0_c_double, 0.0_c_double), (6.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double)]

    ! rocsolver_zbdsqr
    hD = 0
    hE = 0
    hD(:,1) = [3, 2, 1]
    hE(1:2,1) = [1, 1]
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call rocsolverCheck(rocsolver_zbdsqr(handle, rocblas_fill_upper, n, 0_c_int, 0_c_int, 0_c_int, dD, &
         dE, dZ, nz, dZ, nz, dZ, nz, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zbdsqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    s = real(hD(:,1), c_double)
    got = [cmplx(sum(s**2), kind=c_double), cmplx(product(s), kind=c_double), &
           cmplx(merge(1.0_c_double, 0.0_c_double, s(1) >= s(2) .and. s(2) >= s(3) .and. s(3) > 0), &
                 kind=c_double)]
    call expect(got, ref, 3, tol, "rocsolver_zbdsqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dZ))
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


end program rocsolver_bdsqr_test
