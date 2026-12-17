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

! Checks C := alpha*A**H*B (side left, lower, conjugate transpose, which is the
! transpose for s/d, non-unit diagonal, out of place) for the s/d/c/z trmm
! routines, their ILP64 _64 forms and the batched and strided batched forms,
! with nb = 3 problems of m = 3, n = 2, lda = 6, ldb = 5, ldc = 4. The strict
! upper triangle of A holds 50 and must be ignored, and the padding rows of C
! must be left untouched.
program trmm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'trmm_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: ldb = 5
    integer(c_int), parameter :: ldc = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 10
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    ! lower triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict upper triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          if (i > l) then
            v_a(i+(l-1)*lda,b) = cmplx(i + l - b, im*(l - i), c_double)
          else if (i == l) then
            v_a(i+(l-1)*lda,b) = cmplx(2, 0, c_double)
          else
            v_a(i+(l-1)*lda,b) = cmplx(50, 0, c_double)
          end if
        end do
      end do
    end do
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i + j - b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          ! op(A)(i,l) = conjg(A(l,i)), nonzero for l >= i
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(conjg(v_a(i+(i-1)*lda:m+(i-1)*lda,b))*v_bb(i+(j-1)*ldb:m+(j-1)*ldb,b))
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*4_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*4_c_int64_t)

    label = "hipblasStrmm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrmm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasStrmmBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrmmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), p_a, lda, p_bb, ldb, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasStrmmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrmmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, p_c, &
        ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasStrmmStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrmmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, d_c, &
        ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasStrmmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrmmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, &
        st_bb, d_c, ldc_64, st_c, nb_64))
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
    integer(c_int), parameter :: ldb = 5
    integer(c_int), parameter :: ldc = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 10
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    ! lower triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict upper triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          if (i > l) then
            v_a(i+(l-1)*lda,b) = cmplx(i + l - b, im*(l - i), c_double)
          else if (i == l) then
            v_a(i+(l-1)*lda,b) = cmplx(2, 0, c_double)
          else
            v_a(i+(l-1)*lda,b) = cmplx(50, 0, c_double)
          end if
        end do
      end do
    end do
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i + j - b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          ! op(A)(i,l) = conjg(A(l,i)), nonzero for l >= i
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(conjg(v_a(i+(i-1)*lda:m+(i-1)*lda,b))*v_bb(i+(j-1)*ldb:m+(j-1)*ldb,b))
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasDtrmm_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrmm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasDtrmmBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrmmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), p_a, lda, p_bb, ldb, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDtrmmBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrmmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, p_c, &
        ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDtrmmStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrmmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, d_c, &
        ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasDtrmmStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = real(reshape(v_c, [ns_c*nb]), c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrmmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, &
        st_bb, d_c, ldc_64, st_c, nb_64))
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
    integer(c_int), parameter :: ldb = 5
    integer(c_int), parameter :: ldc = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 10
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    ! lower triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict upper triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          if (i > l) then
            v_a(i+(l-1)*lda,b) = cmplx(i + l - b, im*(l - i), c_double)
          else if (i == l) then
            v_a(i+(l-1)*lda,b) = cmplx(2, 0, c_double)
          else
            v_a(i+(l-1)*lda,b) = cmplx(50, 0, c_double)
          end if
        end do
      end do
    end do
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i + j - b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          ! op(A)(i,l) = conjg(A(l,i)), nonzero for l >= i
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(conjg(v_a(i+(i-1)*lda:m+(i-1)*lda,b))*v_bb(i+(j-1)*ldb:m+(j-1)*ldb,b))
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*8_c_int64_t)

    label = "hipblasCtrmm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrmm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasCtrmmBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrmmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), p_a, lda, p_bb, ldb, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCtrmmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrmmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, p_c, &
        ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCtrmmStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrmmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, d_c, &
        ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasCtrmmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrmmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, &
        st_bb, d_c, ldc_64, st_c, nb_64))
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
    integer(c_int), parameter :: ldb = 5
    integer(c_int), parameter :: ldc = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda, ldb_64 = ldb, ldc_64 = ldc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 10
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
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_c = (0.0_c_double, 0.0_c_double)
    ! lower triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict upper triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, m
        do i = 1, m
          if (i > l) then
            v_a(i+(l-1)*lda,b) = cmplx(i + l - b, im*(l - i), c_double)
          else if (i == l) then
            v_a(i+(l-1)*lda,b) = cmplx(2, 0, c_double)
          else
            v_a(i+(l-1)*lda,b) = cmplx(50, 0, c_double)
          end if
        end do
      end do
    end do
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_bb(i+(j-1)*ldb,b) = cmplx(i + j - b, im*(i - j), c_double)
          v_c(i+(j-1)*ldc,b) = cmplx(77, 0, c_double)
        end do
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = cmplx(va_alpha, kind=c_double)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_c = v_c
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          ! op(A)(i,l) = conjg(A(l,i)), nonzero for l >= i
          e_c(i+(j-1)*ldc,b) = va_alpha*sum(conjg(v_a(i+(i-1)*lda:m+(i-1)*lda,b))*v_bb(i+(j-1)*ldb:m+(j-1)*ldb,b))
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_c, int(ns_c*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*16_c_int64_t)
    p_c = make_ptr_array(d_c, st_c*16_c_int64_t)

    label = "hipblasZtrmm_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrmm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, d_bb, ldb_64, d_c, ldc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c, tol)

    label = "hipblasZtrmmBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrmmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, HIPBLAS_OP_C, &
        HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), p_a, lda, p_bb, ldb, p_c, ldc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZtrmmBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrmmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), p_a, lda_64, p_bb, ldb_64, p_c, &
        ldc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZtrmmStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrmmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m, n, c_loc(s_alpha), d_a, lda, st_a, d_bb, ldb, st_bb, d_c, &
        ldc, st_c, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_c), d_c, int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_c = reshape(cmplx(h_c, kind=c_double), [ns_c, nb])
    call check(label, g_c, e_c, ns_c*nb, tol)

    label = "hipblasZtrmmStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_c = cmplx(reshape(v_c, [ns_c*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(ns_c*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrmmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_LOWER, &
        HIPBLAS_OP_C, HIPBLAS_DIAG_NON_UNIT, m_64, n_64, c_loc(s_alpha), d_a, lda_64, st_a, d_bb, ldb_64, &
        st_bb, d_c, ldc_64, st_c, nb_64))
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

end program trmm_variants
