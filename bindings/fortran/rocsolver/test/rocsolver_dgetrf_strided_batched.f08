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

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! rocsolver_dgetrf_strided_batched example / unit test
!
! Computes the LU factorization of a batch of matrices on the GPU.
! The two entries differ and both need partial pivoting (with different
! pivots), so ipiv and P*A = L*U are checked per entry, against the LAPACK
! dgetrf reference pivots. ipiv and info are primed with invalid values.
!
! This test guards the fix for the batched LU "info" argument (myInfo):
! in rocSOLVER the batched routines write an array of `batch_count` integers
! to a *device* pointer, so the Fortran binding must declare `myInfo` as
! type(c_ptr). Previously it was `integer(c_int)`, which can only represent a
! single scalar passed by reference and cannot point at a device array.
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!
program dgetrf_strided_batched
  use iso_c_binding
  use hip
  use rocblas
  use rocsolver

  implicit none

  integer(c_int), parameter :: M = 3, N = 3, lda = 3
  integer(c_int), parameter :: batch_count = 2
  integer(c_int), parameter :: sz_piv = min(M, N)
  integer(c_int64_t), parameter :: strideA = int(lda, c_int64_t) * int(N, c_int64_t)
  integer(c_int64_t), parameter :: strideP = int(sz_piv, c_int64_t)

  ! Two invertible 3x3 matrices stored back-to-back (column-major).
  ! Columns 1..N     -> batch entry 0
  ! Columns N+1..2*N -> batch entry 1
  real(c_double) :: hA(lda, N*batch_count), hLU(lda, N*batch_count)
  ! LAPACK dgetrf pivots of each entry (1-based)
  integer(c_int), parameter :: ipiv_ref(sz_piv, batch_count) = reshape((/2, 3, 3,  3, 2, 3/), (/sz_piv, batch_count/))
  integer(c_int) :: hInfo(batch_count)
  integer(c_int) :: hIpiv(sz_piv*batch_count)

  type(c_ptr)             :: handle = c_null_ptr
  real(c_double), pointer :: dA(:,:)  => null()  ! GPU buffer for the strided matrices
  integer(c_int), pointer :: dIpiv(:) => null()  ! GPU buffer for the pivot indices
  integer(c_int), pointer :: dInfo(:) => null()  ! GPU buffer for the info array

  integer :: b

  write(*,"(a)",advance="no") &
    "-- Running test 'rocsolver_dgetrf_strided_batched' (Fortran 2008 interfaces) - "

  hA(:, 1:N)       = reshape((/ 12.d0, -51.d0,   4.d0, &
                                 6.d0, 167.d0, -68.d0, &
                                -4.d0,  24.d0, -41.d0/), (/lda, N/))
  hA(:, N+1:2*N)   = reshape((/  1.d0,   2.d0,   7.d0, &
                                 3.d0,  -5.d0,   1.d0, &
                                 4.d0,   6.d0,  -2.d0/), (/lda, N/))
  hIpiv = 0       ! invalid pivots and a nonzero info: unwritten outputs fail
  hInfo = 12345

  ! Create rocBLAS handle
  call rocblasCheck(rocblas_create_handle(handle))

  ! Allocate device-side memory & copy the input matrices to the device
  call hipCheck(hipMalloc(dA,    source=hA))
  call hipCheck(hipMalloc(dIpiv, source=hIpiv))
  call hipCheck(hipMalloc(dInfo, source=hInfo))

  ! Compute the batched LU factorization on the device.
  ! `dInfo` is passed as a device pointer to an array of `batch_count` ints,
  ! which is exactly what the myInfo -> c_ptr binding fix enables.
  call rocsolverCheck(rocsolver_dgetrf_strided_batched(handle, M, N, dA, lda, strideA, &
                                                 dIpiv, strideP, c_loc(dInfo), batch_count))

  ! Copy the info array back to the host
  call hipCheck(hipMemcpy(hInfo, dInfo, hipMemcpyDeviceToHost))

  ! For invertible inputs rocSOLVER sets info(b) == 0 for every batch entry.
  do b = 1, batch_count
    if (hInfo(b) /= 0) then
      write(*,*) "FAILED! info(", b, ") = ", hInfo(b), " (expected 0)"
      call exit(1)
    end if
  end do

  ! Pivots and P*A = L*U for every entry
  call hipCheck(hipMemcpy(hIpiv, dIpiv, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(hLU, dA, hipMemcpyDeviceToHost))
  do b = 1, batch_count
    call check_lu(b, hA(:, (b-1)*N+1:b*N), hLU(:, (b-1)*N+1:b*N), hIpiv((b-1)*sz_piv+1:b*sz_piv))
  end do

  ! Clean up
  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dIpiv))
  call hipCheck(hipFree(dInfo))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  ! Checks ipiv against the reference, then P*A = L*U (row swaps k <-> ipiv(k) in order).
  subroutine check_lu(b, A, F, ipiv)
    integer, intent(in) :: b
    real(c_double), intent(in) :: A(:,:), F(:,:)
    integer(c_int), intent(in) :: ipiv(:)
    real(c_double) :: PA(N,N), L(N,N), U(N,N), tmp(N), err, tol
    integer :: k
    PA = A
    do k = 1, N
      if (ipiv(k) /= ipiv_ref(k,b)) then
        write(*,*) "FAILED! entry ", b, " ipiv = ", ipiv, " expected ", ipiv_ref(:,b)
        call exit(1)
      end if
      tmp = PA(k,:); PA(k,:) = PA(ipiv(k),:); PA(ipiv(k),:) = tmp
    end do
    L = 0.d0; U = 0.d0
    do k = 1, N
      L(k,k) = 1.d0; L(k+1:N,k) = F(k+1:N,k); U(1:k,k) = F(1:k,k)
    end do
    err = maxval(abs(matmul(L, U) - PA))
    tol = 100 * epsilon(1.d0) * N * maxval(abs(A))
    if (.not. (err <= tol)) then   ! NaN-safe
      write(*,*) "FAILED! entry ", b, " max |L*U - P*A| = ", err
      call exit(1)
    end if
  end subroutine check_lu

end program dgetrf_strided_batched
