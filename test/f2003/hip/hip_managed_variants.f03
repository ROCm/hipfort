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
! HIP runtime managed memory, location-based forms (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! On a managed allocation, hipMemAdvise_v2 sets read-mostly and a preferred
! location of device 0, and hipMemRangeGetAttributes must read both back in one
! call. hipMemPrefetchAsync_v2 then migrates the range to device 0, where it is
! zeroed, and back to the host, where every element must read zero.
! Needs concurrent managed access, else exits 77 (reported as skipped).
!!!!!!!!!!!!!!
!
program hip_managed_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  ! Advice applies to whole CPU pages: use a page-aligned byte count.
  integer, parameter :: n = 4096
  integer(c_int), parameter :: cpu_device = -1   ! hipCpuDeviceId
  type(c_ptr) :: mptr = c_null_ptr, stream = c_null_ptr
  real(c_double), pointer :: p(:)
  integer(c_size_t) :: nbytes
  type(hipMemLocation) :: dev_loc, host_loc
  integer(c_int), target :: read_mostly, preferred
  integer(c_int), target :: attrs(2)
  integer(c_size_t), target :: sizes(2)
  type(c_ptr) :: values(2)
  integer(c_int) :: managed
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_managed_variants' (Fortran 2003 interfaces) - "

  nbytes = int(n, c_size_t) * 8
  call hipCheck(hipSetDevice(0))
  call hipCheck(hipDeviceGetAttribute(managed, hipDeviceAttributeConcurrentManagedAccess, 0))
  if (managed == 0) then
     write(*,*) "SKIPPED (concurrent managed access unsupported on this device)"
     stop 77
  end if

  dev_loc = hipMemLocation(hipMemLocationTypeDevice, 0)
  host_loc = hipMemLocation(hipMemLocationTypeHost, cpu_device)

  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMallocManaged(mptr, nbytes, hipMemAttachGlobal))
  call c_f_pointer(mptr, p, [n])
  do i = 1, n
     p(i) = real(i, c_double)
  end do

  call hipCheck(hipMemAdvise_v2(mptr, nbytes, hipMemAdviseSetReadMostly, dev_loc))
  call hipCheck(hipMemAdvise_v2(mptr, nbytes, hipMemAdviseSetPreferredLocation, dev_loc))

  read_mostly = -1
  preferred = -12345
  attrs = [hipMemRangeAttributeReadMostly, hipMemRangeAttributePreferredLocation]
  sizes = [4_c_size_t, 4_c_size_t]
  values = [c_loc(read_mostly), c_loc(preferred)]
  call hipCheck(hipMemRangeGetAttributes(values(1), c_loc(sizes), c_loc(attrs), 2_c_size_t, mptr, nbytes))
  if (read_mostly /= 1 .or. preferred /= 0) then
     write(*,*) "FAILED! hipMemRangeGetAttributes: read mostly ", read_mostly, " preferred location ", preferred
     call exit(1)
  end if

  ! Migrate the range to the device, overwrite it there, then pull it back.
  call hipCheck(hipMemPrefetchAsync_v2(mptr, nbytes, dev_loc, 0, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemsetAsync(mptr, 0, nbytes, stream))
  call hipCheck(hipMemPrefetchAsync_v2(mptr, nbytes, host_loc, 0, stream))
  call hipCheck(hipStreamSynchronize(stream))
  do i = 1, n
     if (p(i) /= 0.0d0) then
        write(*,*) "FAILED! p(", i, ") = ", p(i), " (expected 0)"
        call exit(1)
     end if
  end do

  call hipCheck(hipFree(mptr))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

end program hip_managed_variants
