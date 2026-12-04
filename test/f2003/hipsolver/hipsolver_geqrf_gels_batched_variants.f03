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
! hipSOLVER compat batched QR and least squares in single and complex
! precisions (Fortran 2003 interfaces), with their _bufferSize queries:
!   hipsolver{S,C,Z}geqrfBatched and hipsolver{S,C,Z}gelsBatched.
!
! Both batch entries are full-rank 4x3 matrices, A and 2*A (complex entries for
! C and Z). geqrfBatched must give each R with R**H R = A**H A; gelsBatched
! solves the consistent systems A x = c, c = A * x_ref, whose least-squares
! solution in the first 3 rows of c must be x_ref. A, tau and C are device
! arrays of device pointers; argument errors come back in a host hInfo.
! hipSOLVER-only routines: the test is ROCm only.
!!!!!!!!!!!!!!
!
program hipsolver_geqrf_gels_batched_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_geqrf_gels_batched_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverCreate(handle))
  call geqrf_s(handle)
  call geqrf_c(handle)
  call geqrf_z(handle)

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

  subroutine geqrf_s(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    real(c_float), target :: hA(m,n), hX(n), hAb(m,n,batch), hCb(m,batch), hF(m,n)
    real(c_float) :: hR(n,n)
    type(c_ptr), target :: hostA(batch), hostT(batch), hostC(batch)
    type(c_ptr) :: dAarray, dTarray, dCarray, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: hInfo
    integer(c_size_t) :: matbytes, ptrbytes
    integer :: i, j, b

    hA = real(ar, c_float)
    hX = real(xr, c_float)
    matbytes = int(m*n,c_size_t) * 4
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hCb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostT(b), int(n,c_size_t) * 4))
      call hipCheck(hipMalloc(hostC(b), int(m,c_size_t) * 4))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostC(b), c_loc(hCb(1,b)), int(m,c_size_t) * 4, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dTarray, ptrbytes))
    call hipCheck(hipMalloc(dCarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dTarray, c_loc(hostT(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dCarray, c_loc(hostC(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Least squares first (it overwrites A with its own factorization)
    lwork = 0
    call hipsolverCheck(hipsolverSgelsBatched_bufferSize(handle, HIPSOLVER_OP_N, m, n, nrhs, dAarray, m, dCarray, m, &
         c_loc(lwork), batch))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    hInfo = -1
    call hipsolverCheck(hipsolverSgelsBatched(handle, HIPSOLVER_OP_N, m, n, nrhs, dAarray, m, dCarray, m, dWork, &
         lwork, c_loc(hInfo), dInfo, batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverSgelsBatched: nonzero hInfo")
    call check_info(dInfo, batch, "hipsolverSgelsBatched")
    call hipCheck(hipFree(dWork))
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hCb(1,b)), hostC(b), int(m,c_size_t) * 4, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hCb(1:n,b) - hX)), c_double), 1.0d-3, "hipsolverSgelsBatched solution")
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
    end do

    ! QR of the restored matrices
    lwork = 0
    call hipsolverCheck(hipsolverSgeqrfBatched_bufferSize(handle, m, n, dAarray, m, c_loc(lwork), batch))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    hInfo = -1
    call hipsolverCheck(hipsolverSgeqrfBatched(handle, m, n, dAarray, m, dTarray, dWork, lwork, c_loc(hInfo), batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverSgeqrfBatched: nonzero hInfo")
    call hipCheck(hipFree(dWork))
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hF(1,1)), hostA(b), matbytes, hipMemcpyDeviceToHost))
      hR = 0
      do j = 1, n
        do i = 1, j
          hR(i,j) = hF(i,j)
        end do
      end do
      call check_err(real(maxval(abs(matmul((transpose(hR)), hR) - &
           matmul((transpose(hAb(:,:,b))), hAb(:,:,b)))), c_double), 10 * 1.0d-3, "hipsolverSgeqrfBatched R")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostT(b)))
      call hipCheck(hipFree(hostC(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dTarray))
    call hipCheck(hipFree(dCarray))
    call hipCheck(hipFree(dInfo))
  end subroutine geqrf_s

  subroutine geqrf_c(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_float_complex), target :: hA(m,n), hX(n), hAb(m,n,batch), hCb(m,batch), hF(m,n)
    complex(c_float_complex) :: hR(n,n)
    type(c_ptr), target :: hostA(batch), hostT(batch), hostC(batch)
    type(c_ptr) :: dAarray, dTarray, dCarray, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: hInfo
    integer(c_size_t) :: matbytes, ptrbytes
    integer :: i, j, b

    hA = cmplx(ar, ai, c_float)
    hX = cmplx(xr, xi, c_float)
    matbytes = int(m*n,c_size_t) * 8
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hCb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostT(b), int(n,c_size_t) * 8))
      call hipCheck(hipMalloc(hostC(b), int(m,c_size_t) * 8))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostC(b), c_loc(hCb(1,b)), int(m,c_size_t) * 8, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dTarray, ptrbytes))
    call hipCheck(hipMalloc(dCarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dTarray, c_loc(hostT(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dCarray, c_loc(hostC(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Least squares first (it overwrites A with its own factorization)
    lwork = 0
    call hipsolverCheck(hipsolverCgelsBatched_bufferSize(handle, HIPSOLVER_OP_N, m, n, nrhs, dAarray, m, dCarray, m, &
         c_loc(lwork), batch))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    hInfo = -1
    call hipsolverCheck(hipsolverCgelsBatched(handle, HIPSOLVER_OP_N, m, n, nrhs, dAarray, m, dCarray, m, dWork, &
         lwork, c_loc(hInfo), dInfo, batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverCgelsBatched: nonzero hInfo")
    call check_info(dInfo, batch, "hipsolverCgelsBatched")
    call hipCheck(hipFree(dWork))
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hCb(1,b)), hostC(b), int(m,c_size_t) * 8, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hCb(1:n,b) - hX)), c_double), 1.0d-3, "hipsolverCgelsBatched solution")
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
    end do

    ! QR of the restored matrices
    lwork = 0
    call hipsolverCheck(hipsolverCgeqrfBatched_bufferSize(handle, m, n, dAarray, m, c_loc(lwork), batch))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    hInfo = -1
    call hipsolverCheck(hipsolverCgeqrfBatched(handle, m, n, dAarray, m, dTarray, dWork, lwork, c_loc(hInfo), batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverCgeqrfBatched: nonzero hInfo")
    call hipCheck(hipFree(dWork))
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hF(1,1)), hostA(b), matbytes, hipMemcpyDeviceToHost))
      hR = 0
      do j = 1, n
        do i = 1, j
          hR(i,j) = hF(i,j)
        end do
      end do
      call check_err(real(maxval(abs(matmul(conjg(transpose(hR)), hR) - &
           matmul(conjg(transpose(hAb(:,:,b))), hAb(:,:,b)))), c_double), 10 * 1.0d-3, "hipsolverCgeqrfBatched R")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostT(b)))
      call hipCheck(hipFree(hostC(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dTarray))
    call hipCheck(hipFree(dCarray))
    call hipCheck(hipFree(dInfo))
  end subroutine geqrf_c

  subroutine geqrf_z(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int), parameter :: m = 4, n = 3, nrhs = 1, batch = 2
    real(c_double), parameter :: ar(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ai(m,n) = reshape((/0, 1, 0, -1, 1, 0, 0, 1, 0, 0, 1, 0/), (/m,n/))
    real(c_double), parameter :: xr(n) = (/1.0d0, 2.0d0, 3.0d0/), xi(n) = (/1.0d0, -1.0d0, 0.5d0/)
    complex(c_double_complex), target :: hA(m,n), hX(n), hAb(m,n,batch), hCb(m,batch), hF(m,n)
    complex(c_double_complex) :: hR(n,n)
    type(c_ptr), target :: hostA(batch), hostT(batch), hostC(batch)
    type(c_ptr) :: dAarray, dTarray, dCarray, dInfo, dWork
    integer(c_size_t), target :: lwork
    integer(c_int), target :: hInfo
    integer(c_size_t) :: matbytes, ptrbytes
    integer :: i, j, b

    hA = cmplx(ar, ai, c_double)
    hX = cmplx(xr, xi, c_double)
    matbytes = int(m*n,c_size_t) * 16
    ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
    do b = 1, batch
      hAb(:,:,b) = b * hA
      hCb(:,b) = matmul(hAb(:,:,b), hX)
      call hipCheck(hipMalloc(hostA(b), matbytes))
      call hipCheck(hipMalloc(hostT(b), int(n,c_size_t) * 16))
      call hipCheck(hipMalloc(hostC(b), int(m,c_size_t) * 16))
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(hostC(b), c_loc(hCb(1,b)), int(m,c_size_t) * 16, hipMemcpyHostToDevice))
    end do
    call hipCheck(hipMalloc(dAarray, ptrbytes))
    call hipCheck(hipMalloc(dTarray, ptrbytes))
    call hipCheck(hipMalloc(dCarray, ptrbytes))
    call hipCheck(hipMemcpy(dAarray, c_loc(hostA(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dTarray, c_loc(hostT(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dCarray, c_loc(hostC(1)), ptrbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    ! Least squares first (it overwrites A with its own factorization)
    lwork = 0
    call hipsolverCheck(hipsolverZgelsBatched_bufferSize(handle, HIPSOLVER_OP_N, m, n, nrhs, dAarray, m, dCarray, m, &
         c_loc(lwork), batch))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    hInfo = -1
    call hipsolverCheck(hipsolverZgelsBatched(handle, HIPSOLVER_OP_N, m, n, nrhs, dAarray, m, dCarray, m, dWork, &
         lwork, c_loc(hInfo), dInfo, batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverZgelsBatched: nonzero hInfo")
    call check_info(dInfo, batch, "hipsolverZgelsBatched")
    call hipCheck(hipFree(dWork))
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hCb(1,b)), hostC(b), int(m,c_size_t) * 16, hipMemcpyDeviceToHost))
      call check_err(real(maxval(abs(hCb(1:n,b) - hX)), c_double), 1.0d-9, "hipsolverZgelsBatched solution")
      call hipCheck(hipMemcpy(hostA(b), c_loc(hAb(1,1,b)), matbytes, hipMemcpyHostToDevice))
    end do

    ! QR of the restored matrices
    lwork = 0
    call hipsolverCheck(hipsolverZgeqrfBatched_bufferSize(handle, m, n, dAarray, m, c_loc(lwork), batch))
    call hipCheck(hipMalloc(dWork, max(lwork, 1_c_size_t)))
    hInfo = -1
    call hipsolverCheck(hipsolverZgeqrfBatched(handle, m, n, dAarray, m, dTarray, dWork, lwork, c_loc(hInfo), batch))
    call hipCheck(hipDeviceSynchronize())
    if (hInfo /= 0) call fail("hipsolverZgeqrfBatched: nonzero hInfo")
    call hipCheck(hipFree(dWork))
    do b = 1, batch
      call hipCheck(hipMemcpy(c_loc(hF(1,1)), hostA(b), matbytes, hipMemcpyDeviceToHost))
      hR = 0
      do j = 1, n
        do i = 1, j
          hR(i,j) = hF(i,j)
        end do
      end do
      call check_err(real(maxval(abs(matmul(conjg(transpose(hR)), hR) - &
           matmul(conjg(transpose(hAb(:,:,b))), hAb(:,:,b)))), c_double), 10 * 1.0d-9, "hipsolverZgeqrfBatched R")
      call hipCheck(hipFree(hostA(b)))
      call hipCheck(hipFree(hostT(b)))
      call hipCheck(hipFree(hostC(b)))
    end do

    call hipCheck(hipFree(dAarray))
    call hipCheck(hipFree(dTarray))
    call hipCheck(hipFree(dCarray))
    call hipCheck(hipFree(dInfo))
  end subroutine geqrf_z

end program hipsolver_geqrf_gels_batched_variants
