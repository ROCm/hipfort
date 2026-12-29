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
! HIP runtime device, context and limit queries that no other test makes
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! On device 0:
! - hipExtGetLastError reports hipSuccess before anything failed, hipInit(0)
!   succeeds and hipSetValidDevices([0]) is accepted.
! - hipDeviceGet(0) returns device 0, hipDeviceGetName a non-empty name,
!   hipDeviceComputeCapability a positive major version, hipDeviceGetUuid and
!   hipGetDeviceFlags succeed.
! - hipDeviceGetPCIBusId gives a bus id that hipDeviceGetByPCIBusId maps back to
!   device 0.
! - hipDeviceSetLimit(hipLimitStackSize) with the current stack size keeps at
!   least that size, and hipDeviceGetTexture1DLinearMaxWidth for a 32-bit float
!   channel is maxTexture1DLinear / 4.
! - hipDevicePrimaryCtxRetain returns the context hipCtxGetCurrent reports;
!   hipCtxSetCurrent and hipCtxPushCurrent accept it and hipCtxPopCurrent
!   returns it. hipDevicePrimaryCtxGetState reports flags 0 and an active state
!   of 0 or 1, hipDevicePrimaryCtxRelease and hipDevicePrimaryCtxReset succeed.
! - hipCtxGetApiVersion, hipCtxGetCacheConfig, hipCtxSetCacheConfig,
!   hipCtxGetSharedMemConfig, hipCtxSetSharedMemConfig, hipCtxGetFlags,
!   hipCtxSynchronize, hipDevicePrimaryCtxSetFlags, hipProfilerStart and
!   hipProfilerStop may return hipErrorNotSupported (or, for SetFlags,
!   hipErrorContextAlreadyInUse) in HIP; any other error fails. A getter that
!   succeeds must have overwritten its -1 sentinel with a legal value.
! - The graph memory pool uses no memory (hipDeviceGetGraphMemAttribute), its
!   high-water mark resets to 0 (hipDeviceSetGraphMemAttribute) and
!   hipDeviceGraphMemTrim succeeds.
! - hipApiName returns a non-null string.
! The context, hipApiName and hipExtGetLastError bindings are ROCm only.
!!!!!!!!!!!!!!
!
program hip_device_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_int) :: dev, major, minor, flags, active, api_version, ctx_flags
  integer(c_int), target :: valid(1)
  integer(kind(hipFuncCachePreferNone)) :: cache_config
  integer(kind(hipSharedMemBankSizeDefault)) :: shmem_config
  integer(c_size_t) :: stack, stack2, max_width
  integer(c_int64_t), target :: used_current, used_high, zero64
  character(kind=c_char), target :: name(256), bus_id(64)
  type(hipUUID) :: uuid
  type(hipChannelFormatDesc) :: desc
  type(hipDeviceProp_t) :: prop
  type(c_ptr) :: pctx = c_null_ptr, cur = c_null_ptr, popped = c_null_ptr, api_name = c_null_ptr
  integer(c_int) :: stat

  write(*,"(a)",advance="no") "-- Running test 'hip_device_variants' (Fortran 2003 interfaces) - "

  stat = hipExtGetLastError()
  if (stat /= hipSuccess) then
     write(*,*) "FAILED! hipExtGetLastError returned ", stat, " before any error"
     call exit(1)
  end if

  call hipCheck(hipInit(0))
  call hipCheck(hipSetDevice(0))
  valid(1) = 0
  call hipCheck(hipSetValidDevices(c_loc(valid), 1))

  ! Device identity.
  dev = -1
  call hipCheck(hipDeviceGet(dev, 0))
  if (dev /= 0) then
     write(*,*) "FAILED! hipDeviceGet(0) returned device ", dev
     call exit(1)
  end if

  name = c_null_char
  call hipCheck(hipDeviceGetName(c_loc(name), 256, 0))
  if (name(1) == c_null_char) then
     write(*,*) "FAILED! hipDeviceGetName returned an empty name"
     call exit(1)
  end if

  major = -1
  minor = -1
  call hipCheck(hipDeviceComputeCapability(major, minor, 0))
  if (major <= 0 .or. minor < 0) then
     write(*,*) "FAILED! hipDeviceComputeCapability returned ", major, minor
     call exit(1)
  end if

  call hipCheck(hipDeviceGetUuid(uuid, 0))
  call hipCheck(hipGetDeviceFlags(flags))

  bus_id = c_null_char
  call hipCheck(hipDeviceGetPCIBusId(c_loc(bus_id), 64, 0))
  if (bus_id(1) == c_null_char) then
     write(*,*) "FAILED! hipDeviceGetPCIBusId returned an empty bus id"
     call exit(1)
  end if
  dev = -1
  call hipCheck(hipDeviceGetByPCIBusId(dev, c_loc(bus_id)))
  if (dev /= 0) then
     write(*,*) "FAILED! hipDeviceGetByPCIBusId mapped the bus id of device 0 to ", dev
     call exit(1)
  end if

  ! Limits.
  call hipCheck(hipDeviceGetLimit(stack, hipLimitStackSize))
  call hipCheck(hipDeviceSetLimit(hipLimitStackSize, stack))
  call hipCheck(hipDeviceGetLimit(stack2, hipLimitStackSize))
  if (stack2 < stack) then
     write(*,*) "FAILED! hipDeviceSetLimit lowered the stack size from ", stack, " to ", stack2
     call exit(1)
  end if

  call hipCheck(hipGetDeviceProperties(prop, 0))
  desc%x = 32
  desc%y = 0
  desc%z = 0
  desc%w = 0
  desc%f = hipChannelFormatKindFloat
  call hipCheck(hipDeviceGetTexture1DLinearMaxWidth(max_width, desc, 0))
  if (max_width /= int(prop%maxTexture1DLinear, c_size_t) / 4) then
     write(*,*) "FAILED! hipDeviceGetTexture1DLinearMaxWidth returned ", max_width, &
                " expected ", int(prop%maxTexture1DLinear, c_size_t) / 4
     call exit(1)
  end if

  ! Primary context and context stack.
  call hipCheck(hipDevicePrimaryCtxRetain(pctx, 0))
  call hipCheck(hipCtxGetCurrent(cur))
  if (.not. c_associated(pctx) .or. .not. c_associated(cur, pctx)) then
     write(*,*) "FAILED! hipCtxGetCurrent does not return the primary context of device 0"
     call exit(1)
  end if
  call hipCheck(hipCtxSetCurrent(pctx))
  call hipCheck(hipCtxPushCurrent(pctx))
  call hipCheck(hipCtxPopCurrent(popped))
  if (.not. c_associated(popped, pctx)) then
     write(*,*) "FAILED! hipCtxPopCurrent did not return the pushed context"
     call exit(1)
  end if

  flags = -1
  active = -1
  call hipCheck(hipDevicePrimaryCtxGetState(0, flags, active))
  if (flags /= 0 .or. (active /= 0 .and. active /= 1)) then
     write(*,*) "FAILED! hipDevicePrimaryCtxGetState returned flags ", flags, " active ", active
     call exit(1)
  end if

  ! Deprecated context calls, not supported by HIP.
  ! The getters are primed with -1: when one succeeds it must have written a
  ! legal value through its by-reference output.
  api_version = -1
  stat = hipCtxGetApiVersion(pctx, api_version)
  call ok_or(stat, hipErrorNotSupported, "hipCtxGetApiVersion")
  if (stat == hipSuccess .and. api_version <= 0) then
     write(*,*) "FAILED! hipCtxGetApiVersion succeeded with version ", api_version
     call exit(1)
  end if
  cache_config = -1
  stat = hipCtxGetCacheConfig(cache_config)
  call ok_or(stat, hipErrorNotSupported, "hipCtxGetCacheConfig")
  if (stat == hipSuccess .and. cache_config /= hipFuncCachePreferNone .and. &
      cache_config /= hipFuncCachePreferShared .and. cache_config /= hipFuncCachePreferL1 .and. &
      cache_config /= hipFuncCachePreferEqual) then
     write(*,*) "FAILED! hipCtxGetCacheConfig succeeded with ", cache_config, ", not a hipFuncCache_t"
     call exit(1)
  end if
  call ok_or(hipCtxSetCacheConfig(hipFuncCachePreferNone), hipErrorNotSupported, "hipCtxSetCacheConfig")
  shmem_config = -1
  stat = hipCtxGetSharedMemConfig(shmem_config)
  call ok_or(stat, hipErrorNotSupported, "hipCtxGetSharedMemConfig")
  if (stat == hipSuccess .and. shmem_config /= hipSharedMemBankSizeDefault .and. &
      shmem_config /= hipSharedMemBankSizeFourByte .and. shmem_config /= hipSharedMemBankSizeEightByte) then
     write(*,*) "FAILED! hipCtxGetSharedMemConfig succeeded with ", shmem_config, ", not a hipSharedMemConfig"
     call exit(1)
  end if
  call ok_or(hipCtxSetSharedMemConfig(hipSharedMemBankSizeFourByte), hipErrorNotSupported, &
             "hipCtxSetSharedMemConfig")
  ctx_flags = -1
  stat = hipCtxGetFlags(ctx_flags)
  call ok_or(stat, hipErrorNotSupported, "hipCtxGetFlags")
  if (stat == hipSuccess .and. ctx_flags < 0) then
     write(*,*) "FAILED! hipCtxGetFlags succeeded without writing the flags (", ctx_flags, ")"
     call exit(1)
  end if
  call ok_or(hipCtxSynchronize(), hipErrorNotSupported, "hipCtxSynchronize")
  call ok_or(hipDevicePrimaryCtxSetFlags(0, 0), hipErrorContextAlreadyInUse, "hipDevicePrimaryCtxSetFlags")
  call ok_or(hipProfilerStart(), hipErrorNotSupported, "hipProfilerStart")
  call ok_or(hipProfilerStop(), hipErrorNotSupported, "hipProfilerStop")

  ! The graph memory pool of device 0 is unused.
  used_current = -1
  call hipCheck(hipDeviceGetGraphMemAttribute(0, hipGraphMemAttrUsedMemCurrent, c_loc(used_current)))
  if (used_current /= 0) then
     write(*,*) "FAILED! the graph memory pool uses ", used_current, " bytes (expected 0)"
     call exit(1)
  end if
  zero64 = 0
  call hipCheck(hipDeviceSetGraphMemAttribute(0, hipGraphMemAttrUsedMemHigh, c_loc(zero64)))
  used_high = -1
  call hipCheck(hipDeviceGetGraphMemAttribute(0, hipGraphMemAttrUsedMemHigh, c_loc(used_high)))
  if (used_high /= 0) then
     write(*,*) "FAILED! the graph memory high-water mark is ", used_high, " after a reset"
     call exit(1)
  end if
  call hipCheck(hipDeviceGraphMemTrim(0))

  api_name = hipApiName(1_c_int32_t)
  if (.not. c_associated(api_name)) then
     write(*,*) "FAILED! hipApiName returned a null string"
     call exit(1)
  end if

  call hipCheck(hipDevicePrimaryCtxRelease(0))
  call hipCheck(hipDevicePrimaryCtxReset(0))

  ! The device must still work.
  call hipCheck(hipDeviceSynchronize())

  write(*,*) "PASSED!"

contains

  ! hipSuccess, or the one error HIP documents for this call.
  subroutine ok_or(stat, allowed, label)
    integer(c_int), intent(in) :: stat, allowed
    character(len=*), intent(in) :: label
    if (stat /= hipSuccess .and. stat /= allowed) then
       write(*,*) "FAILED! ", label, " returned ", stat
       call exit(1)
    end if
  end subroutine

end program hip_device_variants
