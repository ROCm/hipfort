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
! RCCL signals on one rank (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! Creates a communicator of one rank on GPU 0 with rmaEagerInit set, so that
! ncclSignal and ncclWaitSignal need no window. RCCL may not support RMA on
! the system, in which case the first ncclSignal fails and the test is skipped.
! Otherwise rank 0 signals itself, and ncclWaitSignal waits for it with an
! array of two descriptors whose second has opCnt 0: with nDesc = 1 the second
! is not read and the wait completes, with nDesc = 2 RCCL reads it and must
! return ncclInvalidArgument, so the whole array reaches RCCL.
! Needs one GPU. Exits with 77, reported as skipped, without RMA support.
!!!!!!!!!!!!!!
!
program rccl_signal_single
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types

  implicit none

  type(ncclUniqueId) :: id
  type(ncclConfig_t) :: config
  type(ncclWaitSignalDesc_t) :: descs(2)
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  integer(kind(ncclSuccess)) :: res

  write(*,"(a)",advance="no") "-- Running test 'rccl_signal_single' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  call ncclCheck(ncclGetUniqueId(id))
  config%rmaEagerInit = 1
  res = ncclCommInitRankConfig(comm, 1, id, 0, config)
  if (res /= ncclSuccess) call skip("ncclCommInitRankConfig with rmaEagerInit returned ", res)

  res = ncclSignal(0, 0, 0, 0, comm, stream)
  if (res /= ncclSuccess) then
     call ncclCheck(ncclCommDestroy(comm))
     call skip("ncclSignal returned ", res)
  end if

  descs(1) = ncclWaitSignalDesc_t(opCnt=1, peer=0, sigIdx=0, ctx=0)
  descs(2) = ncclWaitSignalDesc_t(opCnt=0, peer=0, sigIdx=0, ctx=0)
  call ncclCheck(ncclWaitSignal(1, descs, comm, stream))
  call hipCheck(hipStreamSynchronize(stream))

  res = ncclWaitSignal(2, descs, comm, stream)
  if (res /= ncclInvalidArgument) then
     write(*,*) "FAILED! ncclWaitSignal with an invalid second descriptor returned ", res
     call exit(1)
  end if

  call ncclCheck(ncclCommDestroy(comm))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  subroutine skip(msg, code)
    character(len=*), intent(in) :: msg
    integer(kind(ncclSuccess)), intent(in) :: code
    write(*,*) "SKIPPED (no RMA support): ", msg, code
    stop 77
  end subroutine skip

end program rccl_signal_single
