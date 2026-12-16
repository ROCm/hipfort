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

! Checks C := alpha*A*B + beta*C (no transpose) for the h/s/d/c/z gemm routines,
! their ILP64 _64 forms and the batched and strided batched forms, with nb = 3
! problems of m = 3, n = 2, k = 4, lda = 4, ldb = 4, ldc = 5 and small integer
! data (exact in half precision, whose values are passed as binary16 bit
! patterns). The padding rows of C must be left untouched.
program gemm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'gemm_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, k_64 = k, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_c = 8
    integer(c_int64_t), parameter :: st_c = ns_c
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-3_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    integer(c_int16_t), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    integer(c_int16_t), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_c(ns_c, 0:nb-1)
    complex(c_double) :: e_c(ns_c, 0:nb-1), g_c(ns_c, 0:nb-1)
    integer(c_int16_t), target :: h_c(ns_c*nb)
    type(c_ptr) :: d_c = c_null_ptr, p_c = c_null_ptr
    integer(c_int16_t), target :: s_alpha
    complex(c_double) :: va_alpha
    integer(c_int16_t), target :: s_beta
    complex(c_double) :: va_beta
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, k
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i - l + b, im*(l - 1), c_double)
        end do
      end do
      do j = 1, n
        do l = 1, k
          v_bb(l+(j-1)*ldb,b) = cmplx(l + j - 2, -im*j, c_double)
        end do
        do i = 1, m
          v_c(i+(j-1)*ldc,b) = cmplx(i - j, im*b, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    va_beta = cmplx(-1.0_c_double, 0.5_c_double*im, c_double)
    s_alpha = to_half(real(va_alpha, c_double))
    va_alpha = cmplx(from_half(s_alpha), kind=c_double)
    s_beta = to_half(real(va_beta, c_double))
    va_beta = cmplx(from_half(s_beta), kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(v_a(i:i+(k-1)*lda:lda,b)*v_bb(1+(j-1)*ldb:k+(j-1)*ldb,b)) &
              + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*2_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*2_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*2_c_size_t))
    p_a = make_ptr_array(d_a, st_a*2_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*2_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*2_c_int64_t)

    label = "hipblasHgemm"
    h_a = to_half(real(reshape(v_a, [ns_a*nb]), c_double))
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_bb = to_half(real(reshape(v_bb, [ns_bb*nb]), c_double))
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_c = to_half(real(reshape(v_c, [ns_c*nb]), c_double))
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHgemm(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, c_loc(s_alpha), d_a, lda, &
        d_bb, ldb, c_loc(s_beta), d_c, ldc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(from_half(h_c), kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasHgemm_64"
    h_a = to_half(real(reshape(v_a, [ns_a*nb]), c_double))
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_bb = to_half(real(reshape(v_bb, [ns_bb*nb]), c_double))
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_c = to_half(real(reshape(v_c, [ns_c*nb]), c_double))
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHgemm_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, c_loc(s_alpha), &
        d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(from_half(h_c), kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasHgemmBatched"
    h_a = to_half(real(reshape(v_a, [ns_a*nb]), c_double))
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_bb = to_half(real(reshape(v_bb, [ns_bb*nb]), c_double))
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_c = to_half(real(reshape(v_c, [ns_c*nb]), c_double))
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHgemmBatched(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, c_loc(s_alpha), p_a, &
        lda, p_bb, ldb, c_loc(s_beta), p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(from_half(h_c), kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasHgemmBatched_64"
    h_a = to_half(real(reshape(v_a, [ns_a*nb]), c_double))
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_bb = to_half(real(reshape(v_bb, [ns_bb*nb]), c_double))
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_c = to_half(real(reshape(v_c, [ns_c*nb]), c_double))
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHgemmBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(from_half(h_c), kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasHgemmStridedBatched"
    h_a = to_half(real(reshape(v_a, [ns_a*nb]), c_double))
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_bb = to_half(real(reshape(v_bb, [ns_bb*nb]), c_double))
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_c = to_half(real(reshape(v_c, [ns_c*nb]), c_double))
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHgemmStridedBatched(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, &
        c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, c_loc(s_beta), d_c, ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(from_half(h_c), kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasHgemmStridedBatched_64"
    h_a = to_half(real(reshape(v_a, [ns_a*nb]), c_double))
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_bb = to_half(real(reshape(v_bb, [ns_bb*nb]), c_double))
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    h_c = to_half(real(reshape(v_c, [ns_c*nb]), c_double))
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasHgemmStridedBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, st_c, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(from_half(h_c), kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
  end subroutine run_h

  subroutine run_s()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, k_64 = k, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, k
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i - l + b, im*(l - 1), c_double)
        end do
      end do
      do j = 1, n
        do l = 1, k
          v_bb(l+(j-1)*ldb,b) = cmplx(l + j - 2, -im*j, c_double)
        end do
        do i = 1, m
          v_c(i+(j-1)*ldc,b) = cmplx(i - j, im*b, c_double)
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
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(v_a(i:i+(k-1)*lda:lda,b)*v_bb(1+(j-1)*ldb:k+(j-1)*ldb,b)) &
              + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*4_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*4_c_int64_t)

    label = "hipblasSgemm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemm_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, c_loc(s_alpha), &
        d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasSgemmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemmBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasSgemmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgemmStridedBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, st_c, nb_64))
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
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, k_64 = k, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, k
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i - l + b, im*(l - 1), c_double)
        end do
      end do
      do j = 1, n
        do l = 1, k
          v_bb(l+(j-1)*ldb,b) = cmplx(l + j - 2, -im*j, c_double)
        end do
        do i = 1, m
          v_c(i+(j-1)*ldc,b) = cmplx(i - j, im*b, c_double)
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
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(v_a(i:i+(k-1)*lda:lda,b)*v_bb(1+(j-1)*ldb:k+(j-1)*ldb,b)) &
              + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasDgemm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemm_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, c_loc(s_alpha), &
        d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasDgemmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemmBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDgemmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgemmStridedBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, st_c, nb_64))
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
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, k_64 = k, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, k
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i - l + b, im*(l - 1), c_double)
        end do
      end do
      do j = 1, n
        do l = 1, k
          v_bb(l+(j-1)*ldb,b) = cmplx(l + j - 2, -im*j, c_double)
        end do
        do i = 1, m
          v_c(i+(j-1)*ldc,b) = cmplx(i - j, im*b, c_double)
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
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(v_a(i:i+(k-1)*lda:lda,b)*v_bb(1+(j-1)*ldb:k+(j-1)*ldb,b)) &
              + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasCgemm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemm_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, c_loc(s_alpha), &
        d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasCgemmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemmBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCgemmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgemmStridedBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, st_c, nb_64))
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
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 5
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, k_64 = k, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do l = 1, k
        do i = 1, m
          v_a(i+(l-1)*lda,b) = cmplx(i - l + b, im*(l - 1), c_double)
        end do
      end do
      do j = 1, n
        do l = 1, k
          v_bb(l+(j-1)*ldb,b) = cmplx(l + j - 2, -im*j, c_double)
        end do
        do i = 1, m
          v_c(i+(j-1)*ldc,b) = cmplx(i - j, im*b, c_double)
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
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(v_a(i:i+(k-1)*lda:lda,b)*v_bb(1+(j-1)*ldb:k+(j-1)*ldb,b)) &
              + va_beta*v_c(i+(j-1)*ldc,b)
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*16_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*16_c_int64_t)

    label = "hipblasZgemm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemm_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, c_loc(s_alpha), &
        d_a, lda_64, d_bb, ldb_64, c_loc(s_beta), d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasZgemmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemmBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, c_loc(s_beta), p_c, ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZgemmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgemmStridedBatched_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, st_bb, c_loc(s_beta), d_c, ldc_64, st_c, nb_64))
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

end program gemm_variants
