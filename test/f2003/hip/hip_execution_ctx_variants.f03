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
! HIP execution contexts and device resources (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Takes the primary execution context of device 0 (hipDeviceGetExecutionCtx)
! and a green context over the whole device. hipExecutionCtxGetDevice must
! report device 0, hipExecutionCtxGetId must tell the two contexts apart, and
! hipExecutionCtxGetDevResource must give the compute units of the device.
! A memset on a stream of the green context is fenced with
! hipExecutionCtxRecordEvent, waited on by the primary context
! (hipExecutionCtxWaitEvent) and drained by hipExecutionCtxSynchronize: the
! event must then be complete and the buffer set.
! hipStreamGetDevResource on the null stream must match the device resource,
! and on the green-context stream must report compute units with the same
! alignment. hipDevSmResourceSplitByCount first counts the groups of the
! minimum size, then makes one with a remainder holding the rest;
! hipDevSmResourceSplit makes one group of an explicit size.
! These routines have no CUDA runtime counterpart, so the test is ROCm only.
!!!!!!!!!!!!!!
!
program hip_execution_ctx_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer, parameter :: n = 256
  integer(c_size_t), parameter :: nbytes = n

  type(hipDevResource) :: devres, res, group(1), remainder
  type(hipDevSmResourceGroupParams) :: gparams(1)
  type(c_ptr) :: pctx = c_null_ptr, gctx = c_null_ptr, rdesc = c_null_ptr
  type(c_ptr) :: gstream = c_null_ptr, ev = c_null_ptr, dbuf = c_null_ptr
  integer(c_int8_t), target :: hbuf(n)
  integer(c_int64_t) :: idp, idg
  integer(c_int) :: dev, total, align, ngroups

  write(*,"(a)",advance="no") "-- Running test 'hip_execution_ctx_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipDeviceGetDevResource(0, devres, hipDevResourceTypeSm))
  ! hipDevSmResource: smCount, minSmPartitionSize, smCoscheduledAlignment, flags
  total = devres%anonymous_union(1)
  align = devres%anonymous_union(3)
  if (total <= 0 .or. align <= 0) then
     write(*,*) "FAILED! hipDeviceGetDevResource: ", total, " compute units, alignment ", align
     call exit(1)
  end if

  ! The primary context, and a green context over the whole device
  call hipCheck(hipDeviceGetExecutionCtx(pctx, 0))
  call hipCheck(hipDevResourceGenerateDesc(rdesc, [devres], 1))
  call hipCheck(hipGreenCtxCreate(gctx, rdesc, 0, 0))
  if (.not. c_associated(pctx) .or. .not. c_associated(gctx)) then
     write(*,*) "FAILED! null execution context"
     call exit(1)
  end if
  dev = -1
  call hipCheck(hipExecutionCtxGetDevice(dev, pctx))
  if (dev /= 0) then
     write(*,*) "FAILED! hipExecutionCtxGetDevice on the primary context returned ", dev
     call exit(1)
  end if
  dev = -1
  call hipCheck(hipExecutionCtxGetDevice(dev, gctx))
  if (dev /= 0) then
     write(*,*) "FAILED! hipExecutionCtxGetDevice on the green context returned ", dev
     call exit(1)
  end if
  idp = -1
  idg = -1
  call hipCheck(hipExecutionCtxGetId(pctx, idp))
  call hipCheck(hipExecutionCtxGetId(gctx, idg))
  if (idp == idg) then
     write(*,*) "FAILED! hipExecutionCtxGetId gave both contexts the id ", idp
     call exit(1)
  end if
  call hipCheck(hipExecutionCtxGetDevResource(pctx, res, hipDevResourceTypeSm))
  call check_sm("hipExecutionCtxGetDevResource (primary)", res, total)
  call hipCheck(hipExecutionCtxGetDevResource(gctx, res, hipDevResourceTypeSm))
  call check_sm("hipExecutionCtxGetDevResource (green)", res, total)

  ! Work on the green context, fenced by an event
  call hipCheck(hipExecutionCtxStreamCreate(gstream, gctx, hipStreamDefault, 0))
  call hipCheck(hipMalloc(dbuf, nbytes))
  call hipCheck(hipMemset(dbuf, 0, nbytes))
  call hipCheck(hipEventCreate(ev))
  call hipCheck(hipMemsetAsync(dbuf, 7, nbytes, gstream))
  call hipCheck(hipExecutionCtxRecordEvent(gctx, ev))
  call hipCheck(hipExecutionCtxWaitEvent(pctx, ev))
  call hipCheck(hipExecutionCtxSynchronize(gctx))
  if (hipEventQuery(ev) /= hipSuccess) then
     write(*,*) "FAILED! the recorded event is not complete after hipExecutionCtxSynchronize"
     call exit(1)
  end if
  hbuf = 0
  call hipCheck(hipMemcpy(c_loc(hbuf), dbuf, nbytes, hipMemcpyDeviceToHost))
  if (any(hbuf /= 7)) then
     write(*,*) "FAILED! the memset on the green-context stream did not land"
     call exit(1)
  end if

  ! Stream resources
  call hipCheck(hipStreamGetDevResource(c_null_ptr, res, hipDevResourceTypeSm))
  call check_sm("hipStreamGetDevResource (null stream)", res, total)
  call hipCheck(hipStreamGetDevResource(gstream, res, hipDevResourceTypeSm))
  if (res%type /= hipDevResourceTypeSm .or. res%anonymous_union(1) <= 0 .or. res%anonymous_union(3) /= align) then
     write(*,*) "FAILED! hipStreamGetDevResource (green stream): type ", res%type, " compute units ", &
                res%anonymous_union(1), " alignment ", res%anonymous_union(3), " expected ", align
     call exit(1)
  end if

  ! Splits of the device resource
  ngroups = -1
  call hipCheck(hipDevSmResourceSplitByCount(nbGroups=ngroups, input=devres, flags=0, minCount=align))
  if (ngroups /= total / align) then
     write(*,*) "FAILED! hipDevSmResourceSplitByCount counted ", ngroups, " groups, expected ", total / align
     call exit(1)
  end if
  ngroups = 1
  call hipCheck(hipDevSmResourceSplitByCount(group, ngroups, devres, remainder, 0, align))
  if (ngroups /= 1) then
     write(*,*) "FAILED! hipDevSmResourceSplitByCount made ", ngroups, " groups, expected 1"
     call exit(1)
  end if
  call check_sm("hipDevSmResourceSplitByCount group", group(1), align)
  if (total > align) then
     call check_sm("hipDevSmResourceSplitByCount remainder", remainder, total - align)
  else if (remainder%type /= hipDevResourceTypeInvalid) then
     write(*,*) "FAILED! hipDevSmResourceSplitByCount left a remainder of type ", remainder%type
     call exit(1)
  end if

  gparams(1)%smCount = align
  gparams(1)%coscheduledSmCount = 0
  gparams(1)%preferredCoscheduledSmCount = 0
  gparams(1)%flags = 0
  gparams(1)%reserved = 0
  call hipCheck(hipDevSmResourceSplit(group, 1, devres, flags=0, groupParams=gparams))
  call check_sm("hipDevSmResourceSplit group", group(1), align)

  call hipCheck(hipEventDestroy(ev))
  call hipCheck(hipFree(dbuf))
  call hipCheck(hipStreamDestroy(gstream))
  call hipCheck(hipExecutionCtxDestroy(gctx))

  write(*,*) "PASSED!"

contains

  subroutine check_sm(what, r, count)
    character(len=*), intent(in) :: what
    type(hipDevResource), intent(in) :: r
    integer(c_int), intent(in) :: count
    if (r%type /= hipDevResourceTypeSm .or. r%anonymous_union(1) /= count) then
       write(*,*) "FAILED! ", what, ": type ", r%type, " compute units ", r%anonymous_union(1), &
                  " expected ", count
       call exit(1)
    end if
  end subroutine check_sm

end program hip_execution_ctx_variants
