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
! dgetf2_64 example (unblocked LU with the 64-bit integer API)
! Same math as dgetf2; dimensions, pivots and info are 64-bit. Device buffers
! (int64 ipiv/info included) are passed as type(c_ptr) - the _64 routines have
! no native-array overloads. info lives on the DEVICE. The input needs partial
! pivoting, so the int64 pivots are read back (8 bytes each) and compared with
! the LAPACK dgetrf reference, and P*A = L*U is checked by reconstruction.
! ipiv and info are primed with invalid values so unwritten outputs fail.
!!!!!!!!!!!!!!
!
program dgetf2_64
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocsolver
  implicit none
  integer(c_int64_t), parameter :: M = 3, N = 3, lda = 3
  real(c_double), target :: hA(3,3)  = reshape((/1, 2, 7,  3, -5, 1,  4, 6, -2/), (/3, 3/))
  integer(c_int64_t), parameter :: ipiv_ref(3) = (/3, 2, 3/)   ! LAPACK dgetrf pivots (1-based)
  real(c_double), target :: hLU(3,3)
  real(c_double) :: PA(3,3), L(3,3), U(3,3), tmp(3)
  integer(c_size_t) :: size_A = 9
  type(c_ptr) :: dA, dIpiv, dInfo, handle
  integer(c_int64_t), target :: hInfo(1), hIpiv(3)
  integer :: k
  real(c_double) :: error, tol
  write(*,"(a)",advance="no") "-- Running test 'rocsolver_dgetf2_64' (Fortran 2008 interfaces) - "
  hIpiv = 0; hInfo = 12345
  call hipCheck(hipMalloc(dA,    size_A * 8))
  call hipCheck(hipMalloc(dIpiv, 3_c_size_t * 8))   ! int64 pivots
  call hipCheck(hipMalloc(dInfo, 8_c_size_t))       ! int64 info
  call rocblasCheck(rocblas_create_handle(handle))
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), size_A * 8, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dIpiv, c_loc(hIpiv(1)), 3_c_size_t * 8, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dInfo, c_loc(hInfo(1)), 8_c_size_t, hipMemcpyHostToDevice))
  call rocsolverCheck(rocsolver_dgetf2_64(handle, M, N, dA, lda, dIpiv, dInfo))
  call hipCheck(hipMemcpy(c_loc(hInfo(1)), dInfo, 8_c_size_t, hipMemcpyDeviceToHost))
  if (hInfo(1) /= 0) then
    write(*,*) "FAILED! info = ", hInfo(1), " (expected 0)"; call exit(1)
  end if
  call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, 3_c_size_t * 8, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hLU(1,1)), dA, size_A * 8, hipMemcpyDeviceToHost))
  ! Pivots, then P*A = L*U (row swaps k <-> ipiv(k) in order; unit-lower L, U on/above).
  PA = hA
  do k = 1, 3
    if (hIpiv(k) /= ipiv_ref(k)) then
      write(*,*) "FAILED! ipiv = ", hIpiv, " expected ", ipiv_ref; call exit(1)
    end if
    tmp = PA(k,:); PA(k,:) = PA(hIpiv(k),:); PA(hIpiv(k),:) = tmp
  end do
  L = 0.0d0; U = 0.0d0
  do k = 1, 3
    L(k,k) = 1.0d0; L(k+1:3,k) = hLU(k+1:3,k); U(1:k,k) = hLU(1:k,k)
  end do
  error = maxval(abs(matmul(L, U) - PA))
  tol = 100 * epsilon(1.0d0) * 3 * maxval(abs(hA))
  if (.not. (error <= tol)) then   ! NaN-safe
    write(*,*) "FAILED! max |L*U - P*A| = ", error; call exit(1)
  end if
  call hipCheck(hipFree(dA)); call hipCheck(hipFree(dIpiv)); call hipCheck(hipFree(dInfo))
  call rocblasCheck(rocblas_destroy_handle(handle)); call hipCheck(hipDeviceReset())
  write(*,*) "PASSED!"
end program dgetf2_64
