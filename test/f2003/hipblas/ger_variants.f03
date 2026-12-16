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

! Checks the rank-1 update A := alpha*x*y**T + A of the s/d ger routines and
! A := alpha*x*y**H + A of the c/z gerc routines, their ILP64 _64 forms and the
! batched and strided batched forms, with nb = 3 problems of a 3 x 2 matrix
! stored with lda = 4 (the junk padding row must be left untouched) and x, y
! read with stride 2.
program ger_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'ger_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    real(c_float), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    real(c_float), target :: s_alpha
    complex(c_double) :: va_alpha
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    do b = 0, nb-1
      do i = 1, m
        v_x(1+(i-1)*inc,b) = cmplx(i + b, im*i, c_double)
      end do
      do j = 1, n
        v_y(1+(j-1)*inc,b) = cmplx(j - b, -im*(j + 1), c_double)
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i*j, im*(i - j), c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_a = v_a
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          if (conj) then
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*conjg(v_y(1+(j-1)*inc,b))
          else
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*v_y(1+(j-1)*inc,b)
          end if
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*4_c_int64_t)
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)

    label = "hipblasSger_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSger_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64, d_a, &
        lda_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)

    label = "hipblasSgerBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgerBatched(handle, m, n, c_loc(s_alpha), p_x, inc, p_y, inc, p_a, lda, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasSgerBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgerBatched_64(handle, m_64, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, &
        p_a, lda_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasSgerStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgerStridedBatched(handle, m, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, &
        st_y, d_a, lda, st_a, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasSgerStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgerStridedBatched_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, st_x, &
        d_y, inc_64, st_y, d_a, lda_64, st_a, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    real(c_double), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    real(c_double), target :: s_alpha
    complex(c_double) :: va_alpha
    logical, parameter :: conj = .false.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    do b = 0, nb-1
      do i = 1, m
        v_x(1+(i-1)*inc,b) = cmplx(i + b, im*i, c_double)
      end do
      do j = 1, n
        v_y(1+(j-1)*inc,b) = cmplx(j - b, -im*(j + 1), c_double)
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i*j, im*(i - j), c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_a = v_a
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          if (conj) then
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*conjg(v_y(1+(j-1)*inc,b))
          else
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*v_y(1+(j-1)*inc,b)
          end if
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)

    label = "hipblasDger_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDger_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64, d_a, &
        lda_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)

    label = "hipblasDgerBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgerBatched(handle, m, n, c_loc(s_alpha), p_x, inc, p_y, inc, p_a, lda, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasDgerBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgerBatched_64(handle, m_64, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, &
        p_a, lda_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasDgerStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgerStridedBatched(handle, m, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, &
        st_y, d_a, lda, st_a, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasDgerStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgerStridedBatched_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, st_x, &
        d_y, inc_64, st_y, d_a, lda_64, st_a, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_float_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_float_complex), target :: s_alpha
    complex(c_double) :: va_alpha
    logical, parameter :: conj = .true.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    do b = 0, nb-1
      do i = 1, m
        v_x(1+(i-1)*inc,b) = cmplx(i + b, im*i, c_double)
      end do
      do j = 1, n
        v_y(1+(j-1)*inc,b) = cmplx(j - b, -im*(j + 1), c_double)
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i*j, im*(i - j), c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_a = v_a
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          if (conj) then
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*conjg(v_y(1+(j-1)*inc,b))
          else
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*v_y(1+(j-1)*inc,b)
          end if
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)

    label = "hipblasCgerc"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgerc(handle, m, n, c_loc(s_alpha), d_x, inc, d_y, inc, d_a, lda))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)

    label = "hipblasCgerc_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgerc_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64, d_a, &
        lda_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)

    label = "hipblasCgercBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgercBatched(handle, m, n, c_loc(s_alpha), p_x, inc, p_y, inc, p_a, lda, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasCgercBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgercBatched_64(handle, m_64, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, &
        p_a, lda_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasCgercStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgercStridedBatched(handle, m, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, &
        st_y, d_a, lda, st_a, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasCgercStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgercStridedBatched_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, st_x, &
        d_y, inc_64, st_y, d_a, lda_64, st_a, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double_complex), target :: s_alpha
    complex(c_double) :: va_alpha
    logical, parameter :: conj = .true.
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    do b = 0, nb-1
      do i = 1, m
        v_x(1+(i-1)*inc,b) = cmplx(i + b, im*i, c_double)
      end do
      do j = 1, n
        v_y(1+(j-1)*inc,b) = cmplx(j - b, -im*(j + 1), c_double)
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i*j, im*(i - j), c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_a = v_a
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          if (conj) then
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*conjg(v_y(1+(j-1)*inc,b))
          else
            e_a(i+(j-1)*lda,b) = v_a(i+(j-1)*lda,b) + va_alpha*v_x(1+(i-1)*inc,b)*v_y(1+(j-1)*inc,b)
          end if
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)

    label = "hipblasZgerc"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgerc(handle, m, n, c_loc(s_alpha), d_x, inc, d_y, inc, d_a, lda))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)

    label = "hipblasZgerc_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgerc_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, d_y, inc_64, d_a, &
        lda_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)

    label = "hipblasZgercBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgercBatched(handle, m, n, c_loc(s_alpha), p_x, inc, p_y, inc, p_a, lda, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasZgercBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgercBatched_64(handle, m_64, n_64, c_loc(s_alpha), p_x, inc_64, p_y, inc_64, &
        p_a, lda_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasZgercStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgercStridedBatched(handle, m, n, c_loc(s_alpha), d_x, inc, st_x, d_y, inc, &
        st_y, d_a, lda, st_a, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    label = "hipblasZgercStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgercStridedBatched_64(handle, m_64, n_64, c_loc(s_alpha), d_x, inc_64, st_x, &
        d_y, inc_64, st_y, d_a, lda_64, st_a, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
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

end program ger_variants
