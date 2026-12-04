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

! ROCTx calls that the main roctx test does not make.
!
! roctxGetThreadId must return 0 and a positive thread id. That id is passed
! to roctxProfilerPause and roctxProfilerResume, device 0 is named with
! roctxNameHipDevice and a new stream with roctxNameHipStream. An HSA agent
! handle is named with roctxNameHsaAgent: hipfort has no HSA binding, so the
! agent is a local hsa_agent_t (a 64-bit handle), as in the rocprofiler-sdk
! roctx test. With no profiling tool attached every one of these returns 0.
program roctx_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_roctx

  implicit none

  integer(c_int64_t), target :: tid = 0
  integer(c_int) :: ret
  integer(c_int) :: device_id = 0
  type(c_ptr) :: stream = c_null_ptr
  integer(c_int64_t), target :: agent = 0 ! hsa_agent_t: struct { uint64_t handle; }

  write(*,"(a)",advance="no") "-- Running test 'roctx_variants' (Fortran 2003 interfaces) - "

  ret = roctxGetThreadId(tid)
  if (ret /= 0 .or. tid <= 0) then
    write(*,*) "FAILED! roctxGetThreadId returned ", ret, " and thread id ", tid
    call exit(1)
  end if

  ret = roctxProfilerPause(tid)
  if (ret /= 0) then
    write(*,*) "FAILED! roctxProfilerPause returned ", ret
    call exit(1)
  end if

  ret = roctxProfilerResume(tid)
  if (ret /= 0) then
    write(*,*) "FAILED! roctxProfilerResume returned ", ret
    call exit(1)
  end if

  call hipCheck(hipSetDevice(device_id))
  ret = roctxNameHipDevice("device0"//c_null_char, device_id)
  if (ret /= 0) then
    write(*,*) "FAILED! roctxNameHipDevice returned ", ret
    call exit(1)
  end if

  call hipCheck(hipStreamCreate(stream))
  ret = roctxNameHipStream("stream0"//c_null_char, stream)
  if (ret /= 0) then
    write(*,*) "FAILED! roctxNameHipStream returned ", ret
    call exit(1)
  end if
  call hipCheck(hipStreamDestroy(stream))

  ret = roctxNameHsaAgent("agent0"//c_null_char, c_loc(agent))
  if (ret /= 0) then
    write(*,*) "FAILED! roctxNameHsaAgent returned ", ret
    call exit(1)
  end if

  write(*,*) "PASSED!"

end program roctx_variants
