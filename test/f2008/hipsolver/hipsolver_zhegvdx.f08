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
! zhegvdx example (Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/
!
! hegvdx solves a selected subset of A*x = lambda*B*x (itype=1). It is run three
! times: range=all (all N), range=I with il=2, iu=3 (2 eigenpairs, the 2nd and
! 3rd) and range=V with (vl, vu] = (0.03, 1.0] (the 3 smallest).
! A0 = D*tridiag(-1,2,-1)*D**H and B0 = D*tridiag(1,4,1)*D**H with D = diag(u**(k-1)),
! u = 0.6+0.8i: genuinely complex off-diagonals, known spectrum
! lambda_k = (2-2c_k)/(4+2c_k), c_k = cos(k*pi/(N+1)) (the two share their
! eigenvectors).
! Only the upper triangle is referenced (uplo = upper): the strict lower triangle
! of the uploads is filled with junk. Before each call A/B are re-uploaded, W is
! poisoned with NaN and devInfo with -1. Checks devInfo = 0, nev (a HOST integer),
! the selected eigenvalues against the reference, the residuals
! ||A0*z_k - lambda_k*B0*z_k|| and Z**H*B0*Z = I for the returned eigenvectors.
!!!!!!!!!!!!!!
!
program hipsolver_zhegvdx
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums
  implicit none

  integer, parameter :: wp = c_double
  integer(c_int), parameter :: N = 4, lda = N, ldb = N
  integer(c_size_t), parameter :: es = 16, rs = 8

  complex(wp) :: hA(N,N), hB(N,N)
  complex(wp) :: hA0(N,N), hB0(N,N)
  real(wp) :: hW(N)
  real(wp) :: ref(N), pi, cth, tol
  complex(wp), pointer :: dA(:,:), dB(:,:)
  real(wp), pointer :: dW(:)
  integer(c_int), pointer :: dInfo(:)
  integer(c_int) :: hInfo(1)
  type(c_ptr) :: handle = c_null_ptr
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_zhegvdx' (Fortran 2008 interfaces) - "

  pi = acos(-1.0_wp)
  tol = 1000 * N * epsilon(1.0_wp)
  hA0 = 0; hB0 = 0
  do i = 1, N
    hA0(i,i) = 2; hB0(i,i) = 4
    if (i < N) then
      hA0(i,i+1) = cmplx(-0.6_wp, 0.8_wp, wp); hA0(i+1,i) = cmplx(-0.6_wp, -0.8_wp, wp)
      hB0(i,i+1) = cmplx(0.6_wp, -0.8_wp, wp); hB0(i+1,i) = cmplx(0.6_wp, 0.8_wp, wp)
    end if
    cth = cos(i * pi / (N + 1))
    ref(i) = (2 - 2*cth) / (4 + 2*cth)
  end do

  call hipsolverCheck(hipsolverCreate(handle))
  call hipCheck(hipMalloc(dA, source=hA0))
  call hipCheck(hipMalloc(dB, source=hB0))
  call hipCheck(hipMalloc(dW, mold=hW))
  call hipCheck(hipMalloc(dInfo, 1))

  call run(HIPSOLVER_EIG_RANGE_ALL, 0.0_wp, 0.0_wp, 1, N, 1, N, "range=all")
  call run(HIPSOLVER_EIG_RANGE_I, 0.0_wp, 0.0_wp, 2, 3, 2, 2, "range=I")
  call run(HIPSOLVER_EIG_RANGE_V, 0.03_wp, 1.0_wp, 0, 0, 1, 3, "range=V")

  call hipCheck(hipFree(dA)); call hipCheck(hipFree(dB)); call hipCheck(hipFree(dW))
  call hipCheck(hipFree(dInfo))
  call hipsolverCheck(hipsolverDestroy(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  ! Fresh upload of A/B (junk in the unreferenced strict lower triangle) and
  ! poisoned outputs: 0xFF bytes are NaN for W and -1 for devInfo.
  subroutine upload()
    integer :: j
    hA = hA0; hB = hB0
    do j = 1, N - 1
      hA(j+1:N,j) = 99; hB(j+1:N,j) = -77
    end do
    call hipCheck(hipMemcpy(dA, hA, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, hB, hipMemcpyHostToDevice))
    call hipCheck(hipMemset(c_loc(dW(1)), 255, N * rs))
    call hipCheck(hipMemset(c_loc(dInfo(1)), 255, 4_c_size_t))
  end subroutine upload

  subroutine run(rng, vl, vu, il, iu, first, cnt, what)
    integer(c_int), intent(in) :: rng, il, iu, first, cnt
    real(wp), intent(in) :: vl, vu
    character(*), intent(in) :: what
    integer(c_int) :: hNev, nevBuf, lwork
    type(c_ptr) :: dWork

    call upload()
    hNev = -1; nevBuf = -1
    call hipsolverCheck(hipsolverZhegvdx_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, rng, &
         HIPSOLVER_FILL_MODE_UPPER, N, c_loc(dA(1,1)), lda, c_loc(dB(1,1)), ldb, vl, vu, il, iu, nevBuf, c_loc(dW(1)), lwork))
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t) * es, 1_c_size_t)))
    call hipsolverCheck(hipsolverZhegvdx(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, rng, &
         HIPSOLVER_FILL_MODE_UPPER, N, c_loc(dA(1,1)), lda, c_loc(dB(1,1)), ldb, vl, vu, il, iu, hNev, c_loc(dW(1)), &
         dWork, lwork, &
         c_loc(dInfo(1))))
    if (hNev /= cnt) then
      write(*,*) "FAILED! ", what, ": nev = ", hNev, " expected ", cnt; call exit(1)
    end if
    call check(cnt, first, what)
    call hipCheck(hipFree(dWork))
  end subroutine run

  ! Checks devInfo, the nev selected eigenvalues (ref(first:first+nev-1)), the
  ! residuals and the B-orthonormality of the returned eigenvectors (NaN-safe).
  subroutine check(nev, first, what)
    integer(c_int), intent(in) :: nev, first
    character(*), intent(in) :: what
    complex(wp) :: G(N,N)
    real(wp) :: err
    integer :: j

    call hipCheck(hipMemcpy(hA, dA, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(hW, dW, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(hInfo, dInfo, hipMemcpyDeviceToHost))
    if (hInfo(1) /= 0) then
      write(*,*) "FAILED! ", what, ": info = ", hInfo(1), " (expected 0)"; call exit(1)
    end if
    do j = 1, nev
      err = abs(hW(j) - ref(first + j - 1))
      if (.not. err <= tol) then
        write(*,*) "FAILED! ", what, ": lambda(", j, ") = ", hW(j), " expected ", ref(first + j - 1)
        call exit(1)
      end if
      err = sum(abs(matmul(hA0, hA(:,j)) - hW(j) * matmul(hB0, hA(:,j))))
      if (.not. err <= tol) then
        write(*,*) "FAILED! ", what, ": residual = ", err, " eigenpair ", j; call exit(1)
      end if
    end do
    G(1:nev,1:nev) = matmul(conjg(transpose(hA(:,1:nev))), matmul(hB0, hA(:,1:nev)))
    do j = 1, nev
      G(j,j) = G(j,j) - 1
    end do
    err = sum(abs(G(1:nev,1:nev)))
    if (.not. err <= tol) then
      write(*,*) "FAILED! ", what, ": Z**H*B*Z /= I, error = ", err; call exit(1)
    end if
  end subroutine check

end program hipsolver_zhegvdx
