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

! Checks C := alpha*A*B + beta*C in single precision (HIP_R_32F data,
! HIPBLAS_COMPUTE_32F) through gemmEx_64, the batched and strided batched gemmEx
! forms and every gemmExWithFlags form (flags HIPBLAS_GEMM_FLAGS_NONE), with
! nb = 3 problems of m = 3, n = 2, k = 4 and small integer data.
program gemm_ex_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'gemm_ex_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_ex()
  call run_exf()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_ex()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 3
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 3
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

    label = "hipblasGemmEx_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmEx_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, HIP_R_32F, lda_64, d_bb, HIP_R_32F, ldb_64, c_loc(s_beta), d_c, HIP_R_32F, &
        ldc_64, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasGemmBatchedEx"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmBatchedEx(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, c_loc(s_alpha), &
        p_a, HIP_R_32F, lda, p_bb, HIP_R_32F, ldb, c_loc(s_beta), p_c, HIP_R_32F, ldc, nb, &
        HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasGemmBatchedEx_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmBatchedEx_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), p_a, HIP_R_32F, lda_64, p_bb, HIP_R_32F, ldb_64, c_loc(s_beta), p_c, HIP_R_32F, &
        ldc_64, nb_64, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasGemmStridedBatchedEx"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmStridedBatchedEx(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, &
        c_loc(s_alpha), d_a, HIP_R_32F, lda, st_a, d_bb, HIP_R_32F, ldb, st_bb, c_loc(s_beta), d_c, &
        HIP_R_32F, ldc, st_c, nb, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasGemmStridedBatchedEx_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmStridedBatchedEx_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, HIP_R_32F, lda_64, st_a, d_bb, HIP_R_32F, ldb_64, st_bb, c_loc(s_beta), d_c, &
        HIP_R_32F, ldc_64, st_c, nb_64, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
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
  end subroutine run_ex

  subroutine run_exf()
    integer(c_int), parameter :: m = 3
    integer(c_int), parameter :: n = 2
    integer(c_int), parameter :: k = 4
    integer(c_int), parameter :: lda = 3
    integer(c_int), parameter :: ldb = 4
    integer(c_int), parameter :: ldc = 3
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

    label = "hipblasGemmExWithFlags"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmExWithFlags(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, c_loc(s_alpha), &
        d_a, HIP_R_32F, lda, d_bb, HIP_R_32F, ldb, c_loc(s_beta), d_c, HIP_R_32F, ldc, HIPBLAS_COMPUTE_32F, &
        HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasGemmExWithFlags_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmExWithFlags_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, k_64, &
        c_loc(s_alpha), d_a, HIP_R_32F, lda_64, d_bb, HIP_R_32F, ldb_64, c_loc(s_beta), d_c, HIP_R_32F, &
        ldc_64, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasGemmBatchedExWithFlags"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmBatchedExWithFlags(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, &
        c_loc(s_alpha), p_a, HIP_R_32F, lda, p_bb, HIP_R_32F, ldb, c_loc(s_beta), p_c, HIP_R_32F, ldc, nb, &
        HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasGemmBatchedExWithFlags_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmBatchedExWithFlags_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, n_64, &
        k_64, c_loc(s_alpha), p_a, HIP_R_32F, lda_64, p_bb, HIP_R_32F, ldb_64, c_loc(s_beta), p_c, &
        HIP_R_32F, ldc_64, nb_64, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasGemmStridedBatchedExWithFlags"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmStridedBatchedExWithFlags(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m, n, k, &
        c_loc(s_alpha), d_a, HIP_R_32F, lda, st_a, d_bb, HIP_R_32F, ldb, st_bb, c_loc(s_beta), d_c, &
        HIP_R_32F, ldc, st_c, nb, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasGemmStridedBatchedExWithFlags_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasGemmStridedBatchedExWithFlags_64(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, m_64, &
        n_64, k_64, c_loc(s_alpha), d_a, HIP_R_32F, lda_64, st_a, d_bb, HIP_R_32F, ldb_64, st_bb, &
        c_loc(s_beta), d_c, HIP_R_32F, ldc_64, st_c, nb_64, HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, &
        HIPBLAS_GEMM_FLAGS_NONE))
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
  end subroutine run_exf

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

end program gemm_ex_variants
