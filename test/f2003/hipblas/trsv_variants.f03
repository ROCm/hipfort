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

! Checks the triangular solve A*x = b (upper, no transpose) of the s/d/c/z trsv
! routines, their ILP64 _64 forms and the batched and strided batched forms,
! with nb = 3 problems of order 3, lda = 4 and x stored with stride 2: b is
! built from a known x0 and, with a non-unit diagonal, x0 must come back. The
! _64 forms use a unit diagonal instead (the stored one, 2, must be ignored)
! and are checked against the host back substitution of b. The strict lower
! triangle of A holds 50 and the padding row 77; both must be ignored.
program trsv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'trsv_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double) :: e_xu(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > n) and past its last column
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    ! upper triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict lower triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, n
        do i = 1, n
          if (i < l) then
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
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      do i = 1, n
        v_x(1+(i-1)*inc,b) = sum(v_a(i+(i-1)*lda:i+(n-1)*lda:lda,b)*x0(i:n,b))
      end do
    end do
    e_x = v_x
    e_x(1:1+(n-1)*inc:inc,:) = x0
    ! The _64 forms use a unit diagonal, so the stored one must be ignored
    e_xu = v_x
    do b = 0, nb-1
      do i = n, 1, -1
        e_xu(1+(i-1)*inc,b) = v_x(1+(i-1)*inc,b) - &
            sum(v_a(i+i*lda:i+(n-1)*lda:lda,b)*e_xu(1+i*inc:1+(n-1)*inc:inc,b))
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)

    label = "hipblasStrsv_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_UNIT, &
        n_64, d_a, lda_64, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x, tol)

    label = "hipblasStrsvBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_a, lda, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasStrsvBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, p_a, lda_64, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    label = "hipblasStrsvStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_a, lda, st_a, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasStrsvStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasStrsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, d_a, lda_64, st_a, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double) :: e_xu(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > n) and past its last column
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    ! upper triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict lower triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, n
        do i = 1, n
          if (i < l) then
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
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      do i = 1, n
        v_x(1+(i-1)*inc,b) = sum(v_a(i+(i-1)*lda:i+(n-1)*lda:lda,b)*x0(i:n,b))
      end do
    end do
    e_x = v_x
    e_x(1:1+(n-1)*inc:inc,:) = x0
    ! The _64 forms use a unit diagonal, so the stored one must be ignored
    e_xu = v_x
    do b = 0, nb-1
      do i = n, 1, -1
        e_xu(1+(i-1)*inc,b) = v_x(1+(i-1)*inc,b) - &
            sum(v_a(i+i*lda:i+(n-1)*lda:lda,b)*e_xu(1+i*inc:1+(n-1)*inc:inc,b))
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)

    label = "hipblasDtrsv_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_UNIT, &
        n_64, d_a, lda_64, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x, tol)

    label = "hipblasDtrsvBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_a, lda, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasDtrsvBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, p_a, lda_64, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    label = "hipblasDtrsvStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_a, lda, st_a, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasDtrsvStridedBatched_64"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDtrsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, d_a, lda_64, st_a, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double) :: e_xu(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > n) and past its last column
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    ! upper triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict lower triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, n
        do i = 1, n
          if (i < l) then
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
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      do i = 1, n
        v_x(1+(i-1)*inc,b) = sum(v_a(i+(i-1)*lda:i+(n-1)*lda:lda,b)*x0(i:n,b))
      end do
    end do
    e_x = v_x
    e_x(1:1+(n-1)*inc:inc,:) = x0
    ! The _64 forms use a unit diagonal, so the stored one must be ignored
    e_xu = v_x
    do b = 0, nb-1
      do i = n, 1, -1
        e_xu(1+(i-1)*inc,b) = v_x(1+(i-1)*inc,b) - &
            sum(v_a(i+i*lda:i+(n-1)*lda:lda,b)*e_xu(1+i*inc:1+(n-1)*inc:inc,b))
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)

    label = "hipblasCtrsv_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_UNIT, &
        n_64, d_a, lda_64, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x, tol)

    label = "hipblasCtrsvBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_a, lda, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasCtrsvBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, p_a, lda_64, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    label = "hipblasCtrsvStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_a, lda, st_a, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasCtrsvStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCtrsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, d_a, lda_64, st_a, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: inc = 2
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda, inc_64 = inc
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    complex(c_double) :: e_xu(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    complex(c_double) :: x0(n, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    ! junk in the padding row of A (lda > n) and past its last column
    v_a = cmplx(77, -77*im, c_double)
    v_x = (0.0_c_double, 0.0_c_double)
    ! upper triangle of A: power-of-two diagonal, small off-diagonal integers,
    ! the strict lower triangle holds 50 and must never be read
    do b = 0, nb-1
      do l = 1, n
        do i = 1, n
          if (i < l) then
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
      do i = 1, n
        x0(i,b) = cmplx(i + b, im*(i - 2), c_double)
      end do
      do i = 1, n
        v_x(1+(i-1)*inc,b) = sum(v_a(i+(i-1)*lda:i+(n-1)*lda:lda,b)*x0(i:n,b))
      end do
    end do
    e_x = v_x
    e_x(1:1+(n-1)*inc:inc,:) = x0
    ! The _64 forms use a unit diagonal, so the stored one must be ignored
    e_xu = v_x
    do b = 0, nb-1
      do i = n, 1, -1
        e_xu(1+(i-1)*inc,b) = v_x(1+(i-1)*inc,b) - &
            sum(v_a(i+i*lda:i+(n-1)*lda:lda,b)*e_xu(1+i*inc:1+(n-1)*inc:inc,b))
      end do
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)

    label = "hipblasZtrsv_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, HIPBLAS_DIAG_UNIT, &
        n_64, d_a, lda_64, d_x, inc_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x, tol)

    label = "hipblasZtrsvBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, p_a, lda, p_x, inc, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasZtrsvBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, p_a, lda_64, p_x, inc_64, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    label = "hipblasZtrsvStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_NON_UNIT, n, d_a, lda, st_a, d_x, inc, st_x, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasZtrsvStridedBatched_64"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZtrsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
        HIPBLAS_DIAG_UNIT, n_64, d_a, lda_64, st_a, d_x, inc_64, st_x, nb_64))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_xu, ns_x*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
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

end program trsv_variants
