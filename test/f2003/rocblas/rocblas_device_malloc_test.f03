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

! Checks the C entry points behind rocBLAS's rocblas_device_malloc helper, used
! by code that borrows device memory from a handle. The allocating entry point,
! rocblas_device_malloc_alloc, is variadic and has no Fortran binding, so every
! routine is called on a NULL rocblas_device_malloc_base, whose results rocBLAS
! defines: rocblas_device_malloc_success returns false, rocblas_device_malloc_ptr
! and rocblas_device_malloc_get return rocblas_status_invalid_pointer, and
! rocblas_device_malloc_free (a C++ delete) returns rocblas_status_success.
program rocblas_device_malloc_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  type(c_ptr) :: res
  integer(c_int) :: status

  write(*,"(a)",advance="no") "-- Running test 'rocblas_device_malloc_test' (Fortran 2003 interfaces) - "

  if (rocblas_device_malloc_success(c_null_ptr)) then
    write(*,*) "FAILED! rocblas_device_malloc_success(NULL) returned true"
    call exit(1)
  end if

  res = c_null_ptr
  status = rocblas_device_malloc_ptr(c_null_ptr, res)
  if (status /= rocblas_status_invalid_pointer) then
    write(*,*) "FAILED! rocblas_device_malloc_ptr(NULL) returned ", status
    call exit(1)
  end if

  status = rocblas_device_malloc_get(c_null_ptr, 0_c_size_t, res)
  if (status /= rocblas_status_invalid_pointer) then
    write(*,*) "FAILED! rocblas_device_malloc_get(NULL) returned ", status
    call exit(1)
  end if

  status = rocblas_device_malloc_free(c_null_ptr)
  if (status /= rocblas_status_success) then
    write(*,*) "FAILED! rocblas_device_malloc_free(NULL) returned ", status
    call exit(1)
  end if

  write(*,*) "PASSED!"

end program rocblas_device_malloc_test
