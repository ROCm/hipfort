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
! HIP driver error strings (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Exercises hipDrvGetErrorName and hipDrvGetErrorString, which return the C
! string through their second argument. For hipSuccess and for
! hipErrorInvalidValue the string must be set and not empty, and the names must
! match the enumerator names.
!
! These routines have no CUDA runtime counterpart, so the test is ROCm only.
!!!!!!!!!!!!!!
!
program drv_error_strings
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  type(c_ptr) :: cstr
  character(len=256) :: name

  write(*,"(a)",advance="no") "-- Running test 'hip drv_error_strings' (Fortran 2003 interfaces) - "

  cstr = c_null_ptr
  call hipCheck(hipDrvGetErrorName(hipSuccess, cstr))
  name = c_string(cstr)
  if (trim(name) /= "hipSuccess") then
     write(*,*) "FAILED! hipDrvGetErrorName(hipSuccess) = '", trim(name), "'"
     call exit(1)
  end if

  cstr = c_null_ptr
  call hipCheck(hipDrvGetErrorName(hipErrorInvalidValue, cstr))
  name = c_string(cstr)
  if (trim(name) /= "hipErrorInvalidValue") then
     write(*,*) "FAILED! hipDrvGetErrorName(hipErrorInvalidValue) = '", trim(name), "'"
     call exit(1)
  end if

  cstr = c_null_ptr
  call hipCheck(hipDrvGetErrorString(hipSuccess, cstr))
  name = c_string(cstr)
  if (len_trim(name) == 0) then
     write(*,*) "FAILED! hipDrvGetErrorString(hipSuccess) is null or empty"
     call exit(1)
  end if

  cstr = c_null_ptr
  call hipCheck(hipDrvGetErrorString(hipErrorInvalidValue, cstr))
  name = c_string(cstr)
  if (len_trim(name) == 0) then
     write(*,*) "FAILED! hipDrvGetErrorString(hipErrorInvalidValue) is null or empty"
     call exit(1)
  end if

  write(*,*) "PASSED!"

contains

  ! Copy a null-terminated C string returned by reference into a Fortran string.
  function c_string(cptr) result(res)
    type(c_ptr), intent(in) :: cptr
    character(len=256) :: res
    character(kind=c_char), pointer :: chars(:)
    integer :: i

    res = " "
    if (.not. c_associated(cptr)) return
    call c_f_pointer(cptr, chars, [len(res)])
    do i = 1, len(res)
       if (chars(i) == c_null_char) exit
       res(i:i) = chars(i)
    end do
  end function c_string

end program drv_error_strings
