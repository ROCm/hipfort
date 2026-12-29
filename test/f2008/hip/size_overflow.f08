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
! HIP runtime byte counts that do not fit a size_t (Fortran 2008 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! A length whose byte count overflows a c_size_t must return
! hipErrorInvalidValue before HIP is called: hipMalloc and hipHostMalloc leave
! the pointer unassociated, in the length and dims8 forms. A zero length gives
! an empty allocation, whatever the other lengths. hipMemcpy, hipMemcpyAsync,
! hipMemcpy2D and hipHostRegister reject a negative size or a byte count past
! a c_size_t, and copy nothing.
!!!!!!!!!!!!!!
!
program size_overflow
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_size_t), parameter :: big = 2_c_size_t**61
  real(c_double), pointer :: p(:), q(:,:), d(:), d2(:,:)
  real(c_double), target  :: dummy1(2), dummy(2,2), h(4), h2(4,2), back(4)
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip size_overflow' (Fortran 2008 interfaces) - "

  call hipCheck(hipSetDevice(0))

  ! Allocations whose byte count overflows.
  p => dummy1
  call expect_invalid("hipMalloc(p, 2**61)", hipMalloc(p, big))
  if (associated(p)) call fail("hipMalloc(p, 2**61) left the pointer associated")
  q => dummy
  call expect_invalid("hipMalloc(q, 2**40, 2**30)", hipMalloc(q, 2_c_size_t**40, 2_c_size_t**30))
  if (associated(q)) call fail("hipMalloc(q, 2**40, 2**30) left the pointer associated")
  q => dummy
  call expect_invalid("hipMalloc(q, dims8=[2**61, 2])", hipMalloc(q, dims8=[int(big, c_int64_t), 2_c_int64_t]))
  if (associated(q)) call fail("hipMalloc(q, dims8=[2**61, 2]) left the pointer associated")
  q => dummy
  call expect_invalid("hipHostMalloc(q, 2**61, 2)", hipHostMalloc(q, big, 2_c_size_t))
  if (associated(q)) call fail("hipHostMalloc(q, 2**61, 2) left the pointer associated")

  ! A zero length gives an empty allocation, whatever the other one.
  call hipCheck(hipMalloc(q, big, 0_c_size_t))
  if (size(q) /= 0) call fail("hipMalloc(q, 2**61, 0) is not empty")
  call hipCheck(hipFree(q))
  call hipCheck(hipMalloc(q, dims8=[0_c_int64_t, int(big, c_int64_t)]))
  if (size(q) /= 0) call fail("hipMalloc(q, dims8=[0, 2**61]) is not empty")
  call hipCheck(hipFree(q))

  ! Copies with a negative size or a byte count past a c_size_t copy nothing.
  h = [(real(i, c_double), i = 1, 4)]
  call hipCheck(hipMalloc(d, 4))
  call hipCheck(hipMemcpy(d, h, 4, hipMemcpyHostToDevice))
  back = -1.0d0
  call expect_invalid("hipMemcpy(d, back, -1)", hipMemcpy(d, back, -1, hipMemcpyHostToDevice))
  call expect_invalid("hipMemcpy(d, back, -1_c_size_t)", hipMemcpy(d, back, -1_c_size_t, hipMemcpyHostToDevice))
  call expect_invalid("hipMemcpy(d, back, huge)", hipMemcpy(d, back, huge(0_c_size_t), hipMemcpyHostToDevice))
  call expect_invalid("hipMemcpyAsync(d, back, -1)", &
                      hipMemcpyAsync(d, back, -1, hipMemcpyHostToDevice, c_null_ptr))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(back, d, 4, hipMemcpyDeviceToHost))
  if (any(back /= h)) call fail("a rejected hipMemcpy changed the device buffer")

  h2 = 1.0d0
  call hipCheck(hipMalloc(d2, 4, 2))
  call expect_invalid("hipMemcpy2D(width=-1)", hipMemcpy2D(d2, 4, h2, 4, -1, 2, hipMemcpyHostToDevice))
  call expect_invalid("hipMemcpy2D(dpitch=2**61)", &
                      hipMemcpy2D(d2, big, h2, 4_c_size_t, 4_c_size_t, 2_c_size_t, hipMemcpyHostToDevice))

  ! hipHostRegister with a negative length or a byte count past a c_size_t.
  call expect_invalid("hipHostRegister(h2, -4, 2)", hipHostRegister(h2, -4, 2, hipHostRegisterDefault))
  call expect_invalid("hipHostRegister(h2, 2**61, 4)", &
                      hipHostRegister(h2, big, 4_c_size_t, hipHostRegisterDefault))

  call hipCheck(hipFree(d))
  call hipCheck(hipFree(d2))

  write(*,*) "PASSED!"

contains

  subroutine expect_invalid(what, res)
    character(len=*), intent(in) :: what
    integer(c_int), intent(in) :: res
    if (res /= hipErrorInvalidValue) then
       write(*,*) "FAILED! ", what, " returned ", res, " instead of hipErrorInvalidValue"
       call exit(1)
    end if
  end subroutine expect_invalid

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

end program size_overflow
