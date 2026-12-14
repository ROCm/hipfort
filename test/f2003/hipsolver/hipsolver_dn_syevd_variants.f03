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
! hipSOLVER Dn symmetric/Hermitian eigensolvers in every precision (Fortran
! 2003 interfaces), each with its _bufferSize query:
!   hipsolverDn{S,D}syevd / {C,Z}heevd          divide and conquer
!   hipsolverDn{S,D}syevdx / {C,Z}heevdx        selected eigenvalues (range V)
!   hipsolverDn{S,D}syevj / {C,Z}heevj          Jacobi
!   hipsolverDn{S,D}syevjBatched / {C,Z}heevjBatched
! and hipsolverDnXsyevjSetTolerance / hipsolverDnXsyevjSetSortEig on the
! Jacobi parameters.
!
! A is 3x3 with eigenvalues 1, 3 and 5 (a real symmetric matrix for S and D, a
! Hermitian one with imaginary off-diagonals for C and Z). Every solver must
! return them in ascending order, the vector solvers with A V = V diag(W);
! syevdx/heevdx keeps the two in (2, 6]. The batched solver gets A and 2*A.
! devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_syevd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_syevd_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call syevd_s(handle)
  call syevd_d(handle)
  call syevd_c(handle)
  call syevd_z(handle)

  call hipsolverCheck(hipsolverDnDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

  ! Copies n devInfo entries back and fails unless all are zero.
  subroutine check_info(dInfo, n, what)
    type(c_ptr), intent(in) :: dInfo
    integer, intent(in) :: n
    character(len=*), intent(in) :: what
    integer(c_int), target :: hInfo(n)
    hInfo = -1
    call hipCheck(hipMemcpy(c_loc(hInfo(1)), dInfo, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    if (any(hInfo /= 0)) then
      write(*,*) "FAILED! ", what, ": devInfo = ", hInfo
      call exit(1)
    end if
  end subroutine check_info

  ! Fails if err exceeds tol.
  subroutine check_err(err, tol, what)
    real(c_double), intent(in) :: err, tol
    character(len=*), intent(in) :: what
    if (.not. (err <= tol)) then
      write(*,*) "FAILED! ", what, ": error = ", err
      call exit(1)
    end if
  end subroutine check_err

  subroutine syevd_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    real(c_float), target :: hA(n,n), hV(n,n), hAb(n,n,batch)
    real(c_float), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: j, b

    hA = real(ar, c_float)
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSsyevd_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSsyevd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsyevd(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSsyevd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnSsyevd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-3, &
           "hipsolverDnSsyevd eigenvectors")
    end do

    ! Selected eigenvalues in (2, 6]; nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnSsyevdx_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_float), real(6, c_float), 0, 0, c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSsyevdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsyevdx(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_float), real(6, c_float), 0, 0, c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSsyevdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnSsyevdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(2:3))), c_double), 1.0d-3, "hipsolverDnSsyevdx eigenvalues")

    ! Jacobi, sorted, with a tight tolerance
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverDnXsyevjSetTolerance(params, 1.0d-6))
    call hipsolverCheck(hipsolverDnXsyevjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSsyevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnSsyevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsyevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnSsyevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnSsyevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-3, &
           "hipsolverDnSsyevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSsyevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverDnSsyevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsyevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverDnSsyevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-3, &
           "hipsolverDnSsyevjBatched eigenvalues")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevd_s

  subroutine syevd_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    real(c_double), target :: hA(n,n), hV(n,n), hAb(n,n,batch)
    real(c_double), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: j, b

    hA = real(ar, c_double)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDsyevd_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDsyevd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsyevd(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDsyevd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnDsyevd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-9, &
           "hipsolverDnDsyevd eigenvectors")
    end do

    ! Selected eigenvalues in (2, 6]; nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnDsyevdx_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_double), real(6, c_double), 0, 0, c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDsyevdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsyevdx(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_double), real(6, c_double), 0, 0, c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDsyevdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnDsyevdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(2:3))), c_double), 1.0d-9, "hipsolverDnDsyevdx eigenvalues")

    ! Jacobi, sorted, with a tight tolerance
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverDnXsyevjSetTolerance(params, 1.0d-12))
    call hipsolverCheck(hipsolverDnXsyevjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDsyevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnDsyevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsyevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnDsyevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnDsyevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-9, &
           "hipsolverDnDsyevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDsyevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverDnDsyevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsyevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverDnDsyevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-9, &
           "hipsolverDnDsyevjBatched eigenvalues")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevd_d

  subroutine syevd_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    complex(c_float_complex), target :: hA(n,n), hV(n,n), hAb(n,n,batch)
    real(c_float), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: j, b

    hA = cmplx(acr, aci, c_float)
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCheevd_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnCheevd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCheevd(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCheevd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnCheevd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-3, &
           "hipsolverDnCheevd eigenvectors")
    end do

    ! Selected eigenvalues in (2, 6]; nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnCheevdx_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_float), real(6, c_float), 0, 0, c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnCheevdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCheevdx(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_float), real(6, c_float), 0, 0, c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCheevdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnCheevdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(2:3))), c_double), 1.0d-3, "hipsolverDnCheevdx eigenvalues")

    ! Jacobi, sorted, with a tight tolerance
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverDnXsyevjSetTolerance(params, 1.0d-6))
    call hipsolverCheck(hipsolverDnXsyevjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCheevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnCheevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCheevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnCheevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnCheevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-3, &
           "hipsolverDnCheevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnCheevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverDnCheevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnCheevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverDnCheevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-3, &
           "hipsolverDnCheevjBatched eigenvalues")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevd_c

  subroutine syevd_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    complex(c_double_complex), target :: hA(n,n), hV(n,n), hAb(n,n,batch)
    real(c_double), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: j, b

    hA = cmplx(acr, aci, c_double)
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZheevd_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZheevd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZheevd(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZheevd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnZheevd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-9, &
           "hipsolverDnZheevd eigenvectors")
    end do

    ! Selected eigenvalues in (2, 6]; nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnZheevdx_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_double), real(6, c_double), 0, 0, c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZheevdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZheevdx(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_RANGE_V, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, real(2, c_double), real(6, c_double), 0, 0, c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZheevdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnZheevdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(2:3))), c_double), 1.0d-9, "hipsolverDnZheevdx eigenvalues")

    ! Jacobi, sorted, with a tight tolerance
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverDnXsyevjSetTolerance(params, 1.0d-12))
    call hipsolverCheck(hipsolverDnXsyevjSetSortEig(params, 1))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZheevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnZheevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZheevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnZheevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnZheevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-9, &
           "hipsolverDnZheevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZheevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverDnZheevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZheevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverDnZheevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-9, &
           "hipsolverDnZheevjBatched eigenvalues")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevd_z

end program hipsolver_dn_syevd_variants
