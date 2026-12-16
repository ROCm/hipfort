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

!!!!!!!!!!!!!/
! hipsolverZgeqrf example (double-complex QR factorization, Fortran 2003
! interfaces)
! see: https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/
!
! Self-verifying: geqrf overwrites the M x N matrix A (stored with lda > M) with
! R on and above the diagonal and the Householder vectors below it, and writes
! tau. The host rebuilds Q = H(1)*...*H(k), H(i) = I - tau(i)*v(i)*v(i)**H,
! from the returned reflectors and tau, then checks Q**H*Q = I and Q*R = A.
! This pins both the factor and tau, independently of the sign convention.
!
! hipSOLVER uses an explicit workspace sized by the matching _bufferSize query,
! and devInfo lives in device memory.
!
! f2003 style: device buffers are type(c_ptr) allocated by byte count; host
! data is moved with hipMemcpy + c_loc. The call passes type(c_ptr) values, so
! the generic hipsolverZgeqrf resolves to the raw bind(c) interface. tau and
! devInfo are viewed with c_f_pointer and passed as c_loc of their first
! element.
!!!!!!!!!!!!!!/
!
program zgeqrf
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver

  implicit none
  integer :: i

  integer(c_int), parameter :: M = 4
  integer(c_int), parameter :: N = 3
  integer(c_int), parameter :: lda = 5   ! lda > M exercises the leading dimension

  complex(c_double_complex), target :: hA(lda,N)
  complex(c_double_complex) :: hA0(M,N)      ! original kept for verification
  complex(c_double_complex), target :: hTau(N)
  complex(c_double_complex) :: Q(M,M), R(M,N), eye(M,M)

  integer(c_size_t) :: size_A = int(lda*N, c_size_t)
  integer(c_size_t) :: size_tau = int(N, c_size_t)

  type(c_ptr) :: handle = c_null_ptr
  type(c_ptr) :: dA, dTau, dInfo, dWork
  complex(c_double_complex), pointer :: dTau_p(:)
  integer(c_int), pointer :: dInfo_p(:)
  integer(c_int), target :: hInfo
  integer(c_int) :: lwork

  real(c_double) :: tol
  real(c_double), parameter :: eps = epsilon(1.0_c_double)
  !
  write(*,"(a)",advance="no") "-- Running test 'hipsolverZgeqrf' (Fortran 2003 interfaces) - "

  ! Full-rank 4 x 3 input; the padding row lda > M holds a sentinel
  hA0 = cmplx(reshape((/2, 1, -1, 3,  1, 4, 2, -2,  -3, 1, 5, 1/), (/M,N/)), &
        reshape((/1, 0, 2, -1,  0, -1, 1, 3,  2, 1, 0, -2/), (/M,N/)), kind=c_double)
  hA = cmplx(-777, 555, kind=c_double)
  hA(1:M,:) = hA0

  call hipsolverCheck(hipsolverCreate(handle))

  ! Allocate device-side memory
  call hipCheck(hipMalloc(dA, size_A * 16))
  call hipCheck(hipMalloc(dTau, size_tau * 16))
  call hipCheck(hipMalloc(dInfo, 4_c_size_t))
  call c_f_pointer(dTau, dTau_p, (/int(size_tau)/))
  call c_f_pointer(dInfo, dInfo_p, (/1/))

  ! Copy memory from host to device
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), size_A * 16, hipMemcpyHostToDevice))

  ! Query workspace size and allocate it
  call hipsolverCheck(hipsolverZgeqrf_bufferSize(handle, M, N, dA, lda, lwork))
  call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

  ! Compute the QR factorization
  call hipsolverCheck(hipsolverZgeqrf(handle, M, N, dA, lda, c_loc(dTau_p(1)), dWork, lwork, c_loc(dInfo_p(1))))
  call hipCheck(hipMemcpy(c_loc(hInfo), dInfo, 4_c_size_t, hipMemcpyDeviceToHost))
  if(hInfo /= 0) then
    write(*,*) "FAILED! geqrf info = ", hInfo, " (expected 0)"
    call exit(1)
  end if

  ! Copy the factorized matrix and tau back to host
  call hipCheck(hipMemcpy(c_loc(hA(1,1)), dA, size_A * 16, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hTau(1)), dTau, size_tau * 16, hipMemcpyDeviceToHost))

  ! R is the upper triangle of the output; Q is rebuilt from reflectors and tau
  R = 0
  do i = 1, N
    R(1:i,i) = hA(1:i,i)
  end do
  eye = 0
  do i = 1, M
    eye(i,i) = 1
  end do
  Q = eye
  call apply_q(hA(1:M,1:N), hTau, Q)

  ! Verify Q**H*Q = I (NaN-safe comparisons)
  tol = 100 * eps * M
  if(any(.not. (abs(matmul(conjg(transpose(Q)), Q) - eye) <= tol))) then
    write(*,*) "FAILED! Q**H*Q /= I, max error = ", maxval(abs(matmul(conjg(transpose(Q)), Q) - eye))
    call exit(1)
  end if

  ! Verify Q*R = A0
  tol = 100 * eps * M * maxval(abs(hA0))
  if(any(.not. (abs(matmul(Q, R) - hA0) <= tol))) then
    write(*,*) "FAILED! Q*R /= A, max error = ", maxval(abs(matmul(Q, R) - hA0))
    call exit(1)
  end if

  ! Clean up
  call hipCheck(hipFree(dWork))
  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dTau))
  call hipCheck(hipFree(dInfo))
  call hipsolverCheck(hipsolverDestroy(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  ! X <- Q*X with Q = H(1)*H(2)*...*H(k), H(i) = I - tau(i)*v*v**H, where
  ! v(1:i-1) = 0, v(i) = 1 and v(i+1:m) = F(i+1:m,i) (geqrf storage of the
  ! reflectors). dot_product conjugates its first argument for complex types.
  subroutine apply_q(F, tau, X)
    complex(c_double_complex), intent(in) :: F(:,:), tau(:)
    complex(c_double_complex), intent(inout) :: X(:,:)
    complex(c_double_complex) :: v(size(X,1))
    integer :: i, j, m
    m = size(X,1)
    do i = size(tau), 1, -1
      v = 0
      v(i) = 1
      v(i+1:m) = F(i+1:m,i)
      do j = 1, size(X,2)
        X(:,j) = X(:,j) - tau(i) * dot_product(v, X(:,j)) * v
      end do
    end do
  end subroutine apply_q

end program zgeqrf
