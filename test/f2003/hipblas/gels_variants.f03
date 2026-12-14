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

! Checks the least-squares solver of the s/d/c/z gels routines and their batched
! and strided batched forms (no transpose), with nb = 3 consistent overdetermined
! systems A*X = B, A of 4 x 3 with full rank and B = A*X0 for a known X0 with two
! columns: the host info and the device info must be 0 and the first 3 rows of
! each column of B must hold X0.
program gels_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'gels_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: nrhs = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, nrhs_64 = nrhs, lda_64 = lda, ldb_64 = ldb
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_dinfo = 1
    integer(c_int64_t), parameter :: st_dinfo = ns_dinfo
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    complex(c_double) :: e_bb(ns_bb, 0:nb-1), g_bb(ns_bb, 0:nb-1)
    real(c_float), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_dinfo(ns_dinfo, 0:nb-1)
    complex(c_double) :: e_dinfo(ns_dinfo, 0:nb-1), g_dinfo(ns_dinfo, 0:nb-1)
    integer(c_int), target :: h_dinfo(ns_dinfo*nb)
    type(c_ptr) :: d_dinfo = c_null_ptr, p_dinfo = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: x0(n, nrhs, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_dinfo = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i == j) then
            v_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else if (i < j) then
            v_a(i+(j-1)*lda,b) = cmplx(i + j - 1, im*(j - i), c_double)
          else
            v_a(i+(j-1)*lda,b) = cmplx(0, 0, c_double)
          end if
        end do
        v_a(m+(j-1)*lda,b) = cmplx(1, im, c_double)
      end do
      do r = 1, nrhs
        do j = 1, n
          x0(j,r,b) = cmplx(j + r, im*(j - r), c_double)
        end do
        do i = 1, m
          v_bb(i+(r-1)*ldb,b) = sum(v_a(i:i+(n-1)*lda:lda,b)*x0(:,r,b))
        end do
      end do
      v_dinfo(1,b) = -1
    end do
    e_bb = v_bb
    e_dinfo = v_dinfo
    e_dinfo = (0.0_c_double, 0.0_c_double)

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*4_c_int64_t)

    label = "hipblasSgels"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasSgels(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, d_bb, ldb, c_loc(hinfo), &
        d_dinfo))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo, tol)
    do b = 0, 1-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasSgelsBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasSgelsBatched(handle, HIPBLAS_OP_N, m, n, nrhs, p_a, lda, p_bb, ldb, &
        c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasSgelsStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasSgelsStridedBatched(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, st_a, d_bb, &
        ldb, st_bb, c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_dinfo))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: nrhs = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, nrhs_64 = nrhs, lda_64 = lda, ldb_64 = ldb
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_dinfo = 1
    integer(c_int64_t), parameter :: st_dinfo = ns_dinfo
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    complex(c_double) :: e_bb(ns_bb, 0:nb-1), g_bb(ns_bb, 0:nb-1)
    real(c_double), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_dinfo(ns_dinfo, 0:nb-1)
    complex(c_double) :: e_dinfo(ns_dinfo, 0:nb-1), g_dinfo(ns_dinfo, 0:nb-1)
    integer(c_int), target :: h_dinfo(ns_dinfo*nb)
    type(c_ptr) :: d_dinfo = c_null_ptr, p_dinfo = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: x0(n, nrhs, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_dinfo = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i == j) then
            v_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else if (i < j) then
            v_a(i+(j-1)*lda,b) = cmplx(i + j - 1, im*(j - i), c_double)
          else
            v_a(i+(j-1)*lda,b) = cmplx(0, 0, c_double)
          end if
        end do
        v_a(m+(j-1)*lda,b) = cmplx(1, im, c_double)
      end do
      do r = 1, nrhs
        do j = 1, n
          x0(j,r,b) = cmplx(j + r, im*(j - r), c_double)
        end do
        do i = 1, m
          v_bb(i+(r-1)*ldb,b) = sum(v_a(i:i+(n-1)*lda:lda,b)*x0(:,r,b))
        end do
      end do
      v_dinfo(1,b) = -1
    end do
    e_bb = v_bb
    e_dinfo = v_dinfo
    e_dinfo = (0.0_c_double, 0.0_c_double)

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)

    label = "hipblasDgels"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasDgels(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, d_bb, ldb, c_loc(hinfo), &
        d_dinfo))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo, tol)
    do b = 0, 1-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasDgelsBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasDgelsBatched(handle, HIPBLAS_OP_N, m, n, nrhs, p_a, lda, p_bb, ldb, &
        c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasDgelsStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = real(reshape(v_bb, [ns_bb*nb]), c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasDgelsStridedBatched(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, st_a, d_bb, &
        ldb, st_bb, c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_dinfo))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: nrhs = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, nrhs_64 = nrhs, lda_64 = lda, ldb_64 = ldb
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_dinfo = 1
    integer(c_int64_t), parameter :: st_dinfo = ns_dinfo
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    complex(c_double) :: e_bb(ns_bb, 0:nb-1), g_bb(ns_bb, 0:nb-1)
    complex(c_float_complex), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_dinfo(ns_dinfo, 0:nb-1)
    complex(c_double) :: e_dinfo(ns_dinfo, 0:nb-1), g_dinfo(ns_dinfo, 0:nb-1)
    integer(c_int), target :: h_dinfo(ns_dinfo*nb)
    type(c_ptr) :: d_dinfo = c_null_ptr, p_dinfo = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: x0(n, nrhs, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_dinfo = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i == j) then
            v_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else if (i < j) then
            v_a(i+(j-1)*lda,b) = cmplx(i + j - 1, im*(j - i), c_double)
          else
            v_a(i+(j-1)*lda,b) = cmplx(0, 0, c_double)
          end if
        end do
        v_a(m+(j-1)*lda,b) = cmplx(1, im, c_double)
      end do
      do r = 1, nrhs
        do j = 1, n
          x0(j,r,b) = cmplx(j + r, im*(j - r), c_double)
        end do
        do i = 1, m
          v_bb(i+(r-1)*ldb,b) = sum(v_a(i:i+(n-1)*lda:lda,b)*x0(:,r,b))
        end do
      end do
      v_dinfo(1,b) = -1
    end do
    e_bb = v_bb
    e_dinfo = v_dinfo
    e_dinfo = (0.0_c_double, 0.0_c_double)

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*8_c_int64_t)

    label = "hipblasCgels"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasCgels(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, d_bb, ldb, c_loc(hinfo), &
        d_dinfo))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo, tol)
    do b = 0, 1-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasCgelsBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasCgelsBatched(handle, HIPBLAS_OP_N, m, n, nrhs, p_a, lda, p_bb, ldb, &
        c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasCgelsStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasCgelsStridedBatched(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, st_a, d_bb, &
        ldb, st_bb, c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_dinfo))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: nrhs = 2
    integer(c_int), parameter :: lda = 4
    integer(c_int), parameter :: ldb = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, nrhs_64 = nrhs, lda_64 = lda, ldb_64 = ldb
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_bb = 8
    integer(c_int64_t), parameter :: st_bb = ns_bb
    integer, parameter :: ns_dinfo = 1
    integer(c_int64_t), parameter :: st_dinfo = ns_dinfo
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_bb(ns_bb, 0:nb-1)
    complex(c_double) :: e_bb(ns_bb, 0:nb-1), g_bb(ns_bb, 0:nb-1)
    complex(c_double_complex), target :: h_bb(ns_bb*nb)
    type(c_ptr) :: d_bb = c_null_ptr, p_bb = c_null_ptr
    complex(c_double) :: v_dinfo(ns_dinfo, 0:nb-1)
    complex(c_double) :: e_dinfo(ns_dinfo, 0:nb-1), g_dinfo(ns_dinfo, 0:nb-1)
    integer(c_int), target :: h_dinfo(ns_dinfo*nb)
    type(c_ptr) :: d_dinfo = c_null_ptr, p_dinfo = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: x0(n, nrhs, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_bb = (0.0_c_double, 0.0_c_double)
    v_dinfo = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, n
          if (i == j) then
            v_a(i+(j-1)*lda,b) = cmplx(4 + b, 0, c_double)
          else if (i < j) then
            v_a(i+(j-1)*lda,b) = cmplx(i + j - 1, im*(j - i), c_double)
          else
            v_a(i+(j-1)*lda,b) = cmplx(0, 0, c_double)
          end if
        end do
        v_a(m+(j-1)*lda,b) = cmplx(1, im, c_double)
      end do
      do r = 1, nrhs
        do j = 1, n
          x0(j,r,b) = cmplx(j + r, im*(j - r), c_double)
        end do
        do i = 1, m
          v_bb(i+(r-1)*ldb,b) = sum(v_a(i:i+(n-1)*lda:lda,b)*x0(:,r,b))
        end do
      end do
      v_dinfo(1,b) = -1
    end do
    e_bb = v_bb
    e_dinfo = v_dinfo
    e_dinfo = (0.0_c_double, 0.0_c_double)

    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_bb = make_ptr_array(d_bb, st_bb*16_c_int64_t)

    label = "hipblasZgels"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasZgels(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, d_bb, ldb, c_loc(hinfo), &
        d_dinfo))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo, tol)
    do b = 0, 1-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasZgelsBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasZgelsBatched(handle, HIPBLAS_OP_N, m, n, nrhs, p_a, lda, p_bb, ldb, &
        c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    label = "hipblasZgelsStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_bb = cmplx(reshape(v_bb, [ns_bb*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_bb, c_loc(h_bb), int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_dinfo = nint(real(reshape(v_dinfo, [ns_dinfo*nb])), c_int)
    call hipCheck(hipMemcpy(d_dinfo, c_loc(h_dinfo), int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasZgelsStridedBatched(handle, HIPBLAS_OP_N, m, n, nrhs, d_a, lda, st_a, d_bb, &
        ldb, st_bb, c_loc(hinfo), d_dinfo, nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_bb), d_bb, int(ns_bb*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_bb = reshape(cmplx(h_bb, kind=c_double), [ns_bb, nb])
    call hipCheck(hipMemcpy(c_loc(h_dinfo), d_dinfo, int(ns_dinfo*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_dinfo = reshape(cmplx(h_dinfo, kind=c_double), [ns_dinfo, nb])
    call check(label, g_dinfo, e_dinfo, ns_dinfo*nb, tol)
    do b = 0, nb-1
      do r = 1, nrhs
        call check(label, g_bb(1+(r-1)*ldb:n+(r-1)*ldb,b), x0(:,r,b), n, tol)
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_bb))
    call hipCheck(hipFree(p_bb))
    call hipCheck(hipFree(d_dinfo))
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

end program gels_variants
