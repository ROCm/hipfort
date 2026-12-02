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

! The hipSOLVER sparse handle: hipsolverSpCreate, hipsolverSpSetStream and
! hipsolverSpDestroy.
!
! The handle must be created non-null, a new HIP stream is set on it, and the
! handle is destroyed before the stream. hipSOLVER has no hipsolverSpGetStream,
! so the stream is not read back. On ROCm hipsolverSpCreate returns
! HIPSOLVER_STATUS_NOT_SUPPORTED when hipSOLVER cannot load rocSPARSE or
! CHOLMOD, and the test then exits with code 77, which CTest reports as skipped.
program hipsolver_sp_handle
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr
  type(c_ptr) :: stream = c_null_ptr
  integer(kind(HIPSOLVER_STATUS_SUCCESS)) :: status

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_sp_handle' (Fortran 2003 interfaces) - "

  status = hipsolverSpCreate(handle)
  if (status == HIPSOLVER_STATUS_NOT_SUPPORTED) then
     write(*,*) "SKIPPED: this hipSOLVER has no sparse support"
     call exit(77)
  end if
  call hipsolverCheck(status)

  if (.not. c_associated(handle)) then
     write(*,*) "FAILED! hipsolverSpCreate left the handle null"
     STOP 1
  end if

  call hipCheck(hipStreamCreate(stream))
  call hipsolverCheck(hipsolverSpSetStream(handle, stream))

  call hipsolverCheck(hipsolverSpDestroy(handle))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

end program hipsolver_sp_handle
