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

! Checks the h/s/d/bf dot, c/z dotu and c/z dotc routines, their ILP64 _64
! forms and the batched and strided batched forms on nb = 3 pairs of vectors of
! n = 5 small integers: each result must be sum(x*y), with x conjugated for dotc.
! Half and bfloat16 values are passed as their bit patterns, and all sums are exact.
program dot_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'dot_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_h()
  call run_s()
  call run_d()
  call run_bf()
  call run_cu()
  call run_zu()
  call run_cc()
  call run_zc()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_h()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-3_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    integer(c_int16_t), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    integer(c_int16_t), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    integer(c_int16_t), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*2_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*2_c_size_t))
    p_x = make_ptr_array(d_x, st_x*2_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*2_c_int64_t)

    label = "hipblasHdot"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_half(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasHdot(handle, n, d_x, inc, d_y, inc, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_half(res), kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasHdot_64"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_half(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasHdot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_half(res), kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasHdotBatched"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_half(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasHdotBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_half(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasHdotBatched_64"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_half(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasHdotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_half(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasHdotStridedBatched"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_half(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasHdotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_half(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasHdotStridedBatched_64"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_half(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasHdotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_half(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_h

  subroutine run_s()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    real(c_float), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_float), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*4_c_size_t))
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*4_c_int64_t)

    label = "hipblasSdot_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSdot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasSdotBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSdotBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasSdotBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSdotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasSdotStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSdotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasSdotStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSdotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    real(c_double), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_double), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasDdot_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDdot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasDdotBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDdotBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDdotBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDdotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDdotStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDdotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDdotStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDdotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_d

  subroutine run_bf()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-2_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    integer(c_int16_t), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    integer(c_int16_t), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    integer(c_int16_t), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*2_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*2_c_size_t))
    p_x = make_ptr_array(d_x, st_x*2_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*2_c_int64_t)

    label = "hipblasBfdot"
    h_x = to_bf16(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_bf16(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_bf16(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasBfdot(handle, n, d_x, inc, d_y, inc, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_bf16(res), kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasBfdot_64"
    h_x = to_bf16(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_bf16(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_bf16(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasBfdot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_bf16(res), kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasBfdotBatched"
    h_x = to_bf16(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_bf16(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_bf16(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasBfdotBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_bf16(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasBfdotBatched_64"
    h_x = to_bf16(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_bf16(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_bf16(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasBfdotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_bf16(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasBfdotStridedBatched"
    h_x = to_bf16(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_bf16(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_bf16(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasBfdotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_bf16(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasBfdotStridedBatched_64"
    h_x = to_bf16(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_bf16(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    res = to_bf16(real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double))
    call hipblasCheck(hipblasBfdotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(from_bf16(res), kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_bf

  subroutine run_cu()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_float_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_float_complex), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasCdotu_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotu_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasCdotuBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotuBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasCdotuBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotuBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasCdotuStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotuStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasCdotuStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotuStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_cu

  subroutine run_zu()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double_complex), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)

    label = "hipblasZdotu_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotu_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasZdotuBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotuBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasZdotuBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotuBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasZdotuStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotuStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasZdotuStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotuStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_zu

  subroutine run_cc()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_float_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_float_complex), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .true.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasCdotc_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotc_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasCdotcBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotcBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasCdotcBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotcBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasCdotcStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotcStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasCdotcStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_float)
    call hipblasCheck(hipblasCdotcStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_cc

  subroutine run_zc()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double_complex), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    logical, parameter :: conj = .true.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i, im*(b + 1), c_double)
        v_y(i,b) = cmplx(b + 1, -im*i, c_double)
      end do
    end do
    do b = 0, nb-1
      if (conj) then
        e_res(b) = sum(conjg(v_x(:,b))*v_y(:,b))
      else
        e_res(b) = sum(v_x(:,b)*v_y(:,b))
      end if
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)

    label = "hipblasZdotc_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotc_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasZdotcBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotcBatched(handle, n, p_x, inc, p_y, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasZdotcBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotcBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasZdotcStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotcStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasZdotcStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = cmplx(cmplx(-7.0_c_double, 0.0_c_double, c_double), kind=c_double)
    call hipblasCheck(hipblasZdotcStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_zc

  ! Compare the first cnt entries of got and expected with a relative tolerance
  subroutine check(label, got, expected, cnt, tol)
    character(len=*), intent(in) :: label
    complex(c_double), intent(in) :: got(*), expected(*)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    integer :: i
    do i = 1, cnt
      if (abs(got(i) - expected(i)) > tol*max(1.0_c_double, abs(expected(i)))) then
        write(*,*) "FAILED! ", trim(label), " entry ", i, " got ", got(i), " expected ", expected(i)
        call exit(1)
      end if
    end do
  end subroutine check

  subroutine fail(label)
    character(len=*), intent(in) :: label
    write(*,*) "FAILED! ", trim(label)
    call exit(1)
  end subroutine fail

  ! Device array of nb device pointers base, base + stride_bytes, base + 2*stride_bytes, ...
  ! so a batched routine sees the same matrices as the strided batched one.
  function make_ptr_array(base, stride_bytes) result(dptr)
    type(c_ptr), intent(in) :: base
    integer(c_int64_t), intent(in) :: stride_bytes
    type(c_ptr) :: dptr
    type(c_ptr), target :: hp(nb)
    integer(c_intptr_t) :: addr
    integer :: b
    addr = transfer(base, addr)
    do b = 1, nb
      hp(b) = transfer(addr + int(b-1, c_intptr_t)*int(stride_bytes, c_intptr_t), base)
    end do
    dptr = c_null_ptr
    call hipCheck(hipMalloc(dptr, int(nb, c_size_t)*c_sizeof(hp(1))))
    call hipCheck(hipMemcpy(dptr, c_loc(hp(1)), int(nb, c_size_t)*c_sizeof(hp(1)), hipMemcpyHostToDevice))
  end function make_ptr_array

  ! IEEE binary16 bit pattern of v (exact for the small integers the test uses)
  elemental function to_half(v) result(h)
    real(c_double), intent(in) :: v
    integer(c_int16_t) :: h
    integer :: e, mant, bits
    real(c_double) :: a
    a = abs(v)
    if (a == 0.0_c_double) then
      bits = 0
    else
      e = exponent(a) - 1
      mant = nint((a/2.0_c_double**e - 1.0_c_double)*1024.0_c_double)
      bits = (e + 15)*1024 + mant
    end if
    if (v < 0.0_c_double) bits = bits + 32768
    if (bits > 32767) bits = bits - 65536
    h = int(bits, c_int16_t)
  end function to_half

  elemental function from_half(h) result(v)
    integer(c_int16_t), intent(in) :: h
    real(c_double) :: v
    integer :: bits, e, mant
    bits = int(h)
    if (bits < 0) bits = bits + 65536
    e = mod(bits/1024, 32)
    mant = mod(bits, 1024)
    if (e == 0) then
      v = real(mant, c_double)*2.0_c_double**(-24)
    else
      v = (1.0_c_double + real(mant, c_double)/1024.0_c_double)*2.0_c_double**(e - 15)
    end if
    if (bits >= 32768) v = -v
  end function from_half

  ! bfloat16 bit pattern of v: the upper half of the binary32 pattern (exact for small integers)
  elemental function to_bf16(v) result(h)
    real(c_double), intent(in) :: v
    integer(c_int16_t) :: h
    integer(c_int32_t) :: bits
    bits = ishft(transfer(real(v, c_float), 0_c_int32_t), -16)
    if (bits > 32767) bits = bits - 65536
    h = int(bits, c_int16_t)
  end function to_bf16

  elemental function from_bf16(h) result(v)
    integer(c_int16_t), intent(in) :: h
    real(c_double) :: v
    v = real(transfer(ishft(int(h, c_int32_t), 16), 0.0_c_float), c_double)
  end function from_bf16

end program dot_variants
