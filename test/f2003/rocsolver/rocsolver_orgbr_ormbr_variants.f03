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
! orgbr and ormbr (s/d), ungbr and unmbr (c/z) (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! A 3x3 matrix is reduced with gebrd to A = Q*B*P^H. orgbr/ungbr must build Q
! (column-wise) and P^H (row-wise), both unitary, with Q*B*P^H = A. ormbr/unmbr
! applied to B, Q from the left then P^H from the right, must give A back.
!!!!!!!!!!!!!!
!
program rocsolver_orgbr_ormbr_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_orgbr_ormbr_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: n = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    real(c_float), target :: hA(n,n), hF(n,n), hQ(n,n), hPh(n,n), hB(n,n), hC(n,n)
    real(c_float), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTauq, dTaup
    integer :: i
    real(c_double), parameter :: tol = 1.0d-3

    hA = real(reshape(are, (/n, n/)), c_float)
    call dalloc(dA, n*n, 4_c_size_t)
    call dalloc(dQ, n*n, 4_c_size_t)
    call dalloc(dC, n*n, 4_c_size_t)
    call dalloc(dD, n, 4_c_size_t)
    call dalloc(dE, n, 4_c_size_t)
    call dalloc(dTauq, n, 4_c_size_t)
    call dalloc(dTaup, n, 4_c_size_t)

    ! A = Q*B*P^H with gebrd, B upper bidiagonal (D on the diagonal, E above it)
    call put_s(dA, hA, n*n)
    call rocsolverCheck(rocsolver_sgebrd(handle, n, n, dA, n, dD, dE, dTauq, dTaup))
    call get_s(hF, dA, n*n)
    call getr_s(hD, dD, n)
    call getr_s(hE, dE, n - 1)
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! orgbr: Q (column-wise, tauq) and P^H (row-wise, taup), Q*B*P^H = A
    call put_s(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_sorgbr(handle, rocblas_column_wise, n, n, n, dQ, n, dTauq))
    call get_s(hQ, dQ, n*n)
    call put_s(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_sorgbr(handle, rocblas_row_wise, n, n, n, dQ, n, dTaup))
    call get_s(hPh, dQ, n*n)
    call cmp2_s(matmul(hQ, matmul(hB, hPh)), hA, tol, "sorgbr")
    call check_orth_s(hQ, tol, "sorgbr Q")
    call check_orth_s(hPh, tol, "sorgbr P^H")

    ! ormbr: Q*B from the left, then (Q*B)*P^H from the right
    call put_s(dC, hB, n*n)
    call rocsolverCheck(rocsolver_sormbr(handle, rocblas_column_wise, rocblas_side_left, rocblas_operation_none, &
                                              n, n, n, dA, n, dTauq, dC, n))
    call rocsolverCheck(rocsolver_sormbr(handle, rocblas_row_wise, rocblas_side_right, rocblas_operation_transpose, &
                                              n, n, n, dA, n, dTaup, dC, n))
    call get_s(hC, dC, n*n)
    call cmp2_s(hC, hA, tol, "sormbr")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    real(c_double), target :: hA(n,n), hF(n,n), hQ(n,n), hPh(n,n), hB(n,n), hC(n,n)
    real(c_double), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTauq, dTaup
    integer :: i
    real(c_double), parameter :: tol = 1.0d-10

    hA = real(reshape(are, (/n, n/)), c_double)
    call dalloc(dA, n*n, 8_c_size_t)
    call dalloc(dQ, n*n, 8_c_size_t)
    call dalloc(dC, n*n, 8_c_size_t)
    call dalloc(dD, n, 8_c_size_t)
    call dalloc(dE, n, 8_c_size_t)
    call dalloc(dTauq, n, 8_c_size_t)
    call dalloc(dTaup, n, 8_c_size_t)

    ! A = Q*B*P^H with gebrd, B upper bidiagonal (D on the diagonal, E above it)
    call put_d(dA, hA, n*n)
    call rocsolverCheck(rocsolver_dgebrd(handle, n, n, dA, n, dD, dE, dTauq, dTaup))
    call get_d(hF, dA, n*n)
    call getr_d(hD, dD, n)
    call getr_d(hE, dE, n - 1)
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! orgbr: Q (column-wise, tauq) and P^H (row-wise, taup), Q*B*P^H = A
    call put_d(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_dorgbr(handle, rocblas_column_wise, n, n, n, dQ, n, dTauq))
    call get_d(hQ, dQ, n*n)
    call put_d(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_dorgbr(handle, rocblas_row_wise, n, n, n, dQ, n, dTaup))
    call get_d(hPh, dQ, n*n)
    call cmp2_d(matmul(hQ, matmul(hB, hPh)), hA, tol, "dorgbr")
    call check_orth_d(hQ, tol, "dorgbr Q")
    call check_orth_d(hPh, tol, "dorgbr P^H")

    ! ormbr: Q*B from the left, then (Q*B)*P^H from the right
    call put_d(dC, hB, n*n)
    call rocsolverCheck(rocsolver_dormbr(handle, rocblas_column_wise, rocblas_side_left, rocblas_operation_none, &
                                              n, n, n, dA, n, dTauq, dC, n))
    call rocsolverCheck(rocsolver_dormbr(handle, rocblas_row_wise, rocblas_side_right, rocblas_operation_transpose, &
                                              n, n, n, dA, n, dTaup, dC, n))
    call get_d(hC, dC, n*n)
    call cmp2_d(hC, hA, tol, "dormbr")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    complex(c_float_complex), target :: hA(n,n), hF(n,n), hQ(n,n), hPh(n,n), hB(n,n), hC(n,n)
    real(c_float), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTauq, dTaup
    integer :: i
    real(c_double), parameter :: tol = 1.0d-3

    hA = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_float)
    call dalloc(dA, n*n, 8_c_size_t)
    call dalloc(dQ, n*n, 8_c_size_t)
    call dalloc(dC, n*n, 8_c_size_t)
    call dalloc(dD, n, 4_c_size_t)
    call dalloc(dE, n, 4_c_size_t)
    call dalloc(dTauq, n, 8_c_size_t)
    call dalloc(dTaup, n, 8_c_size_t)

    ! A = Q*B*P^H with gebrd, B upper bidiagonal (D on the diagonal, E above it)
    call put_c(dA, hA, n*n)
    call rocsolverCheck(rocsolver_cgebrd(handle, n, n, dA, n, dD, dE, dTauq, dTaup))
    call get_c(hF, dA, n*n)
    call getr_s(hD, dD, n)
    call getr_s(hE, dE, n - 1)
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! ungbr: Q (column-wise, tauq) and P^H (row-wise, taup), Q*B*P^H = A
    call put_c(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_cungbr(handle, rocblas_column_wise, n, n, n, dQ, n, dTauq))
    call get_c(hQ, dQ, n*n)
    call put_c(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_cungbr(handle, rocblas_row_wise, n, n, n, dQ, n, dTaup))
    call get_c(hPh, dQ, n*n)
    call cmp2_c(matmul(hQ, matmul(hB, hPh)), hA, tol, "cungbr")
    call check_orth_c(hQ, tol, "cungbr Q")
    call check_orth_c(hPh, tol, "cungbr P^H")

    ! unmbr: Q*B from the left, then (Q*B)*P^H from the right
    call put_c(dC, hB, n*n)
    call rocsolverCheck(rocsolver_cunmbr(handle, rocblas_column_wise, rocblas_side_left, rocblas_operation_none, &
                                              n, n, n, dA, n, dTauq, dC, n))
    call rocsolverCheck(rocsolver_cunmbr(handle, rocblas_row_wise, rocblas_side_right, &
        rocblas_operation_conjugate_transpose, n, n, n, dA, n, dTaup, dC, n))
    call get_c(hC, dC, n*n)
    call cmp2_c(hC, hA, tol, "cunmbr")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    complex(c_double_complex), target :: hA(n,n), hF(n,n), hQ(n,n), hPh(n,n), hB(n,n), hC(n,n)
    real(c_double), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTauq, dTaup
    integer :: i
    real(c_double), parameter :: tol = 1.0d-10

    hA = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_double)
    call dalloc(dA, n*n, 16_c_size_t)
    call dalloc(dQ, n*n, 16_c_size_t)
    call dalloc(dC, n*n, 16_c_size_t)
    call dalloc(dD, n, 8_c_size_t)
    call dalloc(dE, n, 8_c_size_t)
    call dalloc(dTauq, n, 16_c_size_t)
    call dalloc(dTaup, n, 16_c_size_t)

    ! A = Q*B*P^H with gebrd, B upper bidiagonal (D on the diagonal, E above it)
    call put_z(dA, hA, n*n)
    call rocsolverCheck(rocsolver_zgebrd(handle, n, n, dA, n, dD, dE, dTauq, dTaup))
    call get_z(hF, dA, n*n)
    call getr_d(hD, dD, n)
    call getr_d(hE, dE, n - 1)
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! ungbr: Q (column-wise, tauq) and P^H (row-wise, taup), Q*B*P^H = A
    call put_z(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_zungbr(handle, rocblas_column_wise, n, n, n, dQ, n, dTauq))
    call get_z(hQ, dQ, n*n)
    call put_z(dQ, hF, n*n)
    call rocsolverCheck(rocsolver_zungbr(handle, rocblas_row_wise, n, n, n, dQ, n, dTaup))
    call get_z(hPh, dQ, n*n)
    call cmp2_z(matmul(hQ, matmul(hB, hPh)), hA, tol, "zungbr")
    call check_orth_z(hQ, tol, "zungbr Q")
    call check_orth_z(hPh, tol, "zungbr P^H")

    ! unmbr: Q*B from the left, then (Q*B)*P^H from the right
    call put_z(dC, hB, n*n)
    call rocsolverCheck(rocsolver_zunmbr(handle, rocblas_column_wise, rocblas_side_left, rocblas_operation_none, &
                                              n, n, n, dA, n, dTauq, dC, n))
    call rocsolverCheck(rocsolver_zunmbr(handle, rocblas_row_wise, rocblas_side_right, &
        rocblas_operation_conjugate_transpose, n, n, n, dA, n, dTaup, dC, n))
    call get_z(hC, dC, n*n)
    call cmp2_z(hC, hA, tol, "zunmbr")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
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

end program rocsolver_orgbr_ormbr_variants
