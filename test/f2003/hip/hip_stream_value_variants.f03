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
! HIP runtime stream memory operations
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Needs hipDeviceAttributeCanUseStreamWaitValue, else exits 77 (skipped).
! An 8-byte signal buffer comes from hipExtMallocWithFlags
! (hipMallocSignalMemory), the memory AMD GPUs wait on. On one stream:
! hipStreamWriteValue64 writes 7 and hipStreamWaitValue64 waits for 7
! (hipStreamWaitValueEq, full mask), which is already there, so the stream
! drains; the buffer must then hold 7. hipStreamWriteValue32 then writes 5 in
! the low word and hipStreamWaitValue32 waits for it: the buffer must hold 5.
! hipExtMallocWithFlags is ROCm only.
!!!!!!!!!!!!!!
!
program hip_stream_value_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_int) :: can_wait = 0
  integer(c_int64_t), target :: hval
  type(c_ptr) :: stream = c_null_ptr, sig = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hip_stream_value_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipDeviceGetAttribute(can_wait, hipDeviceAttributeCanUseStreamWaitValue, 0))
  if (can_wait == 0) then
    write(*,*) "SKIPPED (device cannot use stream wait value operations)"
    stop 77
  end if

  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipExtMallocWithFlags(sig, 8_c_size_t, hipMallocSignalMemory))

  call hipCheck(hipStreamWriteValue64(stream, sig, 7_c_int64_t, 0))
  call hipCheck(hipStreamWaitValue64(stream, sig, 7_c_int64_t, hipStreamWaitValueEq, -1_c_int64_t))
  call hipCheck(hipStreamSynchronize(stream))
  hval = 0
  call hipCheck(hipMemcpy(c_loc(hval), sig, 8_c_size_t, hipMemcpyDeviceToHost))
  if (hval /= 7_c_int64_t) then
    write(*,*) "FAILED! hipStreamWriteValue64 left ", hval, " (expected 7)"
    call exit(1)
  end if

  call hipCheck(hipStreamWriteValue32(stream, sig, 5_c_int32_t, 0))
  call hipCheck(hipStreamWaitValue32(stream, sig, 5_c_int32_t, hipStreamWaitValueEq, -1_c_int32_t))
  call hipCheck(hipStreamSynchronize(stream))
  hval = 0
  call hipCheck(hipMemcpy(c_loc(hval), sig, 8_c_size_t, hipMemcpyDeviceToHost))
  if (hval /= 5_c_int64_t) then
    write(*,*) "FAILED! hipStreamWriteValue32 left ", hval, " (expected 5)"
    call exit(1)
  end if

  call hipCheck(hipFree(sig))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

end program hip_stream_value_variants
