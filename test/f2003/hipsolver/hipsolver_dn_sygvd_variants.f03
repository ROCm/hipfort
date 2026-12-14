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
! hipSOLVER Dn generalized symmetric/Hermitian eigensolvers in every precision
! (Fortran 2003 interfaces), each with its _bufferSize query:
!   hipsolverDn{S,D}sygvd / {C,Z}hegvd
!   hipsolverDn{S,D}sygvdx / {C,Z}hegvdx   (range I, the two smallest)
!   hipsolverDn{S,D}sygvj / {C,Z}hegvj
!
! Solves A x = lambda B x (itype 1) with A of eigenvalues 1, 3, 5 (real
! symmetric for S and D, Hermitian for C and Z) and B = 2 I, so lambda must be
! 0.5, 1.5 and 2.5 in ascending order; the vector solvers must also satisfy
! A x = lambda B x. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_sygvd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_sygvd_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call sygvd_s(handle)
  call sygvd_d(handle)
  call sygvd_c(handle)
  call sygvd_z(handle)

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

  subroutine sygvd_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/0.5d0, 1.5d0, 2.5d0/)
    real(c_float), target :: hA(n,n), hB(n,n), hV(n,n)
    real(c_float), target :: hW(n)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_float)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSsygvd_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSsygvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsygvd(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSsygvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnSsygvd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-3, &
           "hipsolverDnSsygvd eigenvectors")
    end do

    ! The two smallest eigenvalues (range I); nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnSsygvdx_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_float), real(0, c_float), 1, 2, &
         c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnSsygvdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsygvdx(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_float), real(0, c_float), 1, 2, &
         c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSsygvdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnSsygvdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(1:2))), c_double), 1.0d-3, "hipsolverDnSsygvdx eigenvalues")

    ! Jacobi
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnSsygvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnSsygvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverDnSsygvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnSsygvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnSsygvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-3, &
           "hipsolverDnSsygvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine sygvd_s

  subroutine sygvd_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/0.5d0, 1.5d0, 2.5d0/)
    real(c_double), target :: hA(n,n), hB(n,n), hV(n,n)
    real(c_double), target :: hW(n)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_double)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDsygvd_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDsygvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsygvd(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDsygvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnDsygvd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-9, &
           "hipsolverDnDsygvd eigenvectors")
    end do

    ! The two smallest eigenvalues (range I); nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnDsygvdx_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_double), real(0, c_double), 1, 2, &
         c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnDsygvdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsygvdx(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_double), real(0, c_double), 1, 2, &
         c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDsygvdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnDsygvdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(1:2))), c_double), 1.0d-9, "hipsolverDnDsygvdx eigenvalues")

    ! Jacobi
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnDsygvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnDsygvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnDsygvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnDsygvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnDsygvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-9, &
           "hipsolverDnDsygvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine sygvd_d

  subroutine sygvd_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/0.5d0, 1.5d0, 2.5d0/)
    complex(c_float_complex), target :: hA(n,n), hB(n,n), hV(n,n)
    real(c_float), target :: hW(n)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(acr, aci, c_float)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnChegvd_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnChegvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnChegvd(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnChegvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnChegvd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-3, &
           "hipsolverDnChegvd eigenvectors")
    end do

    ! The two smallest eigenvalues (range I); nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnChegvdx_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_float), real(0, c_float), 1, 2, &
         c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnChegvdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnChegvdx(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_float), real(0, c_float), 1, 2, &
         c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnChegvdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnChegvdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(1:2))), c_double), 1.0d-3, "hipsolverDnChegvdx eigenvalues")

    ! Jacobi
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnChegvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnChegvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDnChegvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnChegvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverDnChegvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-3, &
           "hipsolverDnChegvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine sygvd_c

  subroutine sygvd_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/0.5d0, 1.5d0, 2.5d0/)
    complex(c_double_complex), target :: hA(n,n), hB(n,n), hV(n,n)
    real(c_double), target :: hW(n)
    integer(c_int), target :: lwork, nev
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(acr, aci, c_double)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))

    ! Divide and conquer, eigenvectors too
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZhegvd_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZhegvd_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZhegvd(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZhegvd")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnZhegvd eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-9, &
           "hipsolverDnZhegvd eigenvectors")
    end do

    ! The two smallest eigenvalues (range I); nev is a host scalar
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    nev = -1
    call hipsolverCheck(hipsolverDnZhegvdx_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_double), real(0, c_double), 1, 2, &
         c_loc(nev), dW, c_loc(lwork)))
    if (lwork < 0) call fail("hipsolverDnZhegvdx_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZhegvdx(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_RANGE_I, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, real(0, c_double), real(0, c_double), 1, 2, &
         c_loc(nev), dW, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZhegvdx")
    call hipCheck(hipFree(dWork))
    if (nev /= 2) call fail("hipsolverDnZhegvdx found the wrong number of eigenvalues")
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(2,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW(1:2) - wref(1:2))), c_double), 1.0d-9, "hipsolverDnZhegvdx eigenvalues")

    ! Jacobi
    call hipsolverCheck(hipsolverDnCreateSyevjInfo(params))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDnZhegvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDnZhegvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverDnZhegvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDnZhegvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDnZhegvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-9, &
           "hipsolverDnZhegvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDnDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine sygvd_z

end program hipsolver_dn_sygvd_variants
