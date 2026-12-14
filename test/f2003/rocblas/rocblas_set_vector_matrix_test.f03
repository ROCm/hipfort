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

! Calls the rocBLAS host to device copies rocblas_set_vector and
! rocblas_set_matrix in their synchronous and asynchronous (on a HIP stream)
! forms, each also in its ILP64 (_64) form. Every vector copy writes x into
! every other element of a zeroed device vector (incy = 2), and every matrix
! copy writes the leading 3 x 2 block of a host matrix with lda = 4 into a
! device matrix with ldb = 3. The device data are read back with hipMemcpy and
! checked element by element.

program rocblas_set_vector_matrix_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: n = 5, incy = 2, rows = 3, cols = 2, lda = 4, ldb = 3
  integer(c_size_t), parameter :: vbytes = n*incy*8, mbytes = ldb*cols*8

  real(c_double), target :: hx(n), hy(n*incy), zeros(n*incy)
  real(c_double), target :: ha(lda, cols), hb(ldb, cols)
  type(c_ptr) :: dy = c_null_ptr, db = c_null_ptr, stream = c_null_ptr
  integer :: v, i, j

  write(*,"(a)",advance="no") "-- Running test 'rocblas_set_vector_matrix_test' (Fortran 2003 interfaces) - "

  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dy, vbytes))
  call hipCheck(hipMalloc(db, mbytes))
  zeros = 0.0_c_double

  ! Vectors: set_vector, set_vector_64, set_vector_async, set_vector_async_64
  do v = 1, 4
    do i = 1, n
      hx(i) = real(10*v + i, c_double)
    end do
    call hipCheck(hipMemcpy(dy, c_loc(zeros(1)), vbytes, hipMemcpyHostToDevice))
    select case (v)
    case (1)
      call rocblasCheck(rocblas_set_vector(int(n, c_int), int(8, c_int), c_loc(hx(1)), int(1, c_int), &
          dy, int(incy, c_int)))
    case (2)
      call rocblasCheck(rocblas_set_vector_64(int(n, c_int64_t), int(8, c_int64_t), c_loc(hx(1)), &
          int(1, c_int64_t), dy, int(incy, c_int64_t)))
    case (3)
      call rocblasCheck(rocblas_set_vector_async(int(n, c_int), int(8, c_int), c_loc(hx(1)), int(1, c_int), &
          dy, int(incy, c_int), stream))
      call hipCheck(hipStreamSynchronize(stream))
    case (4)
      call rocblasCheck(rocblas_set_vector_async_64(int(n, c_int64_t), int(8, c_int64_t), c_loc(hx(1)), &
          int(1, c_int64_t), dy, int(incy, c_int64_t), stream))
      call hipCheck(hipStreamSynchronize(stream))
    end select
    call hipCheck(hipMemcpy(c_loc(hy(1)), dy, vbytes, hipMemcpyDeviceToHost))
    do i = 1, n
      if (hy(1 + (i-1)*incy) /= hx(i) .or. hy(i*incy) /= 0.0_c_double) then
        write(*,*) "FAILED! set_vector form ", v, " element ", i, " got ", hy(1 + (i-1)*incy)
        call exit(1)
      end if
    end do
  end do

  ! Matrices: set_matrix, set_matrix_64, set_matrix_async, set_matrix_async_64
  do v = 1, 4
    do j = 1, cols
      do i = 1, lda
        ha(i,j) = real(100*v + 10*i + j, c_double)
      end do
    end do
    hb = -1.0_c_double
    call hipCheck(hipMemcpy(db, c_loc(hb(1,1)), mbytes, hipMemcpyHostToDevice))
    select case (v)
    case (1)
      call rocblasCheck(rocblas_set_matrix(int(rows, c_int), int(cols, c_int), int(8, c_int), c_loc(ha(1,1)), &
          int(lda, c_int), db, int(ldb, c_int)))
    case (2)
      call rocblasCheck(rocblas_set_matrix_64(int(rows, c_int64_t), int(cols, c_int64_t), int(8, c_int64_t), &
          c_loc(ha(1,1)), int(lda, c_int64_t), db, int(ldb, c_int64_t)))
    case (3)
      call rocblasCheck(rocblas_set_matrix_async(int(rows, c_int), int(cols, c_int), int(8, c_int), &
          c_loc(ha(1,1)), int(lda, c_int), db, int(ldb, c_int), stream))
      call hipCheck(hipStreamSynchronize(stream))
    case (4)
      call rocblasCheck(rocblas_set_matrix_async_64(int(rows, c_int64_t), int(cols, c_int64_t), &
          int(8, c_int64_t), c_loc(ha(1,1)), int(lda, c_int64_t), db, int(ldb, c_int64_t), stream))
      call hipCheck(hipStreamSynchronize(stream))
    end select
    call hipCheck(hipMemcpy(c_loc(hb(1,1)), db, mbytes, hipMemcpyDeviceToHost))
    do j = 1, cols
      do i = 1, rows
        if (hb(i,j) /= ha(i,j)) then
          write(*,*) "FAILED! set_matrix form ", v, " element ", i, j, " got ", hb(i,j)
          call exit(1)
        end if
      end do
    end do
  end do

  call hipCheck(hipFree(dy))
  call hipCheck(hipFree(db))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

end program rocblas_set_vector_matrix_test
