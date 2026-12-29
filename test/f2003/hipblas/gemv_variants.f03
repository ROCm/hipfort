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

! Checks y := alpha*A*x + beta*y (no transpose) for the s/d/c/z gemv routines,
! their ILP64 _64 forms and the batched and strided batched forms, with nb = 3
! problems of a 3 x 2 matrix A of small integers stored with lda = 4 (junk in
! the padding row) and x, y read with stride 2 (the gaps of y must be left
! untouched).
program gemv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'gemv_variants' (Fortran 2003 interfaces) - "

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
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    real(c_float), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_float), target :: s_alpha
    complex(c_double) :: va_alpha
    real(c_float), target :: s_beta
    complex(c_double) :: va_beta
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j - 1 + b, im*(i - j), c_double)
        end do
        v_x(1+(j-1)*inc,b) = cmplx(j, -im*b, c_double)
      end do
      do i = 1, m
        v_y(1+(i-1)*inc,b) = cmplx(b + 1, im, c_double)
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = real(va_alpha, c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = real(va_beta, c_float)
    va_beta = cmplx(s_beta, kind=c_double)
    e_y = v_y
    do b = 0, nb-1
      do i = 1, m
        e_y(1+(i-1)*inc,b) = va_alpha*sum(v_a(i:i+(n-1)*lda:lda,b)*v_x(1:1+(n-1)*inc:inc,b)) &
            + va_beta*v_y(1+(i-1)*inc,b)
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*4_c_int64_t)

    label = "hipblasSgemv_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemv_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_x, &
        inc_64, c_loc(s_beta), d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasSgemvBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemvBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), p_a, lda, p_x, inc, &
        c_loc(s_beta), p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSgemvBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemvBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), p_a, lda_64, &
        p_x, inc_64, c_loc(s_beta), p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSgemvStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemvStridedBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), d_a, lda, &
        st_a, d_x, inc, st_x, c_loc(s_beta), d_y, inc, st_y, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasSgemvStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemvStridedBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, &
        lda_64, st_a, d_x, inc_64, st_x, c_loc(s_beta), d_y, inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    real(c_double), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    real(c_double), target :: s_alpha
    complex(c_double) :: va_alpha
    real(c_double), target :: s_beta
    complex(c_double) :: va_beta
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j - 1 + b, im*(i - j), c_double)
        end do
        v_x(1+(j-1)*inc,b) = cmplx(j, -im*b, c_double)
      end do
      do i = 1, m
        v_y(1+(i-1)*inc,b) = cmplx(b + 1, im, c_double)
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = real(va_alpha, c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = real(va_beta, c_double)
    va_beta = cmplx(s_beta, kind=c_double)
    e_y = v_y
    do b = 0, nb-1
      do i = 1, m
        e_y(1+(i-1)*inc,b) = va_alpha*sum(v_a(i:i+(n-1)*lda:lda,b)*v_x(1:1+(n-1)*inc:inc,b)) &
            + va_beta*v_y(1+(i-1)*inc,b)
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasDgemv_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemv_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_x, &
        inc_64, c_loc(s_beta), d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasDgemvBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemvBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), p_a, lda, p_x, inc, &
        c_loc(s_beta), p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDgemvBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemvBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), p_a, lda_64, &
        p_x, inc_64, c_loc(s_beta), p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDgemvStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemvStridedBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), d_a, lda, &
        st_a, d_x, inc, st_x, c_loc(s_beta), d_y, inc, st_y, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasDgemvStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = real(reshape(v_y, [ns_y*nb]), c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemvStridedBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, &
        lda_64, st_a, d_x, inc_64, st_x, c_loc(s_beta), d_y, inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_float_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_float_complex), target :: s_alpha
    complex(c_double) :: va_alpha
    complex(c_float_complex), target :: s_beta
    complex(c_double) :: va_beta
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j - 1 + b, im*(i - j), c_double)
        end do
        v_x(1+(j-1)*inc,b) = cmplx(j, -im*b, c_double)
      end do
      do i = 1, m
        v_y(1+(i-1)*inc,b) = cmplx(b + 1, im, c_double)
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = cmplx(va_beta, kind=c_float)
    va_beta = cmplx(s_beta, kind=c_double)
    e_y = v_y
    do b = 0, nb-1
      do i = 1, m
        e_y(1+(i-1)*inc,b) = va_alpha*sum(v_a(i:i+(n-1)*lda:lda,b)*v_x(1:1+(n-1)*inc:inc,b)) &
            + va_beta*v_y(1+(i-1)*inc,b)
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*8_c_int64_t)

    label = "hipblasCgemv_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemv_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_x, &
        inc_64, c_loc(s_beta), d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasCgemvBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemvBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), p_a, lda, p_x, inc, &
        c_loc(s_beta), p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCgemvBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemvBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), p_a, lda_64, &
        p_x, inc_64, c_loc(s_beta), p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCgemvStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemvStridedBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), d_a, lda, &
        st_a, d_x, inc, st_x, c_loc(s_beta), d_y, inc, st_y, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasCgemvStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemvStridedBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, &
        lda_64, st_a, d_x, inc_64, st_x, c_loc(s_beta), d_y, inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_y = 8
    integer(c_int64_t), parameter :: st_y = ns_y
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_y(ns_y, 0:nb-1)
    complex(c_double) :: e_y(ns_y, 0:nb-1), g_y(ns_y, 0:nb-1)
    complex(c_double_complex), target :: h_y(ns_y*nb)
    type(c_ptr) :: d_y = c_null_ptr, p_y = c_null_ptr
    complex(c_double_complex), target :: s_alpha
    complex(c_double) :: va_alpha
    complex(c_double_complex), target :: s_beta
    complex(c_double) :: va_beta
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > m)
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_y = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j - 1 + b, im*(i - j), c_double)
        end do
        v_x(1+(j-1)*inc,b) = cmplx(j, -im*b, c_double)
      end do
      do i = 1, m
        v_y(1+(i-1)*inc,b) = cmplx(b + 1, im, c_double)
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = cmplx(va_beta, kind=c_double)
    va_beta = cmplx(s_beta, kind=c_double)
    e_y = v_y
    do b = 0, nb-1
      do i = 1, m
        e_y(1+(i-1)*inc,b) = va_alpha*sum(v_a(i:i+(n-1)*lda:lda,b)*v_x(1:1+(n-1)*inc:inc,b)) &
            + va_beta*v_y(1+(i-1)*inc,b)
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_y, int(ns_y*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_y = make_ptr_array(d_y, st_y*16_c_int64_t)

    label = "hipblasZgemv_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemv_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_x, &
        inc_64, c_loc(s_beta), d_y, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y, tol)

    label = "hipblasZgemvBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemvBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), p_a, lda, p_x, inc, &
        c_loc(s_beta), p_y, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZgemvBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemvBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), p_a, lda_64, &
        p_x, inc_64, c_loc(s_beta), p_y, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZgemvStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemvStridedBatched(handle, HIPBLAS_OP_N, m, n, c_loc(s_alpha), d_a, lda, &
        st_a, d_x, inc, st_x, c_loc(s_beta), d_y, inc, st_y, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    label = "hipblasZgemvStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_y = cmplx(reshape(v_y, [ns_y*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemvStridedBatched_64(handle, HIPBLAS_OP_N, m_64, n_64, c_loc(s_alpha), d_a, &
        lda_64, st_a, d_x, inc_64, st_x, c_loc(s_beta), d_y, inc_64, st_y, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_y), d_y, int(ns_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_y = reshape(cmplx(h_y, kind=c_double), [ns_y, nb])
    call check(label, g_y, e_y, ns_y*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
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

end program gemv_variants
