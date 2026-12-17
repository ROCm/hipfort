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
! HIP runtime stream identity, stream attributes, event record flags,
! capture mode exchange and managed memory attachment
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! hipStreamGetId must give two different ids to two streams. The
! synchronization policy set with hipStreamSetAttribute (hipSyncPolicyYield) must
! be read back by hipStreamGetAttribute and copied to the other stream by
! hipStreamCopyAttributes; the priority attribute must match
! hipStreamGetPriority. hipEventRecordWithFlags (hipEventRecordDefault) after a
! memset to 9 must give an event that completes with the memset.
! hipThreadExchangeStreamCaptureMode must return the default mode
! (hipStreamCaptureModeGlobal) when given hipStreamCaptureModeRelaxed, and give
! hipStreamCaptureModeRelaxed back on the second exchange.
! hipStreamAttachMemAsync attaches a managed buffer to a stream
! (hipMemAttachGlobal); the buffer written on that stream must hold 3.
!!!!!!!!!!!!!!
!
program hip_stream_event_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_int), parameter :: n = 256
  integer(c_int8_t), target :: hbuf(n)
  integer(c_int8_t), pointer :: mbuf(:) => null()
  integer(c_int64_t) :: id1 = -1, id2 = -1
  ! hipStreamAttrValue is a 64-byte union; every member used here is an int at offset 0.
  integer(c_int), target :: attr_val(16)
  integer(c_int) :: priority
  integer(kind(hipStreamCaptureModeGlobal)) :: mode
  type(c_ptr) :: s1 = c_null_ptr, s2 = c_null_ptr, dptr = c_null_ptr, mptr = c_null_ptr
  type(c_ptr) :: ev = c_null_ptr
  integer(c_size_t) :: nbytes
  integer(c_int) :: managed

  write(*,"(a)",advance="no") "-- Running test 'hip_stream_event_variants' (Fortran 2003 interfaces) - "

  nbytes = int(n, c_size_t)

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(s1))
  call hipCheck(hipStreamCreate(s2))

  ! Stream ids.
  call hipCheck(hipStreamGetId(s1, id1))
  call hipCheck(hipStreamGetId(s2, id2))
  if (id1 == id2) then
    write(*,*) "FAILED! hipStreamGetId gave the same id ", id1, " to two streams"
    call exit(1)
  end if

  ! Synchronization policy: set, read back, copy to the other stream.
  attr_val = 0
  attr_val(1) = hipSyncPolicyYield
  call hipCheck(hipStreamSetAttribute(s1, hipLaunchAttributeSynchronizationPolicy, c_loc(attr_val)))
  attr_val = 0
  call hipCheck(hipStreamGetAttribute(s1, hipLaunchAttributeSynchronizationPolicy, c_loc(attr_val)))
  if (attr_val(1) /= hipSyncPolicyYield) then
    write(*,*) "FAILED! hipStreamGetAttribute returned sync policy ", attr_val(1), " (expected ", &
               hipSyncPolicyYield, ")"
    call exit(1)
  end if
  call hipCheck(hipStreamCopyAttributes(s2, s1))
  attr_val = 0
  call hipCheck(hipStreamGetAttribute(s2, hipLaunchAttributeSynchronizationPolicy, c_loc(attr_val)))
  if (attr_val(1) /= hipSyncPolicyYield) then
    write(*,*) "FAILED! hipStreamCopyAttributes did not copy the sync policy: ", attr_val(1)
    call exit(1)
  end if

  ! Priority attribute against hipStreamGetPriority.
  priority = -12345
  call hipCheck(hipStreamGetPriority(s1, priority))
  attr_val = -12345
  call hipCheck(hipStreamGetAttribute(s1, hipLaunchAttributePriority, c_loc(attr_val)))
  if (attr_val(1) /= priority) then
    write(*,*) "FAILED! priority attribute ", attr_val(1), " differs from hipStreamGetPriority ", priority
    call exit(1)
  end if

  ! Event recorded with explicit default flags.
  call hipCheck(hipMalloc(dptr, nbytes))
  call hipCheck(hipEventCreate(ev))
  call hipCheck(hipMemsetAsync(dptr, 9, nbytes, s1))
  call hipCheck(hipEventRecordWithFlags(ev, s1, hipEventRecordDefault))
  call hipCheck(hipEventSynchronize(ev))
  if (hipEventQuery(ev) /= hipSuccess) then
    write(*,*) "FAILED! event recorded with hipEventRecordWithFlags is not complete after hipEventSynchronize"
    call exit(1)
  end if
  hbuf = 0
  call hipCheck(hipMemcpy(c_loc(hbuf(1)), dptr, nbytes, hipMemcpyDeviceToHost))
  if (any(hbuf /= 9_c_int8_t)) then
    write(*,*) "FAILED! buffer not filled with 9 when the event completed"
    call exit(1)
  end if

  ! Capture mode exchange: returns the previous mode of this thread.
  mode = hipStreamCaptureModeRelaxed
  call hipCheck(hipThreadExchangeStreamCaptureMode(mode))
  if (mode /= hipStreamCaptureModeGlobal) then
    write(*,*) "FAILED! first exchange returned mode ", mode, " (expected hipStreamCaptureModeGlobal)"
    call exit(1)
  end if
  call hipCheck(hipThreadExchangeStreamCaptureMode(mode))
  if (mode /= hipStreamCaptureModeRelaxed) then
    write(*,*) "FAILED! second exchange returned mode ", mode, " (expected hipStreamCaptureModeRelaxed)"
    call exit(1)
  end if

  ! Managed buffer attached to a stream, written on that stream, if the device
  ! has managed memory.
  call hipCheck(hipDeviceGetAttribute(managed, hipDeviceAttributeManagedMemory, 0))
  if (managed /= 0) then
     call hipCheck(hipMallocManaged(mptr, nbytes, hipMemAttachGlobal))
     call hipCheck(hipStreamAttachMemAsync(s2, mptr, 0_c_size_t, hipMemAttachGlobal))
     call hipCheck(hipMemsetAsync(mptr, 3, nbytes, s2))
     call hipCheck(hipStreamSynchronize(s2))
     call c_f_pointer(mptr, mbuf, [n])
     if (any(mbuf /= 3_c_int8_t)) then
       write(*,*) "FAILED! managed buffer attached with hipStreamAttachMemAsync does not hold 3"
       call exit(1)
     end if

     call hipCheck(hipFree(mptr))
  end if
  call hipCheck(hipEventDestroy(ev))
  call hipCheck(hipFree(dptr))
  call hipCheck(hipStreamDestroy(s2))
  call hipCheck(hipStreamDestroy(s1))

  write(*,*) "PASSED!"

end program hip_stream_event_variants
