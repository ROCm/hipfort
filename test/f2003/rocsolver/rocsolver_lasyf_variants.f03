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
! lasyf in all precisions (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/auxiliary.html
!
! Partial Bunch-Kaufman factorization (lower, nb = n) of a diagonally dominant
! symmetric 3x3 matrix. kb must be nb or nb-1 with 1x1 pivots and no interchange,
! and L, D and the updated trailing block must rebuild A. The strictly upper
! triangle uploaded holds garbage and kb, ipiv and info are poisoned before the call.
!!!!!!!!!!!!!!
!
program rocsolver_lasyf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_lasyf_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: n = 3, nb = 3
    integer, parameter :: are(9) = (/10, 1, 2, 1, 8, 1, 2, 1, 9/), aim(9) = (/1, 1, -1, 1, -2, 0, -1, 0, 1/)
    real(c_float), target :: hA(n,n), hOut(n,n), hG(n,n)
    real(c_float) :: hL(n,n), hM(n,n)
    integer(c_int), target :: hKb(1), hIpiv(n)
    type(c_ptr) :: dA, dKb, dIpiv, dInfo
    integer :: i, j, kb
    real(c_double), parameter :: tol = 1.0d-3

    ! Symmetric (complex symmetric for c/z) and diagonally dominant: the Bunch-Kaufman
    ! pivoting keeps 1x1 pivots without interchanges
    hA = real(reshape(are, (/n, n/)), c_float)
    call dalloc(dA, n*n, 4_c_size_t)
    call dalloc(dKb, 1, 4_c_size_t)
    call dalloc(dIpiv, n, 4_c_size_t)
    call dalloc(dInfo, 1, 4_c_size_t)
    ! The strictly upper triangle is not referenced with uplo lower: garbage there makes a
    ! binding passing the wrong uplo fail. hA keeps the true matrix for the check.
    hG = hA
    do j = 2, n
      hG(1:j-1,j) = 99
    end do
    call put_s(dA, hG, n*n)
    call poison(dKb, 4_c_size_t)
    call poison(dIpiv, int(n, c_size_t) * 4)
    call poison(dInfo, 4_c_size_t)
    call rocsolverCheck(rocsolver_slasyf(handle, rocblas_fill_lower, n, nb, dKb, dA, n, dIpiv, dInfo))
    call check_info(dInfo, 1, "slasyf")
    call get_i(hKb, dKb, 1)
    call get_i(hIpiv, dIpiv, n)
    call get_s(hOut, dA, n*n)
    kb = hKb(1)
    if (kb /= nb .and. kb /= nb - 1) then
      write(*,*) "FAILED! slasyf kb = ", kb, " expected ", nb, " or ", nb - 1
      call exit(1)
    end if
    do j = 1, kb
      if (hIpiv(j) /= j) then
        write(*,*) "FAILED! slasyf ipiv(", j, ") = ", hIpiv(j), " expected ", j
        call exit(1)
      end if
    end do

    ! A = Lb*Mb*Lb^T: Lb is unit lower triangular with the first kb columns of L below the
    ! diagonal, Mb is block diagonal with D (kb x kb) and the updated trailing block A22
    hL = 0
    hM = 0
    do i = 1, n
      hL(i,i) = 1
    end do
    do j = 1, kb
      hL(j+1:n,j) = hOut(j+1:n,j)
      hM(j,j) = hOut(j,j)
    end do
    do j = kb + 1, n
      do i = j, n
        hM(i,j) = hOut(i,j)
        hM(j,i) = hOut(i,j)
      end do
    end do
    call cmp2_s(matmul(hL, matmul(hM, transpose(hL))), hA, tol, "slasyf")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dKb))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3, nb = 3
    integer, parameter :: are(9) = (/10, 1, 2, 1, 8, 1, 2, 1, 9/), aim(9) = (/1, 1, -1, 1, -2, 0, -1, 0, 1/)
    real(c_double), target :: hA(n,n), hOut(n,n), hG(n,n)
    real(c_double) :: hL(n,n), hM(n,n)
    integer(c_int), target :: hKb(1), hIpiv(n)
    type(c_ptr) :: dA, dKb, dIpiv, dInfo
    integer :: i, j, kb
    real(c_double), parameter :: tol = 1.0d-10

    ! Symmetric (complex symmetric for c/z) and diagonally dominant: the Bunch-Kaufman
    ! pivoting keeps 1x1 pivots without interchanges
    hA = real(reshape(are, (/n, n/)), c_double)
    call dalloc(dA, n*n, 8_c_size_t)
    call dalloc(dKb, 1, 4_c_size_t)
    call dalloc(dIpiv, n, 4_c_size_t)
    call dalloc(dInfo, 1, 4_c_size_t)
    ! The strictly upper triangle is not referenced with uplo lower: garbage there makes a
    ! binding passing the wrong uplo fail. hA keeps the true matrix for the check.
    hG = hA
    do j = 2, n
      hG(1:j-1,j) = 99
    end do
    call put_d(dA, hG, n*n)
    call poison(dKb, 4_c_size_t)
    call poison(dIpiv, int(n, c_size_t) * 4)
    call poison(dInfo, 4_c_size_t)
    call rocsolverCheck(rocsolver_dlasyf(handle, rocblas_fill_lower, n, nb, dKb, dA, n, dIpiv, dInfo))
    call check_info(dInfo, 1, "dlasyf")
    call get_i(hKb, dKb, 1)
    call get_i(hIpiv, dIpiv, n)
    call get_d(hOut, dA, n*n)
    kb = hKb(1)
    if (kb /= nb .and. kb /= nb - 1) then
      write(*,*) "FAILED! dlasyf kb = ", kb, " expected ", nb, " or ", nb - 1
      call exit(1)
    end if
    do j = 1, kb
      if (hIpiv(j) /= j) then
        write(*,*) "FAILED! dlasyf ipiv(", j, ") = ", hIpiv(j), " expected ", j
        call exit(1)
      end if
    end do

    ! A = Lb*Mb*Lb^T: Lb is unit lower triangular with the first kb columns of L below the
    ! diagonal, Mb is block diagonal with D (kb x kb) and the updated trailing block A22
    hL = 0
    hM = 0
    do i = 1, n
      hL(i,i) = 1
    end do
    do j = 1, kb
      hL(j+1:n,j) = hOut(j+1:n,j)
      hM(j,j) = hOut(j,j)
    end do
    do j = kb + 1, n
      do i = j, n
        hM(i,j) = hOut(i,j)
        hM(j,i) = hOut(i,j)
      end do
    end do
    call cmp2_d(matmul(hL, matmul(hM, transpose(hL))), hA, tol, "dlasyf")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dKb))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3, nb = 3
    integer, parameter :: are(9) = (/10, 1, 2, 1, 8, 1, 2, 1, 9/), aim(9) = (/1, 1, -1, 1, -2, 0, -1, 0, 1/)
    complex(c_float_complex), target :: hA(n,n), hOut(n,n), hG(n,n)
    complex(c_float_complex) :: hL(n,n), hM(n,n)
    integer(c_int), target :: hKb(1), hIpiv(n)
    type(c_ptr) :: dA, dKb, dIpiv, dInfo
    integer :: i, j, kb
    real(c_double), parameter :: tol = 1.0d-3

    ! Symmetric (complex symmetric for c/z) and diagonally dominant: the Bunch-Kaufman
    ! pivoting keeps 1x1 pivots without interchanges
    hA = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_float)
    call dalloc(dA, n*n, 8_c_size_t)
    call dalloc(dKb, 1, 4_c_size_t)
    call dalloc(dIpiv, n, 4_c_size_t)
    call dalloc(dInfo, 1, 4_c_size_t)
    ! The strictly upper triangle is not referenced with uplo lower: garbage there makes a
    ! binding passing the wrong uplo fail. hA keeps the true matrix for the check.
    hG = hA
    do j = 2, n
      hG(1:j-1,j) = cmplx(99, -7, kind=c_float)
    end do
    call put_c(dA, hG, n*n)
    call poison(dKb, 4_c_size_t)
    call poison(dIpiv, int(n, c_size_t) * 4)
    call poison(dInfo, 4_c_size_t)
    call rocsolverCheck(rocsolver_clasyf(handle, rocblas_fill_lower, n, nb, dKb, dA, n, dIpiv, dInfo))
    call check_info(dInfo, 1, "clasyf")
    call get_i(hKb, dKb, 1)
    call get_i(hIpiv, dIpiv, n)
    call get_c(hOut, dA, n*n)
    kb = hKb(1)
    if (kb /= nb .and. kb /= nb - 1) then
      write(*,*) "FAILED! clasyf kb = ", kb, " expected ", nb, " or ", nb - 1
      call exit(1)
    end if
    do j = 1, kb
      if (hIpiv(j) /= j) then
        write(*,*) "FAILED! clasyf ipiv(", j, ") = ", hIpiv(j), " expected ", j
        call exit(1)
      end if
    end do

    ! A = Lb*Mb*Lb^T: Lb is unit lower triangular with the first kb columns of L below the
    ! diagonal, Mb is block diagonal with D (kb x kb) and the updated trailing block A22
    hL = 0
    hM = 0
    do i = 1, n
      hL(i,i) = 1
    end do
    do j = 1, kb
      hL(j+1:n,j) = hOut(j+1:n,j)
      hM(j,j) = hOut(j,j)
    end do
    do j = kb + 1, n
      do i = j, n
        hM(i,j) = hOut(i,j)
        hM(j,i) = hOut(i,j)
      end do
    end do
    call cmp2_c(matmul(hL, matmul(hM, transpose(hL))), hA, tol, "clasyf")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dKb))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3, nb = 3
    integer, parameter :: are(9) = (/10, 1, 2, 1, 8, 1, 2, 1, 9/), aim(9) = (/1, 1, -1, 1, -2, 0, -1, 0, 1/)
    complex(c_double_complex), target :: hA(n,n), hOut(n,n), hG(n,n)
    complex(c_double_complex) :: hL(n,n), hM(n,n)
    integer(c_int), target :: hKb(1), hIpiv(n)
    type(c_ptr) :: dA, dKb, dIpiv, dInfo
    integer :: i, j, kb
    real(c_double), parameter :: tol = 1.0d-10

    ! Symmetric (complex symmetric for c/z) and diagonally dominant: the Bunch-Kaufman
    ! pivoting keeps 1x1 pivots without interchanges
    hA = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_double)
    call dalloc(dA, n*n, 16_c_size_t)
    call dalloc(dKb, 1, 4_c_size_t)
    call dalloc(dIpiv, n, 4_c_size_t)
    call dalloc(dInfo, 1, 4_c_size_t)
    ! The strictly upper triangle is not referenced with uplo lower: garbage there makes a
    ! binding passing the wrong uplo fail. hA keeps the true matrix for the check.
    hG = hA
    do j = 2, n
      hG(1:j-1,j) = cmplx(99, -7, kind=c_double)
    end do
    call put_z(dA, hG, n*n)
    call poison(dKb, 4_c_size_t)
    call poison(dIpiv, int(n, c_size_t) * 4)
    call poison(dInfo, 4_c_size_t)
    call rocsolverCheck(rocsolver_zlasyf(handle, rocblas_fill_lower, n, nb, dKb, dA, n, dIpiv, dInfo))
    call check_info(dInfo, 1, "zlasyf")
    call get_i(hKb, dKb, 1)
    call get_i(hIpiv, dIpiv, n)
    call get_z(hOut, dA, n*n)
    kb = hKb(1)
    if (kb /= nb .and. kb /= nb - 1) then
      write(*,*) "FAILED! zlasyf kb = ", kb, " expected ", nb, " or ", nb - 1
      call exit(1)
    end if
    do j = 1, kb
      if (hIpiv(j) /= j) then
        write(*,*) "FAILED! zlasyf ipiv(", j, ") = ", hIpiv(j), " expected ", j
        call exit(1)
      end if
    end do

    ! A = Lb*Mb*Lb^T: Lb is unit lower triangular with the first kb columns of L below the
    ! diagonal, Mb is block diagonal with D (kb x kb) and the updated trailing block A22
    hL = 0
    hM = 0
    do i = 1, n
      hL(i,i) = 1
    end do
    do j = 1, kb
      hL(j+1:n,j) = hOut(j+1:n,j)
      hM(j,j) = hOut(j,j)
    end do
    do j = kb + 1, n
      do i = j, n
        hM(i,j) = hOut(i,j)
        hM(j,i) = hOut(i,j)
      end do
    end do
    call cmp2_z(matmul(hL, matmul(hM, transpose(hL))), hA, tol, "zlasyf")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dKb))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dInfo))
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
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_float)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
  end subroutine cmp1_s

  subroutine cmp2_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_float)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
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
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_double)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
  end subroutine cmp1_d

  subroutine cmp2_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_double)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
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
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_float)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
  end subroutine cmp1_c

  subroutine cmp2_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_float)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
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
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_double)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
  end subroutine cmp1_z

  subroutine cmp2_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: err
    err = real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double)
    ! maxval may skip a NaN: any NaN entry fails
    if (any(.not. (abs(got - want) <= huge(1.0_c_double)))) err = huge(1.0_c_double)
    call check_err(err, tol, what)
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

  ! Fill bytes bytes of device memory with 0xFF (-1 for the integer outputs), so
  ! an output the routine did not write fails the checks
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, bytes))
  end subroutine poison

end program rocsolver_lasyf_variants
