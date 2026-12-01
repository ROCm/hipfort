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
! HIP runtime per-thread default stream (_spt) entry points
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! A non-blocking stream is created with the greatest priority:
! hipStreamGetFlags_spt must return hipStreamNonBlocking and
! hipStreamGetPriority_spt a value inside hipDeviceGetStreamPriorityRange.
! A memset to 7 on that stream is followed by hipEventRecord_spt; a second
! stream waits on the event (hipStreamWaitEvent_spt), then queues
! hipStreamAddCallback_spt and hipLaunchHostFunc_spt, which must both have run
! after hipStreamSynchronize_spt (counter == 2). hipStreamQuery_spt on the first
! stream must then return hipSuccess and the buffer must hold 7.
! hipStreamIsCapturing_spt must report hipStreamCaptureStatusNone, then
! hipStreamCaptureStatusActive between hipStreamBeginCapture_spt and
! hipStreamEndCapture_spt; the captured memset to 5, replayed with
! hipGraphLaunch_spt, must leave 5 in the buffer.
!!!!!!!!!!!!!!
!
program hip_stream_spt_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  interface
    subroutine spt_stream_cb(stream, status, userData) bind(c)
      use iso_c_binding
      use hipfort_enums
      implicit none
      type(c_ptr),               value :: stream
      integer(kind(hipSuccess)), value :: status
      type(c_ptr),               value :: userData
    end subroutine
    subroutine spt_host_fn(userData) bind(c)
      use iso_c_binding
      implicit none
      type(c_ptr), value :: userData
    end subroutine
  end interface

  integer(c_int), parameter :: n = 256
  integer(c_int8_t), target :: hbuf(n)
  integer(c_int), target :: counter = 0
  integer(c_int) :: flags, priority, least, greatest
  integer(kind(hipStreamCaptureStatusNone)) :: capture_status
  type(c_ptr) :: s1 = c_null_ptr, s2 = c_null_ptr, dptr = c_null_ptr, ev = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, errnode = c_null_ptr
  integer(c_size_t) :: nbytes

  write(*,"(a)",advance="no") "-- Running test 'hip_stream_spt_variants' (Fortran 2003 interfaces) - "

  nbytes = int(n, c_size_t)

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipMalloc(dptr, nbytes))
  call hipCheck(hipDeviceGetStreamPriorityRange(least, greatest))
  call hipCheck(hipStreamCreateWithPriority(s1, hipStreamNonBlocking, greatest))
  call hipCheck(hipStreamCreate(s2))
  call hipCheck(hipEventCreate(ev))

  flags = -1
  call hipCheck(hipStreamGetFlags_spt(s1, flags))
  if (flags /= hipStreamNonBlocking) then
    write(*,*) "FAILED! hipStreamGetFlags_spt returned ", flags, " (expected ", hipStreamNonBlocking, ")"
    call exit(1)
  end if

  ! The numerically greatest priority value is the lowest priority.
  priority = huge(0_c_int)
  call hipCheck(hipStreamGetPriority_spt(s1, priority))
  if (priority < min(least, greatest) .or. priority > max(least, greatest)) then
    write(*,*) "FAILED! hipStreamGetPriority_spt returned ", priority, " outside [", greatest, ",", least, "]"
    call exit(1)
  end if

  ! Event ordering across streams, then the two kinds of host callbacks.
  call hipCheck(hipMemsetAsync(dptr, 7, nbytes, s1))
  call hipCheck(hipEventRecord_spt(ev, s1))
  call hipCheck(hipStreamWaitEvent_spt(s2, ev, 0))
  call hipCheck(hipStreamAddCallback_spt(s2, c_funloc(spt_stream_cb), c_loc(counter), 0_c_int))
  call hipCheck(hipLaunchHostFunc_spt(s2, c_funloc(spt_host_fn), c_loc(counter)))
  call hipCheck(hipStreamSynchronize_spt(s2))
  call hipCheck(hipStreamSynchronize_spt(s1))
  if (counter /= 2) then
    write(*,*) "FAILED! callback counter = ", counter, " (expected 2)"
    call exit(1)
  end if
  if (hipStreamQuery_spt(s1) /= hipSuccess) then
    write(*,*) "FAILED! hipStreamQuery_spt did not return hipSuccess on an idle stream"
    call exit(1)
  end if
  hbuf = 0
  call hipCheck(hipMemcpy(c_loc(hbuf(1)), dptr, nbytes, hipMemcpyDeviceToHost))
  if (any(hbuf /= 7_c_int8_t)) then
    write(*,*) "FAILED! buffer not filled with 7"
    call exit(1)
  end if

  ! Capture a memset into a graph and replay it.
  capture_status = hipStreamCaptureStatusActive
  call hipCheck(hipStreamIsCapturing_spt(s1, capture_status))
  if (capture_status /= hipStreamCaptureStatusNone) then
    write(*,*) "FAILED! stream reported capturing before hipStreamBeginCapture_spt"
    call exit(1)
  end if
  call hipCheck(hipStreamBeginCapture_spt(s1, hipStreamCaptureModeGlobal))
  call hipCheck(hipStreamIsCapturing_spt(s1, capture_status))
  if (capture_status /= hipStreamCaptureStatusActive) then
    write(*,*) "FAILED! hipStreamIsCapturing_spt returned ", capture_status, " during capture"
    call exit(1)
  end if
  call hipCheck(hipMemsetAsync(dptr, 5, nbytes, s1))
  call hipCheck(hipStreamEndCapture_spt(s1, graph))
  if (.not. c_associated(graph)) then
    write(*,*) "FAILED! hipStreamEndCapture_spt returned a null graph"
    call exit(1)
  end if
  call hipCheck(hipGraphInstantiate(gexec, graph, errnode, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch_spt(gexec, s1))
  call hipCheck(hipStreamSynchronize_spt(s1))
  hbuf = 0
  call hipCheck(hipMemcpy(c_loc(hbuf(1)), dptr, nbytes, hipMemcpyDeviceToHost))
  if (any(hbuf /= 5_c_int8_t)) then
    write(*,*) "FAILED! graph replay did not fill the buffer with 5"
    call exit(1)
  end if

  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))
  call hipCheck(hipEventDestroy(ev))
  call hipCheck(hipStreamDestroy(s2))
  call hipCheck(hipStreamDestroy(s1))
  call hipCheck(hipFree(dptr))

  write(*,*) "PASSED!"

end program hip_stream_spt_variants

! hipStreamCallback_t: void (*)(hipStream_t stream, hipError_t status, void* userData)
subroutine spt_stream_cb(stream, status, userData) bind(c)
  use iso_c_binding
  use hipfort_enums
  implicit none
  type(c_ptr),               value :: stream
  integer(kind(hipSuccess)), value :: status
  type(c_ptr),               value :: userData
  integer(c_int), pointer :: counter
  call c_f_pointer(userData, counter)
  counter = counter + 1
end subroutine spt_stream_cb

! hipHostFn_t: void (*)(void* userData)
subroutine spt_host_fn(userData) bind(c)
  use iso_c_binding
  implicit none
  type(c_ptr), value :: userData
  integer(c_int), pointer :: counter
  call c_f_pointer(userData, counter)
  counter = counter + 1
end subroutine spt_host_fn
