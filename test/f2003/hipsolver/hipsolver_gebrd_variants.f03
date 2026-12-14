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
! hipSOLVER compat bidiagonal reduction in every precision (Fortran 2003
! interfaces): hipsolver{S,D,C,Z}gebrd and hipsolver{S,D}orgbr /
! hipsolver{C,Z}ungbr, with their _bufferSize queries.
!
! Reduces a full-rank 4x3 matrix to the real upper bidiagonal B = Q**H A P
! (diagonal D, superdiagonal E). orgbr/ungbr then builds the 4x3 Q (side left)
! and the 3x3 P**H (side right) from the reflectors; the test checks
! Q B P**H = A and Q**H Q = I. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_gebrd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_gebrd_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call gebrd_s(handle)
  call gebrd_d(handle)
  call gebrd_c(handle)
  call gebrd_z(handle)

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

  subroutine gebrd_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_float), target :: hA(m,n), hQ(m,n), hP(m,n)
    real(c_float) :: hB(n,n), eye(n,n)
    real(c_float), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dP, dD, dE, dTauq, dTaup, dInfo, dWork
    integer(c_int), target :: lw_brd, lw_q, lw_p
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = real(ar, c_float)
    matbytes = int(m*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dP, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dTauq, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dTaup, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_brd = -1
    lw_q = -1
    lw_p = -1
    call hipsolverCheck(hipsolverSgebrd_bufferSize(handle, m, n, c_loc(lw_brd)))
    call hipsolverCheck(hipsolverSorgbr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dA, m, dTauq, &
         c_loc(lw_q)))
    call hipsolverCheck(hipsolverSorgbr_bufferSize(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dA, m, dTaup, &
         c_loc(lw_p)))
    if (min(lw_brd, lw_q, lw_p) < 0) call fail("hipsolverS bidiagonal _bufferSize did not set lwork")
    lwork = max(lw_brd, lw_q, lw_p, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 4))

    call hipsolverCheck(hipsolverSgebrd(handle, m, n, dA, m, dD, dE, dTauq, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSgebrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 4, hipMemcpyDeviceToHost))
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! Q: 4x3, from the column reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverSorgbr(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dQ, m, dTauq, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSorgbr (Q)")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    ! P**H: 3x3, from the row reflectors of the original 4x3 matrix (k = m)
    call hipCheck(hipMemcpy(dP, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverSorgbr(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dP, m, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverSorgbr (P)")
    call hipCheck(hipMemcpy(c_loc(hP(1,1)), dP, matbytes, hipMemcpyDeviceToHost))

    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul((transpose(hQ)), hQ) - eye)), c_double), 1.0d-3, &
         "hipsolverSorgbr Q**H Q")
    call check_err(real(maxval(abs(matmul(matmul(hQ, hB), hP(1:n,:)) - hA)), c_double), 1.0d-3, &
         "hipsolverSgebrd Q B P**H")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dP))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine gebrd_s

  subroutine gebrd_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), target :: hA(m,n), hQ(m,n), hP(m,n)
    real(c_double) :: hB(n,n), eye(n,n)
    real(c_double), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dP, dD, dE, dTauq, dTaup, dInfo, dWork
    integer(c_int), target :: lw_brd, lw_q, lw_p
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = real(ar, c_double)
    matbytes = int(m*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dP, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTauq, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTaup, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_brd = -1
    lw_q = -1
    lw_p = -1
    call hipsolverCheck(hipsolverDgebrd_bufferSize(handle, m, n, c_loc(lw_brd)))
    call hipsolverCheck(hipsolverDorgbr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dA, m, dTauq, &
         c_loc(lw_q)))
    call hipsolverCheck(hipsolverDorgbr_bufferSize(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dA, m, dTaup, &
         c_loc(lw_p)))
    if (min(lw_brd, lw_q, lw_p) < 0) call fail("hipsolverD bidiagonal _bufferSize did not set lwork")
    lwork = max(lw_brd, lw_q, lw_p, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverDgebrd(handle, m, n, dA, m, dD, dE, dTauq, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDgebrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 8, hipMemcpyDeviceToHost))
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! Q: 4x3, from the column reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDorgbr(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dQ, m, dTauq, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDorgbr (Q)")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    ! P**H: 3x3, from the row reflectors of the original 4x3 matrix (k = m)
    call hipCheck(hipMemcpy(dP, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverDorgbr(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dP, m, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverDorgbr (P)")
    call hipCheck(hipMemcpy(c_loc(hP(1,1)), dP, matbytes, hipMemcpyDeviceToHost))

    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul((transpose(hQ)), hQ) - eye)), c_double), 1.0d-9, &
         "hipsolverDorgbr Q**H Q")
    call check_err(real(maxval(abs(matmul(matmul(hQ, hB), hP(1:n,:)) - hA)), c_double), 1.0d-9, &
         "hipsolverDgebrd Q B P**H")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dP))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine gebrd_d

  subroutine gebrd_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    complex(c_float_complex), target :: hA(m,n), hQ(m,n), hP(m,n)
    complex(c_float_complex) :: hB(n,n), eye(n,n)
    real(c_float), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dP, dD, dE, dTauq, dTaup, dInfo, dWork
    integer(c_int), target :: lw_brd, lw_q, lw_p
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = cmplx(ar, ai, c_float)
    matbytes = int(m*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dP, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 4))
    call hipCheck(hipMalloc(dTauq, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTaup, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_brd = -1
    lw_q = -1
    lw_p = -1
    call hipsolverCheck(hipsolverCgebrd_bufferSize(handle, m, n, c_loc(lw_brd)))
    call hipsolverCheck(hipsolverCungbr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dA, m, dTauq, &
         c_loc(lw_q)))
    call hipsolverCheck(hipsolverCungbr_bufferSize(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dA, m, dTaup, &
         c_loc(lw_p)))
    if (min(lw_brd, lw_q, lw_p) < 0) call fail("hipsolverC bidiagonal _bufferSize did not set lwork")
    lwork = max(lw_brd, lw_q, lw_p, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 8))

    call hipsolverCheck(hipsolverCgebrd(handle, m, n, dA, m, dD, dE, dTauq, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCgebrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 4, hipMemcpyDeviceToHost))
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! Q: 4x3, from the column reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverCungbr(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dQ, m, dTauq, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCungbr (Q)")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    ! P**H: 3x3, from the row reflectors of the original 4x3 matrix (k = m)
    call hipCheck(hipMemcpy(dP, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverCungbr(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dP, m, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverCungbr (P)")
    call hipCheck(hipMemcpy(c_loc(hP(1,1)), dP, matbytes, hipMemcpyDeviceToHost))

    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(conjg(transpose(hQ)), hQ) - eye)), c_double), 1.0d-3, &
         "hipsolverCungbr Q**H Q")
    call check_err(real(maxval(abs(matmul(matmul(hQ, hB), hP(1:n,:)) - hA)), c_double), 1.0d-3, &
         "hipsolverCgebrd Q B P**H")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dP))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine gebrd_c

  subroutine gebrd_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    complex(c_double_complex), target :: hA(m,n), hQ(m,n), hP(m,n)
    complex(c_double_complex) :: hB(n,n), eye(n,n)
    real(c_double), target :: hD(n), hE(n)
    type(c_ptr) :: dA, dQ, dP, dD, dE, dTauq, dTaup, dInfo, dWork
    integer(c_int), target :: lw_brd, lw_q, lw_p
    integer(c_int) :: lwork
    integer(c_size_t) :: matbytes
    integer :: i

    hA = cmplx(ar, ai, c_double)
    matbytes = int(m*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes))
    call hipCheck(hipMalloc(dQ, matbytes))
    call hipCheck(hipMalloc(dP, matbytes))
    call hipCheck(hipMalloc(dD, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dE, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTauq, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dTaup, int(n,c_size_t) * 16))
    call hipCheck(hipMalloc(dInfo, 4_c_size_t))
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))

    lw_brd = -1
    lw_q = -1
    lw_p = -1
    call hipsolverCheck(hipsolverZgebrd_bufferSize(handle, m, n, c_loc(lw_brd)))
    call hipsolverCheck(hipsolverZungbr_bufferSize(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dA, m, dTauq, &
         c_loc(lw_q)))
    call hipsolverCheck(hipsolverZungbr_bufferSize(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dA, m, dTaup, &
         c_loc(lw_p)))
    if (min(lw_brd, lw_q, lw_p) < 0) call fail("hipsolverZ bidiagonal _bufferSize did not set lwork")
    lwork = max(lw_brd, lw_q, lw_p, 1)
    call hipCheck(hipMalloc(dWork, int(lwork,c_size_t) * 16))

    call hipsolverCheck(hipsolverZgebrd(handle, m, n, dA, m, dD, dE, dTauq, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZgebrd")
    call hipCheck(hipMemcpy(c_loc(hD(1)), dD, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1)), dE, int(n-1,c_size_t) * 8, hipMemcpyDeviceToHost))
    hB = 0
    do i = 1, n
      hB(i,i) = hD(i)
    end do
    do i = 1, n - 1
      hB(i,i+1) = hE(i)
    end do

    ! Q: 4x3, from the column reflectors
    call hipCheck(hipMemcpy(dQ, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverZungbr(handle, HIPSOLVER_SIDE_LEFT, m, n, n, dQ, m, dTauq, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZungbr (Q)")
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dQ, matbytes, hipMemcpyDeviceToHost))
    ! P**H: 3x3, from the row reflectors of the original 4x3 matrix (k = m)
    call hipCheck(hipMemcpy(dP, dA, matbytes, hipMemcpyDeviceToDevice))
    call hipsolverCheck(hipsolverZungbr(handle, HIPSOLVER_SIDE_RIGHT, n, n, m, dP, m, dTaup, dWork, lwork, dInfo))
    call check_info(dInfo, 1, "hipsolverZungbr (P)")
    call hipCheck(hipMemcpy(c_loc(hP(1,1)), dP, matbytes, hipMemcpyDeviceToHost))

    eye = 0
    do i = 1, n
      eye(i,i) = 1
    end do
    call check_err(real(maxval(abs(matmul(conjg(transpose(hQ)), hQ) - eye)), c_double), 1.0d-9, &
         "hipsolverZungbr Q**H Q")
    call check_err(real(maxval(abs(matmul(matmul(hQ, hB), hP(1:n,:)) - hA)), c_double), 1.0d-9, &
         "hipsolverZgebrd Q B P**H")

    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dQ))
    call hipCheck(hipFree(dP))
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dTauq))
    call hipCheck(hipFree(dTaup))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dWork))
  end subroutine gebrd_z

end program hipsolver_gebrd_variants
