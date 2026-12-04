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

! Checks the rocBLAS device memory queries on a fresh handle: rocBLAS manages the device
! memory (rocblas_is_managing_device_memory true, rocblas_is_user_managing_device_memory
! false), rocblas_get_device_memory_size succeeds, and a size query opened by
! rocblas_start_device_memory_size_query is reported by rocblas_is_device_memory_size_query
! until rocblas_stop_device_memory_size_query closes it.
program rocblas_device_memory_query_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  type(c_ptr) :: handle = c_null_ptr
  integer(c_size_t), target :: mem_size, query_size

  write(*,"(a)",advance="no") "-- Running test 'rocblas_device_memory_query_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))

  if (.not. rocblas_is_managing_device_memory(handle)) then
    write(*,*) "FAILED! rocblas_is_managing_device_memory is false on a fresh handle"
    call exit(1)
  end if
  if (rocblas_is_user_managing_device_memory(handle)) then
    write(*,*) "FAILED! rocblas_is_user_managing_device_memory is true on a fresh handle"
    call exit(1)
  end if

  mem_size = 0
  call rocblasCheck(rocblas_get_device_memory_size(handle, c_loc(mem_size)))

  if (rocblas_is_device_memory_size_query(handle)) then
    write(*,*) "FAILED! a size query is reported before rocblas_start_device_memory_size_query"
    call exit(1)
  end if
  call rocblasCheck(rocblas_start_device_memory_size_query(handle))
  if (.not. rocblas_is_device_memory_size_query(handle)) then
    write(*,*) "FAILED! rocblas_is_device_memory_size_query is false inside a size query"
    call exit(1)
  end if
  query_size = 0
  call rocblasCheck(rocblas_stop_device_memory_size_query(handle, c_loc(query_size)))
  if (rocblas_is_device_memory_size_query(handle)) then
    write(*,*) "FAILED! rocblas_is_device_memory_size_query is true after the query was stopped"
    call exit(1)
  end if

  call rocblasCheck(rocblas_destroy_handle(handle))

  write(*,*) "PASSED!"

end program rocblas_device_memory_query_test
