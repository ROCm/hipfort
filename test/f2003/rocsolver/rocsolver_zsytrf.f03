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
! zsytrf example (Bunch-Kaufman symmetric factorization, double complex, Fortran 2003)
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/
!
! Factorizes a complex SYMMETRIC matrix (A = A^T, not Hermitian) that needs
! Bunch-Kaufman pivoting (LAPACK picks a 1x1 pivot with an interchange and a 2x2
! pivot). Only the upper triangle is referenced (uplo = upper), so the strictly
! lower triangle is filled with garbage. The test requires info == 0 (read back
! from DEVICE memory, primed with a nonzero sentinel) and rebuilds
! A = U*D*U^T on the host from the factor and ipiv (1-based, LAPACK convention).
!
! f2003 style: device buffers are type(c_ptr) allocated by byte count; host data
! is moved with hipMemcpy + c_loc.
!!!!!!!!!!!!!!
!
program zsytrf
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  implicit none
  integer(c_int), parameter :: N = 4, lda = 4
  real(c_double), parameter :: hAre(N,N) = reshape((/ &
       3.0d0,  0.0d0,  5.0d0,  5.0d0, &
       0.0d0, -1.0d0, -2.0d0,  4.0d0, &
       5.0d0, -2.0d0,  0.0d0,  4.0d0, &
       5.0d0,  4.0d0,  4.0d0,  2.0d0/), (/N,N/))
  real(c_double), parameter :: hAim(N,N) = reshape((/ &
       1.0d0,  0.0d0, -1.0d0,  2.0d0, &
       0.0d0,  2.0d0,  1.0d0,  0.0d0, &
      -1.0d0,  1.0d0,  0.0d0,  1.0d0, &
       2.0d0,  0.0d0,  1.0d0, -2.0d0/), (/N,N/))
  complex(c_double_complex), target :: hA0(N,N), hA(N,N), hF(N,N), hM(N,N)
  integer(c_int), target :: hIpiv(N), hInfo(1)
  type(c_ptr) :: dA, dIpiv, dInfo
  type(c_ptr) :: handle
  integer :: i, j
  logical :: ok
  real(c_double) :: err, tol
  write(*,"(a)",advance="no") "-- Running test 'rocsolver_zsytrf' (Fortran 2003 interfaces) - "
  hA0 = cmplx(hAre, hAim, kind=c_double)
  hA = hA0
  do j = 1, N
    do i = j + 1, N
      hA(i,j) = cmplx(100 + 10*i + j, -7, kind=c_double)   ! garbage: never referenced
    end do
  end do
  hIpiv = 0; hInfo = 12345   ! invalid values: a skipped write fails the checks
  call hipCheck(hipMalloc(dA, int(N*N,c_size_t) * 16))
  call hipCheck(hipMalloc(dIpiv, int(N,c_size_t) * 4))
  call hipCheck(hipMalloc(dInfo, 4_c_size_t))
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(N*N,c_size_t) * 16, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dIpiv, c_loc(hIpiv(1)), int(N,c_size_t) * 4, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dInfo, c_loc(hInfo(1)), 4_c_size_t, hipMemcpyHostToDevice))
  call rocblasCheck(rocblas_create_handle(handle))
  call rocsolverCheck(rocsolver_zsytrf(handle, rocblas_fill_upper, N, dA, lda, dIpiv, dInfo))
  call hipCheck(hipMemcpy(c_loc(hInfo(1)), dInfo, 4_c_size_t, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, int(N,c_size_t) * 4, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hF(1,1)), dA, int(N*N,c_size_t) * 16, hipMemcpyDeviceToHost))
  if (hInfo(1) /= 0) then
     write(*,*) "FAILED! info = ", hInfo(1), " (expected 0)"; call exit(1)
  end if
  call rebuild(hF, hIpiv, hM, ok)
  if (.not. ok) then
     write(*,*) "FAILED! invalid ipiv = ", hIpiv; call exit(1)
  end if
  err = maxval(abs(hM - hA0))
  tol = 100 * epsilon(1.0_c_double) * N * maxval(abs(hA0))
  if (.not. (err <= tol)) then   ! NaN-safe
     write(*,*) "FAILED! max |U*D*U^T - A| = ", err, " ipiv = ", hIpiv; call exit(1)
  end if
  call hipCheck(hipFree(dA)); call hipCheck(hipFree(dIpiv)); call hipCheck(hipFree(dInfo))
  call rocblasCheck(rocblas_destroy_handle(handle)); call hipCheck(hipDeviceReset())
  write(*,*) "PASSED!"
contains
  ! LAPACK sytrf, uplo = upper: A = U*D*U^T with U = P(N)*U(N)*...*P(1)*U(1). Block k is
  ! 1x1 if ipiv(k) > 0 (rows/cols k and ipiv(k) interchanged) or 2x2 on kk:kk+1 if
  ! ipiv(kk) = ipiv(kk+1) < 0 (rows/cols kk and -ipiv(kk) interchanged). U(k) is the
  ! identity plus the factor columns of the block above its diagonal. M is rebuilt from
  ! the innermost factor (k = 1) outwards; only the upper triangle of F is read.
  subroutine rebuild(F, ipiv, M, ok)
    complex(c_double_complex), intent(in) :: F(N,N)
    integer(c_int), intent(in) :: ipiv(N)
    complex(c_double_complex), intent(out) :: M(N,N)
    logical, intent(out) :: ok
    complex(c_double_complex) :: T(N,N), tmp(N)
    integer :: k, kk, kp, l
    ok = .false.; M = 0
    k = 1
    do while (k <= N)
      kk = k
      if (ipiv(k) < 0) then   ! 2x2 block kk:kk+1
        if (k == N) return
        if (ipiv(k+1) /= ipiv(k)) return
        k = k + 1
        M(kk,k) = F(kk,k); M(k,kk) = F(kk,k)   ! transpose, not conjugate
      end if
      M(kk,kk) = F(kk,kk); M(k,k) = F(k,k)
      kp = abs(ipiv(k))
      if (kp < 1 .or. kp > k) return
      T = 0
      do l = 1, N
        T(l,l) = 1
      end do
      T(1:kk-1,kk:k) = F(1:kk-1,kk:k)
      M = matmul(T, matmul(M, transpose(T)))
      tmp = M(kk,:); M(kk,:) = M(kp,:); M(kp,:) = tmp
      tmp = M(:,kk); M(:,kk) = M(:,kp); M(:,kp) = tmp
      k = k + 1
    end do
    ok = .true.
  end subroutine rebuild
end program zsytrf
