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
! orgl2, orglq, orml2 and ormlq (s/d), ungl2, unglq, unml2 and unmlq (c/z) (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! A full rank 3x4 matrix is factored with gelqf (A = L*Q). orgl2/orglq must build
! a Q with orthonormal rows and L*Q = A. orml2/ormlq, applied from the right,
! must give [L 0]*Q = A and, with the (conjugate) transpose, A*Q^H = [L 0].
!!!!!!!!!!!!!!
!
program rocsolver_orglq_ormlq_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_orglq_ormlq_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 3, n = 4
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    real(c_float), target :: hA(m,n), hF(m,n), hQ(m,n), hL(m,m), hLpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-3

    hA = real(reshape(are, (/m, n/)), c_float)
    call dalloc(dA, m*n, 4_c_size_t)
    call dalloc(dQ, m*n, 4_c_size_t)
    call dalloc(dC, m*n, 4_c_size_t)
    call dalloc(dTau, m, 4_c_size_t)

    ! A = L*Q with gelqf: the m x m lower triangular L in the first m columns
    call put_s(dA, hA, m*n)
    call rocsolverCheck(rocsolver_sgelqf(handle, m, n, dA, m, dTau))
    call get_s(hF, dA, m*n)
    hL = 0
    do j = 1, m
      do i = j, m
        hL(i,j) = hF(i,j)
      end do
    end do
    hLpad = 0
    hLpad(:,1:m) = hL

    ! orgl2: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_s(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_sorgl2(handle, m, n, m, dQ, m, dTau))
    call get_s(hQ, dQ, m*n)
    call cmp2_s(matmul(hL, hQ), hA, tol, "sorgl2")
    call check_orth_s(transpose(hQ), tol, "sorgl2")

    ! orglq: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_s(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_sorglq(handle, m, n, m, dQ, m, dTau))
    call get_s(hQ, dQ, m*n)
    call cmp2_s(matmul(hL, hQ), hA, tol, "sorglq")
    call check_orth_s(transpose(hQ), tol, "sorglq")

    ! orml2 from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_s(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_sorml2(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_s(hC, dC, m*n)
    call cmp2_s(hC, hA, tol, "sorml2")
    call put_s(dC, hA, m*n)
    call rocsolverCheck(rocsolver_sorml2(handle, rocblas_side_right, rocblas_operation_transpose, m, n, m, dA, m, &
        dTau, dC, m))
    call get_s(hC, dC, m*n)
    call cmp2_s(hC, hLpad, tol, "sorml2 (transposed)")

    ! ormlq from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_s(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_sormlq(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_s(hC, dC, m*n)
    call cmp2_s(hC, hA, tol, "sormlq")
    call put_s(dC, hA, m*n)
    call rocsolverCheck(rocsolver_sormlq(handle, rocblas_side_right, rocblas_operation_transpose, m, n, m, dA, m, &
        dTau, dC, m))
    call get_s(hC, dC, m*n)
    call cmp2_s(hC, hLpad, tol, "sormlq (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3, n = 4
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    real(c_double), target :: hA(m,n), hF(m,n), hQ(m,n), hL(m,m), hLpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-10

    hA = real(reshape(are, (/m, n/)), c_double)
    call dalloc(dA, m*n, 8_c_size_t)
    call dalloc(dQ, m*n, 8_c_size_t)
    call dalloc(dC, m*n, 8_c_size_t)
    call dalloc(dTau, m, 8_c_size_t)

    ! A = L*Q with gelqf: the m x m lower triangular L in the first m columns
    call put_d(dA, hA, m*n)
    call rocsolverCheck(rocsolver_dgelqf(handle, m, n, dA, m, dTau))
    call get_d(hF, dA, m*n)
    hL = 0
    do j = 1, m
      do i = j, m
        hL(i,j) = hF(i,j)
      end do
    end do
    hLpad = 0
    hLpad(:,1:m) = hL

    ! orgl2: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_d(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_dorgl2(handle, m, n, m, dQ, m, dTau))
    call get_d(hQ, dQ, m*n)
    call cmp2_d(matmul(hL, hQ), hA, tol, "dorgl2")
    call check_orth_d(transpose(hQ), tol, "dorgl2")

    ! orglq: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_d(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_dorglq(handle, m, n, m, dQ, m, dTau))
    call get_d(hQ, dQ, m*n)
    call cmp2_d(matmul(hL, hQ), hA, tol, "dorglq")
    call check_orth_d(transpose(hQ), tol, "dorglq")

    ! orml2 from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_d(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_dorml2(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_d(hC, dC, m*n)
    call cmp2_d(hC, hA, tol, "dorml2")
    call put_d(dC, hA, m*n)
    call rocsolverCheck(rocsolver_dorml2(handle, rocblas_side_right, rocblas_operation_transpose, m, n, m, dA, m, &
        dTau, dC, m))
    call get_d(hC, dC, m*n)
    call cmp2_d(hC, hLpad, tol, "dorml2 (transposed)")

    ! ormlq from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_d(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_dormlq(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_d(hC, dC, m*n)
    call cmp2_d(hC, hA, tol, "dormlq")
    call put_d(dC, hA, m*n)
    call rocsolverCheck(rocsolver_dormlq(handle, rocblas_side_right, rocblas_operation_transpose, m, n, m, dA, m, &
        dTau, dC, m))
    call get_d(hC, dC, m*n)
    call cmp2_d(hC, hLpad, tol, "dormlq (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3, n = 4
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    complex(c_float_complex), target :: hA(m,n), hF(m,n), hQ(m,n), hL(m,m), hLpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-3

    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_float)
    call dalloc(dA, m*n, 8_c_size_t)
    call dalloc(dQ, m*n, 8_c_size_t)
    call dalloc(dC, m*n, 8_c_size_t)
    call dalloc(dTau, m, 8_c_size_t)

    ! A = L*Q with gelqf: the m x m lower triangular L in the first m columns
    call put_c(dA, hA, m*n)
    call rocsolverCheck(rocsolver_cgelqf(handle, m, n, dA, m, dTau))
    call get_c(hF, dA, m*n)
    hL = 0
    do j = 1, m
      do i = j, m
        hL(i,j) = hF(i,j)
      end do
    end do
    hLpad = 0
    hLpad(:,1:m) = hL

    ! ungl2: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_c(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_cungl2(handle, m, n, m, dQ, m, dTau))
    call get_c(hQ, dQ, m*n)
    call cmp2_c(matmul(hL, hQ), hA, tol, "cungl2")
    call check_orth_c(conjg(transpose(hQ)), tol, "cungl2")

    ! unglq: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_c(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_cunglq(handle, m, n, m, dQ, m, dTau))
    call get_c(hQ, dQ, m*n)
    call cmp2_c(matmul(hL, hQ), hA, tol, "cunglq")
    call check_orth_c(conjg(transpose(hQ)), tol, "cunglq")

    ! unml2 from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_c(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_cunml2(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_c(hC, dC, m*n)
    call cmp2_c(hC, hA, tol, "cunml2")
    call put_c(dC, hA, m*n)
    call rocsolverCheck(rocsolver_cunml2(handle, rocblas_side_right, rocblas_operation_conjugate_transpose, m, n, m, &
        dA, m, dTau, dC, m))
    call get_c(hC, dC, m*n)
    call cmp2_c(hC, hLpad, tol, "cunml2 (transposed)")

    ! unmlq from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_c(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_cunmlq(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_c(hC, dC, m*n)
    call cmp2_c(hC, hA, tol, "cunmlq")
    call put_c(dC, hA, m*n)
    call rocsolverCheck(rocsolver_cunmlq(handle, rocblas_side_right, rocblas_operation_conjugate_transpose, m, n, m, &
        dA, m, dTau, dC, m))
    call get_c(hC, dC, m*n)
    call cmp2_c(hC, hLpad, tol, "cunmlq (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3, n = 4
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    complex(c_double_complex), target :: hA(m,n), hF(m,n), hQ(m,n), hL(m,m), hLpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-10

    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_double)
    call dalloc(dA, m*n, 16_c_size_t)
    call dalloc(dQ, m*n, 16_c_size_t)
    call dalloc(dC, m*n, 16_c_size_t)
    call dalloc(dTau, m, 16_c_size_t)

    ! A = L*Q with gelqf: the m x m lower triangular L in the first m columns
    call put_z(dA, hA, m*n)
    call rocsolverCheck(rocsolver_zgelqf(handle, m, n, dA, m, dTau))
    call get_z(hF, dA, m*n)
    hL = 0
    do j = 1, m
      do i = j, m
        hL(i,j) = hF(i,j)
      end do
    end do
    hLpad = 0
    hLpad(:,1:m) = hL

    ! ungl2: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_z(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_zungl2(handle, m, n, m, dQ, m, dTau))
    call get_z(hQ, dQ, m*n)
    call cmp2_z(matmul(hL, hQ), hA, tol, "zungl2")
    call check_orth_z(conjg(transpose(hQ)), tol, "zungl2")

    ! unglq: the m x n matrix Q, L*Q = A and Q*Q^H = I
    call put_z(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_zunglq(handle, m, n, m, dQ, m, dTau))
    call get_z(hQ, dQ, m*n)
    call cmp2_z(matmul(hL, hQ), hA, tol, "zunglq")
    call check_orth_z(conjg(transpose(hQ)), tol, "zunglq")

    ! unml2 from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_z(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_zunml2(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_z(hC, dC, m*n)
    call cmp2_z(hC, hA, tol, "zunml2")
    call put_z(dC, hA, m*n)
    call rocsolverCheck(rocsolver_zunml2(handle, rocblas_side_right, rocblas_operation_conjugate_transpose, m, n, m, &
        dA, m, dTau, dC, m))
    call get_z(hC, dC, m*n)
    call cmp2_z(hC, hLpad, tol, "zunml2 (transposed)")

    ! unmlq from the right: [L 0]*Q = A, then A*Q^H = [L 0]
    call put_z(dC, hLpad, m*n)
    call rocsolverCheck(rocsolver_zunmlq(handle, rocblas_side_right, rocblas_operation_none, m, n, m, dA, m, dTau, &
                                           dC, m))
    call get_z(hC, dC, m*n)
    call cmp2_z(hC, hA, tol, "zunmlq")
    call put_z(dC, hA, m*n)
    call rocsolverCheck(rocsolver_zunmlq(handle, rocblas_side_right, rocblas_operation_conjugate_transpose, m, n, m, &
        dA, m, dTau, dC, m))
    call get_z(hC, dC, m*n)
    call cmp2_z(hC, hLpad, tol, "zunmlq (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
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

end program rocsolver_orglq_ormlq_variants
