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
! hipSOLVER compat Jacobi eigensolvers in every precision (Fortran 2003
! interfaces), each with its _bufferSize query:
!   hipsolver{S,D}syevj / {C,Z}heevj, hipsolver{S,D}syevjBatched /
!   {C,Z}heevjBatched and hipsolver{S,D}sygvj / {C,Z}hegvj,
! with hipsolverXsyevjSetSortEig on the Jacobi parameters.
!
! A is 3x3 with eigenvalues 1, 3 and 5 (real symmetric for S and D, Hermitian
! with imaginary off-diagonals for C and Z). syevj/heevj must return them in
! ascending order with A V = V diag(W), the batched solver 1, 3, 5 and 2, 6, 10
! for A and 2*A, and sygvj/hegvj 0.5, 1.5, 2.5 for A x = lambda B x with
! B = 2 I. devInfo is checked after every call.
!!!!!!!!!!!!!!
!
program hipsolver_syevj_heevj_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_syevj_heevj_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call syevj_s(handle)
  call syevj_d(handle)
  call syevj_c(handle)
  call syevj_z(handle)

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

  subroutine syevj_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    real(c_float), target :: hA(n,n), hV(n,n), hAb(n,n,batch), hB(n,n)
    real(c_float), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j, b

    hA = real(ar, c_float)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 4
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))
    call hipsolverCheck(hipsolverCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverXsyevjSetSortEig(params, 1))

    ! Jacobi with eigenvectors
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverSsyevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverSsyevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverSsyevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverSsyevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverSsyevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-3, &
           "hipsolverSsyevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverSsyevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverSsyevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverSsyevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverSsyevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-3, "hipsolverSsyevjBatched eigenvalues")
    end do

    ! Generalized problem with B = 2 I
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverSsygvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverSsygvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 4))
    call hipsolverCheck(hipsolverSsygvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverSsygvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref / 2)), c_double), 1.0d-3, "hipsolverSsygvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-3, &
           "hipsolverSsygvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevj_s

  subroutine syevj_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    real(c_double), target :: hA(n,n), hV(n,n), hAb(n,n,batch), hB(n,n)
    real(c_double), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j, b

    hA = real(ar, c_double)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))
    call hipsolverCheck(hipsolverCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverXsyevjSetSortEig(params, 1))

    ! Jacobi with eigenvectors
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDsyevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDsyevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDsyevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDsyevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverDsyevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-9, &
           "hipsolverDsyevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDsyevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverDsyevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDsyevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverDsyevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-9, "hipsolverDsyevjBatched eigenvalues")
    end do

    ! Generalized problem with B = 2 I
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverDsygvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverDsygvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverDsygvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverDsygvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref / 2)), c_double), 1.0d-9, "hipsolverDsygvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-9, &
           "hipsolverDsygvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevj_d

  subroutine syevj_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    complex(c_float_complex), target :: hA(n,n), hV(n,n), hAb(n,n,batch), hB(n,n)
    real(c_float), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j, b

    hA = cmplx(acr, aci, c_float)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 8
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 4))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))
    call hipsolverCheck(hipsolverCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverXsyevjSetSortEig(params, 1))

    ! Jacobi with eigenvectors
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverCheevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverCheevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverCheevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverCheevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-3, "hipsolverCheevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-3, &
           "hipsolverCheevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverCheevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverCheevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverCheevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverCheevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 4, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-3, "hipsolverCheevjBatched eigenvalues")
    end do

    ! Generalized problem with B = 2 I
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverChegvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverChegvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 8))
    call hipsolverCheck(hipsolverChegvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverChegvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 4, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref / 2)), c_double), 1.0d-3, "hipsolverChegvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-3, &
           "hipsolverChegvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevj_c

  subroutine syevj_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: n = 3, batch = 2
    real(c_double), parameter :: ar(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: acr(n,n) = reshape((/2, 0, 0, 0, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: aci(n,n) = reshape((/0, -1, 0, 1, 0, 0, 0, 0, 0/), (/n,n/))
    real(c_double), parameter :: wref(n) = (/1.0d0, 3.0d0, 5.0d0/)
    complex(c_double_complex), target :: hA(n,n), hV(n,n), hAb(n,n,batch), hB(n,n)
    real(c_double), target :: hW(n), hWb(n,batch)
    integer(c_int), target :: lwork
    type(c_ptr) :: dA, dB, dW, dInfo, dWork, params
    integer(c_size_t) :: matbytes
    integer :: i, j, b

    hA = cmplx(acr, aci, c_double)
    hB = 0
    do i = 1, n
      hB(i,i) = 2
    end do
    matbytes = int(n*n,c_size_t) * 16
    call hipCheck(hipMalloc(dA, matbytes * batch))
    call hipCheck(hipMalloc(dB, matbytes))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))
    call hipsolverCheck(hipsolverCreateSyevjInfo(params))
    call hipsolverCheck(hipsolverXsyevjSetSortEig(params, 1))

    ! Jacobi with eigenvectors
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverZheevj_bufferSize(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverZheevj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverZheevj(handle, HIPSOLVER_EIG_MODE_VECTOR, HIPSOLVER_FILL_MODE_LOWER, n, dA, n, &
         dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverZheevj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref)), c_double), 1.0d-9, "hipsolverZheevj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * hV(:,j))), c_double), 1.0d-9, &
           "hipsolverZheevj eigenvectors")
    end do

    ! Batched Jacobi on A and 2*A, stored one after the other
    do b = 1, batch
      hAb(:,:,b) = b * hA
    end do
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), matbytes * batch, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverZheevjBatched_bufferSize(handle, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dW, c_loc(lwork), params, batch))
    if (lwork < 0) call fail("hipsolverZheevjBatched_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverZheevjBatched(handle, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, dA, n, dW, dWork, lwork, dInfo, params, batch))
    call check_info(dInfo, batch, "hipsolverZheevjBatched")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
    do b = 1, batch
      call check_err(real(maxval(abs(hWb(:,b) - b * wref)), c_double), 1.0d-9, "hipsolverZheevjBatched eigenvalues")
    end do

    ! Generalized problem with B = 2 I
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), matbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), matbytes, hipMemcpyHostToDevice))
    lwork = -1
    call hipsolverCheck(hipsolverZhegvj_bufferSize(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, c_loc(lwork), params))
    if (lwork < 0) call fail("hipsolverZhegvj_bufferSize did not set lwork")
    call hipCheck(hipMalloc(dWork, max(int(lwork,c_size_t), 1_c_size_t) * 16))
    call hipsolverCheck(hipsolverZhegvj(handle, HIPSOLVER_EIG_TYPE_1, HIPSOLVER_EIG_MODE_VECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, dA, n, dB, n, dW, dWork, lwork, dInfo, params))
    call check_info(dInfo, 1, "hipsolverZhegvj")
    call hipCheck(hipFree(dWork))
    call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hV(1,1)), dA, matbytes, hipMemcpyDeviceToHost))
    call check_err(real(maxval(abs(hW - wref / 2)), c_double), 1.0d-9, "hipsolverZhegvj eigenvalues")
    do j = 1, n
      call check_err(real(maxval(abs(matmul(hA, hV(:,j)) - hW(j) * matmul(hB, hV(:,j)))), c_double), 1.0d-9, &
           "hipsolverZhegvj eigenvectors")
    end do

    call hipsolverCheck(hipsolverDestroySyevjInfo(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
  end subroutine syevj_z

end program hipsolver_syevj_heevj_variants
