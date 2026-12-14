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
! larfb in all precisions (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/auxiliary.html
!
! The block reflector H = I - V*T*V^H (two column-wise forward reflectors, V unit
! lower trapezoidal, T upper triangular) and its (conjugate) transpose are applied
! to a 4x2 matrix from the left and compared with the products on the host.
!!!!!!!!!!!!!!
!
program rocsolver_larfb_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_larfb_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 4, n = 2, k = 2
    integer, parameter :: vre(8) = (/1, 2, 0, -1, 0, 1, 1, 2/), vim(8) = (/0, 1, -1, 0, 0, 0, 1, 1/)
    integer, parameter :: are(8) = (/1, -2, 3, 0, 2, 1, -1, 4/), aim(8) = (/1, 0, 2, -1, 0, 1, 1, 0/)
    real(c_float), target :: hV(m,k), hT(k,k), hA(m,n), hOut(m,n), hE(m,n)
    type(c_ptr) :: dV, dT, dA
    real(c_double), parameter :: tol = 1.0d-3

    ! V is unit lower trapezoidal (column-wise, forward), T upper triangular
    hV = real(reshape(vre, (/m, k/)), c_float)
    hT = real(reshape((/0.5, 0.0, 0.25, 1.0/), (/k, k/)), c_float)
    hA = real(reshape(are, (/m, n/)), c_float)
    call dalloc(dV, m*k, 4_c_size_t)
    call dalloc(dT, k*k, 4_c_size_t)
    call dalloc(dA, m*n, 4_c_size_t)
    call put_s(dV, hV, m*k)
    call put_s(dT, hT, k*k)

    ! H*A = A - V*T*V^H*A
    call put_s(dA, hA, m*n)
    call rocsolverCheck(rocsolver_slarfb(handle, rocblas_side_left, rocblas_operation_none, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(hT, matmul(transpose(hV), hA)))
    call get_s(hOut, dA, m*n)
    call cmp2_s(hOut, hE, tol, "slarfb")

    ! H^H*A = A - V*T^H*V^H*A
    call put_s(dA, hA, m*n)
    call rocsolverCheck(rocsolver_slarfb(handle, rocblas_side_left, rocblas_operation_transpose, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(transpose(hT), matmul(transpose(hV), hA)))
    call get_s(hOut, dA, m*n)
    call cmp2_s(hOut, hE, tol, "slarfb (transposed)")

    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dT))
    call hipCheck(hipFree(dA))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 4, n = 2, k = 2
    integer, parameter :: vre(8) = (/1, 2, 0, -1, 0, 1, 1, 2/), vim(8) = (/0, 1, -1, 0, 0, 0, 1, 1/)
    integer, parameter :: are(8) = (/1, -2, 3, 0, 2, 1, -1, 4/), aim(8) = (/1, 0, 2, -1, 0, 1, 1, 0/)
    real(c_double), target :: hV(m,k), hT(k,k), hA(m,n), hOut(m,n), hE(m,n)
    type(c_ptr) :: dV, dT, dA
    real(c_double), parameter :: tol = 1.0d-10

    ! V is unit lower trapezoidal (column-wise, forward), T upper triangular
    hV = real(reshape(vre, (/m, k/)), c_double)
    hT = real(reshape((/0.5, 0.0, 0.25, 1.0/), (/k, k/)), c_double)
    hA = real(reshape(are, (/m, n/)), c_double)
    call dalloc(dV, m*k, 8_c_size_t)
    call dalloc(dT, k*k, 8_c_size_t)
    call dalloc(dA, m*n, 8_c_size_t)
    call put_d(dV, hV, m*k)
    call put_d(dT, hT, k*k)

    ! H*A = A - V*T*V^H*A
    call put_d(dA, hA, m*n)
    call rocsolverCheck(rocsolver_dlarfb(handle, rocblas_side_left, rocblas_operation_none, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(hT, matmul(transpose(hV), hA)))
    call get_d(hOut, dA, m*n)
    call cmp2_d(hOut, hE, tol, "dlarfb")

    ! H^H*A = A - V*T^H*V^H*A
    call put_d(dA, hA, m*n)
    call rocsolverCheck(rocsolver_dlarfb(handle, rocblas_side_left, rocblas_operation_transpose, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(transpose(hT), matmul(transpose(hV), hA)))
    call get_d(hOut, dA, m*n)
    call cmp2_d(hOut, hE, tol, "dlarfb (transposed)")

    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dT))
    call hipCheck(hipFree(dA))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 4, n = 2, k = 2
    integer, parameter :: vre(8) = (/1, 2, 0, -1, 0, 1, 1, 2/), vim(8) = (/0, 1, -1, 0, 0, 0, 1, 1/)
    integer, parameter :: are(8) = (/1, -2, 3, 0, 2, 1, -1, 4/), aim(8) = (/1, 0, 2, -1, 0, 1, 1, 0/)
    complex(c_float_complex), target :: hV(m,k), hT(k,k), hA(m,n), hOut(m,n), hE(m,n)
    type(c_ptr) :: dV, dT, dA
    real(c_double), parameter :: tol = 1.0d-3

    ! V is unit lower trapezoidal (column-wise, forward), T upper triangular
    hV = cmplx(reshape(vre, (/m, k/)), reshape(vim, (/m, k/)), kind=c_float)
    hT = cmplx(reshape((/0.5, 0.0, 0.25, 1.0/), (/k, k/)), reshape((/0.5, 0.0, 0.0, -0.5/), (/k, k/)), kind=c_float)
    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_float)
    call dalloc(dV, m*k, 8_c_size_t)
    call dalloc(dT, k*k, 8_c_size_t)
    call dalloc(dA, m*n, 8_c_size_t)
    call put_c(dV, hV, m*k)
    call put_c(dT, hT, k*k)

    ! H*A = A - V*T*V^H*A
    call put_c(dA, hA, m*n)
    call rocsolverCheck(rocsolver_clarfb(handle, rocblas_side_left, rocblas_operation_none, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(hT, matmul(conjg(transpose(hV)), hA)))
    call get_c(hOut, dA, m*n)
    call cmp2_c(hOut, hE, tol, "clarfb")

    ! H^H*A = A - V*T^H*V^H*A
    call put_c(dA, hA, m*n)
    call rocsolverCheck(rocsolver_clarfb(handle, rocblas_side_left, rocblas_operation_conjugate_transpose, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(conjg(transpose(hT)), matmul(conjg(transpose(hV)), hA)))
    call get_c(hOut, dA, m*n)
    call cmp2_c(hOut, hE, tol, "clarfb (transposed)")

    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dT))
    call hipCheck(hipFree(dA))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 4, n = 2, k = 2
    integer, parameter :: vre(8) = (/1, 2, 0, -1, 0, 1, 1, 2/), vim(8) = (/0, 1, -1, 0, 0, 0, 1, 1/)
    integer, parameter :: are(8) = (/1, -2, 3, 0, 2, 1, -1, 4/), aim(8) = (/1, 0, 2, -1, 0, 1, 1, 0/)
    complex(c_double_complex), target :: hV(m,k), hT(k,k), hA(m,n), hOut(m,n), hE(m,n)
    type(c_ptr) :: dV, dT, dA
    real(c_double), parameter :: tol = 1.0d-10

    ! V is unit lower trapezoidal (column-wise, forward), T upper triangular
    hV = cmplx(reshape(vre, (/m, k/)), reshape(vim, (/m, k/)), kind=c_double)
    hT = cmplx(reshape((/0.5, 0.0, 0.25, 1.0/), (/k, k/)), reshape((/0.5, 0.0, 0.0, -0.5/), (/k, k/)), kind=c_double)
    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_double)
    call dalloc(dV, m*k, 16_c_size_t)
    call dalloc(dT, k*k, 16_c_size_t)
    call dalloc(dA, m*n, 16_c_size_t)
    call put_z(dV, hV, m*k)
    call put_z(dT, hT, k*k)

    ! H*A = A - V*T*V^H*A
    call put_z(dA, hA, m*n)
    call rocsolverCheck(rocsolver_zlarfb(handle, rocblas_side_left, rocblas_operation_none, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(hT, matmul(conjg(transpose(hV)), hA)))
    call get_z(hOut, dA, m*n)
    call cmp2_z(hOut, hE, tol, "zlarfb")

    ! H^H*A = A - V*T^H*V^H*A
    call put_z(dA, hA, m*n)
    call rocsolverCheck(rocsolver_zlarfb(handle, rocblas_side_left, rocblas_operation_conjugate_transpose, &
                                          rocblas_forward_direction, rocblas_column_wise, m, n, k, dV, m, dT, k, dA, m))
    hE = hA - matmul(hV, matmul(conjg(transpose(hT)), matmul(conjg(transpose(hV)), hA)))
    call get_z(hOut, dA, m*n)
    call cmp2_z(hOut, hE, tol, "zlarfb (transposed)")

    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dT))
    call hipCheck(hipFree(dA))
  end subroutine run_z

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

end program rocsolver_larfb_variants
