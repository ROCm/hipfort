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
! HIP runtime virtual memory queries (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Maps a physical allocation on device 0 into a reserved range and grants the
! device read/write access, as virtual_memory does. Then:
!   - hipMemGetAccess must report read/write access for device 0;
!   - hipMemRetainAllocationHandle must give back a handle from the mapped
!     address, whose properties (hipMemGetAllocationPropertiesFromHandle) are
!     a pinned allocation on device 0. The retained handle is released too.
! Finally the range is written and read through the device.
!!!!!!!!!!!!!!
!
program hip_vmm_query_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_int), parameter :: n = 1024

  type(hipMemAllocationProp) :: prop, qprop
  type(hipMemAccessDesc)     :: desc
  type(hipMemLocation)       :: loc
  type(c_ptr)                :: vptr = c_null_ptr
  type(c_ptr)                :: handle = c_null_ptr, rhandle = c_null_ptr
  integer(c_size_t), target  :: granularity
  integer(c_size_t)          :: nbytes, padded
  integer(c_int64_t)         :: flags
  real(c_double), target     :: hx(n), hy(n)
  integer                    :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_vmm_query_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  prop%type = hipMemAllocationTypePinned
  prop%requestedHandleType = 0
  prop%location%type = hipMemLocationTypeDevice
  prop%location%id = 0
  prop%win32HandleMetaData = c_null_ptr
  prop%allocFlags = 0

  granularity = 0
  call hipCheck(hipMemGetAllocationGranularity(granularity, prop, hipMemAllocationGranularityMinimum))
  nbytes = int(n, c_size_t) * 8
  padded = ((nbytes + granularity - 1) / granularity) * granularity

  call hipCheck(hipMemAddressReserve(vptr, padded, 0_c_size_t, c_null_ptr, 0_c_int64_t))
  call hipCheck(hipMemCreate(handle, padded, prop, 0_c_int64_t))
  call hipCheck(hipMemMap(vptr, padded, 0_c_size_t, handle, 0_c_int64_t))
  desc%location%type = hipMemLocationTypeDevice
  desc%location%id = 0
  desc%flags = hipMemAccessFlagsProtReadWrite
  call hipCheck(hipMemSetAccess(vptr, padded, [desc], 1_c_size_t))

  ! The access just granted
  loc%type = hipMemLocationTypeDevice
  loc%id = 0
  flags = -1
  call hipCheck(hipMemGetAccess(flags, loc, vptr))
  if (flags /= int(hipMemAccessFlagsProtReadWrite, c_int64_t)) then
     write(*,*) "FAILED! hipMemGetAccess returned ", flags, " expected ", hipMemAccessFlagsProtReadWrite
     call exit(1)
  end if

  ! The allocation behind the address, and its properties
  call hipCheck(hipMemRetainAllocationHandle(rhandle, vptr))
  if (.not. c_associated(rhandle)) then
     write(*,*) "FAILED! hipMemRetainAllocationHandle returned a null handle"
     call exit(1)
  end if
  qprop%type = -1
  qprop%location%type = -1
  qprop%location%id = -1
  call hipCheck(hipMemGetAllocationPropertiesFromHandle(qprop, rhandle))
  if (qprop%type /= hipMemAllocationTypePinned .or. qprop%location%type /= hipMemLocationTypeDevice &
      .or. qprop%location%id /= 0) then
     write(*,*) "FAILED! hipMemGetAllocationPropertiesFromHandle: type ", qprop%type, " location ", &
                qprop%location%type, qprop%location%id
     call exit(1)
  end if
  call hipCheck(hipMemRelease(rhandle))

  ! The mapping still works
  do i = 1, n
     hx(i) = real(i, c_double)
     hy(i) = 0.0_c_double
  end do
  call hipCheck(hipMemcpy(vptr, c_loc(hx(1)), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(c_loc(hy(1)), vptr, nbytes, hipMemcpyDeviceToHost))
  if (any(hy /= hx)) then
     write(*,*) "FAILED! the mapped range did not keep the copied values"
     call exit(1)
  end if

  call hipCheck(hipMemUnmap(vptr, padded))
  call hipCheck(hipMemRelease(handle))
  call hipCheck(hipMemAddressFree(vptr, padded))

  write(*,*) "PASSED!"

end program hip_vmm_query_variants
