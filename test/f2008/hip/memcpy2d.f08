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
! HIP runtime hipMemcpy2D (Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Copies the leading M x N block of three arrays with different leading
! dimensions, host (LDS) -> device (LDD) -> host (LDH), with the native-array
! hipMemcpy2D overload (pitch/width in ELEMENTS). Every pitch differs from the
! width and the two pitches of each copy differ, so a pitch taken as a width,
! or the destination and source pitches swapped, scatters the data. The rows
! past M of the destination must keep their sentinel.
!!!!!!!!!!!!!!
!
program memcpy2d
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_int), parameter :: M = 4, N = 3, LDS = 6, LDD = 5, LDH = 7
  real(c_double), target :: hsrc(LDS,N), hdst(LDH,N)
  real(c_double), pointer :: dDev(:,:)
  integer :: i, j

  write(*,"(a)",advance="no") "-- Running test 'hip memcpy2d' (Fortran 2008 interfaces) - "

  do j = 1, N
     do i = 1, LDS
        hsrc(i,j) = real((j-1)*LDS + i, c_double)
     end do
  end do
  hdst = -1.0d0

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipMalloc(dDev, int(LDD,c_size_t), int(N,c_size_t)))

  ! dpitch, spitch and width in elements, height in rows (columns here).
  call hipCheck(hipMemcpy2D(dDev, int(LDD,c_size_t), hsrc, int(LDS,c_size_t), int(M,c_size_t), &
                            int(N,c_size_t), hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy2D(hdst, int(LDH,c_size_t), dDev, int(LDD,c_size_t), int(M,c_size_t), &
                            int(N,c_size_t), hipMemcpyDeviceToHost))

  do j = 1, N
     do i = 1, LDH
        if (i <= M) then
           if (hdst(i,j) /= hsrc(i,j)) then
              write(*,*) "FAILED! hdst(", i, ",", j, ") = ", hdst(i,j), " expected ", hsrc(i,j)
              call exit(1)
           end if
        else if (hdst(i,j) /= -1.0d0) then
           write(*,*) "FAILED! hdst(", i, ",", j, ") = ", hdst(i,j), " past the copied rows (expected -1)"
           call exit(1)
        end if
     end do
  end do

  call hipCheck(hipFree(dDev))

  write(*,*) "PASSED!"

end program memcpy2d
