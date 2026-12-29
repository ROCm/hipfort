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
! HIP runtime hipMalloc(mold=) with more than 2**32 elements
! (Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! The pointer from hipMalloc(d, mold=a) must have the extent of a when it
! passes 2**31 - 1. a has 2**32 + 16 one-byte elements and only gives the
! shape, so it points at a single host byte that hipMalloc never reads. The
! device allocation takes 4 GiB, and the test is skipped (exit 77) when the
! device cannot allocate it.
!!!!!!!!!!!!!!
!
program malloc_mold_large
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_int64_t), parameter :: n = 2_c_int64_t**32 + 16
  logical(c_bool), target  :: x
  logical(c_bool), pointer :: a(:), d(:)
  integer(c_int) :: res

  write(*,"(a)",advance="no") "-- Running test 'hip malloc_mold_large' (Fortran 2008 interfaces) - "

  call hipCheck(hipSetDevice(0))

  call c_f_pointer(c_loc(x), a, [n])
  res = hipMalloc(d, mold=a)
  if (res /= hipSuccess) then
     res = hipGetLastError()
     write(*,*) "SKIPPED! the device cannot allocate 4 GiB"
     call exit(77)
  end if
  if (size(d, kind=c_int64_t) /= n .or. ubound(d, 1, kind=c_int64_t) /= n) then
     write(*,*) "FAILED! hipMalloc(d, mold=a) gave ", size(d, kind=c_int64_t), " elements, expected ", n
     call exit(1)
  end if
  call hipCheck(hipFree(d))

  write(*,*) "PASSED!"

end program malloc_mold_large
