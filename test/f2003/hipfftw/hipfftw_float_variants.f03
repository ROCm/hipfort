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

! Single-precision hipFFTW plan variants that no other test creates.
!
! Every buffer comes from fftwf_malloc (host accessible). Each batch holds a
! constant plus a different harmonic along its fastest dimension, so the result
! is known exactly: two nonzero bins per batch, at batch-dependent places and
! of batch-dependent values. A C2R transform gets that spectrum back and must
! return m times the signal. A wrong stride, distance or dimension order moves
! or mixes the bins.
!   C2C: fftwf_plan_dft_1d, fftwf_plan_dft_2d, fftwf_plan_dft_3d,
!        fftwf_plan_dft (rank 2), fftwf_plan_many_dft, fftwf_plan_guru_dft and
!        fftwf_plan_guru64_dft (2 batches of 8 points).
!   R2C: fftwf_plan_dft_r2c (rank 1), fftwf_plan_dft_r2c_2d, fftwf_plan_dft_r2c_3d,
!        fftwf_plan_many_dft_r2c, fftwf_plan_guru_dft_r2c, fftwf_plan_guru64_dft_r2c.
!   C2R: fftwf_plan_dft_c2r (rank 1), fftwf_plan_dft_c2r_1d, fftwf_plan_dft_c2r_2d,
!        fftwf_plan_dft_c2r_3d, fftwf_plan_many_dft_c2r, fftwf_plan_guru_dft_c2r,
!        fftwf_plan_guru64_dft_c2r.
! Plans run through fftwf_execute, fftwf_execute_dft, fftwf_execute_dft_r2c or
! fftwf_execute_dft_c2r. fftwf_set_timelimit, fftwf_print_plan, fftwf_flops and
! fftwf_cleanup are accepted and do nothing in hipFFTW; fftwf_cost must not be
! negative.
program hipfftw_float_variants

  use iso_c_binding
  use hipfort_hipfftw
  use hipfort_hipfftw_types

  implicit none

  integer, parameter :: NBUF = 64
  real, parameter :: tol = 1.0e-4
  double precision, parameter :: two_pi = 2.0d0 * acos(-1.0d0)

  type(c_ptr) :: pr = c_null_ptr, pc = c_null_ptr, pc2 = c_null_ptr, plan = c_null_ptr
  real(c_float), pointer :: x(:) => null()
  complex(c_float_complex), pointer :: y(:) => null(), z(:) => null()
  integer(c_int), target :: n1(1) = [8], n2(2) = [4, 4]
  type(fftw_iodim) :: dims(1), howmany_dims(1)
  type(fftw_iodim64) :: dims64(1), howmany_dims64(1)
  real(c_double), target :: nadd, nmul, nfma
  real(c_double) :: cost

  write(*,"(a)",advance="no") "-- Running test 'hipfftw_float_variants' (Fortran 2003 interfaces) - "

  pr = fftwf_malloc(int(NBUF * 4, c_size_t))
  pc = fftwf_malloc(int(NBUF * 8, c_size_t))
  pc2 = fftwf_malloc(int(NBUF * 8, c_size_t))
  if (.not. c_associated(pr) .or. .not. c_associated(pc) .or. .not. c_associated(pc2)) then
    write(*,*) "FAILED! fftwf_malloc returned a null pointer"
    call exit(1)
  end if
  call c_f_pointer(pr, x, [NBUF])
  call c_f_pointer(pc, y, [NBUF])
  call c_f_pointer(pc2, z, [NBUF])

  call fftwf_set_timelimit(1.0d0)

  ! C2C, from y to z.
  plan = fftwf_plan_dft_1d(8, pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_1d")
  call prep_c2c(1, 8, 8)
  call fftwf_execute(plan)
  call check_c2c(1, 8, 8, "fftwf_plan_dft_1d")
  cost = fftwf_cost(plan)
  if (cost < 0.0d0) then
    write(*,*) "FAILED! fftwf_cost returned a negative cost: ", cost
    call exit(1)
  end if
  nadd = 0.0d0
  nmul = 0.0d0
  nfma = 0.0d0
  call fftwf_flops(plan, c_loc(nadd), c_loc(nmul), c_loc(nfma))
  call fftwf_print_plan(plan)
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_2d(4, 4, pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_2d")
  call prep_c2c(1, 16, 4)
  call fftwf_execute_dft(plan, pc, pc2)
  call check_c2c(1, 16, 4, "fftwf_plan_dft_2d")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_3d(2, 4, 4, pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_3d")
  call prep_c2c(1, 32, 4)
  call fftwf_execute(plan)
  call check_c2c(1, 32, 4, "fftwf_plan_dft_3d")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft(2, c_loc(n2), pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft")
  call prep_c2c(1, 16, 4)
  call fftwf_execute(plan)
  call check_c2c(1, 16, 4, "fftwf_plan_dft")
  call fftwf_destroy_plan(plan)

  ! 2 batches of 8 points, contiguous, distance 8.
  plan = fftwf_plan_many_dft(1, c_loc(n1), 2, pc, c_null_ptr, 1, 8, pc2, c_null_ptr, 1, 8, &
                             FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_many_dft")
  call prep_c2c(2, 8, 8)
  call fftwf_execute(plan)
  call check_c2c(2, 8, 8, "fftwf_plan_many_dft")
  call fftwf_destroy_plan(plan)

  dims(1) = fftw_iodim(8, 1, 1)
  howmany_dims(1) = fftw_iodim(2, 8, 8)
  plan = fftwf_plan_guru_dft(1, dims, 1, howmany_dims, pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_guru_dft")
  call prep_c2c(2, 8, 8)
  call fftwf_execute(plan)
  call check_c2c(2, 8, 8, "fftwf_plan_guru_dft")
  call fftwf_destroy_plan(plan)

  dims64(1) = fftw_iodim64(8_c_intptr_t, 1_c_intptr_t, 1_c_intptr_t)
  howmany_dims64(1) = fftw_iodim64(2_c_intptr_t, 8_c_intptr_t, 8_c_intptr_t)
  plan = fftwf_plan_guru64_dft(1, dims64, 1, howmany_dims64, pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_guru64_dft")
  call prep_c2c(2, 8, 8)
  call fftwf_execute(plan)
  call check_c2c(2, 8, 8, "fftwf_plan_guru64_dft")
  call fftwf_destroy_plan(plan)

  ! R2C, from x to y.
  plan = fftwf_plan_dft_r2c(1, c_loc(n1), pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_r2c")
  call prep_r2c(1, 8, 8)
  call fftwf_execute(plan)
  call check_r2c(1, 8, 8, 5, "fftwf_plan_dft_r2c")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_r2c_2d(4, 4, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_r2c_2d")
  call prep_r2c(1, 16, 4)
  call fftwf_execute_dft_r2c(plan, pr, pc)
  call check_r2c(1, 16, 4, 12, "fftwf_plan_dft_r2c_2d")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_r2c_3d(2, 4, 4, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_r2c_3d")
  call prep_r2c(1, 32, 4)
  call fftwf_execute(plan)
  call check_r2c(1, 32, 4, 24, "fftwf_plan_dft_r2c_3d")
  call fftwf_destroy_plan(plan)

  ! 2 batches of 8 points: real distance 8, complex distance 5.
  plan = fftwf_plan_many_dft_r2c(1, c_loc(n1), 2, pr, c_null_ptr, 1, 8, pc, c_null_ptr, 1, 5, &
                                 FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_many_dft_r2c")
  call prep_r2c(2, 8, 8)
  call fftwf_execute(plan)
  call check_r2c(2, 8, 8, 5, "fftwf_plan_many_dft_r2c")
  call fftwf_destroy_plan(plan)

  dims(1) = fftw_iodim(8, 1, 1)
  howmany_dims(1) = fftw_iodim(2, 8, 5)
  plan = fftwf_plan_guru_dft_r2c(1, dims, 1, howmany_dims, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_guru_dft_r2c")
  call prep_r2c(2, 8, 8)
  call fftwf_execute(plan)
  call check_r2c(2, 8, 8, 5, "fftwf_plan_guru_dft_r2c")
  call fftwf_destroy_plan(plan)

  dims64(1) = fftw_iodim64(8_c_intptr_t, 1_c_intptr_t, 1_c_intptr_t)
  howmany_dims64(1) = fftw_iodim64(2_c_intptr_t, 8_c_intptr_t, 5_c_intptr_t)
  plan = fftwf_plan_guru64_dft_r2c(1, dims64, 1, howmany_dims64, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_guru64_dft_r2c")
  call prep_r2c(2, 8, 8)
  call fftwf_execute(plan)
  call check_r2c(2, 8, 8, 5, "fftwf_plan_guru64_dft_r2c")
  call fftwf_destroy_plan(plan)

  ! C2R, from y to x.
  plan = fftwf_plan_dft_c2r(1, c_loc(n1), pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_c2r")
  call prep_c2r(1, 8, 8, 5)
  call fftwf_execute(plan)
  call check_c2r(1, 8, 8, "fftwf_plan_dft_c2r")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_c2r_1d(8, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_c2r_1d")
  call prep_c2r(1, 8, 8, 5)
  call fftwf_execute_dft_c2r(plan, pc, pr)
  call check_c2r(1, 8, 8, "fftwf_plan_dft_c2r_1d")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_c2r_2d(4, 4, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_c2r_2d")
  call prep_c2r(1, 16, 4, 12)
  call fftwf_execute(plan)
  call check_c2r(1, 16, 4, "fftwf_plan_dft_c2r_2d")
  call fftwf_destroy_plan(plan)

  plan = fftwf_plan_dft_c2r_3d(2, 4, 4, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_dft_c2r_3d")
  call prep_c2r(1, 32, 4, 24)
  call fftwf_execute(plan)
  call check_c2r(1, 32, 4, "fftwf_plan_dft_c2r_3d")
  call fftwf_destroy_plan(plan)

  ! 2 batches: complex distance 5, real distance 8.
  plan = fftwf_plan_many_dft_c2r(1, c_loc(n1), 2, pc, c_null_ptr, 1, 5, pr, c_null_ptr, 1, 8, &
                                 FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_many_dft_c2r")
  call prep_c2r(2, 8, 8, 5)
  call fftwf_execute(plan)
  call check_c2r(2, 8, 8, "fftwf_plan_many_dft_c2r")
  call fftwf_destroy_plan(plan)

  dims(1) = fftw_iodim(8, 1, 1)
  howmany_dims(1) = fftw_iodim(2, 5, 8)
  plan = fftwf_plan_guru_dft_c2r(1, dims, 1, howmany_dims, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_guru_dft_c2r")
  call prep_c2r(2, 8, 8, 5)
  call fftwf_execute(plan)
  call check_c2r(2, 8, 8, "fftwf_plan_guru_dft_c2r")
  call fftwf_destroy_plan(plan)

  dims64(1) = fftw_iodim64(8_c_intptr_t, 1_c_intptr_t, 1_c_intptr_t)
  howmany_dims64(1) = fftw_iodim64(2_c_intptr_t, 5_c_intptr_t, 8_c_intptr_t)
  plan = fftwf_plan_guru64_dft_c2r(1, dims64, 1, howmany_dims64, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftwf_plan_guru64_dft_c2r")
  call prep_c2r(2, 8, 8, 5)
  call fftwf_execute(plan)
  call check_c2r(2, 8, 8, "fftwf_plan_guru64_dft_c2r")
  call fftwf_destroy_plan(plan)

  call fftwf_free(pr)
  call fftwf_free(pc)
  call fftwf_free(pc2)
  call fftwf_cleanup()

  write(*,*) "PASSED!"

contains

  subroutine expect_plan(label)
    character(len=*), intent(in) :: label
    if (.not. c_associated(plan)) then
      write(*,*) "FAILED! ", label, " returned a null plan"
      call exit(1)
    end if
  end subroutine

  ! Batch b (0-based) of m points holds a + exp(2*pi*i*k*j/nf) along its fastest
  ! dimension (length nf, index j), with a = b+1 and k = kc(b, nf). Its forward
  ! transform is a*m in bin 0, m in bin k of the first row and zero elsewhere,
  ! so the batches differ and a wrong stride, distance or dimension order shows.
  subroutine prep_c2c(nbatch, m, nf)
    integer, intent(in) :: nbatch, m, nf
    integer :: b, i
    y(:) = (0.0, 0.0)
    do b = 0, nbatch - 1
      do i = 0, m - 1
        y(b*m + i + 1) = cmplx(dble(b + 1) + exp(cmplx(0.0d0, two_pi * mod(kc(b, nf) * mod(i, nf), nf) / dble(nf), &
                                                       kind=c_double_complex)), kind=c_float_complex)
      end do
    end do
    z(:) = (-7.0, -7.0)
  end subroutine

  subroutine check_c2c(nbatch, m, nf, label)
    integer, intent(in) :: nbatch, m, nf
    character(len=*), intent(in) :: label
    integer :: b, i
    complex(c_float_complex) :: expected
    do b = 0, nbatch - 1
      do i = 0, m - 1
        expected = (0.0, 0.0)
        if (i == 0) expected = cmplx((b + 1) * m, 0, kind=c_float_complex)
        if (i == kc(b, nf)) expected = cmplx(m, 0, kind=c_float_complex)
        if (abs(z(b*m + i + 1) - expected) > tol * m * (b + 2)) then
          write(*,*) "FAILED! ", label, ": wrong output at batch ", b, " index ", i, ": ", z(b*m + i + 1)
          call exit(1)
        end if
      end do
    end do
  end subroutine

  ! The real counterpart: batch b of m reals holds a + 2*cos(2*pi*k*j/nf), with
  ! a = b+1 and k = kr(b, nf) < nf/2. Its R2C transform is a*m in bin 0, m in
  ! bin k of the first row of nf/2+1 complex values and zero elsewhere. A
  ! sentinel fills the complex buffer.
  subroutine prep_r2c(nbatch, m, nf)
    integer, intent(in) :: nbatch, m, nf
    integer :: b, i
    x(:) = 0.0
    do b = 0, nbatch - 1
      do i = 0, m - 1
        x(b*m + i + 1) = real(dble(b + 1) + 2.0d0 * cos(two_pi * mod(kr(b, nf) * mod(i, nf), nf) / dble(nf)), c_float)
      end do
    end do
    y(:) = (-7.0, -7.0)
  end subroutine

  ! nbatch transforms of m reals, ncb complex outputs each.
  subroutine check_r2c(nbatch, m, nf, ncb, label)
    integer, intent(in) :: nbatch, m, nf, ncb
    character(len=*), intent(in) :: label
    integer :: b, i
    complex(c_float_complex) :: expected
    do b = 0, nbatch - 1
      do i = 0, ncb - 1
        expected = (0.0, 0.0)
        if (i == 0) expected = cmplx((b + 1) * m, 0, kind=c_float_complex)
        if (i == kr(b, nf)) expected = cmplx(m, 0, kind=c_float_complex)
        if (abs(y(b*ncb + i + 1) - expected) > tol * m * (b + 2)) then
          write(*,*) "FAILED! ", label, ": wrong output at batch ", b, " index ", i, ": ", y(b*ncb + i + 1)
          call exit(1)
        end if
      end do
    end do
  end subroutine

  ! The spectrum prep_r2c's input transforms to: a*m in bin 0 and m in bin k of
  ! each of the nbatch inputs of ncb complex values. A sentinel fills the reals.
  subroutine prep_c2r(nbatch, m, nf, ncb)
    integer, intent(in) :: nbatch, m, nf, ncb
    integer :: b
    y(:) = (0.0, 0.0)
    do b = 0, nbatch - 1
      y(b*ncb + 1) = cmplx((b + 1) * m, 0, kind=c_float_complex)
      y(b*ncb + kr(b, nf) + 1) = cmplx(m, 0, kind=c_float_complex)
    end do
    x(:) = -7.0
  end subroutine

  ! C2R is unnormalized: batch b must hold m times the input of prep_r2c.
  subroutine check_c2r(nbatch, m, nf, label)
    integer, intent(in) :: nbatch, m, nf
    character(len=*), intent(in) :: label
    integer :: b, i
    double precision :: expected
    do b = 0, nbatch - 1
      do i = 0, m - 1
        expected = m * (dble(b + 1) + 2.0d0 * cos(two_pi * mod(kr(b, nf) * mod(i, nf), nf) / dble(nf)))
        if (abs(x(b*m + i + 1) - expected) > tol * m * (b + 3)) then
          write(*,*) "FAILED! ", label, ": wrong output at batch ", b, " index ", i, ": ", x(b*m + i + 1)
          call exit(1)
        end if
      end do
    end do
  end subroutine

  ! Harmonic of batch b for a complex transform of fastest length nf (1..nf-1).
  integer function kc(b, nf)
    integer, intent(in) :: b, nf
    kc = 1 + mod(b, nf - 1)
  end function

  ! Harmonic of batch b for a real transform: 1..nf/2-1, below the Nyquist bin.
  integer function kr(b, nf)
    integer, intent(in) :: b, nf
    kr = 1 + mod(b, nf / 2 - 1)
  end function

end program hipfftw_float_variants
