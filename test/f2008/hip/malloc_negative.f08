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
! HIP runtime hipMalloc/hipMallocManaged/hipHostMalloc with negative lengths
! (Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! A negative length must return hipErrorInvalidValue and leave the pointer
! unassociated, with one negative length and with two, whose product is
! positive, in the length, dims and dims8 forms.
!!!!!!!!!!!!!!
!
program malloc_negative
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  real(c_double), pointer :: q(:,:)
  real(c_double), target  :: dummy(2,2)

  write(*,"(a)",advance="no") "-- Running test 'hip malloc_negative' (Fortran 2008 interfaces) - "

  call hipCheck(hipSetDevice(0))

  q => dummy
  call expect_invalid("hipMalloc(q, -4, 4)", hipMalloc(q, -4, 4))
  q => dummy
  call expect_invalid("hipMalloc(q, -2, -3)", hipMalloc(q, -2, -3))
  q => dummy
  call expect_invalid("hipMalloc(q, -2_c_size_t, -3_c_size_t)", hipMalloc(q, -2_c_size_t, -3_c_size_t))
  q => dummy
  call expect_invalid("hipMalloc(q, dims=[-2,-3])", hipMalloc(q, dims=[-2,-3]))
  q => dummy
  call expect_invalid("hipMalloc(q, dims8=[-2,-3])", hipMalloc(q, dims8=[-2_c_int64_t,-3_c_int64_t]))
  q => dummy
  call expect_invalid("hipMallocManaged(q, -2, -3)", hipMallocManaged(q, -2, -3))
  q => dummy
  call expect_invalid("hipHostMalloc(q, -2, -3)", hipHostMalloc(q, -2, -3))
  q => dummy
  call expect_invalid("hipHostMalloc(q, dims=[-2,-3])", &
                      hipHostMalloc(q, dims=[-2,-3], flags=hipHostMallocDefault))

  write(*,*) "PASSED!"

contains

  subroutine expect_invalid(what, res)
    character(len=*), intent(in) :: what
    integer(c_int), intent(in) :: res
    if (res /= hipErrorInvalidValue) then
       write(*,*) "FAILED! ", what, " returned ", res, " instead of hipErrorInvalidValue"
       call exit(1)
    end if
    if (associated(q)) then
       write(*,*) "FAILED! ", what, " left the pointer associated"
       call exit(1)
    end if
  end subroutine expect_invalid

end program malloc_negative
