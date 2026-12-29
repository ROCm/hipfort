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
! HIP runtime hipMalloc/hipHostMalloc(source=, mold=, dsource=) with lower
! bounds (Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! The source, mold and dsource forms cannot see the lower bounds of their
! array, so the pointer starts at 1 unless lbounds or lbounds8 is given. With
! lbounds=lbound(h), the copy of h(-2:3,0:4) has the bounds of h and the same
! elements.
!!!!!!!!!!!!!!
!
program malloc_source_lbounds
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  real(c_double), target  :: h(-2:3,0:4), back(-2:3,0:4)
  real(c_double), pointer :: d1(:,:), d2(:,:), d3(:,:), d4(:,:), p(:,:)
  integer(c_size_t), parameter :: nbytes = 30_c_size_t*8_c_size_t
  integer :: i, j

  write(*,"(a)",advance="no") "-- Running test 'hip malloc_source_lbounds' (Fortran 2008 interfaces) - "

  call hipCheck(hipSetDevice(0))

  do j = 0, 4
     do i = -2, 3
        h(i,j) = real(10*i + j, c_double)
     end do
  end do

  call hipCheck(hipMalloc(d1, source=h))
  call expect_bounds("hipMalloc(d, source=h)", d1, [1,1], [6,5])

  call hipCheck(hipMalloc(d2, source=h, lbounds=lbound(h)))
  call expect_bounds("hipMalloc(d, source=h, lbounds=lbound(h))", d2, [-2,0], [3,4])
  call expect_copy("hipMalloc(d, source=h, lbounds=lbound(h))", d2)

  call hipCheck(hipMalloc(d3, mold=h, lbounds8=int(lbound(h), c_int64_t)))
  call expect_bounds("hipMalloc(d, mold=h, lbounds8=lbound(h))", d3, [-2,0], [3,4])

  call hipCheck(hipMalloc(d4, dsource=d2, lbounds=lbound(d2)))
  call expect_bounds("hipMalloc(d, dsource=d2, lbounds=lbound(d2))", d4, [-2,0], [3,4])
  call expect_copy("hipMalloc(d, dsource=d2, lbounds=lbound(d2))", d4)

  call hipCheck(hipHostMalloc(p, source=h, lbounds=lbound(h), flags=hipHostMallocDefault))
  call expect_bounds("hipHostMalloc(p, source=h, lbounds=lbound(h))", p, [-2,0], [3,4])
  if (any(p /= h)) then
     write(*,*) "FAILED! hipHostMalloc(p, source=h, lbounds=lbound(h)) copied ", p
     call exit(1)
  end if

  call hipCheck(hipFree(d1))
  call hipCheck(hipFree(d2))
  call hipCheck(hipFree(d3))
  call hipCheck(hipFree(d4))
  call hipCheck(hipHostFree(p))

  write(*,*) "PASSED!"

contains

  subroutine expect_bounds(what, a, lb, ub)
    character(len=*), intent(in) :: what
    real(c_double), pointer, intent(in) :: a(:,:)
    integer, intent(in) :: lb(2), ub(2)
    if (any(lbound(a) /= lb) .or. any(ubound(a) /= ub)) then
       write(*,*) "FAILED! ", what, " gave bounds ", lbound(a), ubound(a), " expected ", lb, ub
       call exit(1)
    end if
  end subroutine expect_bounds

  subroutine expect_copy(what, a)
    character(len=*), intent(in) :: what
    real(c_double), pointer, intent(in) :: a(:,:)
    back = 0.0d0
    call hipCheck(hipMemcpy(c_loc(back), c_loc(a), nbytes, hipMemcpyDeviceToHost))
    if (any(back /= h)) then
       write(*,*) "FAILED! ", what, " copied ", back
       call exit(1)
    end if
  end subroutine expect_copy

end program malloc_source_lbounds
