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

! Checks the LU factorization of the s/d/c/z getrf routines and their batched
! and strided batched forms, with nb = 3 matrices A = P**T*L*U of order 3, where
! L is unit lower triangular with 0.5 below the diagonal, U upper triangular with
! small integers and P the row interchanges ipiv = 3, 3, 3 / 2, 2, 3 / 1, 2, 3
! (applied in reverse order on the host). As every multiplier is below 1 in
! magnitude, partial pivoting must pick exactly these rows: the factors come
! back exactly, ipiv must match and info (on the device) must be 0.
program getrf_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'getrf_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: lda = 3
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_ipiv = 3
    integer(c_int64_t), parameter :: st_ipiv = ns_ipiv
    integer, parameter :: ns_info = 1
    integer(c_int64_t), parameter :: st_info = ns_info
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_ipiv(ns_ipiv, 0:nb-1)
    complex(c_double) :: e_ipiv(ns_ipiv, 0:nb-1), g_ipiv(ns_ipiv, 0:nb-1)
    integer(c_int), target :: h_ipiv(ns_ipiv*nb)
    type(c_ptr) :: d_ipiv = c_null_ptr, p_ipiv = c_null_ptr
    complex(c_double) :: v_info(ns_info, 0:nb-1)
    complex(c_double) :: e_info(ns_info, 0:nb-1), g_info(ns_info, 0:nb-1)
    integer(c_int), target :: h_info(ns_info*nb)
    type(c_ptr) :: d_info = c_null_ptr, p_info = c_null_ptr
    complex(c_double) :: lm(n, n), um(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_ipiv = (0.0_c_double, 0.0_c_double)
    v_info = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      lm = (0.0_c_double, 0.0_c_double)
      um = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, n
          if (i == j) then
            lm(i,j) = cmplx(1, 0, c_double)
            um(i,j) = cmplx(4 + b, 0, c_double)
          else if (i > j) then
            lm(i,j) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else
            um(i,j) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
      end do
      v_a(1:lda*n,b) = reshape(unpivot(matmul(lm, um), b), [lda*n])
      do i = 1, n
        v_ipiv(i,b) = 0
      end do
      v_info(1,b) = -1
    end do
    e_a = v_a
    e_ipiv = v_ipiv
    e_info = v_info
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i > j) then
            e_a(i+(j-1)*lda,b) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else if (i == j) then
            e_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else
            e_a(i+(j-1)*lda,b) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
        e_ipiv(j,b) = max(j, 3-b)
      end do
      e_info(1,b) = 0
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_info, int(ns_info*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)

    label = "hipblasSgetrf"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgetrf(handle, n, d_a, lda, d_ipiv, d_info))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info, tol)

    label = "hipblasSgetrfBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasSgetrfBatched(handle, n, p_a, lda, d_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_info))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 3
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_ipiv = 3
    integer(c_int64_t), parameter :: st_ipiv = ns_ipiv
    integer, parameter :: ns_info = 1
    integer(c_int64_t), parameter :: st_info = ns_info
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_ipiv(ns_ipiv, 0:nb-1)
    complex(c_double) :: e_ipiv(ns_ipiv, 0:nb-1), g_ipiv(ns_ipiv, 0:nb-1)
    integer(c_int), target :: h_ipiv(ns_ipiv*nb)
    type(c_ptr) :: d_ipiv = c_null_ptr, p_ipiv = c_null_ptr
    complex(c_double) :: v_info(ns_info, 0:nb-1)
    complex(c_double) :: e_info(ns_info, 0:nb-1), g_info(ns_info, 0:nb-1)
    integer(c_int), target :: h_info(ns_info*nb)
    type(c_ptr) :: d_info = c_null_ptr, p_info = c_null_ptr
    complex(c_double) :: lm(n, n), um(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_ipiv = (0.0_c_double, 0.0_c_double)
    v_info = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      lm = (0.0_c_double, 0.0_c_double)
      um = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, n
          if (i == j) then
            lm(i,j) = cmplx(1, 0, c_double)
            um(i,j) = cmplx(4 + b, 0, c_double)
          else if (i > j) then
            lm(i,j) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else
            um(i,j) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
      end do
      v_a(1:lda*n,b) = reshape(unpivot(matmul(lm, um), b), [lda*n])
      do i = 1, n
        v_ipiv(i,b) = 0
      end do
      v_info(1,b) = -1
    end do
    e_a = v_a
    e_ipiv = v_ipiv
    e_info = v_info
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i > j) then
            e_a(i+(j-1)*lda,b) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else if (i == j) then
            e_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else
            e_a(i+(j-1)*lda,b) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
        e_ipiv(j,b) = max(j, 3-b)
      end do
      e_info(1,b) = 0
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_info, int(ns_info*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)

    label = "hipblasDgetrf"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgetrf(handle, n, d_a, lda, d_ipiv, d_info))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info, tol)

    label = "hipblasDgetrfBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgetrfBatched(handle, n, p_a, lda, d_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    label = "hipblasDgetrfStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasDgetrfStridedBatched(handle, n, d_a, lda, st_a, d_ipiv, st_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_info))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 3
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_ipiv = 3
    integer(c_int64_t), parameter :: st_ipiv = ns_ipiv
    integer, parameter :: ns_info = 1
    integer(c_int64_t), parameter :: st_info = ns_info
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_ipiv(ns_ipiv, 0:nb-1)
    complex(c_double) :: e_ipiv(ns_ipiv, 0:nb-1), g_ipiv(ns_ipiv, 0:nb-1)
    integer(c_int), target :: h_ipiv(ns_ipiv*nb)
    type(c_ptr) :: d_ipiv = c_null_ptr, p_ipiv = c_null_ptr
    complex(c_double) :: v_info(ns_info, 0:nb-1)
    complex(c_double) :: e_info(ns_info, 0:nb-1), g_info(ns_info, 0:nb-1)
    integer(c_int), target :: h_info(ns_info*nb)
    type(c_ptr) :: d_info = c_null_ptr, p_info = c_null_ptr
    complex(c_double) :: lm(n, n), um(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_ipiv = (0.0_c_double, 0.0_c_double)
    v_info = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      lm = (0.0_c_double, 0.0_c_double)
      um = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, n
          if (i == j) then
            lm(i,j) = cmplx(1, 0, c_double)
            um(i,j) = cmplx(4 + b, 0, c_double)
          else if (i > j) then
            lm(i,j) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else
            um(i,j) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
      end do
      v_a(1:lda*n,b) = reshape(unpivot(matmul(lm, um), b), [lda*n])
      do i = 1, n
        v_ipiv(i,b) = 0
      end do
      v_info(1,b) = -1
    end do
    e_a = v_a
    e_ipiv = v_ipiv
    e_info = v_info
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i > j) then
            e_a(i+(j-1)*lda,b) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else if (i == j) then
            e_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else
            e_a(i+(j-1)*lda,b) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
        e_ipiv(j,b) = max(j, 3-b)
      end do
      e_info(1,b) = 0
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_info, int(ns_info*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)

    label = "hipblasCgetrf"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgetrf(handle, n, d_a, lda, d_ipiv, d_info))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info, tol)

    label = "hipblasCgetrfBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgetrfBatched(handle, n, p_a, lda, d_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    label = "hipblasCgetrfStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasCgetrfStridedBatched(handle, n, d_a, lda, st_a, d_ipiv, st_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_info))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 3
    integer(c_int64_t), parameter :: n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_ipiv = 3
    integer(c_int64_t), parameter :: st_ipiv = ns_ipiv
    integer, parameter :: ns_info = 1
    integer(c_int64_t), parameter :: st_info = ns_info
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_ipiv(ns_ipiv, 0:nb-1)
    complex(c_double) :: e_ipiv(ns_ipiv, 0:nb-1), g_ipiv(ns_ipiv, 0:nb-1)
    integer(c_int), target :: h_ipiv(ns_ipiv*nb)
    type(c_ptr) :: d_ipiv = c_null_ptr, p_ipiv = c_null_ptr
    complex(c_double) :: v_info(ns_info, 0:nb-1)
    complex(c_double) :: e_info(ns_info, 0:nb-1), g_info(ns_info, 0:nb-1)
    integer(c_int), target :: h_info(ns_info*nb)
    type(c_ptr) :: d_info = c_null_ptr, p_info = c_null_ptr
    complex(c_double) :: lm(n, n), um(n, n)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_ipiv = (0.0_c_double, 0.0_c_double)
    v_info = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      lm = (0.0_c_double, 0.0_c_double)
      um = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        do i = 1, n
          if (i == j) then
            lm(i,j) = cmplx(1, 0, c_double)
            um(i,j) = cmplx(4 + b, 0, c_double)
          else if (i > j) then
            lm(i,j) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else
            um(i,j) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
      end do
      v_a(1:lda*n,b) = reshape(unpivot(matmul(lm, um), b), [lda*n])
      do i = 1, n
        v_ipiv(i,b) = 0
      end do
      v_info(1,b) = -1
    end do
    e_a = v_a
    e_ipiv = v_ipiv
    e_info = v_info
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i > j) then
            e_a(i+(j-1)*lda,b) = cmplx(0.5_c_double, 0.0_c_double, c_double)
          else if (i == j) then
            e_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else
            e_a(i+(j-1)*lda,b) = cmplx(i + j - 1, 0, c_double)
          end if
        end do
        e_ipiv(j,b) = max(j, 3-b)
      end do
      e_info(1,b) = 0
    end do

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_info, int(ns_info*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)

    label = "hipblasZgetrf"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgetrf(handle, n, d_a, lda, d_ipiv, d_info))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info, tol)

    label = "hipblasZgetrfBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgetrfBatched(handle, n, p_a, lda, d_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    label = "hipblasZgetrfStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_ipiv = nint(real(reshape(v_ipiv, [ns_ipiv*nb])), c_int)
    call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_info = nint(real(reshape(v_info, [ns_info*nb])), c_int)
    call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasZgetrfStridedBatched(handle, n, d_a, lda, st_a, d_ipiv, st_ipiv, d_info, nb))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    call check(label, g_a, e_a, ns_a*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_ipiv), d_ipiv, int(ns_ipiv*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_ipiv = reshape(cmplx(h_ipiv, kind=c_double), [ns_ipiv, nb])
    call check(label, g_ipiv, e_ipiv, ns_ipiv*nb, tol)
    call hipCheck(hipMemcpy(c_loc(h_info), d_info, int(ns_info*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_info = reshape(cmplx(h_info, kind=c_double), [ns_info, nb])
    call check(label, g_info, e_info, ns_info*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_info))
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

  ! P**T*x for the row interchanges ipiv(k) = max(k, 3-b) of batch entry b: the
  ! interchanges are undone in reverse order, so getrf must find them again.
  function unpivot(x, b) result(y)
    complex(c_double), intent(in) :: x(:,:)
    integer, intent(in) :: b
    complex(c_double) :: y(size(x,1), size(x,2))
    integer :: k, l
    y = x
    do k = size(x,1), 1, -1
      l = max(k, 3-b)
      if (l /= k) y([k,l],:) = y([l,k],:)
    end do
  end function unpivot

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

end program getrf_variants
