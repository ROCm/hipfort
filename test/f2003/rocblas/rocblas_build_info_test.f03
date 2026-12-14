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

! Checks the rocBLAS build information routines: rocblas_initialize runs,
! rocblas_get_commit_hash_string_size returns a positive size and
! rocblas_get_commit_hash_string fills a buffer of that size with a null terminated string,
! and rocblas_status_to_string(rocblas_status_success) is "rocblas_status_success".
program rocblas_build_info_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  character(len=*), parameter :: expected = "rocblas_status_success"
  integer(c_size_t), target :: hash_size
  character(kind=c_char), allocatable, target :: hash(:)
  character(kind=c_char), pointer :: str(:)
  type(c_ptr) :: cstr
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rocblas_build_info_test' (Fortran 2003 interfaces) - "

  call rocblas_initialize()

  hash_size = 0
  call rocblasCheck(rocblas_get_commit_hash_string_size(c_loc(hash_size)))
  if (hash_size < 1) then
    write(*,*) "FAILED! rocblas_get_commit_hash_string_size returned ", hash_size
    call exit(1)
  end if
  allocate(hash(hash_size))
  hash = 'x'
  call rocblasCheck(rocblas_get_commit_hash_string(c_loc(hash(1)), hash_size))
  if (all(hash /= c_null_char)) then
    write(*,*) "FAILED! the commit hash string is not null terminated"
    call exit(1)
  end if
  deallocate(hash)

  cstr = rocblas_status_to_string(rocblas_status_success)
  if (.not. c_associated(cstr)) then
    write(*,*) "FAILED! rocblas_status_to_string returned a null pointer"
    call exit(1)
  end if
  call c_f_pointer(cstr, str, [len(expected) + 1])
  do i = 1, len(expected)
    if (str(i) /= expected(i:i)) then
      write(*,*) "FAILED! rocblas_status_to_string(rocblas_status_success) differs at character ", i
      call exit(1)
    end if
  end do
  if (str(len(expected) + 1) /= c_null_char) then
    write(*,*) "FAILED! rocblas_status_to_string(rocblas_status_success) is longer than expected"
    call exit(1)
  end if

  write(*,*) "PASSED!"

end program rocblas_build_info_test
