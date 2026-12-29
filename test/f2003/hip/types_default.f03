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
! Default values of the HIP derived types (Fortran 2003 interfaces)
!
! A declared variable of a HIP derived type holds what `= {}` gives it in C:
! hipMemPoolProps has zero fields, a null pointer and zero reserved bytes, its
! hipMemLocation component takes the defaults of its own type, and dim3 keeps
! its components at 1. The structure constructor can then omit components.
! Runs on the host only.
!!!!!!!!!!!!!!
!
program types_default
  use iso_c_binding
  use hipfort_types

  implicit none

  type(hipMemPoolProps) :: props
  type(dim3) :: grid

  write(*,"(a)",advance="no") "-- Running test 'types_default' (Fortran 2003 interfaces) - "

  if (props%allocType /= 0 .or. props%handleTypes /= 0 .or. props%maxSize /= 0) &
     call fail("hipMemPoolProps scalar fields")
  if (props%location%type /= 0 .or. props%location%id /= 0) call fail("hipMemPoolProps%location")
  if (c_associated(props%win32SecurityAttributes)) call fail("hipMemPoolProps%win32SecurityAttributes")
  if (any(props%reserved /= c_null_char)) call fail("hipMemPoolProps%reserved")
  if (grid%x /= 1 .or. grid%y /= 1 .or. grid%z /= 1) call fail("dim3")

  grid = dim3(320)
  if (grid%x /= 320 .or. grid%y /= 1 .or. grid%z /= 1) call fail("dim3(320)")
  props = hipMemPoolProps(allocType=1)
  if (props%allocType /= 1 .or. any(props%reserved /= c_null_char)) call fail("hipMemPoolProps(allocType=1)")

  write(*,*) "PASSED!"

contains

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

end program types_default
