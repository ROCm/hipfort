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

!!!!!!!!!!!!!!
! larfg and larfg_64 in all precisions (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/auxiliary.html
!
! Each call generates the Householder reflector H of w = (alpha, x). The check
! rebuilds H from tau and the returned vector and verifies H^H*w = (beta, 0, 0)
! with beta the returned alpha and |beta| = ||w||.
!!!!!!!!!!!!!!
!
program rocsolver_larfg_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_larfg_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: n = 3, incx = 1
    integer(c_int64_t), parameter :: n64 = 3, incx64 = 1
    real(c_float), target :: hW(n)
    type(c_ptr) :: dAlpha, dX, dTau
    real(c_double), parameter :: tol = 1.0d-3

    ! w = (alpha, x)
    hW = real((/3, 1, 2/), c_float)
    call dalloc(dAlpha, 1, 4_c_size_t)
    call dalloc(dX, n - 1, 4_c_size_t)
    call dalloc(dTau, 1, 4_c_size_t)

    call put_s(dAlpha, hW(1), 1)
    call put_s(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_slarfg(handle, n, dAlpha, dX, incx, dTau))
    call check_larfg_s(hW, dAlpha, dX, dTau, tol, "slarfg")

    call put_s(dAlpha, hW(1), 1)
    call put_s(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_slarfg_64(handle, n64, dAlpha, dX, incx64, dTau))
    call check_larfg_s(hW, dAlpha, dX, dTau, tol, "slarfg_64")

    call hipCheck(hipFree(dAlpha))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dTau))
  end subroutine run_s

  subroutine check_larfg_s(hW, dAlpha, dX, dTau, tol, what)
    ! With v = (1, x_out) and H = I - tau*v*v^H: H^H*w = (beta, 0, ..., 0) and |beta| = ||w||
    real(c_float), intent(in) :: hW(:)
    type(c_ptr), intent(in) :: dAlpha, dX, dTau
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float), target :: hBeta(1), hTau(1), v(size(hW)), y(size(hW))
    integer(c_int) :: nn
    nn = size(hW)
    call get_s(hBeta, dAlpha, 1)
    call get_s(hTau, dTau, 1)
    v(1) = 1
    call get_s(v(2), dX, nn - 1)
    y = hW - hTau(1) * v * dot_product(v, hW)
    call check_err(real(abs(y(1) - hBeta(1)), c_double), tol, what // " beta")
    call check_err(real(maxval(abs(y(2:nn))), c_double), tol, what // " annihilated entries")
    call check_err(real(abs(abs(hBeta(1)) - sqrt(sum(abs(hW)**2))), c_double), tol, what // " norm")
  end subroutine check_larfg_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3, incx = 1
    integer(c_int64_t), parameter :: n64 = 3, incx64 = 1
    real(c_double), target :: hW(n)
    type(c_ptr) :: dAlpha, dX, dTau
    real(c_double), parameter :: tol = 1.0d-10

    ! w = (alpha, x)
    hW = real((/3, 1, 2/), c_double)
    call dalloc(dAlpha, 1, 8_c_size_t)
    call dalloc(dX, n - 1, 8_c_size_t)
    call dalloc(dTau, 1, 8_c_size_t)

    call put_d(dAlpha, hW(1), 1)
    call put_d(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_dlarfg(handle, n, dAlpha, dX, incx, dTau))
    call check_larfg_d(hW, dAlpha, dX, dTau, tol, "dlarfg")

    call put_d(dAlpha, hW(1), 1)
    call put_d(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_dlarfg_64(handle, n64, dAlpha, dX, incx64, dTau))
    call check_larfg_d(hW, dAlpha, dX, dTau, tol, "dlarfg_64")

    call hipCheck(hipFree(dAlpha))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dTau))
  end subroutine run_d

  subroutine check_larfg_d(hW, dAlpha, dX, dTau, tol, what)
    ! With v = (1, x_out) and H = I - tau*v*v^H: H^H*w = (beta, 0, ..., 0) and |beta| = ||w||
    real(c_double), intent(in) :: hW(:)
    type(c_ptr), intent(in) :: dAlpha, dX, dTau
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double), target :: hBeta(1), hTau(1), v(size(hW)), y(size(hW))
    integer(c_int) :: nn
    nn = size(hW)
    call get_d(hBeta, dAlpha, 1)
    call get_d(hTau, dTau, 1)
    v(1) = 1
    call get_d(v(2), dX, nn - 1)
    y = hW - hTau(1) * v * dot_product(v, hW)
    call check_err(real(abs(y(1) - hBeta(1)), c_double), tol, what // " beta")
    call check_err(real(maxval(abs(y(2:nn))), c_double), tol, what // " annihilated entries")
    call check_err(real(abs(abs(hBeta(1)) - sqrt(sum(abs(hW)**2))), c_double), tol, what // " norm")
  end subroutine check_larfg_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3, incx = 1
    integer(c_int64_t), parameter :: n64 = 3, incx64 = 1
    complex(c_float_complex), target :: hW(n)
    type(c_ptr) :: dAlpha, dX, dTau
    real(c_double), parameter :: tol = 1.0d-3

    ! w = (alpha, x)
    hW = cmplx((/3, 1, 2/), (/1, -1, 0/), kind=c_float)
    call dalloc(dAlpha, 1, 8_c_size_t)
    call dalloc(dX, n - 1, 8_c_size_t)
    call dalloc(dTau, 1, 8_c_size_t)

    call put_c(dAlpha, hW(1), 1)
    call put_c(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_clarfg(handle, n, dAlpha, dX, incx, dTau))
    call check_larfg_c(hW, dAlpha, dX, dTau, tol, "clarfg")

    call put_c(dAlpha, hW(1), 1)
    call put_c(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_clarfg_64(handle, n64, dAlpha, dX, incx64, dTau))
    call check_larfg_c(hW, dAlpha, dX, dTau, tol, "clarfg_64")

    call hipCheck(hipFree(dAlpha))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dTau))
  end subroutine run_c

  subroutine check_larfg_c(hW, dAlpha, dX, dTau, tol, what)
    ! With v = (1, x_out) and H = I - tau*v*v^H: H^H*w = (beta, 0, ..., 0) and |beta| = ||w||
    complex(c_float_complex), intent(in) :: hW(:)
    type(c_ptr), intent(in) :: dAlpha, dX, dTau
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex), target :: hBeta(1), hTau(1), v(size(hW)), y(size(hW))
    integer(c_int) :: nn
    nn = size(hW)
    call get_c(hBeta, dAlpha, 1)
    call get_c(hTau, dTau, 1)
    v(1) = 1
    call get_c(v(2), dX, nn - 1)
    y = hW - conjg(hTau(1)) * v * dot_product(v, hW)
    call check_err(real(abs(y(1) - hBeta(1)), c_double), tol, what // " beta")
    call check_err(real(maxval(abs(y(2:nn))), c_double), tol, what // " annihilated entries")
    call check_err(real(abs(abs(hBeta(1)) - sqrt(sum(abs(hW)**2))), c_double), tol, what // " norm")
  end subroutine check_larfg_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3, incx = 1
    integer(c_int64_t), parameter :: n64 = 3, incx64 = 1
    complex(c_double_complex), target :: hW(n)
    type(c_ptr) :: dAlpha, dX, dTau
    real(c_double), parameter :: tol = 1.0d-10

    ! w = (alpha, x)
    hW = cmplx((/3, 1, 2/), (/1, -1, 0/), kind=c_double)
    call dalloc(dAlpha, 1, 16_c_size_t)
    call dalloc(dX, n - 1, 16_c_size_t)
    call dalloc(dTau, 1, 16_c_size_t)

    call put_z(dAlpha, hW(1), 1)
    call put_z(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_zlarfg(handle, n, dAlpha, dX, incx, dTau))
    call check_larfg_z(hW, dAlpha, dX, dTau, tol, "zlarfg")

    call put_z(dAlpha, hW(1), 1)
    call put_z(dX, hW(2), n - 1)
    call rocsolverCheck(rocsolver_zlarfg_64(handle, n64, dAlpha, dX, incx64, dTau))
    call check_larfg_z(hW, dAlpha, dX, dTau, tol, "zlarfg_64")

    call hipCheck(hipFree(dAlpha))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dTau))
  end subroutine run_z

  subroutine check_larfg_z(hW, dAlpha, dX, dTau, tol, what)
    ! With v = (1, x_out) and H = I - tau*v*v^H: H^H*w = (beta, 0, ..., 0) and |beta| = ||w||
    complex(c_double_complex), intent(in) :: hW(:)
    type(c_ptr), intent(in) :: dAlpha, dX, dTau
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex), target :: hBeta(1), hTau(1), v(size(hW)), y(size(hW))
    integer(c_int) :: nn
    nn = size(hW)
    call get_z(hBeta, dAlpha, 1)
    call get_z(hTau, dTau, 1)
    v(1) = 1
    call get_z(v(2), dX, nn - 1)
    y = hW - conjg(hTau(1)) * v * dot_product(v, hW)
    call check_err(real(abs(y(1) - hBeta(1)), c_double), tol, what // " beta")
    call check_err(real(maxval(abs(y(2:nn))), c_double), tol, what // " annihilated entries")
    call check_err(real(abs(abs(hBeta(1)) - sqrt(sum(abs(hW)**2))), c_double), tol, what // " norm")
  end subroutine check_larfg_z

  subroutine put_s(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_s

  subroutine get_s(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_s

  subroutine cmp1_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_s

  subroutine cmp2_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_s

  subroutine check_orth_s(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    real(c_float), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(transpose(Q), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_s

  subroutine put_d(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_d

  subroutine get_d(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_d

  subroutine cmp1_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_d

  subroutine cmp2_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_d

  subroutine check_orth_d(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    real(c_double), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(transpose(Q), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_d

  subroutine put_c(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    complex(c_float_complex), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_c

  subroutine get_c(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    complex(c_float_complex), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_c

  subroutine cmp1_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_c

  subroutine cmp2_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_c

  subroutine check_orth_c(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    complex(c_float_complex), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(conjg(transpose(Q)), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_c

  subroutine put_z(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    complex(c_double_complex), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 16_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_z

  subroutine get_z(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    complex(c_double_complex), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 16_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_z

  subroutine cmp1_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_z

  subroutine cmp2_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_z

  subroutine check_orth_z(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    complex(c_double_complex), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(conjg(transpose(Q)), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_z

  subroutine putr_s(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4_c_size_t, hipMemcpyHostToDevice))
  end subroutine putr_s

  subroutine getr_s(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4_c_size_t, hipMemcpyDeviceToHost))
  end subroutine getr_s

  subroutine putr_d(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine putr_d

  subroutine getr_d(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine getr_d

  subroutine check_err(err, tol, what)
    real(c_double), intent(in) :: err, tol
    character(len=*), intent(in) :: what
    ! written so that a NaN error also fails
    if (.not. (err <= tol)) then
      write(*,*) "FAILED! ", what, " error = ", err, " tolerance = ", tol
      call exit(1)
    end if
  end subroutine check_err

  subroutine check_ival(d, cnt, expected, what)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt, expected
    character(len=*), intent(in) :: what
    integer(c_int), target :: h(cnt)
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
    if (any(h /= expected)) then
      write(*,*) "FAILED! ", what, " = ", h, " expected ", expected
      call exit(1)
    end if
  end subroutine check_ival

  subroutine check_info(d, cnt, what)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    call check_ival(d, cnt, 0, what // " info")
  end subroutine check_info

  subroutine dalloc(d, cnt, bytes)
    type(c_ptr), intent(inout) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMalloc(d, int(cnt, c_size_t) * bytes))
  end subroutine dalloc

  subroutine put_ptrs(d, h, cnt)
    type(c_ptr), intent(inout) :: d
    integer(c_int), intent(in) :: cnt
    type(c_ptr), target, intent(in) :: h(cnt)
    call hipCheck(hipMalloc(d, int(cnt, c_size_t) * c_sizeof(c_null_ptr)))
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * c_sizeof(c_null_ptr), hipMemcpyHostToDevice))
  end subroutine put_ptrs

  subroutine put_i(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_int), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4, hipMemcpyHostToDevice))
  end subroutine put_i

  subroutine get_i(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    integer(c_int), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
  end subroutine get_i

end program rocsolver_larfg_variants
