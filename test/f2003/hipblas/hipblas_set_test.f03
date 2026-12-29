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

! Checks the hipBLAS helpers that move data and set handle state: SetMatrix
! and SetMatrixAsync copy a 3 x 3 block of a host matrix with lda = 4 into a
! device matrix with ldb = 3. SetVector reads every second host entry and
! SetVectorAsync writes every second device entry (the others keep -1).
! SetWorkspace hands the handle a user buffer, an sgemm C = A*B (A and B do not
! commute) must still be right, then nullptr gives the handle back its own
! memory. SetBatchAlphaStride and SetBatchBetaStride must be read back by the
! matching getters, then reset to 0.
program hipblas_set_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: rows = 3, cols = 3, lda = 4, ldb = 3, nv = 4
  integer(c_int), parameter :: elem = 4
  integer(c_size_t), parameter :: wsbytes = 1048576
  real(c_float), target :: ha(lda, cols), hb(ldb, cols), hx(2*nv), hy(2*nv)
  real(c_float), target :: g2a(2, 2), g2b(2, 2), g2c(2, 2)
  real(c_float), target :: alpha = 1.0, beta = 0.0
  integer(c_int64_t), target :: stride
  type(c_ptr) :: handle = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: db = c_null_ptr, dy = c_null_ptr, dws = c_null_ptr
  type(c_ptr) :: d2a = c_null_ptr, d2b = c_null_ptr, d2c = c_null_ptr
  integer :: i, j, form

  write(*,"(a)",advance="no") "-- Running test 'hipblas_set_test' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))
  call hipCheck(hipStreamCreate(stream))

  do j = 1, cols
    do i = 1, lda
      ha(i,j) = real(10*i + j, c_float)
    end do
  end do
  do i = 1, 2*nv
    hx(i) = real(i, c_float)
  end do

  ! SetMatrix (form 1) and SetMatrixAsync (form 2)
  call hipCheck(hipMalloc(db, int(ldb*cols, c_size_t)*4_c_size_t))
  do form = 1, 2
    hb = -1.0
    call hipCheck(hipMemcpy(db, c_loc(hb), int(ldb*cols, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    if (form == 1) then
      call hipblasCheck(hipblasSetMatrix(rows, cols, elem, c_loc(ha), lda, db, ldb))
    else
      call hipblasCheck(hipblasSetMatrixAsync(rows, cols, elem, c_loc(ha), lda, db, ldb, stream))
      call hipCheck(hipStreamSynchronize(stream))
    end if
    call hipCheck(hipMemcpy(c_loc(hb), db, int(ldb*cols, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    do j = 1, cols
      do i = 1, rows
        if (hb(i,j) /= ha(i,j)) then
          write(*,*) "FAILED! SetMatrix form ", form, " B(", i, ",", j, ") = ", hb(i,j), " expected ", ha(i,j)
          call exit(1)
        end if
      end do
    end do
  end do
  call hipCheck(hipFree(db))

  ! SetVector: host incx = 2, device incy = 1
  call hipCheck(hipMalloc(dy, int(2*nv, c_size_t)*4_c_size_t))
  hy = -1.0
  call hipCheck(hipMemcpy(dy, c_loc(hy), int(2*nv, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
  call hipblasCheck(hipblasSetVector(nv, elem, c_loc(hx), 2, dy, 1))
  call hipCheck(hipMemcpy(c_loc(hy), dy, int(2*nv, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
  do i = 1, nv
    if (hy(i) /= hx(2*i-1) .or. hy(nv+i) /= -1.0) then
      write(*,*) "FAILED! SetVector y = ", hy
      call exit(1)
    end if
  end do

  ! SetVectorAsync: host incx = 1, device incy = 2
  hy = -1.0
  call hipCheck(hipMemcpy(dy, c_loc(hy), int(2*nv, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
  call hipblasCheck(hipblasSetVectorAsync(nv, elem, c_loc(hx), 1, dy, 2, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(c_loc(hy), dy, int(2*nv, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
  do i = 1, nv
    if (hy(2*i-1) /= hx(i) .or. hy(2*i) /= -1.0) then
      write(*,*) "FAILED! SetVectorAsync y = ", hy
      call exit(1)
    end if
  end do
  call hipCheck(hipFree(dy))

  ! SetWorkspace: a user-owned buffer, then back to the handle's own memory
  call hipCheck(hipMalloc(dws, wsbytes))
  call hipblasCheck(hipblasSetWorkspace(handle, dws, wsbytes))
  g2a = reshape([1.0, 2.0, 3.0, 4.0], [2, 2])
  ! B does not commute with A, so a swap of the operands would show
  g2b = reshape([5.0, 6.0, 7.0, 8.0], [2, 2])
  g2c = 0.0
  call hipCheck(hipMalloc(d2a, 16_c_size_t))
  call hipCheck(hipMalloc(d2b, 16_c_size_t))
  call hipCheck(hipMalloc(d2c, 16_c_size_t))
  call hipCheck(hipMemcpy(d2a, c_loc(g2a), 16_c_size_t, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d2b, c_loc(g2b), 16_c_size_t, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d2c, c_loc(g2c), 16_c_size_t, hipMemcpyHostToDevice))
  call hipblasCheck(hipblasSgemm(handle, HIPBLAS_OP_N, HIPBLAS_OP_N, 2, 2, 2, c_loc(alpha), d2a, 2, d2b, 2, &
      c_loc(beta), d2c, 2))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(c_loc(g2c), d2c, 16_c_size_t, hipMemcpyDeviceToHost))
  if (any(g2c /= matmul(g2a, g2b))) then
    write(*,*) "FAILED! sgemm with a user workspace gave ", g2c
    call exit(1)
  end if
  call hipblasCheck(hipblasSetWorkspace(handle, c_null_ptr, 0_c_size_t))
  call hipCheck(hipFree(d2a))
  call hipCheck(hipFree(d2b))
  call hipCheck(hipFree(d2c))
  call hipCheck(hipFree(dws))

  ! Batch alpha and beta strides
  call hipblasCheck(hipblasSetBatchAlphaStride(handle, 3_c_int64_t))
  stride = -1
  call hipblasCheck(hipblasGetBatchAlphaStride(handle, c_loc(stride)))
  if (stride /= 3) then
    write(*,*) "FAILED! batch alpha stride = ", stride
    call exit(1)
  end if
  call hipblasCheck(hipblasSetBatchAlphaStride(handle, 0_c_int64_t))
  call hipblasCheck(hipblasSetBatchBetaStride(handle, 5_c_int64_t))
  stride = -1
  call hipblasCheck(hipblasGetBatchBetaStride(handle, c_loc(stride)))
  if (stride /= 5) then
    write(*,*) "FAILED! batch beta stride = ", stride
    call exit(1)
  end if
  call hipblasCheck(hipblasSetBatchBetaStride(handle, 0_c_int64_t))
  stride = -1
  call hipblasCheck(hipblasGetBatchBetaStride(handle, c_loc(stride)))
  if (stride /= 0) then
    write(*,*) "FAILED! batch beta stride not reset: ", stride
    call exit(1)
  end if

  call hipCheck(hipStreamDestroy(stream))
  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

end program hipblas_set_test
