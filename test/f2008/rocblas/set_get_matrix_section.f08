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
! rocBLAS rocblas_set_matrix/get_matrix and their async versions on submatrices
! (Fortran 2008 interfaces)
!
! The rank-2 overloads take no leading dimension. A submatrix is passed without
! a copy, so the leading dimension is that of the whole array. Set copies
! h(1:4,1:3) of h(10,10) to the device, Get copies it back into b(3:6,2:4) of
! b(10,10) and must leave the rest of b alone, and Set into the section
! dbig(2:5,3:5) of a device matrix must leave the rest of dbig alone. One
! column of h(1:4,3:1:-1) and an empty matrix must work too, and Get of more
! rows than the section has must fail without writing to b. A section whose
! rows are not next to each other, such as h(1:8:2,1:3), has no leading
! dimension: Set from it and Get into one must fail, and Get must not write.
!!!!!!!!!!!!!!
!
program rocblas_set_get_matrix_section
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums

  implicit none

  integer(c_int), parameter :: ld = 10, m = 4, n = 3
  real(c_double), target  :: h(ld,ld), b(ld,ld), back(m,n), big(ld,ld)
  real(c_double), pointer :: d(:,:), dbig(:,:), d8(:,:)
  type(c_ptr) :: stream = c_null_ptr
  integer :: i, j, form
  integer(c_int) :: status

  write(*,"(a)",advance="no") "-- Running test 'rocblas set_get_matrix_section' (Fortran 2008 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  do j = 1, ld
     do i = 1, ld
        h(i,j) = real(100*i + j, c_double)
     end do
  end do
  call hipCheck(hipMalloc(d, m, n))
  call hipCheck(hipMalloc(dbig, ld, ld))

  do form = 1, 2
     back = -1.0d0
     call hipCheck(hipMemcpy(c_loc(d), c_loc(back), int(m*n, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
     if (form == 1) then
        call rocblasCheck(rocblas_set_matrix(m, n, h(1:m,1:n), d))
     else
        call rocblasCheck(rocblas_set_matrix_async(m, n, h(1:m,1:n), d, stream))
        call hipCheck(hipStreamSynchronize(stream))
     end if
     call hipCheck(hipMemcpy(c_loc(back), c_loc(d), int(m*n, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
     if (any(back /= h(1:m,1:n))) then
        write(*,*) "FAILED! Set form ", form, " of h(1:4,1:3) gave ", back
        call exit(1)
     end if

     b = -1.0d0
     if (form == 1) then
        call rocblasCheck(rocblas_get_matrix(m, n, d, b(3:6,2:4)))
     else
        call rocblasCheck(rocblas_get_matrix_async(m, n, d, b(3:6,2:4), stream))
        call hipCheck(hipStreamSynchronize(stream))
     end if
     if (any(b(3:6,2:4) /= h(1:m,1:n))) then
        write(*,*) "FAILED! Get form ", form, " into b(3:6,2:4) gave ", b(3:6,2:4)
        call exit(1)
     end if
     if (count(b /= -1.0d0) /= m*n) then
        write(*,*) "FAILED! Get form ", form, " changed ", count(b /= -1.0d0) - m*n, " elements outside b(3:6,2:4)"
        call exit(1)
     end if

     big = 0.0d0
     call hipCheck(hipMemcpy(c_loc(dbig), c_loc(big), int(ld*ld, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
     if (form == 1) then
        call rocblasCheck(rocblas_set_matrix(m, n, h(1:m,1:n), dbig(2:5,3:5)))
     else
        call rocblasCheck(rocblas_set_matrix_async(m, n, h(1:m,1:n), dbig(2:5,3:5), stream))
        call hipCheck(hipStreamSynchronize(stream))
     end if
     call hipCheck(hipMemcpy(c_loc(big), c_loc(dbig), int(ld*ld, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
     if (any(big(2:5,3:5) /= h(1:m,1:n)) .or. count(big /= 0.0d0) /= m*n) then
        write(*,*) "FAILED! Set form ", form, " into dbig(2:5,3:5) gave ", big(2:5,3:5)
        call exit(1)
     end if
  end do

  ! One column needs no column stride, even from a section whose columns run
  ! backwards. An empty matrix has no element, and must still succeed.
  back = -1.0d0
  call hipCheck(hipMemcpy(c_loc(d), c_loc(back), int(m*n, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
  call rocblasCheck(rocblas_set_matrix(m, 1, h(1:m,3:1:-1), d(:,1:1)))
  call hipCheck(hipMemcpy(c_loc(back), c_loc(d), int(m*n, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
  if (any(back(:,1) /= h(1:m,3)) .or. any(back(:,2:n) /= -1.0d0)) then
     write(*,*) "FAILED! Set of h(1:4,3:1:-1) with one column gave ", back
     call exit(1)
  end if
  call rocblasCheck(rocblas_set_matrix(m, 0, h(1:m,1:0), d(:,1:0)))

  ! More rows than the section has must be rejected, not written past it.
  call hipCheck(hipMalloc(d8, 8, n))
  b = -1.0d0
  status = rocblas_get_matrix(8, n, d8, b(3:6,2:4))
  if (status == rocblas_status_success .or. any(b /= -1.0d0)) then
     write(*,*) "FAILED! Get of 8 rows into b(3:6,2:4) returned ", status, " and changed ", count(b /= -1.0d0), " elements"
     call exit(1)
  end if
  call hipCheck(hipFree(d8))

  ! A section with a row stride cannot be described by a leading dimension.
  status = rocblas_set_matrix(m, n, h(1:2*m:2,1:n), d)
  if (status == rocblas_status_success) then
     write(*,*) "FAILED! Set from h(1:8:2,1:3) returned ", status
     call exit(1)
  end if
  b = -1.0d0
  status = rocblas_get_matrix(m, n, d, b(1:2*m:2,2:4))
  if (status == rocblas_status_success .or. any(b /= -1.0d0)) then
     write(*,*) "FAILED! Get into b(1:8:2,2:4) returned ", status, " and changed ", count(b /= -1.0d0), " elements"
     call exit(1)
  end if

  call hipCheck(hipFree(d))
  call hipCheck(hipFree(dbig))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

end program rocblas_set_get_matrix_section
