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
! hipSOLVER Dn QR in every precision (Fortran 2003 interfaces):
! hipsolverDn{S,D,C,Z}geqrf, hipsolverDn{S,D}orgqr / hipsolverDn{C,Z}ungqr and
! hipsolverDn{S,D}ormqr / hipsolverDn{C,Z}unmqr, with their _bufferSize queries.
!
! Factorizes a full-rank 4x3 matrix A = Q R. orgqr/ungqr builds the explicit
! 4x3 Q, checked through Q**H Q = I and Q R = A. ormqr/unmqr applies Q**H
! (Q**T for real types) to A from the left, which must give R on top of a zero
! row. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_dn_geqrf_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_geqrf_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call geqrf_s(handle)
  call geqrf_d(handle)
  call geqrf_c(handle)
  call geqrf_z(handle)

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

  subroutine geqrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_float), target :: hA(m,n), hQR(m,n), hQ(m,n), hC(m,n)
    real(c_float) :: hR(n,n), eye(n,n)
    type(c_ptr) :: dA, dQ, dC, dTau, dInfo, dWork
    integer(c_int), target :: lw_geqrf, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_float)
    matbytes = int(m*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_geqrf = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverDnSgeqrf_bufferSize(handle, m, n, dA, m, c_loc(lw_geqrf)))
    call hipsolverCheck(hipsolverDnSorgqr_bufferSize(handle, m, n, n, dA, m, dTau, c_loc(lw_org)))
    call hipsolverCheck(hipsolverDnSormqr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_T, m, n, n, dA, m, &
         dTau, dC, m, c_loc(lw_orm)))
    if (min(lw_geqrf, lw_org, lw_orm) < 0) call fail("hipsolverDnS QR _bufferSize did not set lwork")
    lwork = max(lw_geqrf, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))

    call hipsolverCheck(hipsolverDnSgeqrf(handle, m, n, dA, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSgeqrf")
    call hipCheck(hipMemcpy(c_loc(hQR(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hQR(i,j)
      end do
    end do

    ! Explicit Q from a copy of the reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDnSorgqr(handle, m, n, n, dQ, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSorgqr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul((transpose(hQ)), hQ) - eye)), c_double), 1.0d-3, &
         "hipsolverDnSorgqr Q**H Q")
    call check_err(real(maxval(abs(matmul(hQ, hR) - hA)), c_double), 1.0d-3, "hipsolverDnSorgqr Q R")

    ! Q**H A = [R; 0]
    call hipsolverCheck(hipsolverDnSormqr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_T, m, n, n, dA, m, dTau, &
         dC, m, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnSormqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(max(maxval(abs(hC(1:n,:) - hR)), maxval(abs(hC(m,:)))), c_double), 1.0d-3, &
         "hipsolverDnSormqr Q**H A")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine geqrf_s

  subroutine geqrf_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), target :: hA(m,n), hQR(m,n), hQ(m,n), hC(m,n)
    real(c_double) :: hR(n,n), eye(n,n)
    type(c_ptr) :: dA, dQ, dC, dTau, dInfo, dWork
    integer(c_int), target :: lw_geqrf, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = real(ar, c_double)
    matbytes = int(m*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_geqrf = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverDnDgeqrf_bufferSize(handle, m, n, dA, m, c_loc(lw_geqrf)))
    call hipsolverCheck(hipsolverDnDorgqr_bufferSize(handle, m, n, n, dA, m, dTau, c_loc(lw_org)))
    call hipsolverCheck(hipsolverDnDormqr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_T, m, n, n, dA, m, &
         dTau, dC, m, c_loc(lw_orm)))
    if (min(lw_geqrf, lw_org, lw_orm) < 0) call fail("hipsolverDnD QR _bufferSize did not set lwork")
    lwork = max(lw_geqrf, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverDnDgeqrf(handle, m, n, dA, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDgeqrf")
    call hipCheck(hipMemcpy(c_loc(hQR(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hQR(i,j)
      end do
    end do

    ! Explicit Q from a copy of the reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDnDorgqr(handle, m, n, n, dQ, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDorgqr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul((transpose(hQ)), hQ) - eye)), c_double), 1.0d-9, &
         "hipsolverDnDorgqr Q**H Q")
    call check_err(real(maxval(abs(matmul(hQ, hR) - hA)), c_double), 1.0d-9, "hipsolverDnDorgqr Q R")

    ! Q**H A = [R; 0]
    call hipsolverCheck(hipsolverDnDormqr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_T, m, n, n, dA, m, dTau, &
         dC, m, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnDormqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(max(maxval(abs(hC(1:n,:) - hR)), maxval(abs(hC(m,:)))), c_double), 1.0d-9, &
         "hipsolverDnDormqr Q**H A")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine geqrf_d

  subroutine geqrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    complex(c_float_complex), target :: hA(m,n), hQR(m,n), hQ(m,n), hC(m,n)
    complex(c_float_complex) :: hR(n,n), eye(n,n)
    type(c_ptr) :: dA, dQ, dC, dTau, dInfo, dWork
    integer(c_int), target :: lw_geqrf, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_float)
    matbytes = int(m*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_geqrf = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverDnCgeqrf_bufferSize(handle, m, n, dA, m, c_loc(lw_geqrf)))
    call hipsolverCheck(hipsolverDnCungqr_bufferSize(handle, m, n, n, dA, m, dTau, c_loc(lw_org)))
    call hipsolverCheck(hipsolverDnCunmqr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_C, m, n, n, dA, m, &
         dTau, dC, m, c_loc(lw_orm)))
    if (min(lw_geqrf, lw_org, lw_orm) < 0) call fail("hipsolverDnC QR _bufferSize did not set lwork")
    lwork = max(lw_geqrf, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverDnCgeqrf(handle, m, n, dA, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCgeqrf")
    call hipCheck(hipMemcpy(c_loc(hQR(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hQR(i,j)
      end do
    end do

    ! Explicit Q from a copy of the reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDnCungqr(handle, m, n, n, dQ, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCungqr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(conjg(transpose(hQ)), hQ) - eye)), c_double), 1.0d-3, &
         "hipsolverDnCungqr Q**H Q")
    call check_err(real(maxval(abs(matmul(hQ, hR) - hA)), c_double), 1.0d-3, "hipsolverDnCungqr Q R")

    ! Q**H A = [R; 0]
    call hipsolverCheck(hipsolverDnCunmqr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_C, m, n, n, dA, m, dTau, &
         dC, m, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnCunmqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(max(maxval(abs(hC(1:n,:) - hR)), maxval(abs(hC(m,:)))), c_double), 1.0d-3, &
         "hipsolverDnCunmqr Q**H A")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine geqrf_c

  subroutine geqrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    complex(c_double_complex), target :: hA(m,n), hQR(m,n), hQ(m,n), hC(m,n)
    complex(c_double_complex) :: hR(n,n), eye(n,n)
    type(c_ptr) :: dA, dQ, dC, dTau, dInfo, dWork
    integer(c_int), target :: lw_geqrf, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i, j

    hA = cmplx(ar, ai, c_double)
    matbytes = int(m*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_geqrf = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverDnZgeqrf_bufferSize(handle, m, n, dA, m, c_loc(lw_geqrf)))
    call hipsolverCheck(hipsolverDnZungqr_bufferSize(handle, m, n, n, dA, m, dTau, c_loc(lw_org)))
    call hipsolverCheck(hipsolverDnZunmqr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_C, m, n, n, dA, m, &
         dTau, dC, m, c_loc(lw_orm)))
    if (min(lw_geqrf, lw_org, lw_orm) < 0) call fail("hipsolverDnZ QR _bufferSize did not set lwork")
    lwork = max(lw_geqrf, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

    call hipsolverCheck(hipsolverDnZgeqrf(handle, m, n, dA, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZgeqrf")
    call hipCheck(hipMemcpy(c_loc(hQR(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hQR(i,j)
      end do
    end do

    ! Explicit Q from a copy of the reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDnZungqr(handle, m, n, n, dQ, m, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZungqr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(conjg(transpose(hQ)), hQ) - eye)), c_double), 1.0d-9, &
         "hipsolverDnZungqr Q**H Q")
    call check_err(real(maxval(abs(matmul(hQ, hR) - hA)), c_double), 1.0d-9, "hipsolverDnZungqr Q R")

    ! Q**H A = [R; 0]
    call hipsolverCheck(hipsolverDnZunmqr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_OP_C, m, n, n, dA, m, dTau, &
         dC, m, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDnZunmqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(max(maxval(abs(hC(1:n,:) - hR)), maxval(abs(hC(m,:)))), c_double), 1.0d-9, &
         "hipsolverDnZunmqr Q**H A")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine geqrf_z

end program hipsolver_dn_geqrf_variants
