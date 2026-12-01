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
! HIP runtime allocation and pointer query variants (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Pinned host buffers come from hipMallocHost, hipMemAllocHost and
! hipHostAlloc(hipHostAllocPortable); hipHostGetFlags must report the portable
! flag of the last one. A device buffer comes from
! hipExtMallocWithFlags(hipDeviceMallocDefault). 64 integers travel from the
! first pinned buffer to the device buffer and on to the two others, and must
! arrive unchanged; the three are released with hipFreeHost.
! On a hipMalloc buffer of 256 bytes, hipMemPtrGetInfo must report at least 256
! bytes, hipMemGetAddressRange of an address 16 bytes inside must give the
! buffer start and at least 256 bytes, hipPointerGetAttribute and
! hipDrvPointerGetAttributes must report device memory on device 0, and
! hipPointerGetAttribute must report host memory for a pinned buffer.
! hipMemAllocPitch for 4 rows of 30 bytes must give a pitch of at least 30
! bytes, and the whole pitched buffer must be writable.
!!!!!!!!!!!!!!
!
program hip_host_memory_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer, parameter :: n = 64
  integer(c_size_t), parameter :: nbytes = n * 4
  integer(c_size_t), parameter :: wbytes = 30, rows = 4

  type(c_ptr) :: ph = c_null_ptr, pm = c_null_ptr, pa = c_null_ptr
  type(c_ptr) :: dx = c_null_ptr, dm = c_null_ptr, dpitch = c_null_ptr
  type(c_ptr) :: base = c_null_ptr, inner = c_null_ptr
  integer(c_int), pointer :: xh(:), xm(:), xa(:)
  integer(c_int8_t), allocatable, target :: hpitch(:)
  integer(c_int) :: flags
  integer(c_size_t) :: info_size, range_size, pitch
  integer(c_int), target :: mtype, ordinal, mtype2, ordinal2
  integer(c_int), target :: attrs(2)
  type(c_ptr) :: values(2)
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_host_memory_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  ! Pinned host buffers.
  call hipCheck(hipMallocHost(ph, nbytes))
  call hipCheck(hipMemAllocHost(pm, nbytes))
  call hipCheck(hipHostAlloc(pa, nbytes, hipHostAllocPortable))
  if (.not. c_associated(ph) .or. .not. c_associated(pm) .or. .not. c_associated(pa)) then
     write(*,*) "FAILED! a pinned host allocation returned a null pointer"
     call exit(1)
  end if
  flags = 0
  call hipCheck(hipHostGetFlags(flags, pa))
  if (iand(flags, hipHostAllocPortable) == 0) then
     write(*,*) "FAILED! hipHostGetFlags returned ", flags, " without hipHostAllocPortable"
     call exit(1)
  end if

  call c_f_pointer(ph, xh, [n])
  call c_f_pointer(pm, xm, [n])
  call c_f_pointer(pa, xa, [n])
  do i = 1, n
     xh(i) = 3 * i
  end do
  xm = 0
  xa = 0

  call hipCheck(hipExtMallocWithFlags(dx, nbytes, hipDeviceMallocDefault))
  call hipCheck(hipMemcpy(dx, ph, nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(pm, dx, nbytes, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(pa, dx, nbytes, hipMemcpyDeviceToHost))
  if (any(xm /= xh) .or. any(xa /= xh)) then
     write(*,*) "FAILED! data changed between the pinned buffers and the device"
     call exit(1)
  end if

  ! Pointer queries on a hipMalloc buffer.
  call hipCheck(hipMalloc(dm, nbytes))
  info_size = 0
  call hipCheck(hipMemPtrGetInfo(dm, info_size))
  if (info_size < nbytes) then
     write(*,*) "FAILED! hipMemPtrGetInfo reported ", info_size, " bytes"
     call exit(1)
  end if

  inner = transfer(transfer(dm, 0_c_intptr_t) + 16_c_intptr_t, c_null_ptr)
  range_size = 0
  call hipCheck(hipMemGetAddressRange(base, range_size, inner))
  if (.not. c_associated(base, dm) .or. range_size < nbytes) then
     write(*,*) "FAILED! hipMemGetAddressRange gave another base or ", range_size, " bytes"
     call exit(1)
  end if

  mtype = -1
  call hipCheck(hipPointerGetAttribute(c_loc(mtype), HIP_POINTER_ATTRIBUTE_MEMORY_TYPE, dm))
  if (mtype /= hipMemoryTypeDevice) then
     write(*,*) "FAILED! hipPointerGetAttribute: memory type ", mtype, " (expected device)"
     call exit(1)
  end if
  ordinal = -1
  call hipCheck(hipPointerGetAttribute(c_loc(ordinal), HIP_POINTER_ATTRIBUTE_DEVICE_ORDINAL, dm))
  if (ordinal /= 0) then
     write(*,*) "FAILED! hipPointerGetAttribute: device ordinal ", ordinal, " (expected 0)"
     call exit(1)
  end if
  mtype = -1
  call hipCheck(hipPointerGetAttribute(c_loc(mtype), HIP_POINTER_ATTRIBUTE_MEMORY_TYPE, ph))
  if (mtype /= hipMemoryTypeHost) then
     write(*,*) "FAILED! hipPointerGetAttribute: pinned memory type ", mtype, " (expected host)"
     call exit(1)
  end if

  attrs = [HIP_POINTER_ATTRIBUTE_MEMORY_TYPE, HIP_POINTER_ATTRIBUTE_DEVICE_ORDINAL]
  mtype2 = -1
  ordinal2 = -1
  values = [c_loc(mtype2), c_loc(ordinal2)]
  call hipCheck(hipDrvPointerGetAttributes(2, c_loc(attrs), values(1), dm))
  if (mtype2 /= hipMemoryTypeDevice .or. ordinal2 /= 0) then
     write(*,*) "FAILED! hipDrvPointerGetAttributes: type ", mtype2, " ordinal ", ordinal2
     call exit(1)
  end if

  ! Pitched allocation.
  pitch = 0
  call hipCheck(hipMemAllocPitch(dpitch, pitch, wbytes, rows, 4))
  if (pitch < wbytes) then
     write(*,*) "FAILED! hipMemAllocPitch returned pitch ", pitch
     call exit(1)
  end if
  allocate(hpitch(pitch * rows))
  call hipCheck(hipMemset(dpitch, 5, pitch * rows))
  hpitch = 0
  call hipCheck(hipMemcpy(c_loc(hpitch), dpitch, pitch * rows, hipMemcpyDeviceToHost))
  if (any(hpitch /= 5)) then
     write(*,*) "FAILED! the hipMemAllocPitch buffer did not take the memset"
     call exit(1)
  end if
  deallocate(hpitch)

  call hipCheck(hipFree(dpitch))
  call hipCheck(hipFree(dm))
  call hipCheck(hipFree(dx))
  call hipCheck(hipFreeHost(pa))
  call hipCheck(hipFreeHost(pm))
  call hipCheck(hipFreeHost(ph))

  write(*,*) "PASSED!"

end program hip_host_memory_variants
