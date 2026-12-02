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
! HIP runtime logging controls (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Exercises hipExtSetLoggingParams, hipExtEnableLogging and
! hipExtDisableLogging. hipExtSetLoggingParams only stores the level, size and
! mask that hipExtEnableLogging applies later. The test stores the runtime
! defaults (all zero), so enabling logging prints nothing, then disables it.
! Logging ends off, as it starts when AMD_LOG_LEVEL is not set.
!
! These routines have no CUDA runtime counterpart, so the test is ROCm only.
!!!!!!!!!!!!!!
!
program ext_logging
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_int), target :: hval
  type(c_ptr) :: dptr = c_null_ptr
  integer(c_size_t) :: nbytes

  write(*,"(a)",advance="no") "-- Running test 'hip ext_logging' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  call hipCheck(hipExtSetLoggingParams(0_c_size_t, 0_c_size_t, 0_c_size_t))
  call hipCheck(hipExtEnableLogging())

  ! Some runtime work while logging is enabled.
  nbytes = 4_c_size_t
  call hipCheck(hipMalloc(dptr, nbytes))
  hval = 42
  call hipCheck(hipMemcpy(dptr, c_loc(hval), nbytes, hipMemcpyHostToDevice))
  hval = 0
  call hipCheck(hipMemcpy(c_loc(hval), dptr, nbytes, hipMemcpyDeviceToHost))
  call hipCheck(hipFree(dptr))

  call hipCheck(hipExtDisableLogging())

  if (hval /= 42) then
     write(*,*) "FAILED! round trip with logging enabled returned ", hval
     call exit(1)
  end if

  write(*,*) "PASSED!"

end program ext_logging
