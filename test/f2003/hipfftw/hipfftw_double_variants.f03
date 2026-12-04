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

! Double-precision hipFFTW plan variants that no other test creates.
!
! Every buffer comes from fftw_malloc (host accessible) and every plan runs
! through fftw_execute on the buffers it was created with. The data make the
! result exact: a forward transform of ones gives n in bin 0 and zeros
! elsewhere, and a C2R transform of n in bin 0 gives n everywhere.
!   R2C: fftw_plan_dft_r2c (rank 1), fftw_plan_dft_r2c_2d, fftw_plan_dft_r2c_3d,
!        fftw_plan_guru_dft_r2c and fftw_plan_guru64_dft_r2c (2 batches).
!   C2R: fftw_plan_dft_c2r (rank 1), fftw_plan_dft_c2r_2d, fftw_plan_dft_c2r_3d,
!        fftw_plan_guru_dft_c2r and fftw_plan_guru64_dft_c2r (2 batches).
!   C2C: fftw_plan_dft (rank 2).
! fftw_set_timelimit, fftw_print_plan, fftw_flops and fftw_cleanup are accepted
! and do nothing in hipFFTW; fftw_cost must not be negative.
program hipfftw_double_variants

  use iso_c_binding
  use hipfort_hipfftw
  use hipfort_hipfftw_types

  implicit none

  integer, parameter :: NBUF = 64
  double precision, parameter :: tol = 1.0d-10

  type(c_ptr) :: pr = c_null_ptr, pc = c_null_ptr, pc2 = c_null_ptr, plan = c_null_ptr
  real(c_double), pointer :: x(:) => null()
  complex(c_double_complex), pointer :: y(:) => null(), z(:) => null()
  integer(c_int), target :: n1(1) = [8], n2(2) = [4, 4]
  type(fftw_iodim) :: dims(1), howmany_dims(1)
  type(fftw_iodim64) :: dims64(1), howmany_dims64(1)
  real(c_double), target :: nadd, nmul, nfma
  real(c_double) :: cost

  write(*,"(a)",advance="no") "-- Running test 'hipfftw_double_variants' (Fortran 2003 interfaces) - "

  pr = fftw_malloc(int(NBUF * 8, c_size_t))
  pc = fftw_malloc(int(NBUF * 16, c_size_t))
  pc2 = fftw_malloc(int(NBUF * 16, c_size_t))
  if (.not. c_associated(pr) .or. .not. c_associated(pc) .or. .not. c_associated(pc2)) then
    write(*,*) "FAILED! fftw_malloc returned a null pointer"
    call exit(1)
  end if
  call c_f_pointer(pr, x, [NBUF])
  call c_f_pointer(pc, y, [NBUF])
  call c_f_pointer(pc2, z, [NBUF])

  call fftw_set_timelimit(1.0d0)

  ! R2C, one transform of 8 points: 5 complex outputs.
  plan = fftw_plan_dft_r2c(1, c_loc(n1), pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft_r2c")
  call prep_r2c(8)
  call fftw_execute(plan)
  call check_r2c(1, 8, 5, "fftw_plan_dft_r2c")
  cost = fftw_cost(plan)
  if (cost < 0.0d0) then
    write(*,*) "FAILED! fftw_cost returned a negative cost: ", cost
    call exit(1)
  end if
  nadd = 0.0d0
  nmul = 0.0d0
  nfma = 0.0d0
  call fftw_flops(plan, c_loc(nadd), c_loc(nmul), c_loc(nfma))
  call fftw_print_plan(plan)
  call fftw_destroy_plan(plan)

  ! R2C 4 x 4: 4 x 3 complex outputs.
  plan = fftw_plan_dft_r2c_2d(4, 4, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft_r2c_2d")
  call prep_r2c(16)
  call fftw_execute(plan)
  call check_r2c(1, 16, 12, "fftw_plan_dft_r2c_2d")
  call fftw_destroy_plan(plan)

  ! R2C 2 x 4 x 4: 2 x 4 x 3 complex outputs.
  plan = fftw_plan_dft_r2c_3d(2, 4, 4, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft_r2c_3d")
  call prep_r2c(32)
  call fftw_execute(plan)
  call check_r2c(1, 32, 24, "fftw_plan_dft_r2c_3d")
  call fftw_destroy_plan(plan)

  ! Guru R2C: 2 batches of 8 points, real distance 8, complex distance 5.
  dims(1) = fftw_iodim(8, 1, 1)
  howmany_dims(1) = fftw_iodim(2, 8, 5)
  plan = fftw_plan_guru_dft_r2c(1, dims, 1, howmany_dims, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_guru_dft_r2c")
  call prep_r2c(16)
  call fftw_execute(plan)
  call check_r2c(2, 8, 5, "fftw_plan_guru_dft_r2c")
  call fftw_destroy_plan(plan)

  dims64(1) = fftw_iodim64(8_c_intptr_t, 1_c_intptr_t, 1_c_intptr_t)
  howmany_dims64(1) = fftw_iodim64(2_c_intptr_t, 8_c_intptr_t, 5_c_intptr_t)
  plan = fftw_plan_guru64_dft_r2c(1, dims64, 1, howmany_dims64, pr, pc, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_guru64_dft_r2c")
  call prep_r2c(16)
  call fftw_execute(plan)
  call check_r2c(2, 8, 5, "fftw_plan_guru64_dft_r2c")
  call fftw_destroy_plan(plan)

  ! C2R, one transform of 8 points from 5 complex inputs.
  plan = fftw_plan_dft_c2r(1, c_loc(n1), pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft_c2r")
  call prep_c2r(1, 8, 5)
  call fftw_execute(plan)
  call check_c2r(8, 8, "fftw_plan_dft_c2r")
  call fftw_destroy_plan(plan)

  plan = fftw_plan_dft_c2r_2d(4, 4, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft_c2r_2d")
  call prep_c2r(1, 16, 12)
  call fftw_execute(plan)
  call check_c2r(16, 16, "fftw_plan_dft_c2r_2d")
  call fftw_destroy_plan(plan)

  plan = fftw_plan_dft_c2r_3d(2, 4, 4, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft_c2r_3d")
  call prep_c2r(1, 32, 24)
  call fftw_execute(plan)
  call check_c2r(32, 32, "fftw_plan_dft_c2r_3d")
  call fftw_destroy_plan(plan)

  ! Guru C2R: 2 batches, complex distance 5, real distance 8.
  dims(1) = fftw_iodim(8, 1, 1)
  howmany_dims(1) = fftw_iodim(2, 5, 8)
  plan = fftw_plan_guru_dft_c2r(1, dims, 1, howmany_dims, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_guru_dft_c2r")
  call prep_c2r(2, 8, 5)
  call fftw_execute(plan)
  call check_c2r(16, 8, "fftw_plan_guru_dft_c2r")
  call fftw_destroy_plan(plan)

  dims64(1) = fftw_iodim64(8_c_intptr_t, 1_c_intptr_t, 1_c_intptr_t)
  howmany_dims64(1) = fftw_iodim64(2_c_intptr_t, 5_c_intptr_t, 8_c_intptr_t)
  plan = fftw_plan_guru64_dft_c2r(1, dims64, 1, howmany_dims64, pc, pr, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_guru64_dft_c2r")
  call prep_c2r(2, 8, 5)
  call fftw_execute(plan)
  call check_c2r(16, 8, "fftw_plan_guru64_dft_c2r")
  call fftw_destroy_plan(plan)

  ! C2C 4 x 4 through the rank-n entry point.
  plan = fftw_plan_dft(2, c_loc(n2), pc, pc2, FFTW_FORWARD, FFTW_ESTIMATE)
  call expect_plan("fftw_plan_dft")
  y(1:16) = (1.0d0, 0.0d0)
  z(:) = (-7.0d0, -7.0d0)
  call fftw_execute(plan)
  if (abs(z(1) - (16.0d0, 0.0d0)) > tol .or. maxval(abs(z(2:16))) > tol) then
    write(*,*) "FAILED! fftw_plan_dft: wrong spectrum"
    call exit(1)
  end if
  call fftw_destroy_plan(plan)

  call fftw_free(pr)
  call fftw_free(pc)
  call fftw_free(pc2)
  call fftw_cleanup()

  write(*,*) "PASSED!"

contains

  subroutine expect_plan(label)
    character(len=*), intent(in) :: label
    if (.not. c_associated(plan)) then
      write(*,*) "FAILED! ", label, " returned a null plan"
      call exit(1)
    end if
  end subroutine

  ! Ones in the first m reals, a sentinel in the complex buffer.
  subroutine prep_r2c(m)
    integer, intent(in) :: m
    x(:) = 0.0d0
    x(1:m) = 1.0d0
    y(:) = (-7.0d0, -7.0d0)
  end subroutine

  ! nbatch transforms of n points, ncb complex outputs each: n in bin 0.
  subroutine check_r2c(nbatch, n, ncb, label)
    integer, intent(in) :: nbatch, n, ncb
    character(len=*), intent(in) :: label
    integer :: b, k
    complex(c_double_complex) :: expected
    do b = 0, nbatch - 1
      do k = 1, ncb
        expected = (0.0d0, 0.0d0)
        if (k == 1) expected = cmplx(dble(n), 0.0d0, kind=c_double_complex)
        if (abs(y(b*ncb + k) - expected) > tol) then
          write(*,*) "FAILED! ", label, ": wrong output at batch ", b, " index ", k
          call exit(1)
        end if
      end do
    end do
  end subroutine

  ! n in bin 0 of each of the nbatch inputs of ncb complex values.
  subroutine prep_c2r(nbatch, n, ncb)
    integer, intent(in) :: nbatch, n, ncb
    integer :: b
    y(:) = (0.0d0, 0.0d0)
    do b = 0, nbatch - 1
      y(b*ncb + 1) = cmplx(dble(n), 0.0d0, kind=c_double_complex)
    end do
    x(:) = -7.0d0
  end subroutine

  ! The first m reals must all equal n.
  subroutine check_c2r(m, n, label)
    integer, intent(in) :: m, n
    character(len=*), intent(in) :: label
    if (maxval(abs(x(1:m) - dble(n))) > tol) then
      write(*,*) "FAILED! ", label, ": wrong output, max error ", maxval(abs(x(1:m) - dble(n)))
      call exit(1)
    end if
  end subroutine

end program hipfftw_double_variants
