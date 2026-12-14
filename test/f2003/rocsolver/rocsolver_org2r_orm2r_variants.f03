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
! org2r and orm2r (s/d), ung2r and unm2r (c/z) (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! A full rank 4x3 matrix is factored with geqrf. org2r/ung2r must build a Q with
! orthonormal columns and Q*R = A. orm2r/unm2r must give Q*Rpad = A and,
! with the (conjugate) transpose, Q^H*A = Rpad, where Rpad is R over a zero row.
!!!!!!!!!!!!!!
!
program rocsolver_org2r_orm2r_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_org2r_orm2r_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 4, n = 3
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    real(c_float), target :: hA(m,n), hF(m,n), hQ(m,n), hR(n,n), hRpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-3

    hA = real(reshape(are, (/m, n/)), c_float)
    call dalloc(dA, m*n, 4_c_size_t)
    call dalloc(dQ, m*n, 4_c_size_t)
    call dalloc(dC, m*n, 4_c_size_t)
    call dalloc(dTau, n, 4_c_size_t)

    ! A = Q*R with geqrf: R in the upper triangle, the reflectors below it and in tau
    call put_s(dA, hA, m*n)
    call rocsolverCheck(rocsolver_sgeqrf(handle, m, n, dA, m, dTau))
    call get_s(hF, dA, m*n)
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hF(i,j)
      end do
    end do
    hRpad = 0
    hRpad(1:n,:) = hR

    ! org2r: the m x n matrix Q, Q*R = A and Q^H*Q = I
    call put_s(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_sorg2r(handle, m, n, n, dQ, m, dTau))
    call get_s(hQ, dQ, m*n)
    call cmp2_s(matmul(hQ, hR), hA, tol, "sorg2r")
    call check_orth_s(hQ, tol, "sorg2r")

    ! orm2r: Q*Rpad = A, then Q^H*A = Rpad (Rpad is R over a zero row)
    call put_s(dC, hRpad, m*n)
    call rocsolverCheck(rocsolver_sorm2r(handle, rocblas_side_left, rocblas_operation_none, m, n, n, dA, m, dTau, &
                                              dC, m))
    call get_s(hC, dC, m*n)
    call cmp2_s(hC, hA, tol, "sorm2r")
    call put_s(dC, hA, m*n)
    call rocsolverCheck(rocsolver_sorm2r(handle, rocblas_side_left, rocblas_operation_transpose, m, n, n, dA, m, dTau, &
        dC, m))
    call get_s(hC, dC, m*n)
    call cmp2_s(hC, hRpad, tol, "sorm2r (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 4, n = 3
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    real(c_double), target :: hA(m,n), hF(m,n), hQ(m,n), hR(n,n), hRpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-10

    hA = real(reshape(are, (/m, n/)), c_double)
    call dalloc(dA, m*n, 8_c_size_t)
    call dalloc(dQ, m*n, 8_c_size_t)
    call dalloc(dC, m*n, 8_c_size_t)
    call dalloc(dTau, n, 8_c_size_t)

    ! A = Q*R with geqrf: R in the upper triangle, the reflectors below it and in tau
    call put_d(dA, hA, m*n)
    call rocsolverCheck(rocsolver_dgeqrf(handle, m, n, dA, m, dTau))
    call get_d(hF, dA, m*n)
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hF(i,j)
      end do
    end do
    hRpad = 0
    hRpad(1:n,:) = hR

    ! org2r: the m x n matrix Q, Q*R = A and Q^H*Q = I
    call put_d(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_dorg2r(handle, m, n, n, dQ, m, dTau))
    call get_d(hQ, dQ, m*n)
    call cmp2_d(matmul(hQ, hR), hA, tol, "dorg2r")
    call check_orth_d(hQ, tol, "dorg2r")

    ! orm2r: Q*Rpad = A, then Q^H*A = Rpad (Rpad is R over a zero row)
    call put_d(dC, hRpad, m*n)
    call rocsolverCheck(rocsolver_dorm2r(handle, rocblas_side_left, rocblas_operation_none, m, n, n, dA, m, dTau, &
                                              dC, m))
    call get_d(hC, dC, m*n)
    call cmp2_d(hC, hA, tol, "dorm2r")
    call put_d(dC, hA, m*n)
    call rocsolverCheck(rocsolver_dorm2r(handle, rocblas_side_left, rocblas_operation_transpose, m, n, n, dA, m, dTau, &
        dC, m))
    call get_d(hC, dC, m*n)
    call cmp2_d(hC, hRpad, tol, "dorm2r (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 4, n = 3
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    complex(c_float_complex), target :: hA(m,n), hF(m,n), hQ(m,n), hR(n,n), hRpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-3

    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_float)
    call dalloc(dA, m*n, 8_c_size_t)
    call dalloc(dQ, m*n, 8_c_size_t)
    call dalloc(dC, m*n, 8_c_size_t)
    call dalloc(dTau, n, 8_c_size_t)

    ! A = Q*R with geqrf: R in the upper triangle, the reflectors below it and in tau
    call put_c(dA, hA, m*n)
    call rocsolverCheck(rocsolver_cgeqrf(handle, m, n, dA, m, dTau))
    call get_c(hF, dA, m*n)
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hF(i,j)
      end do
    end do
    hRpad = 0
    hRpad(1:n,:) = hR

    ! ung2r: the m x n matrix Q, Q*R = A and Q^H*Q = I
    call put_c(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_cung2r(handle, m, n, n, dQ, m, dTau))
    call get_c(hQ, dQ, m*n)
    call cmp2_c(matmul(hQ, hR), hA, tol, "cung2r")
    call check_orth_c(hQ, tol, "cung2r")

    ! unm2r: Q*Rpad = A, then Q^H*A = Rpad (Rpad is R over a zero row)
    call put_c(dC, hRpad, m*n)
    call rocsolverCheck(rocsolver_cunm2r(handle, rocblas_side_left, rocblas_operation_none, m, n, n, dA, m, dTau, &
                                              dC, m))
    call get_c(hC, dC, m*n)
    call cmp2_c(hC, hA, tol, "cunm2r")
    call put_c(dC, hA, m*n)
    call rocsolverCheck(rocsolver_cunm2r(handle, rocblas_side_left, rocblas_operation_conjugate_transpose, m, n, n, &
        dA, m, dTau, dC, m))
    call get_c(hC, dC, m*n)
    call cmp2_c(hC, hRpad, tol, "cunm2r (transposed)")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 4, n = 3
    integer, parameter :: are(12) = (/2, 0, 1, -1, 1, 3, 0, 2, 0, 1, 4, 1/)
    integer, parameter :: aim(12) = (/1, 0, -1, 0, 0, 2, 1, 0, -1, 0, 0, 1/)
    complex(c_double_complex), target :: hA(m,n), hF(m,n), hQ(m,n), hR(n,n), hRpad(m,n), hC(m,n)
    type(c_ptr) :: dA, dQ, dC, dTau
    integer :: i, j
    real(c_double), parameter :: tol = 1.0d-10

    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_double)
    call dalloc(dA, m*n, 16_c_size_t)
    call dalloc(dQ, m*n, 16_c_size_t)
    call dalloc(dC, m*n, 16_c_size_t)
    call dalloc(dTau, n, 16_c_size_t)

    ! A = Q*R with geqrf: R in the upper triangle, the reflectors below it and in tau
    call put_z(dA, hA, m*n)
    call rocsolverCheck(rocsolver_zgeqrf(handle, m, n, dA, m, dTau))
    call get_z(hF, dA, m*n)
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hF(i,j)
      end do
    end do
    hRpad = 0
    hRpad(1:n,:) = hR

    ! ung2r: the m x n matrix Q, Q*R = A and Q^H*Q = I
    call put_z(dQ, hF, m*n)
    call rocsolverCheck(rocsolver_zung2r(handle, m, n, n, dQ, m, dTau))
    call get_z(hQ, dQ, m*n)
    call cmp2_z(matmul(hQ, hR), hA, tol, "zung2r")
    call check_orth_z(hQ, tol, "zung2r")

    ! unm2r: Q*Rpad = A, then Q^H*A = Rpad (Rpad is R over a zero row)
    call put_z(dC, hRpad, m*n)
    call rocsolverCheck(rocsolver_zunm2r(handle, rocblas_side_left, rocblas_operation_none, m, n, n, dA, m, dTau, &
                                              dC, m))
    call get_z(hC, dC, m*n)
    call cmp2_z(hC, hA, tol, "zunm2r")
    call put_z(dC, hA, m*n)
    call rocsolverCheck(rocsolver_zunm2r(handle, rocblas_side_left, rocblas_operation_conjugate_transpose, m, n, n, &
        dA, m, dTau, dC, m))
    call get_z(hC, dC, m*n)
    call cmp2_z(hC, hRpad, tol, "zunm2r (transposed)")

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

end program rocsolver_org2r_orm2r_variants
