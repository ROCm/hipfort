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

module hipfort_hipfftxt_types
  use, intrinsic :: iso_c_binding
  implicit none

  type, bind(c) :: hipXtDesc
    integer(c_int) :: version = 0
    integer(c_int) :: nGPUs = 0
    integer(c_int) :: GPUs(64) = 0
    type(c_ptr) :: data(64) = c_null_ptr
    integer(c_size_t) :: size(64) = 0
    type(c_ptr) :: hipXtState = c_null_ptr
  end type hipXtDesc

  type, bind(c) :: hipLibXtDesc
    integer(c_int) :: version = 0
    type(c_ptr) :: descriptor = c_null_ptr
    integer(c_int) :: library = 0
    integer(c_int) :: subFormat = 0
    type(c_ptr) :: libDescriptor = c_null_ptr
  end type hipLibXtDesc

end module hipfort_hipfftxt_types
