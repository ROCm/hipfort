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

! Checks the packed triangular solve A*x = b (upper, no transpose, non-unit
! diagonal) of the s/d/c/z tpsv routines, their ILP64 _64 forms and the batched
! and strided batched forms, with nb = 3 problems of order 3 (6 packed entries):
! b is built from a known x0, and x0 must come back.
program tpsv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'tpsv_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: np = 6
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, np_64 = np, inc_64 = inc
    integer, parameter :: ns_ap = 8
    integer(c_int64_t), parameter :: st_ap = ns_ap
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_ap(ns_ap, 0:nb-1)
    real(c_float), target :: h_ap(ns_ap*nb)
    type(c_ptr) :: d_ap = c_null_ptr, p_ap = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1), af(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_ap = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      af = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, j
          if (i == j) then
            af(i,j) = cmplx(2, 0, c_double)
          else
            af(i,j) = cmplx(i + j - b, im*(j - i), c_double)
          end if
          v_ap(i+(j*(j-1))/2,b) = af(i,j)
        end do
      end do
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      v_x(1:n,b) = matmul(af, x0(:,b))
    end do
    e_x = v_x
    e_x(1:n,:) = x0

    call hipCheck(hipMalloc(d_ap, int(ns_ap*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    p_ap = make_ptr_array(d_ap, st_ap*4_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)

    label = "hipblasStpsv"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStpsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, n, &
        d_ap, d_x, inc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasStpsv_64"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStpsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, &
        n_64, d_ap, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasStpsvBatched"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStpsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_ap, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasStpsvBatched_64"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStpsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, p_ap, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasStpsvStridedBatched"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStpsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_ap, st_ap, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasStpsvStridedBatched_64"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStpsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, d_ap, st_ap, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    call hipCheck(hipFree(d_ap))
    call hipCheck(hipFree(p_ap))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: np = 6
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, np_64 = np, inc_64 = inc
    integer, parameter :: ns_ap = 8
    integer(c_int64_t), parameter :: st_ap = ns_ap
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_ap(ns_ap, 0:nb-1)
    real(c_double), target :: h_ap(ns_ap*nb)
    type(c_ptr) :: d_ap = c_null_ptr, p_ap = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1), af(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_ap = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      af = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, j
          if (i == j) then
            af(i,j) = cmplx(2, 0, c_double)
          else
            af(i,j) = cmplx(i + j - b, im*(j - i), c_double)
          end if
          v_ap(i+(j*(j-1))/2,b) = af(i,j)
        end do
      end do
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      v_x(1:n,b) = matmul(af, x0(:,b))
    end do
    e_x = v_x
    e_x(1:n,:) = x0

    call hipCheck(hipMalloc(d_ap, int(ns_ap*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    p_ap = make_ptr_array(d_ap, st_ap*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)

    label = "hipblasDtpsv"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtpsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, n, &
        d_ap, d_x, inc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasDtpsv_64"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtpsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, &
        n_64, d_ap, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasDtpsvBatched"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtpsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_ap, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasDtpsvBatched_64"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtpsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, p_ap, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasDtpsvStridedBatched"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtpsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_ap, st_ap, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasDtpsvStridedBatched_64"
    h_ap = real(reshape(v_ap, [ns_ap*nb]), c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtpsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, d_ap, st_ap, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    call hipCheck(hipFree(d_ap))
    call hipCheck(hipFree(p_ap))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: np = 6
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, np_64 = np, inc_64 = inc
    integer, parameter :: ns_ap = 8
    integer(c_int64_t), parameter :: st_ap = ns_ap
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_ap(ns_ap, 0:nb-1)
    complex(c_float_complex), target :: h_ap(ns_ap*nb)
    type(c_ptr) :: d_ap = c_null_ptr, p_ap = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1), af(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_ap = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      af = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, j
          if (i == j) then
            af(i,j) = cmplx(2, 0, c_double)
          else
            af(i,j) = cmplx(i + j - b, im*(j - i), c_double)
          end if
          v_ap(i+(j*(j-1))/2,b) = af(i,j)
        end do
      end do
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      v_x(1:n,b) = matmul(af, x0(:,b))
    end do
    e_x = v_x
    e_x(1:n,:) = x0

    call hipCheck(hipMalloc(d_ap, int(ns_ap*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    p_ap = make_ptr_array(d_ap, st_ap*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)

    label = "hipblasCtpsv"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtpsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, n, &
        d_ap, d_x, inc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasCtpsv_64"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtpsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, &
        n_64, d_ap, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasCtpsvBatched"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtpsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_ap, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasCtpsvBatched_64"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtpsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, p_ap, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasCtpsvStridedBatched"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtpsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_ap, st_ap, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasCtpsvStridedBatched_64"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtpsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, d_ap, st_ap, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    call hipCheck(hipFree(d_ap))
    call hipCheck(hipFree(p_ap))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: np = 6
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, np_64 = np, inc_64 = inc
    integer, parameter :: ns_ap = 8
    integer(c_int64_t), parameter :: st_ap = ns_ap
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_ap(ns_ap, 0:nb-1)
    complex(c_double_complex), target :: h_ap(ns_ap*nb)
    type(c_ptr) :: d_ap = c_null_ptr, p_ap = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1), af(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_ap = (0.0_c_double, 0.0_c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      af = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, j
          if (i == j) then
            af(i,j) = cmplx(2, 0, c_double)
          else
            af(i,j) = cmplx(i + j - b, im*(j - i), c_double)
          end if
          v_ap(i+(j*(j-1))/2,b) = af(i,j)
        end do
      end do
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      v_x(1:n,b) = matmul(af, x0(:,b))
    end do
    e_x = v_x
    e_x(1:n,:) = x0

    call hipCheck(hipMalloc(d_ap, int(ns_ap*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    p_ap = make_ptr_array(d_ap, st_ap*16_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)

    label = "hipblasZtpsv"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtpsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, n, &
        d_ap, d_x, inc))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasZtpsv_64"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtpsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_NON_UNIT, &
        n_64, d_ap, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasZtpsvBatched"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtpsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_ap, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasZtpsvBatched_64"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtpsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, p_ap, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasZtpsvStridedBatched"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtpsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_ap, st_ap, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasZtpsvStridedBatched_64"
    h_ap = cmplx(reshape(v_ap, [ns_ap*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_ap, c_loc(h_ap), int(ns_ap*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtpsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n_64, d_ap, st_ap, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    call hipCheck(hipFree(d_ap))
    call hipCheck(hipFree(p_ap))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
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

end program tpsv_variants
