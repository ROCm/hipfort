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

! Checks the plane rotation x := c*x + s*y, y := c*y - conj(s)*x of the s/d/c/z
! rot routines (real c, s of the vector type) and zd rot (real c and s), their
! ILP64 _64 forms and the batched and strided batched forms, on nb = 3 pairs of
! vectors of n = 5 entries, with c = 0.5 and s = 0.75 (+ 0.5i for c/z).
program rot_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rot_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()
  call run_zd()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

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
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    real(c_float), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_float), target :: s_c
    complex(c_double) :: va_c
    real(c_float), target :: s_s
    complex(c_double) :: va_s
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
    va_c = cmplx(0.5_c_double, 0.0_c_double, c_double)
    va_s = cmplx(0.75_c_double, 0.5_c_double*im, c_double)
    s_c = real(va_c, c_float)
    va_c = cmplx(s_c, kind=c_double)
    s_s = real(va_s, c_float)
    va_s = cmplx(s_s, kind=c_double)
    e_x = v_x
    e_y = v_y
    e_x = va_c*v_x + va_s*v_y
    e_y = va_c*v_y - conjg(va_s)*v_x

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*4_c_size_t))
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*4_c_int64_t)

    label = "hipblasSrot"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSrot(handle, n, d_x, inc, d_y, inc, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasSrot_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSrot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasSrotBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSrotBatched(handle, n, p_x, inc, p_y, inc, c_loc(s_c), c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSrotBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSrotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, c_loc(s_c), c_loc(s_s), &
        nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSrotStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSrotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, c_loc(s_c), &
        c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSrotStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSrotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        c_loc(s_c), c_loc(s_s), nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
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
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    real(c_double), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_double), target :: s_c
    complex(c_double) :: va_c
    real(c_double), target :: s_s
    complex(c_double) :: va_s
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
    va_c = cmplx(0.5_c_double, 0.0_c_double, c_double)
    va_s = cmplx(0.75_c_double, 0.5_c_double*im, c_double)
    s_c = real(va_c, c_double)
    va_c = cmplx(s_c, kind=c_double)
    s_s = real(va_s, c_double)
    va_s = cmplx(s_s, kind=c_double)
    e_x = v_x
    e_y = v_y
    e_x = va_c*v_x + va_s*v_y
    e_y = va_c*v_y - conjg(va_s)*v_x

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasDrot"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDrot(handle, n, d_x, inc, d_y, inc, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasDrot_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDrot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasDrotBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDrotBatched(handle, n, p_x, inc, p_y, inc, c_loc(s_c), c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDrotBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDrotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, c_loc(s_c), c_loc(s_s), &
        nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDrotStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDrotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, c_loc(s_c), &
        c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDrotStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDrotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        c_loc(s_c), c_loc(s_s), nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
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
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_float_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_float), target :: s_c
    complex(c_double) :: va_c
    complex(c_float_complex), target :: s_s
    complex(c_double) :: va_s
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
    va_c = cmplx(0.5_c_double, 0.0_c_double, c_double)
    va_s = cmplx(0.75_c_double, 0.5_c_double*im, c_double)
    s_c = real(va_c, c_float)
    va_c = cmplx(s_c, kind=c_double)
    s_s = cmplx(va_s, kind=c_float)
    va_s = cmplx(s_s, kind=c_double)
    e_x = v_x
    e_y = v_y
    e_x = va_c*v_x + va_s*v_y
    e_y = va_c*v_y - conjg(va_s)*v_x

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasCrot"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCrot(handle, n, d_x, inc, d_y, inc, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasCrot_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCrot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasCrotBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCrotBatched(handle, n, p_x, inc, p_y, inc, c_loc(s_c), c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCrotBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCrotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, c_loc(s_c), c_loc(s_s), &
        nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCrotStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCrotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, c_loc(s_c), &
        c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCrotStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCrotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        c_loc(s_c), c_loc(s_s), nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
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
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_double), target :: s_c
    complex(c_double) :: va_c
    complex(c_double_complex), target :: s_s
    complex(c_double) :: va_s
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
    va_c = cmplx(0.5_c_double, 0.0_c_double, c_double)
    va_s = cmplx(0.75_c_double, 0.5_c_double*im, c_double)
    s_c = real(va_c, c_double)
    va_c = cmplx(s_c, kind=c_double)
    s_s = cmplx(va_s, kind=c_double)
    va_s = cmplx(s_s, kind=c_double)
    e_x = v_x
    e_y = v_y
    e_x = va_c*v_x + va_s*v_y
    e_y = va_c*v_y - conjg(va_s)*v_x

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)

    label = "hipblasZrot"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZrot(handle, n, d_x, inc, d_y, inc, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasZrot_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZrot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasZrotBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZrotBatched(handle, n, p_x, inc, p_y, inc, c_loc(s_c), c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZrotBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZrotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, c_loc(s_c), c_loc(s_s), &
        nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZrotStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZrotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, c_loc(s_c), &
        c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZrotStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZrotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        c_loc(s_c), c_loc(s_s), nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_z

  subroutine run_zd()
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
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_double), target :: s_c
    complex(c_double) :: va_c
    real(c_double), target :: s_s
    complex(c_double) :: va_s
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
    va_c = cmplx(0.5_c_double, 0.0_c_double, c_double)
    va_s = cmplx(0.75_c_double, 0.5_c_double*im, c_double)
    s_c = real(va_c, c_double)
    va_c = cmplx(s_c, kind=c_double)
    s_s = real(va_s, c_double)
    va_s = cmplx(s_s, kind=c_double)
    e_x = v_x
    e_y = v_y
    e_x = va_c*v_x + va_s*v_y
    e_y = va_c*v_y - conjg(va_s)*v_x

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)

    label = "hipblasZdrot"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdrot(handle, n, d_x, inc, d_y, inc, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasZdrot_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdrot_64(handle, n_64, d_x, inc_64, d_y, inc_64, c_loc(s_c), c_loc(s_s)))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasZdrotBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdrotBatched(handle, n, p_x, inc, p_y, inc, c_loc(s_c), c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZdrotBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdrotBatched_64(handle, n_64, p_x, inc_64, p_y, inc_64, c_loc(s_c), &
        c_loc(s_s), nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZdrotStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdrotStridedBatched(handle, n, d_x, inc, st_x, d_y, inc, st_y, c_loc(s_c), &
        c_loc(s_s), nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZdrotStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdrotStridedBatched_64(handle, n_64, d_x, inc_64, st_x, d_y, inc_64, st_y, &
        c_loc(s_c), c_loc(s_s), nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_zd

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

end program rot_variants
