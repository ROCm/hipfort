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
! labrd in all precisions (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/auxiliary.html
!
! labrd with k = m = n reduces a whole 3x3 matrix to bidiagonal form B. The
! diagonal D and superdiagonal E must keep the Frobenius norm of A
! (sum D^2 + sum E^2 = ||A||_F^2) and its determinant in modulus (|prod D| = |det A|).
!!!!!!!!!!!!!!
!
program rocsolver_labrd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_labrd_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 3, n = 3, k = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    real(c_float), target :: hA(m,n)
    real(c_float), target :: hD(k), hE(k)
    real(c_float) :: det
    real(c_double) :: fro
    type(c_ptr) :: dA, dD, dE, dTauq, dTaup, dX, dY
    real(c_double), parameter :: tol = 1.0d-3

    hA = real(reshape(are, (/m, n/)), c_float)
    det = hA(1,1) * (hA(2,2) * hA(3,3) - hA(2,3) * hA(3,2)) - hA(1,2) * (hA(2,1) * hA(3,3) - hA(2,3) * hA(3,1)) &
        + hA(1,3) * (hA(2,1) * hA(3,2) - hA(2,2) * hA(3,1))
    fro = real(sum(abs(hA)**2), c_double)

    call dalloc(dA, m*n, 4_c_size_t)
    call dalloc(dD, k, 4_c_size_t)
    call dalloc(dE, k, 4_c_size_t)
    call dalloc(dTauq, k, 4_c_size_t)
    call dalloc(dTaup, k, 4_c_size_t)
    call dalloc(dX, m*k, 4_c_size_t)
    call dalloc(dY, n*k, 4_c_size_t)
    call put_s(dA, hA, m*n)
    ! k = min(m,n): the whole matrix is reduced to the bidiagonal form B = Q^H*A*P
    call rocsolverCheck(rocsolver_slabrd(handle, m, n, k, dA, m, dD, dE, dTauq, dTaup, dX, m, dY, n))
    call getr_s(hD, dD, k)
    call getr_s(hE, dE, k)
    ! Q and P are unitary: B keeps the Frobenius norm and |det| of A
    call check_err(abs(real(sum(hD**2) + sum(hE(1:k-1)**2), c_double) - fro) / fro, tol, "slabrd Frobenius norm")
    call check_err(real(abs(abs(product(hD)) - abs(det)) / abs(det), c_double), tol, "slabrd determinant")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dY))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3, n = 3, k = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    real(c_double), target :: hA(m,n)
    real(c_double), target :: hD(k), hE(k)
    real(c_double) :: det
    real(c_double) :: fro
    type(c_ptr) :: dA, dD, dE, dTauq, dTaup, dX, dY
    real(c_double), parameter :: tol = 1.0d-10

    hA = real(reshape(are, (/m, n/)), c_double)
    det = hA(1,1) * (hA(2,2) * hA(3,3) - hA(2,3) * hA(3,2)) - hA(1,2) * (hA(2,1) * hA(3,3) - hA(2,3) * hA(3,1)) &
        + hA(1,3) * (hA(2,1) * hA(3,2) - hA(2,2) * hA(3,1))
    fro = real(sum(abs(hA)**2), c_double)

    call dalloc(dA, m*n, 8_c_size_t)
    call dalloc(dD, k, 8_c_size_t)
    call dalloc(dE, k, 8_c_size_t)
    call dalloc(dTauq, k, 8_c_size_t)
    call dalloc(dTaup, k, 8_c_size_t)
    call dalloc(dX, m*k, 8_c_size_t)
    call dalloc(dY, n*k, 8_c_size_t)
    call put_d(dA, hA, m*n)
    ! k = min(m,n): the whole matrix is reduced to the bidiagonal form B = Q^H*A*P
    call rocsolverCheck(rocsolver_dlabrd(handle, m, n, k, dA, m, dD, dE, dTauq, dTaup, dX, m, dY, n))
    call getr_d(hD, dD, k)
    call getr_d(hE, dE, k)
    ! Q and P are unitary: B keeps the Frobenius norm and |det| of A
    call check_err(abs(real(sum(hD**2) + sum(hE(1:k-1)**2), c_double) - fro) / fro, tol, "dlabrd Frobenius norm")
    call check_err(real(abs(abs(product(hD)) - abs(det)) / abs(det), c_double), tol, "dlabrd determinant")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dY))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3, n = 3, k = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    complex(c_float_complex), target :: hA(m,n)
    real(c_float), target :: hD(k), hE(k)
    complex(c_float_complex) :: det
    real(c_double) :: fro
    type(c_ptr) :: dA, dD, dE, dTauq, dTaup, dX, dY
    real(c_double), parameter :: tol = 1.0d-3

    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_float)
    det = hA(1,1) * (hA(2,2) * hA(3,3) - hA(2,3) * hA(3,2)) - hA(1,2) * (hA(2,1) * hA(3,3) - hA(2,3) * hA(3,1)) &
        + hA(1,3) * (hA(2,1) * hA(3,2) - hA(2,2) * hA(3,1))
    fro = real(sum(abs(hA)**2), c_double)

    call dalloc(dA, m*n, 8_c_size_t)
    call dalloc(dD, k, 4_c_size_t)
    call dalloc(dE, k, 4_c_size_t)
    call dalloc(dTauq, k, 8_c_size_t)
    call dalloc(dTaup, k, 8_c_size_t)
    call dalloc(dX, m*k, 8_c_size_t)
    call dalloc(dY, n*k, 8_c_size_t)
    call put_c(dA, hA, m*n)
    ! k = min(m,n): the whole matrix is reduced to the bidiagonal form B = Q^H*A*P
    call rocsolverCheck(rocsolver_clabrd(handle, m, n, k, dA, m, dD, dE, dTauq, dTaup, dX, m, dY, n))
    call getr_s(hD, dD, k)
    call getr_s(hE, dE, k)
    ! Q and P are unitary: B keeps the Frobenius norm and |det| of A
    call check_err(abs(real(sum(hD**2) + sum(hE(1:k-1)**2), c_double) - fro) / fro, tol, "clabrd Frobenius norm")
    call check_err(real(abs(abs(product(hD)) - abs(det)) / abs(det), c_double), tol, "clabrd determinant")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dY))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3, n = 3, k = 3
    integer, parameter :: are(9) = (/4, 2, 1, 1, 5, 3, 2, 1, 6/), aim(9) = (/1, 0, -1, 2, 1, 0, 0, -1, 1/)
    complex(c_double_complex), target :: hA(m,n)
    real(c_double), target :: hD(k), hE(k)
    complex(c_double_complex) :: det
    real(c_double) :: fro
    type(c_ptr) :: dA, dD, dE, dTauq, dTaup, dX, dY
    real(c_double), parameter :: tol = 1.0d-10

    hA = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_double)
    det = hA(1,1) * (hA(2,2) * hA(3,3) - hA(2,3) * hA(3,2)) - hA(1,2) * (hA(2,1) * hA(3,3) - hA(2,3) * hA(3,1)) &
        + hA(1,3) * (hA(2,1) * hA(3,2) - hA(2,2) * hA(3,1))
    fro = real(sum(abs(hA)**2), c_double)

    call dalloc(dA, m*n, 16_c_size_t)
    call dalloc(dD, k, 8_c_size_t)
    call dalloc(dE, k, 8_c_size_t)
    call dalloc(dTauq, k, 16_c_size_t)
    call dalloc(dTaup, k, 16_c_size_t)
    call dalloc(dX, m*k, 16_c_size_t)
    call dalloc(dY, n*k, 16_c_size_t)
    call put_z(dA, hA, m*n)
    ! k = min(m,n): the whole matrix is reduced to the bidiagonal form B = Q^H*A*P
    call rocsolverCheck(rocsolver_zlabrd(handle, m, n, k, dA, m, dD, dE, dTauq, dTaup, dX, m, dY, n))
    call getr_d(hD, dD, k)
    call getr_d(hE, dE, k)
    ! Q and P are unitary: B keeps the Frobenius norm and |det| of A
    call check_err(abs(real(sum(hD**2) + sum(hE(1:k-1)**2), c_double) - fro) / fro, tol, "zlabrd Frobenius norm")
    call check_err(real(abs(abs(product(hD)) - abs(det)) / abs(det), c_double), tol, "zlabrd determinant")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dX))
    call hipCheck(hipFree(dY))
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

end program rocsolver_labrd_variants
