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
! hipsolver zpotrfBatched example (batched Cholesky factorization, double-complex, Fortran 2003)
! see: https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/
!
! Factorizes a batch of distinct, non-diagonal Hermitian positive-definite
! matrices A_b = U_b**H*U_b (upper triangle referenced). The batched API
! takes A as an array of device pointers that itself lives in DEVICE memory: each
! matrix is allocated on the device, their device addresses are collected in a
! host array, and that array is copied to a device buffer whose address (by
! value) is passed as A. devInfo is a device array of batch ints. The strictly
! lower triangle and the padding row (lda > N) hold garbage, so a wrong uplo
! fails. Checks info == 0 and U**H*U = A on the upper triangle for every
! batch entry.
!
! f2003 style: device buffers are type(c_ptr) allocated by byte count; host data
! is moved with hipMemcpy + c_loc.
!!!!!!!!!!!!!!
!
program zpotrfbatched
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  implicit none
  integer :: b, i, j
  integer(c_int), parameter :: N = 3, lda = 4, batch = 2
  complex(c_double_complex) :: hU(N,N,batch)         ! exact upper Cholesky factors
  complex(c_double_complex) :: hRef(N,N,batch)       ! A_b = U_b**H*U_b
  complex(c_double_complex), target :: hA(lda,N,batch)
  complex(c_double_complex), target :: hOut(lda,N)
  complex(c_double_complex) :: U(N,N), UHU(N,N)
  integer(c_int), target :: hInfo(batch)
  type(c_ptr), target :: hostPtrs(batch)
  type(c_ptr) :: dPtrArray, dWork, dInfo
  type(c_ptr) :: handle
  integer(c_int), pointer :: dInfo_p(:)
  integer(c_int) :: lwork
  integer(c_size_t) :: ptrbytes, abytes
  real(c_double) :: tol
  real(c_double), parameter :: eps = epsilon(1.0_c_double)
  write(*,"(a)",advance="no") "-- Running test 'hipsolver_zpotrfbatched' (Fortran 2003 interfaces) - "

  ! Two distinct upper factors with positive real diagonals (column-major)
  hU = cmplx(reshape((/2, 0, 0,  1, 3, 0,  -1, 2, 1,    3, 0, 0,  -1, 2, 0,  2, 1, 4/), (/N,N,batch/)), &
        reshape((/0, 0, 0,  1, 0, 0,  2, -1, 0,    0, 0, 0,  -2, 0, 0,  1, 1, 0/), (/N,N,batch/)), kind=c_double)
  hA = cmplx(-777, 555, kind=c_double)
  do b = 1, batch
     U = hU(:,:,b)
     hRef(:,:,b) = matmul(conjg(transpose(U)), U)
     do j = 1, N
        hA(1:j,j,b) = hRef(1:j,j,b)   ! upper triangle only; garbage below
     end do
  end do

  call hipsolverCheck(hipsolverCreate(handle))
  abytes = int(lda*N,c_size_t) * 16
  do b = 1, batch
     call hipCheck(hipMalloc(hostPtrs(b), abytes))
     call hipCheck(hipMemcpy(hostPtrs(b), c_loc(hA(1,1,b)), abytes, hipMemcpyHostToDevice))
  end do

  ptrbytes = int(batch,c_size_t) * c_sizeof(c_null_ptr)
  call hipCheck(hipMalloc(dPtrArray, ptrbytes))
  call hipCheck(hipMemcpy(dPtrArray, c_loc(hostPtrs), ptrbytes, hipMemcpyHostToDevice))

  call hipCheck(hipMalloc(dInfo, int(batch,c_size_t) * 4))
  call c_f_pointer(dInfo, dInfo_p, (/batch/))

  call hipsolverCheck(hipsolverZpotrfBatched_bufferSize(handle, HIPSOLVER_FILL_MODE_UPPER, &
       N, dPtrArray, lda, lwork, batch))
  call hipCheck(hipMalloc(dWork, int(max(lwork,1),c_size_t) * 16))
  call hipsolverCheck(hipsolverZpotrfBatched(handle, HIPSOLVER_FILL_MODE_UPPER, &
       N, dPtrArray, lda, dWork, lwork, c_loc(dInfo_p(1)), batch))
  call hipCheck(hipDeviceSynchronize())

  call hipCheck(hipMemcpy(c_loc(hInfo(1)), dInfo, int(batch,c_size_t) * 4, hipMemcpyDeviceToHost))

  do b = 1, batch
     if (hInfo(b) /= 0) then
        write(*,*) "FAILED! info(", b, ") = ", hInfo(b), " (expected 0)"; call exit(1)
     end if
  end do

  ! Check U**H*U = A on the referenced (upper) triangle of every batch entry
  do b = 1, batch
     call hipCheck(hipMemcpy(c_loc(hOut(1,1)), hostPtrs(b), abytes, hipMemcpyDeviceToHost))
     U = 0
     do j = 1, N
        U(1:j,j) = hOut(1:j,j)
     end do
     UHU = matmul(conjg(transpose(U)), U)
     tol = 100 * eps * N * maxval(abs(hRef(:,:,b)))
     do j = 1, N
        do i = 1, j
           if (.not. (abs(UHU(i,j) - hRef(i,j,b)) <= tol)) then
              write(*,*) "FAILED! batch ", b, ": (U**H*U)(", i, ",", j, ") = ", UHU(i,j), " expected ", hRef(i,j,b)
              call exit(1)
           end if
        end do
     end do
  end do

  do b = 1, batch
     call hipCheck(hipFree(hostPtrs(b)))
  end do
  call hipCheck(hipFree(dPtrArray))
  call hipCheck(hipFree(dWork)); call hipCheck(hipFree(dInfo))
  call hipsolverCheck(hipsolverDestroy(handle)); call hipCheck(hipDeviceReset())
  write(*,*) "PASSED!"
end program zpotrfbatched
