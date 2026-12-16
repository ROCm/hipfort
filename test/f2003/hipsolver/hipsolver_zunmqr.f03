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
! hipsolverZunmqr example (double-complex multiply by Q from a QR
! factorization, Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/
!
! Self-verifying: factorize the M x K matrix A with geqrf to obtain Q (as K
! Householder reflectors + tau), then form Q*C with unmqr (SIDE_LEFT, OP_N).
! The reflectors and tau are read back after geqrf and the host applies
! Q = H(1)*...*H(k), H(i) = I - tau(i)*v(i)*v(i)**H, to the original C; the
! device result must match this reference (a no-op, Q**H instead of Q or a
! wrong side all fail). ||Q*C||_F = ||C||_F is also checked (Q is unitary).
! lda and ldc are larger than M to exercise the leading dimensions.
!
! f2003 style: device buffers are type(c_ptr) allocated by byte count; host
! data is moved with hipMemcpy + c_loc. tau and devInfo are passed as
! c_loc of c_f_pointer views of their device allocations.
!!!!!!!!!!!!!!/
!
program zunmqr
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  integer(c_int), parameter :: M = 4
  integer(c_int), parameter :: N = 2   ! number of columns of C
  integer(c_int), parameter :: K = 3   ! number of reflectors (columns of A)
  integer(c_int), parameter :: lda = 5
  integer(c_int), parameter :: ldc = 6

  ! Matrix to factorize and a separate C to multiply (column-major)
  complex(c_double_complex), target :: hA(lda,K), hC(ldc,N), hTau(K)
  complex(c_double_complex) :: hC0(M,N), hRef(M,N)
  real(c_double) :: norm_in, norm_out

  integer(c_size_t) :: size_A = int(lda*K, c_size_t)
  integer(c_size_t) :: size_C = int(ldc*N, c_size_t)
  integer(c_size_t) :: size_tau = int(K, c_size_t)

  type(c_ptr) :: handle = c_null_ptr
  type(c_ptr) :: dA, dC, dTau, dInfo, dWork
  complex(c_double_complex), pointer :: dTau_p(:)
  integer(c_int), pointer :: dInfo_p(:)
  integer(c_int), target :: hInfo
  integer(c_int) :: lwork_qr, lwork_mq, lwork

  real(c_double) :: tol
  real(c_double), parameter :: eps = epsilon(1.0_c_double)
  !
  write(*,"(a)",advance="no") "-- Running test 'hipsolverZunmqr' (Fortran 2003 interfaces) - "

  ! Inputs; the padding rows beyond M hold a sentinel
  hA = cmplx(-777, 555, kind=c_double)
  hA(1:M,:) = cmplx(reshape((/2, 1, -1, 3,  1, 4, 2, -2,  -3, 1, 5, 1/), (/M,K/)), &
              reshape((/1, 0, 2, -1,  0, -1, 1, 3,  2, 1, 0, -2/), (/M,K/)), kind=c_double)
  hC0 = cmplx(reshape((/1, 2, 3, 4,  5, -6, 7, 8/), (/M,N/)), &
        reshape((/1, 0, -1, 2,  0, 2, 1, -1/), (/M,N/)), kind=c_double)
  hC = cmplx(-777, 555, kind=c_double)
  hC(1:M,:) = hC0

  ! Norm of the input C (Frobenius)
  norm_in = sqrt(sum(abs(hC0)**2))

  call hipsolverCheck(hipsolverCreate(handle))

  ! Allocate device-side memory
  call hipCheck(hipMalloc(dA, size_A * 16))
  call hipCheck(hipMalloc(dC, size_C * 16))
  call hipCheck(hipMalloc(dTau, size_tau * 16))
  call hipCheck(hipMalloc(dInfo, 4_c_size_t))
  call c_f_pointer(dTau, dTau_p, (/int(size_tau)/))
  call c_f_pointer(dInfo, dInfo_p, (/1/))

  ! Copy inputs to device
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), size_A * 16, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), size_C * 16, hipMemcpyHostToDevice))

  ! Workspace big enough for both geqrf and unmqr
  call hipsolverCheck(hipsolverZgeqrf_bufferSize(handle, M, K, dA, lda, lwork_qr))
  call hipsolverCheck(hipsolverZunmqr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_N, &
       M, N, K, dA, lda, c_loc(dTau_p(1)), dC, ldc, lwork_mq))
  lwork = max(lwork_qr, lwork_mq)
  call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

  ! Factorize A = Q*R (Q stored as reflectors) and read the reflectors and tau back
  call hipsolverCheck(hipsolverZgeqrf(handle, M, K, dA, lda, c_loc(dTau_p(1)), dWork, lwork, c_loc(dInfo_p(1))))
  call hipCheck(hipMemcpy(c_loc(hInfo), dInfo, 4_c_size_t, hipMemcpyDeviceToHost))
  if(hInfo /= 0) then
    write(*,*) "FAILED! geqrf info = ", hInfo, " (expected 0)"
    call exit(1)
  end if
  call hipCheck(hipMemcpy(c_loc(hA(1,1)), dA, size_A * 16, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hTau(1)), dTau, size_tau * 16, hipMemcpyDeviceToHost))

  ! Form C <- Q*C in place
  call hipsolverCheck(hipsolverZunmqr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_N, &
       M, N, K, dA, lda, c_loc(dTau_p(1)), dC, ldc, dWork, lwork, c_loc(dInfo_p(1))))
  call hipCheck(hipMemcpy(c_loc(hInfo), dInfo, 4_c_size_t, hipMemcpyDeviceToHost))
  if(hInfo /= 0) then
    write(*,*) "FAILED! unmqr info = ", hInfo, " (expected 0)"
    call exit(1)
  end if

  ! Copy the transformed C back to host
  call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, size_C * 16, hipMemcpyDeviceToHost))

  ! Host reference: apply Q, rebuilt from the returned reflectors and tau, to C0
  hRef = hC0
  call apply_q(hA(1:M,1:K), hTau, hRef)
  tol = 100 * eps * M * max(norm_in, 1.0_c_double)
  if(any(.not. (abs(hC(1:M,:) - hRef) <= tol))) then
      write(*,*) "FAILED! Q*C differs from the host reference, max error = ", maxval(abs(hC(1:M,:) - hRef))
      call exit(1)
  end if

  ! Verify ||Q*C||_F = ||C||_F (Q is unitary)
  norm_out = sqrt(sum(abs(hC(1:M,:))**2))
  if(.not. (abs(norm_out - norm_in) <= tol)) then
      write(*,*) "FAILED! Norm not preserved! ||C|| = ", norm_in, " ||Q*C|| = ", norm_out
      call exit(1)
  end if

  ! Clean up
  call hipCheck(hipFree(dWork))
  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dC))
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

end program zunmqr
