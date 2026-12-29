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

! Checks the QR factorization of the s/d/c/z geqrf routines and their batched
! and strided batched forms, with nb = 3 matrices A of 4 x 3 small integers: the
! host info must be 0, and Q = H(1) H(2) H(3) rebuilt on the host from the
! Householder vectors left below the diagonal and the returned tau
! (H(j) = I - tau(j) v v**H, v(j) = 1) times the R factor left in the upper
! triangle must give back A.
program geqrf_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'geqrf_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: lda = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_tau = 8
    integer(c_int64_t), parameter :: st_tau = ns_tau
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    real(c_float), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_tau(ns_tau, 0:nb-1)
    real(c_float), target :: h_tau(ns_tau*nb)
    type(c_ptr) :: d_tau = c_null_ptr, p_tau = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: g_tau(ns_tau, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_tau = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(mod(i*j + 3*i, 7) + 1 + b, im*(i - j), c_double)
        end do
      end do
      v_tau(:,b) = (0.0_c_double, 0.0_c_double)
    end do
    e_a = v_a


    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*4_c_size_t))
    call hipCheck(hipMalloc(d_tau, int(ns_tau*nb, c_size_t)*4_c_size_t))
    p_a = make_ptr_array(d_a, st_a*4_c_int64_t)
    p_tau = make_ptr_array(d_tau, st_tau*4_c_int64_t)

    label = "hipblasSgeqrfBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_tau = real(reshape(v_tau, [ns_tau*nb]), c_float)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasSgeqrfBatched(handle, m, n, p_a, lda, p_tau, c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasSgeqrfStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    h_tau = real(reshape(v_tau, [ns_tau*nb]), c_float)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasSgeqrfStridedBatched(handle, m, n, d_a, lda, st_a, d_tau, st_tau, &
        c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_tau))
    call hipCheck(hipFree(p_tau))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_tau = 8
    integer(c_int64_t), parameter :: st_tau = ns_tau
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    real(c_double), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_tau(ns_tau, 0:nb-1)
    real(c_double), target :: h_tau(ns_tau*nb)
    type(c_ptr) :: d_tau = c_null_ptr, p_tau = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: g_tau(ns_tau, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_tau = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(mod(i*j + 3*i, 7) + 1 + b, im*(i - j), c_double)
        end do
      end do
      v_tau(:,b) = (0.0_c_double, 0.0_c_double)
    end do
    e_a = v_a


    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_tau = make_ptr_array(d_tau, st_tau*8_c_int64_t)

    label = "hipblasDgeqrf"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_tau = real(reshape(v_tau, [ns_tau*nb]), c_double)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasDgeqrf(handle, m, n, d_a, lda, d_tau, c_loc(hinfo)))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, 1-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasDgeqrfBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_tau = real(reshape(v_tau, [ns_tau*nb]), c_double)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasDgeqrfBatched(handle, m, n, p_a, lda, p_tau, c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasDgeqrfStridedBatched"
    h_a = real(reshape(v_a, [ns_a*nb]), c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_tau = real(reshape(v_tau, [ns_tau*nb]), c_double)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasDgeqrfStridedBatched(handle, m, n, d_a, lda, st_a, d_tau, st_tau, &
        c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_tau))
    call hipCheck(hipFree(p_tau))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_tau = 8
    integer(c_int64_t), parameter :: st_tau = ns_tau
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    complex(c_float_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_tau(ns_tau, 0:nb-1)
    complex(c_float_complex), target :: h_tau(ns_tau*nb)
    type(c_ptr) :: d_tau = c_null_ptr, p_tau = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: g_tau(ns_tau, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_tau = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(mod(i*j + 3*i, 7) + 1 + b, im*(i - j), c_double)
        end do
      end do
      v_tau(:,b) = (0.0_c_double, 0.0_c_double)
    end do
    e_a = v_a


    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*8_c_size_t))
    call hipCheck(hipMalloc(d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t))
    p_a = make_ptr_array(d_a, st_a*8_c_int64_t)
    p_tau = make_ptr_array(d_tau, st_tau*8_c_int64_t)

    label = "hipblasCgeqrf"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_tau = cmplx(reshape(v_tau, [ns_tau*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasCgeqrf(handle, m, n, d_a, lda, d_tau, c_loc(hinfo)))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, 1-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasCgeqrfBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_tau = cmplx(reshape(v_tau, [ns_tau*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasCgeqrfBatched(handle, m, n, p_a, lda, p_tau, c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasCgeqrfStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    h_tau = cmplx(reshape(v_tau, [ns_tau*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasCgeqrfStridedBatched(handle, m, n, d_a, lda, st_a, d_tau, st_tau, &
        c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_tau))
    call hipCheck(hipFree(p_tau))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 4
    integer(c_int), parameter :: n = 3
    integer(c_int), parameter :: lda = 4
    integer(c_int64_t), parameter :: m_64 = m, n_64 = n, lda_64 = lda
    integer, parameter :: ns_a = 16
    integer(c_int64_t), parameter :: st_a = ns_a
    integer, parameter :: ns_tau = 8
    integer(c_int64_t), parameter :: st_tau = ns_tau
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_a(ns_a, 0:nb-1)
    complex(c_double) :: e_a(ns_a, 0:nb-1), g_a(ns_a, 0:nb-1)
    complex(c_double_complex), target :: h_a(ns_a*nb)
    type(c_ptr) :: d_a = c_null_ptr, p_a = c_null_ptr
    complex(c_double) :: v_tau(ns_tau, 0:nb-1)
    complex(c_double_complex), target :: h_tau(ns_tau*nb)
    type(c_ptr) :: d_tau = c_null_ptr, p_tau = c_null_ptr
    integer(c_int), target :: hinfo
    complex(c_double) :: g_tau(ns_tau, 0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_a = (0.0_c_double, 0.0_c_double)
    v_tau = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do j = 1, n
        do i = 1, m
          v_a(i+(j-1)*lda,b) = cmplx(mod(i*j + 3*i, 7) + 1 + b, im*(i - j), c_double)
        end do
      end do
      v_tau(:,b) = (0.0_c_double, 0.0_c_double)
    end do
    e_a = v_a


    call hipCheck(hipMalloc(d_a, int(ns_a*nb, c_size_t)*16_c_size_t))
    call hipCheck(hipMalloc(d_tau, int(ns_tau*nb, c_size_t)*16_c_size_t))
    p_a = make_ptr_array(d_a, st_a*16_c_int64_t)
    p_tau = make_ptr_array(d_tau, st_tau*16_c_int64_t)

    label = "hipblasZgeqrf"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_tau = cmplx(reshape(v_tau, [ns_tau*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasZgeqrf(handle, m, n, d_a, lda, d_tau, c_loc(hinfo)))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, 1-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasZgeqrfBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_tau = cmplx(reshape(v_tau, [ns_tau*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasZgeqrfBatched(handle, m, n, p_a, lda, p_tau, c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    label = "hipblasZgeqrfStridedBatched"
    h_a = cmplx(reshape(v_a, [ns_a*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    h_tau = cmplx(reshape(v_tau, [ns_tau*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_tau, c_loc(h_tau), int(ns_tau*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    hinfo = -99
    call hipblasCheck(hipblasZgeqrfStridedBatched(handle, m, n, d_a, lda, st_a, d_tau, st_tau, &
        c_loc(hinfo), nb))
    call hipCheck(hipDeviceSynchronize())
    if (hinfo /= 0) call fail(label)
    call hipCheck(hipMemcpy(c_loc(h_a), d_a, int(ns_a*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(h_tau), d_tau, int(ns_tau*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))
    g_a = reshape(cmplx(h_a, kind=c_double), [ns_a, nb])
    g_tau = reshape(cmplx(h_tau, kind=c_double), [ns_tau, nb])
    do b = 0, nb-1
      call check_qr(label, g_a(:,b), g_tau(:,b), v_a(:,b), m, n, lda, tol)
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_tau))
    call hipCheck(hipFree(p_tau))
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

  ! Rebuild Q = H(1) H(2) ... H(n) from the Householder vectors stored below the
  ! diagonal of the factored f (v(j) = 1, H(j) = I - tau(j) v v**H) and check that
  ! Q times the upper triangle R of f gives back the input a.
  subroutine check_qr(label, f, tau, a, m, n, lda, tol)
    character(len=*), intent(in) :: label
    complex(c_double), intent(in) :: f(*), tau(*), a(*)
    integer(c_int), intent(in) :: m, n, lda
    real(c_double), intent(in) :: tol
    complex(c_double) :: q(m, m), v(m), w(m), rr(m, n), aa(m, n)
    integer :: i, j
    q = (0.0_c_double, 0.0_c_double)
    do i = 1, m
      q(i,i) = (1.0_c_double, 0.0_c_double)
    end do
    do j = 1, n
      v = (0.0_c_double, 0.0_c_double)
      v(j) = (1.0_c_double, 0.0_c_double)
      v(j+1:m) = f(j+1+(j-1)*lda:m+(j-1)*lda)
      ! Q <- Q*H(j) = Q - tau(j)*(Q*v)*v**H
      w = matmul(q, v)
      do i = 1, m
        q(:,i) = q(:,i) - tau(j)*conjg(v(i))*w
      end do
    end do
    rr = (0.0_c_double, 0.0_c_double)
    do j = 1, n
      rr(1:j,j) = f(1+(j-1)*lda:j+(j-1)*lda)
      aa(:,j) = a(1+(j-1)*lda:m+(j-1)*lda)
    end do
    if (maxval(abs(matmul(q, rr) - aa)) > tol*maxval(abs(aa))) call fail(label)
  end subroutine check_qr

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

end program geqrf_variants
