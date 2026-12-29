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

! Checks C := A*diag(x) (side right) for the s/d/c/z dgmm routines, their ILP64
! _64 forms and the batched and strided batched forms, with nb = 3 problems of a
! 3 x 2 matrix of small integers with lda = 4, ldc = 5 (the padding rows of C
! must be left untouched).
program dgmm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'dgmm_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: ldc = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldc_64 = ldc, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    real(c_float), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j + b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
        v_x(j,b) = cmplx(j + 1, -im*b, c_double)
      end do
    end do
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          e_c(i+(j-1)*ldc,b) = v_a(i+(j-1)*lda,b)*v_x(j,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*4_c_int64_t)

    label = "hipblasSdgmm"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSdgmm(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, d_x, inc, d_c, ldc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasSdgmm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSdgmm_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, d_x, inc_64, &
        d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasSdgmmBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSdgmmBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, p_a, lda, p_x, inc, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSdgmmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSdgmmBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, p_a, lda_64, p_x, &
        inc_64, p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSdgmmStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSdgmmStridedBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, st_a, d_x, &
        inc, st_x, d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSdgmmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSdgmmStridedBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, &
        st_a, d_x, inc_64, st_x, d_c, ldc_64, st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldc_64 = ldc, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    real(c_double), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j + b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
        v_x(j,b) = cmplx(j + 1, -im*b, c_double)
      end do
    end do
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          e_c(i+(j-1)*ldc,b) = v_a(i+(j-1)*lda,b)*v_x(j,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasDdgmm"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDdgmm(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, d_x, inc, d_c, ldc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasDdgmm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDdgmm_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, d_x, inc_64, &
        d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasDdgmmBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDdgmmBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, p_a, lda, p_x, inc, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDdgmmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDdgmmBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, p_a, lda_64, p_x, &
        inc_64, p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDdgmmStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDdgmmStridedBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, st_a, d_x, &
        inc, st_x, d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDdgmmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDdgmmStridedBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, &
        st_a, d_x, inc_64, st_x, d_c, ldc_64, st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldc_64 = ldc, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    complex(c_float_complex), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j + b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
        v_x(j,b) = cmplx(j + 1, -im*b, c_double)
      end do
    end do
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          e_c(i+(j-1)*ldc,b) = v_a(i+(j-1)*lda,b)*v_x(j,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasCdgmm"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCdgmm(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, d_x, inc, d_c, ldc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasCdgmm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCdgmm_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, d_x, inc_64, &
        d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasCdgmmBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCdgmmBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, p_a, lda, p_x, inc, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCdgmmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCdgmmBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, p_a, lda_64, p_x, &
        inc_64, p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCdgmmStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCdgmmStridedBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, st_a, d_x, &
        inc, st_x, d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCdgmmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCdgmmStridedBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, &
        st_a, d_x, inc_64, st_x, d_c, ldc_64, st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldc_64 = ldc, inc_64 = inc
    integer, parameter :: ns_a = 8
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    complex(c_double_complex), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(i + j + b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
        v_x(j,b) = cmplx(j + 1, -im*b, c_double)
      end do
    end do
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          e_c(i+(j-1)*ldc,b) = v_a(i+(j-1)*lda,b)*v_x(j,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*16_c_int64_t)

    label = "hipblasZdgmm"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdgmm(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, d_x, inc, d_c, ldc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasZdgmm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdgmm_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, d_x, inc_64, &
        d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasZdgmmBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdgmmBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, p_a, lda, p_x, inc, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZdgmmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdgmmBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, p_a, lda_64, p_x, &
        inc_64, p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZdgmmStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdgmmStridedBatched(handle, HIPBLAS_SIDE_RIGHT, m, n, d_a, lda, st_a, d_x, &
        inc, st_x, d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZdgmmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZdgmmStridedBatched_64(handle, HIPBLAS_SIDE_RIGHT, m_64, n_64, d_a, lda_64, &
        st_a, d_x, inc_64, st_x, d_c, ldc_64, st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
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

end program dgmm_variants
