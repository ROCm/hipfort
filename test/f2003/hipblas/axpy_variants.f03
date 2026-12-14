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

! Checks y := alpha*x + y for the h/s/d/c/z axpy routines, their ILP64 _64
! forms and the batched and strided batched forms, on nb = 3 pairs of vectors of
! n = 5 small integers (exact in every precision, half included: the half values
! are passed as their binary16 bit patterns).
program axpy_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'axpy_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_h()
  call run_s()
  call run_d()
  call run_c()
  call run_z()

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
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    integer(c_int16_t), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    integer(c_int16_t), target :: s_alpha
    complex(c_double) :: va_alpha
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
    va_alpha = cmplx(2, im, c_double)
    s_alpha = to_half(real(va_alpha, c_double))
    va_alpha = cmplx(from_half(s_alpha), kind=c_double)
    e_y = v_y
    e_y = va_alpha*v_x + v_y

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*2_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*2_c_size_t))
    p_x = make_ptr_array(d_x, st_x*2_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*2_c_int64_t)

    label = "hipblasHaxpy"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHaxpy(handle, n, c_loc(s_alpha), d_x, inc, d_y, inc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(from_half(h_y), kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasHaxpy_64"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHaxpy_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(from_half(h_y), kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasHaxpyBatched"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHaxpyBatched(handle, n, c_loc(s_alpha), p_x, inc, p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(from_half(h_y), kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasHaxpyBatched_64"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHaxpyBatched_64(handle, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(from_half(h_y), kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasHaxpyStridedBatched"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHaxpyStridedBatched(handle, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, st_y, &
        nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(from_half(h_y), kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasHaxpyStridedBatched_64"
    h_x = to_half(real(reshape(v_x, [ns_x*nb]), c_double))
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_y = to_half(real(reshape(v_y, [ns_y*nb]), c_double))
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHaxpyStridedBatched_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, st_x, d_y, &
        inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(from_half(h_y), kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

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
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    real(c_float), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_float), target :: s_alpha
    complex(c_double) :: va_alpha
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
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_y = v_y
    e_y = va_alpha*v_x + v_y

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*4_c_size_t))
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*4_c_int64_t)

    label = "hipblasSaxpy_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSaxpy_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasSaxpyBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSaxpyBatched(handle, n, c_loc(s_alpha), p_x, inc, p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSaxpyBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSaxpyBatched_64(handle, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSaxpyStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSaxpyStridedBatched(handle, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, st_y, &
        nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSaxpyStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSaxpyStridedBatched_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, st_x, d_y, &
        inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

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
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    real(c_double), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_double), target :: s_alpha
    complex(c_double) :: va_alpha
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
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_y = v_y
    e_y = va_alpha*v_x + v_y

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasDaxpy_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDaxpy_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasDaxpyBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDaxpyBatched(handle, n, c_loc(s_alpha), p_x, inc, p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDaxpyBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDaxpyBatched_64(handle, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDaxpyStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDaxpyStridedBatched(handle, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, st_y, &
        nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDaxpyStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDaxpyStridedBatched_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, st_x, d_y, &
        inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_d

  subroutine run_c()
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
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_float_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_float_complex), target :: s_alpha
    complex(c_double) :: va_alpha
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
    va_alpha = cmplx(2, im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_y = v_y
    e_y = va_alpha*v_x + v_y

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasCaxpy_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCaxpy_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasCaxpyBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCaxpyBatched(handle, n, c_loc(s_alpha), p_x, inc, p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCaxpyBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCaxpyBatched_64(handle, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCaxpyStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCaxpyStridedBatched(handle, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, st_y, &
        nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCaxpyStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCaxpyStridedBatched_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, st_x, d_y, &
        inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_c

  subroutine run_z()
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
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double_complex), target :: s_alpha
    complex(c_double) :: va_alpha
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
    va_alpha = cmplx(2, im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_y = v_y
    e_y = va_alpha*v_x + v_y

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)

    label = "hipblasZaxpy_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZaxpy_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasZaxpyBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZaxpyBatched(handle, n, c_loc(s_alpha), p_x, inc, p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZaxpyBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZaxpyBatched_64(handle, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZaxpyStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZaxpyStridedBatched(handle, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, st_y, &
        nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZaxpyStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZaxpyStridedBatched_64(handle, n_64, c_loc(s_alpha), d_x, inc_64, st_x, d_y, &
        inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_z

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

end program axpy_variants
