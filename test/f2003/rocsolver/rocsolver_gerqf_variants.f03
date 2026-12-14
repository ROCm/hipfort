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
! gerqf in all precisions, single, batched and strided batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! RQ factorization A = R*Q of two full rank 3x4 matrices, the second twice the
! first. Q has orthonormal rows, so the upper triangular R returned in the last
! three columns must satisfy R*R^H = A*A^H.
!!!!!!!!!!!!!!
!
program rocsolver_gerqf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_gerqf_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: m = 3, n = 4, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideP = k
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    real(c_float), target :: hA(m,n,batch), hOut(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! Full rank 3x4 matrix, the second entry twice the first
    hA(:,:,1) = real(reshape(are, (/m, n/)), c_float)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 4_c_size_t)
    call dalloc(dTau, k*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 4_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    call put_s(dA, hA, m*n)
    call rocsolverCheck(rocsolver_sgerqf(handle, m, n, dA, m, dTau))
    call get_s(hOut, dA, m*n)
    call check_rq_s(hA(:,:,1), hOut(:,:,1), tol, "sgerqf")

    do b = 1, batch
      call put_s(pA(b), hA(1,1,b), m*n)
    end do
    call rocsolverCheck(rocsolver_sgerqf_batched(handle, m, n, dAarr, m, dTau, strideP, batch))
    do b = 1, batch
      call get_s(hOut(1,1,b), pA(b), m*n)
      call check_rq_s(hA(:,:,b), hOut(:,:,b), tol, "sgerqf_batched")
    end do

    call put_s(dA, hA, m*n*batch)
    call rocsolverCheck(rocsolver_sgerqf_strided_batched(handle, m, n, dA, m, strideA, dTau, strideP, batch))
    call get_s(hOut, dA, m*n*batch)
    do b = 1, batch
      call check_rq_s(hA(:,:,b), hOut(:,:,b), tol, "sgerqf_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dTau))
  end subroutine run_s

  subroutine check_rq_s(A, F, tol, what)
    ! A = R*Q with Q*Q^H = I, so A*A^H = R*R^H, R upper triangular in the last m columns of F
    real(c_float), intent(in) :: A(:,:), F(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float) :: R(size(A,1), size(A,1))
    integer :: i, j, m, n
    m = size(A,1)
    n = size(A,2)
    R = 0
    do j = 1, m
      do i = 1, j
        R(i,j) = F(i,n-m+j)
      end do
    end do
    call cmp2_s(matmul(R, transpose(R)), matmul(A, transpose(A)), tol, what)
  end subroutine check_rq_s

  subroutine run_d()
    integer(c_int), parameter :: m = 3, n = 4, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideP = k
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    real(c_double), target :: hA(m,n,batch), hOut(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! Full rank 3x4 matrix, the second entry twice the first
    hA(:,:,1) = real(reshape(are, (/m, n/)), c_double)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 8_c_size_t)
    call dalloc(dTau, k*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    call put_d(dA, hA, m*n)
    call rocsolverCheck(rocsolver_dgerqf(handle, m, n, dA, m, dTau))
    call get_d(hOut, dA, m*n)
    call check_rq_d(hA(:,:,1), hOut(:,:,1), tol, "dgerqf")

    do b = 1, batch
      call put_d(pA(b), hA(1,1,b), m*n)
    end do
    call rocsolverCheck(rocsolver_dgerqf_batched(handle, m, n, dAarr, m, dTau, strideP, batch))
    do b = 1, batch
      call get_d(hOut(1,1,b), pA(b), m*n)
      call check_rq_d(hA(:,:,b), hOut(:,:,b), tol, "dgerqf_batched")
    end do

    call put_d(dA, hA, m*n*batch)
    call rocsolverCheck(rocsolver_dgerqf_strided_batched(handle, m, n, dA, m, strideA, dTau, strideP, batch))
    call get_d(hOut, dA, m*n*batch)
    do b = 1, batch
      call check_rq_d(hA(:,:,b), hOut(:,:,b), tol, "dgerqf_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dTau))
  end subroutine run_d

  subroutine check_rq_d(A, F, tol, what)
    ! A = R*Q with Q*Q^H = I, so A*A^H = R*R^H, R upper triangular in the last m columns of F
    real(c_double), intent(in) :: A(:,:), F(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: R(size(A,1), size(A,1))
    integer :: i, j, m, n
    m = size(A,1)
    n = size(A,2)
    R = 0
    do j = 1, m
      do i = 1, j
        R(i,j) = F(i,n-m+j)
      end do
    end do
    call cmp2_d(matmul(R, transpose(R)), matmul(A, transpose(A)), tol, what)
  end subroutine check_rq_d

  subroutine run_c()
    integer(c_int), parameter :: m = 3, n = 4, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideP = k
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    complex(c_float_complex), target :: hA(m,n,batch), hOut(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! Full rank 3x4 matrix, the second entry twice the first
    hA(:,:,1) = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_float)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 8_c_size_t)
    call dalloc(dTau, k*batch, 8_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    call put_c(dA, hA, m*n)
    call rocsolverCheck(rocsolver_cgerqf(handle, m, n, dA, m, dTau))
    call get_c(hOut, dA, m*n)
    call check_rq_c(hA(:,:,1), hOut(:,:,1), tol, "cgerqf")

    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), m*n)
    end do
    call rocsolverCheck(rocsolver_cgerqf_batched(handle, m, n, dAarr, m, dTau, strideP, batch))
    do b = 1, batch
      call get_c(hOut(1,1,b), pA(b), m*n)
      call check_rq_c(hA(:,:,b), hOut(:,:,b), tol, "cgerqf_batched")
    end do

    call put_c(dA, hA, m*n*batch)
    call rocsolverCheck(rocsolver_cgerqf_strided_batched(handle, m, n, dA, m, strideA, dTau, strideP, batch))
    call get_c(hOut, dA, m*n*batch)
    do b = 1, batch
      call check_rq_c(hA(:,:,b), hOut(:,:,b), tol, "cgerqf_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dTau))
  end subroutine run_c

  subroutine check_rq_c(A, F, tol, what)
    ! A = R*Q with Q*Q^H = I, so A*A^H = R*R^H, R upper triangular in the last m columns of F
    complex(c_float_complex), intent(in) :: A(:,:), F(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex) :: R(size(A,1), size(A,1))
    integer :: i, j, m, n
    m = size(A,1)
    n = size(A,2)
    R = 0
    do j = 1, m
      do i = 1, j
        R(i,j) = F(i,n-m+j)
      end do
    end do
    call cmp2_c(matmul(R, conjg(transpose(R))), matmul(A, conjg(transpose(A))), tol, what)
  end subroutine check_rq_c

  subroutine run_z()
    integer(c_int), parameter :: m = 3, n = 4, k = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = m*n, strideP = k
    integer, parameter :: are(12) = (/2, 1, 0, 0, 3, 1, 1, 0, 4, -1, 2, 1/)
    integer, parameter :: aim(12) = (/1, 0, 1, -1, 0, 0, 0, 2, 0, 1, 0, -1/)
    complex(c_double_complex), target :: hA(m,n,batch), hOut(m,n,batch)
    type(c_ptr), target :: pA(batch)
    type(c_ptr) :: dA, dTau, dAarr
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! Full rank 3x4 matrix, the second entry twice the first
    hA(:,:,1) = cmplx(reshape(are, (/m, n/)), reshape(aim, (/m, n/)), kind=c_double)
    hA(:,:,2) = 2 * hA(:,:,1)

    call dalloc(dA, m*n*batch, 16_c_size_t)
    call dalloc(dTau, k*batch, 16_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), m*n, 16_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)

    call put_z(dA, hA, m*n)
    call rocsolverCheck(rocsolver_zgerqf(handle, m, n, dA, m, dTau))
    call get_z(hOut, dA, m*n)
    call check_rq_z(hA(:,:,1), hOut(:,:,1), tol, "zgerqf")

    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), m*n)
    end do
    call rocsolverCheck(rocsolver_zgerqf_batched(handle, m, n, dAarr, m, dTau, strideP, batch))
    do b = 1, batch
      call get_z(hOut(1,1,b), pA(b), m*n)
      call check_rq_z(hA(:,:,b), hOut(:,:,b), tol, "zgerqf_batched")
    end do

    call put_z(dA, hA, m*n*batch)
    call rocsolverCheck(rocsolver_zgerqf_strided_batched(handle, m, n, dA, m, strideA, dTau, strideP, batch))
    call get_z(hOut, dA, m*n*batch)
    do b = 1, batch
      call check_rq_z(hA(:,:,b), hOut(:,:,b), tol, "zgerqf_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
    end do
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dTau))
  end subroutine run_z

  subroutine check_rq_z(A, F, tol, what)
    ! A = R*Q with Q*Q^H = I, so A*A^H = R*R^H, R upper triangular in the last m columns of F
    complex(c_double_complex), intent(in) :: A(:,:), F(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex) :: R(size(A,1), size(A,1))
    integer :: i, j, m, n
    m = size(A,1)
    n = size(A,2)
    R = 0
    do j = 1, m
      do i = 1, j
        R(i,j) = F(i,n-m+j)
      end do
    end do
    call cmp2_z(matmul(R, conjg(transpose(R))), matmul(A, conjg(transpose(A))), tol, what)
  end subroutine check_rq_z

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

end program rocsolver_gerqf_variants
