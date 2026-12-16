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
! dgetrf_batched example (batched LU, array-of-pointers form)
! Exercises the "array of device pointers" argument class: A is a device array
! of per-batch matrix pointers (not the strided form). The two entries differ and
! both need partial pivoting (with different pivots), so per batch the pivots are
! compared with the LAPACK dgetrf reference and P*A = L*U is checked by
! reconstruction, plus info == 0. rocSOLVER writes info to DEVICE memory; ipiv
! and info are primed with invalid values so unwritten outputs fail.
!!!!!!!!!!!!!!
!
program dgetrf_batched
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocsolver
  implicit none
  integer :: k, b
  integer(c_int), parameter :: M = 3, N = 3, lda = 3, batch = 2
  real(c_double), target :: hA(3,3,batch) = reshape((/12, -51, 4,  6, 167, -68,  -4, 24, -41, &
                                                       1,   2, 7,  3,  -5,   1,   4,  6,  -2/), (/3,3,batch/))
  integer(c_int), parameter :: ipiv_ref(3,batch) = reshape((/2, 3, 3,  3, 2, 3/), (/3,batch/))  ! LAPACK dgetrf
  real(c_double), target :: hLU(3,3)
  real(c_double) :: PA(3,3), L(3,3), U(3,3), tmp(3)
  integer(c_int), target :: hInfo_t(batch), hIpiv(N,batch)
  type(c_ptr) :: d1 = c_null_ptr, d2 = c_null_ptr
  type(c_ptr), target :: hptrs(batch)
  type(c_ptr) :: dA_ptrs = c_null_ptr, dIpiv = c_null_ptr, dInfo = c_null_ptr, handle = c_null_ptr
  integer(c_size_t) :: matbytes, psize
  real(c_double) :: error, tol

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_dgetrf_batched' (Fortran 2008 interfaces) - "

  matbytes = int(M,c_size_t) * int(N,c_size_t) * 8
  psize    = c_sizeof(d1)

  call hipCheck(hipMalloc(d1, matbytes))
  call hipCheck(hipMalloc(d2, matbytes))
  call hipCheck(hipMemcpy(d1, c_loc(hA(1,1,1)), matbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d2, c_loc(hA(1,1,2)), matbytes, hipMemcpyHostToDevice))

  hptrs(1) = d1
  hptrs(2) = d2
  call hipCheck(hipMalloc(dA_ptrs, int(batch,c_size_t) * psize))
  call hipCheck(hipMemcpy(dA_ptrs, c_loc(hptrs(1)), int(batch,c_size_t) * psize, hipMemcpyHostToDevice))

  hIpiv = 0; hInfo_t = 12345
  call hipCheck(hipMalloc(dIpiv, int(N,c_size_t) * int(batch,c_size_t) * 4))
  call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))
  call hipCheck(hipMemcpy(dIpiv, c_loc(hIpiv(1,1)), int(N,c_size_t) * int(batch,c_size_t) * 4, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dInfo, c_loc(hInfo_t(1)), int(batch,c_size_t) * 4, hipMemcpyHostToDevice))

  call rocblasCheck(rocblas_create_handle(handle))
  call rocsolverCheck(rocsolver_dgetrf_batched(handle, M, N, dA_ptrs, lda, dIpiv, int(N,c_int64_t), dInfo, batch))

  call hipCheck(hipMemcpy(c_loc(hInfo_t(1)), dInfo, int(batch,c_size_t)*4, hipMemcpyDeviceToHost))
  do b = 1, batch
     if (hInfo_t(b) /= 0) then
        write(*,*) "FAILED! info(", b, ") = ", hInfo_t(b)
        call exit(1)
     end if
  end do
  call hipCheck(hipMemcpy(c_loc(hIpiv(1,1)), dIpiv, int(N,c_size_t) * int(batch,c_size_t) * 4, hipMemcpyDeviceToHost))

  ! Per batch matrix: pivots, then P*A = L*U (row swaps k <-> ipiv(k) in order).
  do b = 1, batch
     if (b == 1) then
        call hipCheck(hipMemcpy(c_loc(hLU(1,1)), d1, matbytes, hipMemcpyDeviceToHost))
     else
        call hipCheck(hipMemcpy(c_loc(hLU(1,1)), d2, matbytes, hipMemcpyDeviceToHost))
     end if
     PA = hA(:,:,b)
     do k = 1, N
        if (hIpiv(k,b) /= ipiv_ref(k,b)) then
           write(*,*) "FAILED! batch ", b, " ipiv = ", hIpiv(:,b), " expected ", ipiv_ref(:,b)
           call exit(1)
        end if
        tmp = PA(k,:); PA(k,:) = PA(hIpiv(k,b),:); PA(hIpiv(k,b),:) = tmp
     end do
     L = 0.0d0; U = 0.0d0
     do k = 1, N
        L(k,k) = 1.0d0; L(k+1:N,k) = hLU(k+1:N,k); U(1:k,k) = hLU(1:k,k)
     end do
     error = maxval(abs(matmul(L, U) - PA))
     tol = 100 * epsilon(1.0d0) * N * maxval(abs(hA(:,:,b)))
     if (.not. (error <= tol)) then   ! NaN-safe
        write(*,*) "FAILED! batch ", b, " max |L*U - P*A| = ", error
        call exit(1)
     end if
  end do

  call hipCheck(hipFree(d1)); call hipCheck(hipFree(d2)); call hipCheck(hipFree(dA_ptrs))
  call hipCheck(hipFree(dIpiv)); call hipCheck(hipFree(dInfo))
  call rocblasCheck(rocblas_destroy_handle(handle)); call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"
end program dgetrf_batched
