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
! HIP runtime memory pool calls that the mem_pool test does not make
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! On device 0, whose current pool is its default pool at start:
! - hipDeviceGetMemPool and hipMemGetMemPool (pinned, device location 0) return
!   the pool that hipMemGetDefaultMemPool returns; hipDeviceSetMemPool and
!   hipMemSetMemPool accept it back.
! - hipMemPoolSetAttribute sets a release threshold of 1 MiB that
!   hipMemPoolGetAttribute reads back.
! - hipMemPoolSetAccess grants device 0 read/write access, which
!   hipMemPoolGetAccess reports.
! - hipMallocFromPoolAsync returns a buffer that round-trips a pattern; while it
!   is live the pool reports at least its size in use (hipMemPoolAttrUsedMemCurrent).
! - hipMemPoolTrimTo(0) succeeds once the buffer is freed, and the threshold is
!   set back to 0.
! Exits 77 (skipped) when the device reports no memory pool support.
!!!!!!!!!!!!!!
!
program hip_mem_pool_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_int), parameter :: n = 65536
  integer(c_int), target :: hbuf(n)
  integer(c_size_t) :: nbytes
  integer(c_int) :: pools_supported
  integer(c_int64_t), target :: threshold, value64
  integer(kind(hipMemAccessFlagsProtNone)) :: flags
  type(hipMemLocation) :: location
  type(hipMemAccessDesc) :: access
  type(c_ptr) :: default_pool = c_null_ptr, pool = c_null_ptr, pool2 = c_null_ptr
  type(c_ptr) :: stream = c_null_ptr, dptr = c_null_ptr
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_mem_pool_variants' (Fortran 2003 interfaces) - "

  nbytes = int(n, c_size_t) * 4
  call hipCheck(hipSetDevice(0))

  call hipCheck(hipDeviceGetAttribute(pools_supported, hipDeviceAttributeMemoryPoolsSupported, 0))
  if (pools_supported == 0) then
     write(*,*) "SKIPPED (no memory pool support)"
     stop 77
  end if

  location%type = hipMemLocationTypeDevice
  location%id = 0

  call hipCheck(hipMemGetDefaultMemPool(default_pool, location, hipMemAllocationTypePinned))
  if (.not. c_associated(default_pool)) then
     write(*,*) "FAILED! hipMemGetDefaultMemPool returned a null pool"
     call exit(1)
  end if
  call hipCheck(hipDeviceGetMemPool(pool, 0))
  if (.not. c_associated(pool, default_pool)) then
     write(*,*) "FAILED! hipDeviceGetMemPool does not return the default pool"
     call exit(1)
  end if
  call hipCheck(hipMemGetMemPool(pool2, location, hipMemAllocationTypePinned))
  if (.not. c_associated(pool2, default_pool)) then
     write(*,*) "FAILED! hipMemGetMemPool does not return the default pool"
     call exit(1)
  end if
  call hipCheck(hipDeviceSetMemPool(0, pool))
  call hipCheck(hipMemSetMemPool(location, hipMemAllocationTypePinned, pool))

  threshold = 1048576
  call hipCheck(hipMemPoolSetAttribute(pool, hipMemPoolAttrReleaseThreshold, c_loc(threshold)))
  value64 = -1
  call hipCheck(hipMemPoolGetAttribute(pool, hipMemPoolAttrReleaseThreshold, c_loc(value64)))
  if (value64 /= threshold) then
     write(*,*) "FAILED! release threshold reads ", value64, " (expected ", threshold, ")"
     call exit(1)
  end if

  access%location = location
  access%flags = hipMemAccessFlagsProtReadWrite
  call hipCheck(hipMemPoolSetAccess(pool, [access], 1_c_size_t))
  flags = -1
  call hipCheck(hipMemPoolGetAccess(flags, pool, location))
  if (flags /= hipMemAccessFlagsProtReadWrite) then
     write(*,*) "FAILED! hipMemPoolGetAccess reported ", flags, " after hipMemPoolSetAccess"
     call exit(1)
  end if

  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMallocFromPoolAsync(dptr, nbytes, pool, stream))
  if (.not. c_associated(dptr)) then
     write(*,*) "FAILED! hipMallocFromPoolAsync returned a null pointer"
     call exit(1)
  end if
  do i = 1, n
     hbuf(i) = i
  end do
  call hipCheck(hipMemcpyAsync(dptr, c_loc(hbuf(1)), nbytes, hipMemcpyHostToDevice, stream))
  call hipCheck(hipStreamSynchronize(stream))
  hbuf = 0
  call hipCheck(hipMemcpyAsync(c_loc(hbuf(1)), dptr, nbytes, hipMemcpyDeviceToHost, stream))
  call hipCheck(hipStreamSynchronize(stream))
  do i = 1, n
     if (hbuf(i) /= i) then
        write(*,*) "FAILED! hbuf(", i, ") = ", hbuf(i), " (expected ", i, ")"
        call exit(1)
     end if
  end do

  value64 = -1
  call hipCheck(hipMemPoolGetAttribute(pool, hipMemPoolAttrUsedMemCurrent, c_loc(value64)))
  if (value64 < int(nbytes, c_int64_t)) then
     write(*,*) "FAILED! the pool reports ", value64, " bytes in use with ", nbytes, " allocated"
     call exit(1)
  end if

  call hipCheck(hipFreeAsync(dptr, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipStreamDestroy(stream))

  call hipCheck(hipMemPoolTrimTo(pool, 0_c_size_t))
  threshold = 0
  call hipCheck(hipMemPoolSetAttribute(pool, hipMemPoolAttrReleaseThreshold, c_loc(threshold)))

  write(*,*) "PASSED!"

end program hip_mem_pool_variants
