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
! zgesvd example (complex singular value decomposition, Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/
!
! Computes the full SVD (jobu = jobv = 'A') of a 3x2 matrix with known singular
! values, stored with lda = 4 > M (the padding row must be ignored). Checks
! devInfo = 0, each singular value (sorted descending) against the reference,
! the reconstruction A0 = U(:,1:2)*diag(S)*VT and the unitarity of U and VT.
! Outputs are poisoned with 0xFF bytes (NaN, info = -1) before the call.
!
! Note: jobu/jobv are `signed char` job codes passed by value. The hipfort
! binding types them as character(c_char), so a literal such as 'A' is passed
! directly. V returns V**H (N x N). devInfo lives on the DEVICE.
!!!!!!!!!!!!!!
!
program hipsolver_zgesvd
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  implicit none

  integer, parameter :: wp = c_double
  integer(c_int), parameter :: M = 3, N = 2, lda = 4, ldu = M, ldv = N, mn = N
  integer(c_size_t), parameter :: es = 16, rs = 8

  ! A0 = [2*c1, c2] * W with c1 = (1, 2i, 2), c2 = (2, i, -2) (orthogonal, both of
! norm 3) and W = [[0.6, 0.8i], [0.8i, 0.6]] unitary, so A0 is genuinely complex
! with singular values exactly 6 and 3.
  complex(wp) :: hA0(M,N) = reshape((/ (1.2_wp,1.6_wp), (-0.8_wp,2.4_wp), (2.4_wp,-1.6_wp), &
                   (1.2_wp,1.6_wp), (-3.2_wp,0.6_wp), (-1.2_wp,3.2_wp) /), (/M,N/))
  real(wp), parameter :: sref(mn) = (/ 6.0_wp, 3.0_wp /)

  complex(wp), target :: hA(lda,N), hU(ldu,M), hVT(ldv,N)
  complex(wp) :: R(M,N), GU(M,M), GV(N,N)
  real(wp), target :: hS(mn)
  type(c_ptr) :: dA, dS, dU, dV, dWork, dRwork, dInfo, handle = c_null_ptr
  integer(c_int) :: lwork
  integer(c_int), target :: hInfo
  real(wp) :: err, tol
  integer :: i, j

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_zgesvd' (Fortran 2008 interfaces) - "

  tol = 100 * M * epsilon(1.0_wp) * sref(1)
  hA = 99                 ! padding row (lda > M) must not be read
  hA(1:M,:) = hA0

  call hipsolverCheck(hipsolverCreate(handle))
  call hipCheck(hipMalloc(dA,     int(lda,c_size_t) * N * es))
  call hipCheck(hipMalloc(dS,     int(mn,c_size_t) * rs))
  call hipCheck(hipMalloc(dU,     int(ldu,c_size_t) * M * es))
  call hipCheck(hipMalloc(dV,     int(ldv,c_size_t) * N * es))
  call hipCheck(hipMalloc(dRwork, int(mn,c_size_t) * rs))
  call hipCheck(hipMalloc(dInfo,  4_c_size_t))
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(lda,c_size_t) * N * es, hipMemcpyHostToDevice))
  ! Poison the outputs: 0xFF bytes are NaN for S, U, VT and -1 for devInfo
  call hipCheck(hipMemset(dS, 255, int(mn,c_size_t) * rs))
  call hipCheck(hipMemset(dU, 255, int(ldu,c_size_t) * M * es))
  call hipCheck(hipMemset(dV, 255, int(ldv,c_size_t) * N * es))
  call hipCheck(hipMemset(dInfo, 255, 4_c_size_t))

  call hipsolverCheck(hipsolverZgesvd_bufferSize(handle, 'A', 'A', M, N, lwork))
  call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t) * es, 1_c_size_t)))

  call hipsolverCheck(hipsolverZgesvd(handle, 'A', 'A', M, N, dA, lda, dS, &
                                      dU, ldu, dV, ldv, dWork, lwork, dRwork, dInfo))

  call hipCheck(hipMemcpy(c_loc(hInfo), dInfo, 4_c_size_t, hipMemcpyDeviceToHost))
  if (hInfo /= 0) then
     write(*,*) "FAILED! info = ", hInfo, " (expected 0)"
     call exit(1)
  end if
  call hipCheck(hipMemcpy(c_loc(hS(1)), dS, int(mn,c_size_t) * rs, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hU(1,1)), dU, int(ldu,c_size_t) * M * es, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hVT(1,1)), dV, int(ldv,c_size_t) * N * es, hipMemcpyDeviceToHost))

  ! Singular values, sorted descending (NaN-safe comparisons)
  do i = 1, mn
     err = abs(hS(i) - sref(i))
     if (.not. err <= tol) then
        write(*,*) "FAILED! sigma(", i, ") = ", hS(i), " expected ", sref(i)
        call exit(1)
     end if
  end do

  ! Reconstruction A0 = U(:,1:mn) * diag(S) * VT
  do j = 1, N
     do i = 1, M
        R(i,j) = sum(hU(i,1:mn) * hS(1:mn) * hVT(1:mn,j))
     end do
  end do
  err = sum(abs(R - hA0))
  if (.not. err <= tol) then
     write(*,*) "FAILED! ||U*diag(S)*VT - A|| = ", err
     call exit(1)
  end if

  ! U and VT are unitary
  GU = matmul(conjg(transpose(hU)), hU)
  GV = matmul(hVT, conjg(transpose(hVT)))
  do i = 1, M
     GU(i,i) = GU(i,i) - 1
  end do
  do i = 1, N
     GV(i,i) = GV(i,i) - 1
  end do
  err = sum(abs(GU)) + sum(abs(GV))
  if (.not. err <= tol) then
     write(*,*) "FAILED! U or VT not unitary, error = ", err
     call exit(1)
  end if

  call hipCheck(hipFree(dA)); call hipCheck(hipFree(dS)); call hipCheck(hipFree(dU))
  call hipCheck(hipFree(dV)); call hipCheck(hipFree(dRwork)); call hipCheck(hipFree(dWork))
  call hipCheck(hipFree(dInfo))
  call hipsolverCheck(hipsolverDestroy(handle))

  write(*,*) "PASSED!"

end program hipsolver_zgesvd
