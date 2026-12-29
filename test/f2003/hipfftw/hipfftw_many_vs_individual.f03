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

! =============================================================================
! GPU hipfftw test: fftw_plan_many_dft against fftw_plan_dft_1d
! =============================================================================
!
! Transforms 5 random complex signals of length 16 with one fftw_plan_many_dft
! plan, then each one with its own fftw_plan_dft_1d plan, and checks that the
! two give the same result, and that both match a direct O(N^2) DFT computed on
! the host. The output buffers are primed with a sentinel first, so a transform
! that writes nothing cannot pass.
! =============================================================================
program hipfftw_many_vs_individual_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipfftw
  implicit none

  double precision, parameter :: tol = 1.0d-12
  integer :: nfail, seed_size
  integer, allocatable :: seed(:)

  call random_seed(size=seed_size)
  allocate(seed(seed_size))
  seed = 42
  call random_seed(put=seed)
  deallocate(seed)

  nfail = 0
  write(*,'(a)') "=== hipfftw many vs individual GPU Test ==="

  call test_many_vs_individual_c2c(nfail)

  write(*,*)
  if (nfail > 0) then
    write(*,'(i0,a)') nfail, " test(s) FAILED"
    call exit(1)
  else
    write(*,*) "PASSED!"
  end if

contains

  subroutine report(max_err, tolerance, nfail)
    double precision, intent(in) :: max_err, tolerance
    integer, intent(inout) :: nfail
    if (max_err > tolerance) then
      write(*,'(a,es12.4,a)') "FAILED (max_err=", max_err, ")"
      nfail = nfail + 1
    else
      write(*,'(a,es12.4,a)') "PASSED (max_err=", max_err, ")"
    end if
  end subroutine

  ! ===========================================================================
  ! 1D C2C: many_dft vs individual dft_1d per batch on GPU
  ! Uses random complex input (any complex signal is valid for C2C).
  ! ===========================================================================
  subroutine test_many_vs_individual_c2c(nfail)
    integer, intent(inout) :: nfail
    integer(c_int), parameter :: N = 16, howmany = 5
    integer(c_size_t), parameter :: total_bytes = N * howmany * 16
    integer(c_size_t), parameter :: slice_bytes = N * 16
    complex(c_double_complex), allocatable, target :: hx(:), hout_many(:), hout_ind(:)
    type(c_ptr) :: dx = c_null_ptr, dy = c_null_ptr
    type(c_ptr) :: d_sin = c_null_ptr, d_sout = c_null_ptr
    type(c_ptr) :: plan = c_null_ptr
    integer(c_int), target :: n_arr(1), ie(1), oe(1)
    integer :: j
    double precision :: max_err, err
    real(c_double) :: rr(N*howmany), ri(N*howmany)
    integer :: b, k
    complex(c_double_complex), allocatable, target :: sentinel(:), href(:)
    double precision, parameter :: two_pi = 2.0d0 * acos(-1.0d0)
    ! The host reference carries its own rounding error, of order N*eps*|x|.
    double precision, parameter :: tol_ref = 1.0d-10

    write(*,'(a)',advance="no") "  1D C2C many vs individual:     "
    allocate(hx(N*howmany), hout_many(N*howmany), hout_ind(N*howmany))
    allocate(sentinel(N*howmany), href(N*howmany))
    sentinel = cmplx(-7.0d0, -7.0d0, kind=c_double_complex)

    call random_number(rr)
    call random_number(ri)
    do j = 1, N*howmany
      hx(j) = cmplx(rr(j), ri(j), kind=c_double_complex)
    end do

    call hipCheck(hipMalloc(dx, total_bytes))
    call hipCheck(hipMalloc(dy, total_bytes))
    call hipCheck(hipMemcpy(dx, c_loc(hx(1)), total_bytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dy, c_loc(sentinel(1)), total_bytes, hipMemcpyHostToDevice))

    n_arr = [N]; ie = [N]; oe = [N]
    plan = fftw_plan_many_dft(1, c_loc(n_arr), howmany, &
        dx, c_loc(ie), 1, N, dy, c_loc(oe), 1, N, FFTW_FORWARD, FFTW_ESTIMATE)
    call fftw_execute_dft(plan, dx, dy)
    call fftw_destroy_plan(plan)
    call hipCheck(hipMemcpy(c_loc(hout_many(1)), dy, total_bytes, hipMemcpyDeviceToHost))
    call hipCheck(hipFree(dx))
    call hipCheck(hipFree(dy))

    call hipCheck(hipMalloc(d_sin, slice_bytes))
    call hipCheck(hipMalloc(d_sout, slice_bytes))

    do b = 0, howmany-1
      call hipCheck(hipMemcpy(d_sin, c_loc(hx(b*N+1)), slice_bytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_sout, c_loc(sentinel(1)), slice_bytes, hipMemcpyHostToDevice))
      plan = fftw_plan_dft_1d(N, d_sin, d_sout, FFTW_FORWARD, FFTW_ESTIMATE)
      call fftw_execute_dft(plan, d_sin, d_sout)
      call fftw_destroy_plan(plan)
      call hipCheck(hipMemcpy(c_loc(hout_ind(b*N+1)), d_sout, slice_bytes, hipMemcpyDeviceToHost))
    end do
    call hipCheck(hipFree(d_sin))
    call hipCheck(hipFree(d_sout))

    max_err = 0d0
    do j = 1, N*howmany
      err = abs(hout_many(j) - hout_ind(j))
      max_err = max(max_err, err)
    end do

    call report(max_err, tol, nfail)

    ! Direct DFT on the host: X[k] = sum_j x[j] * exp(-2*pi*i*j*k/N).
    write(*,'(a)',advance="no") "  1D C2C many vs direct DFT:     "
    do b = 0, howmany-1
      do k = 0, N-1
        href(b*N + k + 1) = (0.0d0, 0.0d0)
        do j = 0, N-1
          href(b*N + k + 1) = href(b*N + k + 1) + hx(b*N + j + 1) * &
              exp(cmplx(0.0d0, -two_pi * dble(mod(j*k, N)) / dble(N), kind=c_double_complex))
        end do
      end do
    end do
    max_err = 0d0
    do j = 1, N*howmany
      max_err = max(max_err, abs(hout_many(j) - href(j)), abs(hout_ind(j) - href(j)))
    end do
    call report(max_err, tol_ref, nfail)

    deallocate(hx, hout_many, hout_ind, sentinel, href)
  end subroutine

end program hipfftw_many_vs_individual_test
