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

! Checks rocblas_get_vector and rocblas_get_matrix, their _64 forms and their asynchronous
! forms (on a user stream): a strided device vector and a sub-block of a device matrix are
! copied back to the host and compared with the data uploaded by hipMemcpy.
program rocblas_get_vector_matrix_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nx = 8, n = 4         ! device vector length, elements copied
  integer, parameter :: m = 4, nc = 3, mr = 2 ! device matrix m x nc, rows copied
  real(c_double), target :: hx(nx), hy(n)
  real(c_double), target :: ha(m,nc), hb(mr,nc)
  type(c_ptr) :: dx = c_null_ptr, da = c_null_ptr, stream = c_null_ptr
  integer :: v, i, j

  write(*,"(a)",advance="no") "-- Running test 'rocblas_get_vector_matrix_test' (Fortran 2003 interfaces) - "

  do i = 1, nx
    hx(i) = real(i, c_double)
  end do
  do j = 1, nc
    do i = 1, m
      ha(i,j) = real(10*i + j, c_double)
    end do
  end do

  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dx, int(nx, c_size_t)*8_c_size_t))
  call hipCheck(hipMalloc(da, int(m*nc, c_size_t)*8_c_size_t))
  call hipCheck(hipMemcpy(dx, c_loc(hx(1)), int(nx, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(da, c_loc(ha(1,1)), int(m*nc, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

  ! Every second element of the device vector: y = x(1), x(3), x(5), x(7)
  do v = 1, 4
    hy = -1.0_c_double
    select case (v)
    case (1)
      call rocblasCheck(rocblas_get_vector(n, 8, dx, 2, c_loc(hy(1)), 1))
    case (2)
      call rocblasCheck(rocblas_get_vector_64(int(n, c_int64_t), 8_c_int64_t, dx, 2_c_int64_t, &
                                              c_loc(hy(1)), 1_c_int64_t))
    case (3)
      call rocblasCheck(rocblas_get_vector_async(n, 8, dx, 2, c_loc(hy(1)), 1, stream))
      call hipCheck(hipStreamSynchronize(stream))
    case (4)
      call rocblasCheck(rocblas_get_vector_async_64(int(n, c_int64_t), 8_c_int64_t, dx, 2_c_int64_t, &
                                                    c_loc(hy(1)), 1_c_int64_t, stream))
      call hipCheck(hipStreamSynchronize(stream))
    end select
    do i = 1, n
      if (hy(i) /= hx(2*i-1)) then
        write(*,*) "FAILED! get_vector variant ", v, " y(", i, ") = ", hy(i), " expected ", hx(2*i-1)
        call exit(1)
      end if
    end do
  end do

  ! The first mr rows of the device matrix (lda = m) into a host matrix with ldb = mr
  do v = 1, 4
    hb = -1.0_c_double
    select case (v)
    case (1)
      call rocblasCheck(rocblas_get_matrix(mr, nc, 8, da, m, c_loc(hb(1,1)), mr))
    case (2)
      call rocblasCheck(rocblas_get_matrix_64(int(mr, c_int64_t), int(nc, c_int64_t), 8_c_int64_t, da, &
                                              int(m, c_int64_t), c_loc(hb(1,1)), int(mr, c_int64_t)))
    case (3)
      call rocblasCheck(rocblas_get_matrix_async(mr, nc, 8, da, m, c_loc(hb(1,1)), mr, stream))
      call hipCheck(hipStreamSynchronize(stream))
    case (4)
      call rocblasCheck(rocblas_get_matrix_async_64(int(mr, c_int64_t), int(nc, c_int64_t), 8_c_int64_t, da, &
                                                    int(m, c_int64_t), c_loc(hb(1,1)), int(mr, c_int64_t), stream))
      call hipCheck(hipStreamSynchronize(stream))
    end select
    do j = 1, nc
      do i = 1, mr
        if (hb(i,j) /= ha(i,j)) then
          write(*,*) "FAILED! get_matrix variant ", v, " b(", i, ",", j, ") = ", hb(i,j), " expected ", ha(i,j)
          call exit(1)
        end if
      end do
    end do
  end do

  call hipCheck(hipFree(dx))
  call hipCheck(hipFree(da))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

end program rocblas_get_vector_matrix_test
