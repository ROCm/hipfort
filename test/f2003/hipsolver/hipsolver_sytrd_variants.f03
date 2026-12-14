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
! hipSOLVER compat tridiagonal reduction in every precision (Fortran 2003
! interfaces): hipsolver{S,D}sytrd / hipsolver{C,Z}hetrd,
! hipsolver{S,D}orgtr / hipsolver{C,Z}ungtr and hipsolver{S,D}ormtr /
! hipsolver{C,Z}unmtr, with their _bufferSize queries.
!
! Reduces a 3x3 symmetric (Hermitian) matrix, lower triangle, to the real
! tridiagonal T = tridiag(E, D, E). orgtr/ungtr builds Q, checked through
! Q**H A Q = T. ormtr/unmtr applies Q**H (Q**T for real types) to the identity
! from the left, which must give Q**H. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_sytrd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_sytrd_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call sytrd_s(handle)
  call sytrd_d(handle)
  call sytrd_c(handle)
  call sytrd_z(handle)

  call hipsolverCheck(hipsolverDestroy(handle))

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

  subroutine sytrd_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 2, 1, 3, 1, 2, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 1, 1, 0, -1, -1, 1, 0/), (/n,n/))
    real(c_float), target :: hA(n,n), hQ(n,n), hC(n,n)
    real(c_float) :: hT(n,n)
    real(c_float), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTau, dInfo, dWork
    integer(c_int), target :: lw_trd, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = real(ar, c_float)
    hC = 0
    do i = 1, n
      hC(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_trd = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverSsytrd_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         c_loc(lw_trd)))
    call hipsolverCheck(hipsolverSorgtr_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dTau, &
         c_loc(lw_org)))
    call hipsolverCheck(hipsolverSormtr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_T, &
         n, n, dA, n, dTau, dC, n, c_loc(lw_orm)))
    if (min(lw_trd, lw_org, lw_orm) < 0) call fail("hipsolverS tridiagonal _bufferSize did not set lwork")
    lwork = max(lw_trd, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))

    call hipsolverCheck(hipsolverSsytrd(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSsytrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 4, hipMemcpyDeviceToHost))
    hT = 0
    do i = 1, n
      hT(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hT(i+1,i) = hE(i)
      hT(i,i+1) = hE(i)
    end do

    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverSorgtr(handle, HIPSOLVER_FILL_MODE_LOWER, n, dQ, n, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSorgtr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(matmul(matmul((transpose(hQ)), hA), hQ) - hT)), c_double), 1.0d-3, &
         "hipsolverSorgtr Q**H A Q")

    call hipsolverCheck(hipsolverSormtr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_T, n, n, &
         dA, n, dTau, dC, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSormtr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hC - (transpose(hQ)))), c_double), 1.0d-3, "hipsolverSormtr Q**H I")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrd_s

  subroutine sytrd_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 2, 1, 3, 1, 2, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 1, 1, 0, -1, -1, 1, 0/), (/n,n/))
    real(c_double), target :: hA(n,n), hQ(n,n), hC(n,n)
    real(c_double) :: hT(n,n)
    real(c_double), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTau, dInfo, dWork
    integer(c_int), target :: lw_trd, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = real(ar, c_double)
    hC = 0
    do i = 1, n
      hC(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_trd = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverDsytrd_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         c_loc(lw_trd)))
    call hipsolverCheck(hipsolverDorgtr_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dTau, &
         c_loc(lw_org)))
    call hipsolverCheck(hipsolverDormtr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_T, &
         n, n, dA, n, dTau, dC, n, c_loc(lw_orm)))
    if (min(lw_trd, lw_org, lw_orm) < 0) call fail("hipsolverD tridiagonal _bufferSize did not set lwork")
    lwork = max(lw_trd, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverDsytrd(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDsytrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 8, hipMemcpyDeviceToHost))
    hT = 0
    do i = 1, n
      hT(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hT(i+1,i) = hE(i)
      hT(i,i+1) = hE(i)
    end do

    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDorgtr(handle, HIPSOLVER_FILL_MODE_LOWER, n, dQ, n, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDorgtr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(matmul(matmul((transpose(hQ)), hA), hQ) - hT)), c_double), 1.0d-9, &
         "hipsolverDorgtr Q**H A Q")

    call hipsolverCheck(hipsolverDormtr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_T, n, n, &
         dA, n, dTau, dC, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDormtr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hC - (transpose(hQ)))), c_double), 1.0d-9, "hipsolverDormtr Q**H I")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrd_d

  subroutine sytrd_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 2, 1, 3, 1, 2, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 1, 1, 0, -1, -1, 1, 0/), (/n,n/))
    complex(c_float_complex), target :: hA(n,n), hQ(n,n), hC(n,n)
    complex(c_float_complex) :: hT(n,n)
    real(c_float), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTau, dInfo, dWork
    integer(c_int), target :: lw_trd, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = cmplx(ar, ai, c_float)
    hC = 0
    do i = 1, n
      hC(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_trd = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverChetrd_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         c_loc(lw_trd)))
    call hipsolverCheck(hipsolverCungtr_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dTau, &
         c_loc(lw_org)))
    call hipsolverCheck(hipsolverCunmtr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_C, &
         n, n, dA, n, dTau, dC, n, c_loc(lw_orm)))
    if (min(lw_trd, lw_org, lw_orm) < 0) call fail("hipsolverC tridiagonal _bufferSize did not set lwork")
    lwork = max(lw_trd, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverChetrd(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverChetrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 4, hipMemcpyDeviceToHost))
    hT = 0
    do i = 1, n
      hT(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hT(i+1,i) = hE(i)
      hT(i,i+1) = hE(i)
    end do

    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverCungtr(handle, HIPSOLVER_FILL_MODE_LOWER, n, dQ, n, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCungtr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(matmul(matmul(conjg(transpose(hQ)), hA), hQ) - hT)), c_double), 1.0d-3, &
         "hipsolverCungtr Q**H A Q")

    call hipsolverCheck(hipsolverCunmtr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_C, n, n, &
         dA, n, dTau, dC, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCunmtr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hC - conjg(transpose(hQ)))), c_double), 1.0d-3, "hipsolverCunmtr Q**H I")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrd_c

  subroutine sytrd_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3
    real(c_double), parameter :: ar(n,n) = reshape((/4, 1, 2, 1, 3, 1, 2, 1, 2/), (/n,n/))
    real(c_double), parameter :: ai(n,n) = reshape((/0, -1, 1, 1, 0, -1, -1, 1, 0/), (/n,n/))
    complex(c_double_complex), target :: hA(n,n), hQ(n,n), hC(n,n)
    complex(c_double_complex) :: hT(n,n)
    real(c_double), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dC, dD, dE, dTau, dInfo, dWork
    integer(c_int), target :: lw_trd, lw_org, lw_orm
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = cmplx(ar, ai, c_double)
    hC = 0
    do i = 1, n
      hC(i,i) = 1
    end do
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dC, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_trd = -1
    lw_org = -1
    lw_orm = -1
    call hipsolverCheck(hipsolverZhetrd_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         c_loc(lw_trd)))
    call hipsolverCheck(hipsolverZungtr_bufferSize(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dTau, &
         c_loc(lw_org)))
    call hipsolverCheck(hipsolverZunmtr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_C, &
         n, n, dA, n, dTau, dC, n, c_loc(lw_orm)))
    if (min(lw_trd, lw_org, lw_orm) < 0) call fail("hipsolverZ tridiagonal _bufferSize did not set lwork")
    lwork = max(lw_trd, lw_org, lw_orm, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

    call hipsolverCheck(hipsolverZhetrd(handle, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dD, dE, dTau, &
         dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZhetrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 8, hipMemcpyDeviceToHost))
    hT = 0
    do i = 1, n
      hT(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hT(i+1,i) = hE(i)
      hT(i,i+1) = hE(i)
    end do

    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverZungtr(handle, HIPSOLVER_FILL_MODE_LOWER, n, dQ, n, dTau, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZungtr")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(matmul(matmul(conjg(transpose(hQ)), hA), hQ) - hT)), c_double), 1.0d-9, &
         "hipsolverZungtr Q**H A Q")

    call hipsolverCheck(hipsolverZunmtr(handle, HIPSOLVER_SIDE_LEFT, HIPSOLVER_FILL_MODE_LOWER, HIPSOLVER_OP_C, n, n, &
         dA, n, dTau, dC, n, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZunmtr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hC - conjg(transpose(hQ)))), c_double), 1.0d-9, "hipsolverZunmtr Q**H I")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine sytrd_z

end program hipsolver_sytrd_variants
