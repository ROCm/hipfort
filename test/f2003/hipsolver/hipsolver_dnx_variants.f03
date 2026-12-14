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
! hipSOLVER 64-bit generic API, double precision (Fortran 2003 interfaces):
! hipsolverDnXgetrf(_bufferSize), hipsolverDnXgetrs, hipsolverDnXgeqrf(_bufferSize),
! hipsolverDnXgeev(_bufferSize), hipsolverDnXsyevd(_bufferSize),
! hipsolverDnXsyevBatched(_bufferSize), hipsolverDnXlarft(_bufferSize) and
! hipsolverDnSetAdvOptions.
!
! getrf/getrs solve a 3x3 system with b = A * x_ref; geqrf must give R with
! R**T R = A**T A; geev must find the eigenvalues 1, 4, 6 of a triangular
! matrix (complex W, as both backends require for a real A); syevd and
! syevBatched the eigenvalues 1, 3, 5 of a symmetric matrix (and 2, 6, 10 for
! the second batch entry 2*A); larft the 2x2 triangular factor of two given
! reflectors. hipsolverDnSetAdvOptions returns HIPSOLVER_STATUS_NOT_SUPPORTED
! on ROCm and is accepted with either status; so is NOT_SUPPORTED from the
! larft and syevd/syevBatched size queries (ROCm builds without the 64-bit
! eigensolvers), in which case those routines are not run.
!!!!!!!!!!!!!!
!
program hipsolver_dnx_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr

  ! Workspace of the 64-bit API, shared by the helpers below
  integer(c_size_t), target :: lwDevice = 0, lwHost = 0
  type(c_ptr) :: dWork = c_null_ptr, hWorkPtr = c_null_ptr
  integer(c_int8_t), allocatable, target :: hWork(:)

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dnx_variants' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreate(handle))
  call dnx_d(handle)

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


  ! Checks a size query and allocates its device and host workspaces (bytes).
  subroutine ws_query(status, what)
    integer(c_int), intent(in) :: status
    character(len=*), intent(in) :: what
    if (status /= HIPSOLVER_STATUS_SUCCESS) then
      write(*,*) "FAILED! ", what, " returned status ", status
      call exit(1)
    end if
    call hipCheck(hipMalloc(dWork, max(lwDevice, 1_c_size_t)))
    hWorkPtr = c_null_ptr
    if (lwHost > 0) then
      allocate(hWork(lwHost))
      hWorkPtr = c_loc(hWork(1))
    end if
  end subroutine ws_query

  subroutine ws_free()
    call hipCheck(hipFree(dWork))
    dWork = c_null_ptr
    if (allocated(hWork)) deallocate(hWork)
    hWorkPtr = c_null_ptr
  end subroutine ws_free

  ! Ascending copy of three values.
  subroutine sort3(x, y)
    real(c_double), intent(in) :: x(3)
    real(c_double), intent(out) :: y(3)
    real(c_double) :: t
    integer :: i, j
    y = x
    do i = 2, 3
      do j = i, 2, -1
        if (y(j) < y(j-1)) then
          t = y(j)
          y(j) = y(j-1)
          y(j-1) = t
        end if
      end do
    end do
  end subroutine sort3

  subroutine dnx_d(handle)
    type(c_ptr), intent(in) :: handle
    integer(c_int64_t), parameter :: n = 3, m = 4, nrhs = 1, batch = 2, k = 2
    real(c_double), parameter :: ga(n,n) = reshape((/1, 4, 7, 2, 5, 8, 3, 6, 10/), (/n,n/))
    real(c_double), parameter :: qa(m,n) = reshape((/1, 1, 1, 1, 2, 0, 1, 1, 0, 1, 1, 2/), (/m,n/))
    real(c_double), parameter :: ea(n,n) = reshape((/1, 0, 0, 2, 4, 0, 3, 5, 6/), (/n,n/))
    real(c_double), parameter :: sa(n,n) = reshape((/2, 1, 0, 1, 2, 0, 0, 0, 5/), (/n,n/))
    real(c_double), parameter :: va(m,k) = reshape((/1.0d0, 0.5d0, 0.0d0, 0.5d0, 0.0d0, 1.0d0, 0.5d0, 0.0d0/), (/m,k/))
    real(c_double), parameter :: tauv(k) = (/1.0d0, 2.0d0/)
    real(c_double), target :: hA(n,n), hQ(m,n), hB(n), hX(n), hAb(n,n,batch), hW(n), hWb(n,batch)
    real(c_double), target :: hV(m,k), hTau(k), hT(k,k)
    real(c_double) :: hR(n,n), wsorted(n)
    complex(c_double_complex), target :: hWc(n)
    integer(c_int), target :: status
    type(c_ptr) :: params, dA, dB, dIpiv, dTau, dW, dV, dT, dInfo
    integer :: i, j

    call hipsolverCheck(hipsolverDnCreateParams(params))
    call hipCheck(hipMalloc(dA, int(m*n*batch,c_size_t) * 8))
    call hipCheck(hipMalloc(dB, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dIpiv, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dTau, int(n,c_size_t) * 8))
    call hipCheck(hipMalloc(dW, int(n*batch,c_size_t) * 16))
    call hipCheck(hipMalloc(dV, int(m*k,c_size_t) * 8))
    call hipCheck(hipMalloc(dT, int(k*k,c_size_t) * 8))
    call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))

    status = hipsolverDnSetAdvOptions(params, HIPSOLVERDN_GETRF, HIPSOLVER_ALG_0)
    if (status /= HIPSOLVER_STATUS_SUCCESS .and. status /= HIPSOLVER_STATUS_NOT_SUPPORTED) &
      call fail("hipsolverDnSetAdvOptions returned an unexpected status")

    ! LU solve
    hA = ga
    hX = (/1.0d0, 2.0d0, 3.0d0/)
    hB = matmul(hA, hX)
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dB, c_loc(hB(1)), int(n,c_size_t) * 8, hipMemcpyHostToDevice))
    call ws_query(hipsolverDnXgetrf_bufferSize(handle, params, n, n, HIP_R_64F, dA, n, HIP_R_64F, &
         c_loc(lwDevice), c_loc(lwHost)), "hipsolverDnXgetrf_bufferSize")
    call hipsolverCheck(hipsolverDnXgetrf(handle, params, n, n, HIP_R_64F, dA, n, dIpiv, HIP_R_64F, &
         dWork, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXgetrf")
    call ws_free()
    call hipsolverCheck(hipsolverDnXgetrs(handle, params, HIPSOLVER_OP_N, n, nrhs, HIP_R_64F, dA, n, dIpiv, &
         HIP_R_64F, dB, n, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXgetrs")
    call hipCheck(hipMemcpy(c_loc(hB(1)), dB, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_err(maxval(abs(hB - hX)), 1.0d-9, "hipsolverDnXgetrs solution")

    ! QR: R**T R = A**T A
    hQ = qa
    call hipCheck(hipMemcpy(dA, c_loc(hQ(1,1)), int(m*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call ws_query(hipsolverDnXgeqrf_bufferSize(handle, params, m, n, HIP_R_64F, dA, m, HIP_R_64F, dTau, &
         HIP_R_64F, c_loc(lwDevice), c_loc(lwHost)), "hipsolverDnXgeqrf_bufferSize")
    call hipsolverCheck(hipsolverDnXgeqrf(handle, params, m, n, HIP_R_64F, dA, m, HIP_R_64F, dTau, HIP_R_64F, &
         dWork, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXgeqrf")
    call ws_free()
    call hipCheck(hipMemcpy(c_loc(hQ(1,1)), dA, int(m*n,c_size_t) * 8, hipMemcpyDeviceToHost))
    hR = 0
    do j = 1, n
      do i = 1, j
        hR(i,j) = hQ(i,j)
      end do
    end do
    call check_err(maxval(abs(matmul(transpose(hR), hR) - matmul(transpose(qa), qa))), 1.0d-9, "hipsolverDnXgeqrf R")

    ! Nonsymmetric eigenvalues, no eigenvectors
    hA = ea
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    call ws_query(hipsolverDnXgeev_bufferSize(handle, params, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_EIG_MODE_NOVECTOR, n, HIP_R_64F, dA, n, HIP_C_64F, dW, HIP_R_64F, c_null_ptr, 1_c_int64_t, &
         HIP_R_64F, c_null_ptr, 1_c_int64_t, HIP_R_64F, c_loc(lwDevice), c_loc(lwHost)), "hipsolverDnXgeev_bufferSize")
    call hipsolverCheck(hipsolverDnXgeev(handle, params, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_EIG_MODE_NOVECTOR, &
         n, HIP_R_64F, dA, n, HIP_C_64F, dW, HIP_R_64F, c_null_ptr, 1_c_int64_t, HIP_R_64F, c_null_ptr, 1_c_int64_t, &
         HIP_R_64F, dWork, lwDevice, hWorkPtr, lwHost, dInfo))
    call check_info(dInfo, 1, "hipsolverDnXgeev")
    call ws_free()
    call hipCheck(hipMemcpy(c_loc(hWc(1)), dW, int(n,c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_err(maxval(abs(aimag(hWc))), 1.0d-9, "hipsolverDnXgeev imaginary parts")
    call sort3(real(hWc, c_double), wsorted)
    call check_err(maxval(abs(wsorted - (/1.0d0, 4.0d0, 6.0d0/))), 1.0d-9, "hipsolverDnXgeev eigenvalues")

    ! Symmetric eigenvalues
    hA = sa
    call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), int(n*n,c_size_t) * 8, hipMemcpyHostToDevice))
    status = hipsolverDnXsyevd_bufferSize(handle, params, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
         n, HIP_R_64F, dA, n, HIP_R_64F, dW, HIP_R_64F, c_loc(lwDevice), c_loc(lwHost))
    if (status /= HIPSOLVER_STATUS_NOT_SUPPORTED) then
      call ws_query(status, "hipsolverDnXsyevd_bufferSize")
      call hipsolverCheck(hipsolverDnXsyevd(handle, params, HIPSOLVER_EIG_MODE_NOVECTOR, HIPSOLVER_FILL_MODE_LOWER, &
           n, HIP_R_64F, dA, n, HIP_R_64F, dW, HIP_R_64F, dWork, lwDevice, hWorkPtr, lwHost, dInfo))
      call check_info(dInfo, 1, "hipsolverDnXsyevd")
      call ws_free()
      call hipCheck(hipMemcpy(c_loc(hW(1)), dW, int(n,c_size_t) * 8, hipMemcpyDeviceToHost))
      call check_err(maxval(abs(hW - (/1.0d0, 3.0d0, 5.0d0/))), 1.0d-9, "hipsolverDnXsyevd eigenvalues")
    end if

    hAb(:,:,1) = sa
    hAb(:,:,2) = 2 * sa
    call hipCheck(hipMemcpy(dA, c_loc(hAb(1,1,1)), int(n*n*batch,c_size_t) * 8, hipMemcpyHostToDevice))
    status = hipsolverDnXsyevBatched_bufferSize(handle, params, HIPSOLVER_EIG_MODE_NOVECTOR, &
         HIPSOLVER_FILL_MODE_LOWER, n, HIP_R_64F, dA, n, HIP_R_64F, dW, HIP_R_64F, c_loc(lwDevice), c_loc(lwHost), batch)
    if (status /= HIPSOLVER_STATUS_NOT_SUPPORTED) then
      call ws_query(status, "hipsolverDnXsyevBatched_bufferSize")
      call hipsolverCheck(hipsolverDnXsyevBatched(handle, params, HIPSOLVER_EIG_MODE_NOVECTOR, &
           HIPSOLVER_FILL_MODE_LOWER, n, HIP_R_64F, dA, n, HIP_R_64F, dW, HIP_R_64F, dWork, lwDevice, hWorkPtr, &
           lwHost, dInfo, batch))
      call check_info(dInfo, int(batch), "hipsolverDnXsyevBatched")
      call ws_free()
      call hipCheck(hipMemcpy(c_loc(hWb(1,1)), dW, int(n*batch,c_size_t) * 8, hipMemcpyDeviceToHost))
      do j = 1, int(batch)
        call check_err(maxval(abs(hWb(:,j) - j * (/1.0d0, 3.0d0, 5.0d0/))), 1.0d-9, "hipsolverDnXsyevBatched eigenvalues")
      end do
    end if

    ! Triangular factor of two forward, column-wise reflectors:
    ! T = [tau1, -tau1 (v1**T v2) tau2; 0, tau2] with v1**T v2 = 0.5
    hV = va
    hTau = tauv
    hT = 0
    call hipCheck(hipMemcpy(dV, c_loc(hV(1,1)), int(m*k,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dTau, c_loc(hTau(1)), int(k,c_size_t) * 8, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dT, c_loc(hT(1,1)), int(k*k,c_size_t) * 8, hipMemcpyHostToDevice))
    status = hipsolverDnXlarft_bufferSize(handle, params, HIPSOLVER_DIRECT_FORWARD, HIPSOLVER_STOREV_COLUMNWISE, &
         m, k, HIP_R_64F, dV, m, HIP_R_64F, dTau, HIP_R_64F, dT, k, HIP_R_64F, c_loc(lwDevice), c_loc(lwHost))
    if (status /= HIPSOLVER_STATUS_NOT_SUPPORTED) then
      call ws_query(status, "hipsolverDnXlarft_bufferSize")
      call hipsolverCheck(hipsolverDnXlarft(handle, params, HIPSOLVER_DIRECT_FORWARD, HIPSOLVER_STOREV_COLUMNWISE, &
           m, k, HIP_R_64F, dV, m, HIP_R_64F, dTau, HIP_R_64F, dT, k, HIP_R_64F, dWork, lwDevice, hWorkPtr, lwHost))
      call ws_free()
      call hipCheck(hipMemcpy(c_loc(hT(1,1)), dT, int(k*k,c_size_t) * 8, hipMemcpyDeviceToHost))
      call check_err(max(abs(hT(1,1) - 1.0d0), abs(hT(1,2) + 1.0d0), abs(hT(2,2) - 2.0d0)), 1.0d-9, &
           "hipsolverDnXlarft T")
    end if

    call hipsolverCheck(hipsolverDnDestroyParams(params))
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dIpiv))
    call hipCheck(hipFree(dTau))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dV))
    call hipCheck(hipFree(dT))
    call hipCheck(hipFree(dInfo))
  end subroutine dnx_d

end program hipsolver_dnx_variants
