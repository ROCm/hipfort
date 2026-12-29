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

! Checks C := alpha*A*B + beta*C (side left, A symmetric with its upper triangle
! referenced) for the s/d/c/z symm routines, their ILP64 _64 forms and the batched
! and strided batched forms, with nb = 3 problems of m = 3, n = 2, lda = 6,
! ldb = 4, ldc = 5. The lower triangle of A holds values that differ from the
! upper one and must be ignored, and the padding rows of C must be left untouched.
program symm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'symm_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: lda = 6
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    real(c_float), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    real(c_float), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    real(c_float), target :: s_alpha
    complex(c_double) :: va_alpha
    real(c_float), target :: s_beta
    complex(c_double) :: va_beta
    complex(c_double) :: acc
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i + 2*l + b, im*(l - i), c_double)
        end do
      end do
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i - j, im*j, c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(j + b, -im, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = real(va_alpha, c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = real(va_beta, c_float)
    va_beta = cmplx(s_beta, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          acc = (0.0_c_double, 0.0_c_double)
          do l = 1, m
            acc = acc + v_a(min(i,l)+(max(i,l)-1)*lda,b)*v_bb(l+(j-1)*ldb,b)
          end do
          e_c(i+(j-1)*ldc,b) = va_alpha*acc + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*4_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*4_c_int64_t)

    label = "hipblasSsymm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSsymm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, n_64, &
        c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasSsymmBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSsymmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), p_a, lda, p_bb, ldb, c_loc(s_beta), p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSsymmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSsymmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, &
        n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSsymmStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSsymmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, c_loc(s_beta), d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSsymmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSsymmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
        m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, &
        st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 6
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    real(c_double), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    real(c_double), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    real(c_double), target :: s_alpha
    complex(c_double) :: va_alpha
    real(c_double), target :: s_beta
    complex(c_double) :: va_beta
    complex(c_double) :: acc
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i + 2*l + b, im*(l - i), c_double)
        end do
      end do
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i - j, im*j, c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(j + b, -im, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = real(va_alpha, c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = real(va_beta, c_double)
    va_beta = cmplx(s_beta, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          acc = (0.0_c_double, 0.0_c_double)
          do l = 1, m
            acc = acc + v_a(min(i,l)+(max(i,l)-1)*lda,b)*v_bb(l+(j-1)*ldb,b)
          end do
          e_c(i+(j-1)*ldc,b) = va_alpha*acc + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasDsymm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDsymm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, n_64, &
        c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasDsymmBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDsymmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), p_a, lda, p_bb, ldb, c_loc(s_beta), p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDsymmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDsymmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, &
        n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDsymmStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDsymmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, c_loc(s_beta), d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDsymmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDsymmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
        m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, &
        st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 6
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    complex(c_float_complex), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    complex(c_float_complex), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    complex(c_float_complex), target :: s_alpha
    complex(c_double) :: va_alpha
    complex(c_float_complex), target :: s_beta
    complex(c_double) :: va_beta
    complex(c_double) :: acc
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i + 2*l + b, im*(l - i), c_double)
        end do
      end do
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i - j, im*j, c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(j + b, -im, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = cmplx(va_beta, kind=c_float)
    va_beta = cmplx(s_beta, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          acc = (0.0_c_double, 0.0_c_double)
          do l = 1, m
            acc = acc + v_a(min(i,l)+(max(i,l)-1)*lda,b)*v_bb(l+(j-1)*ldb,b)
          end do
          e_c(i+(j-1)*ldc,b) = va_alpha*acc + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasCsymm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCsymm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, n_64, &
        c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasCsymmBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCsymmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), p_a, lda, p_bb, ldb, c_loc(s_beta), p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCsymmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCsymmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, &
        n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCsymmStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCsymmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, c_loc(s_beta), d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCsymmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCsymmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
        m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, &
        st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: lda = 6
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    complex(c_double_complex), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    complex(c_double_complex), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    complex(c_double_complex), target :: s_alpha
    complex(c_double) :: va_alpha
    complex(c_double_complex), target :: s_beta
    complex(c_double) :: va_beta
    complex(c_double) :: acc
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i + 2*l + b, im*(l - i), c_double)
        end do
      end do
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i - j, im*j, c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(j + b, -im, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    s_beta = cmplx(va_beta, kind=c_double)
    va_beta = cmplx(s_beta, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          acc = (0.0_c_double, 0.0_c_double)
          do l = 1, m
            acc = acc + v_a(min(i,l)+(max(i,l)-1)*lda,b)*v_bb(l+(j-1)*ldb,b)
          end do
          e_c(i+(j-1)*ldc,b) = va_alpha*acc + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*16_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*16_c_int64_t)

    label = "hipblasZsymm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZsymm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, n_64, &
        c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasZsymmBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZsymmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), p_a, lda, p_bb, ldb, c_loc(s_beta), p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZsymmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZsymmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m_64, &
        n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZsymmStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZsymmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, m, n, &
        c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, c_loc(s_beta), d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZsymmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZsymmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
        m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, &
        st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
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

end program symm_variants
