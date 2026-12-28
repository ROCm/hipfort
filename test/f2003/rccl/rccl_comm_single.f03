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
! RCCL communicator management on one rank (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! Creates a communicator of one rank on GPU 0 with ncclGetUniqueId and
! ncclCommInitRankScalable (an array of one unique id, a ncclConfig_t set as
! NCCL_CONFIG_INITIALIZER does), then:
! - ncclCommMemStats reads 0 for ncclStatGpuMemSuspended, 1 after
!   ncclCommSuspend(NCCL_SUSPEND_MEM) and 0 again after ncclCommResume, and
!   the total memory is the persistent plus the suspendable memory; an
!   ncclAllReduce (a copy on one rank) works before and after;
! - a buffer registered with ncclCommRegister is reduced, then released with
!   ncclCommDeregister;
! - ncclCommSplit (color 0) gives a communicator of one rank, which is revoked
!   with ncclCommRevoke and destroyed; a second split is closed with
!   ncclCommAbort;
! - a split without config, which passes NULL so that the new communicator
!   takes the configuration of comm, gives a communicator of one rank that
!   reduces;
! - ncclCommInitRankScalable without config, which passes NULL for the library
!   defaults, gives a communicator that reduces;
! - ncclCommGetUniqueId makes the id a later ncclCommGrow would use.
! Needs one GPU.
!!!!!!!!!!!!!!
!
program rccl_comm_single
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types

  implicit none

  integer, parameter :: N = 1024
  integer(c_size_t), parameter :: cnt = int(N, c_size_t)
  integer(c_size_t), parameter :: Nbytes = cnt * 4
  integer(c_int), parameter :: undef = -huge(0_c_int) - 1   ! NCCL_CONFIG_UNDEF_INT

  real(c_float), target :: hx(N), hy(N)
  integer(c_int64_t) :: suspended, total, persist, suspendable
  integer(c_int) :: nranks, rank
  type(ncclUniqueId) :: id, grow_id, ids(1)
  type(ncclConfig_t) :: config
  type(c_ptr) :: comm = c_null_ptr, sub = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: dsend = c_null_ptr, drecv = c_null_ptr, reg_handle = c_null_ptr
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rccl_comm_single' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call ncclCheck(ncclGetUniqueId(id))
  call init_config(config)
  call ncclCheck(ncclCommInitRankScalable(comm, 1, 0, 1, [id], config))
  call check_comm(comm, "ncclCommInitRankScalable")

  do i = 1, N
     hx(i) = real(i, c_float)
  end do
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dsend, Nbytes))
  call hipCheck(hipMalloc(drecv, Nbytes))
  call hipCheck(hipMemcpy(dsend, c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  call allreduce_check(comm, "ncclAllReduce before ncclCommSuspend")

  ! Suspend and resume the memory of the communicator.
  call ncclCheck(ncclCommMemStats(comm, ncclStatGpuMemSuspended, suspended))
  if (suspended /= 0) call fail("ncclCommMemStats reports a suspended communicator after init")
  call ncclCheck(ncclCommSuspend(comm, NCCL_SUSPEND_MEM))
  call ncclCheck(ncclCommMemStats(comm, ncclStatGpuMemSuspended, suspended))
  if (suspended /= 1) call fail("ncclCommMemStats does not report the suspended communicator")
  call ncclCheck(ncclCommResume(comm))
  call ncclCheck(ncclCommMemStats(comm, ncclStatGpuMemSuspended, suspended))
  if (suspended /= 0) call fail("ncclCommMemStats reports a suspended communicator after ncclCommResume")
  call ncclCheck(ncclCommMemStats(comm, ncclStatGpuMemTotal, total))
  call ncclCheck(ncclCommMemStats(comm, ncclStatGpuMemPersist, persist))
  call ncclCheck(ncclCommMemStats(comm, ncclStatGpuMemSuspend, suspendable))
  if (total /= persist + suspendable) then
     write(*,*) "FAILED! ncclCommMemStats: total ", total, " /= persistent ", persist, " + suspendable ", suspendable
     call exit(1)
  end if
  call allreduce_check(comm, "ncclAllReduce after ncclCommResume")

  ! A registered send buffer.
  call ncclCheck(ncclCommRegister(comm, dsend, Nbytes, reg_handle))
  call allreduce_check(comm, "ncclAllReduce on a registered buffer")
  call ncclCheck(ncclCommDeregister(comm, reg_handle))

  ! Split, then revoke and destroy.
  call ncclCheck(ncclCommSplit(comm, 0, 0, sub, config))
  call check_comm(sub, "ncclCommSplit")
  call allreduce_check(sub, "ncclAllReduce on the split communicator")
  call ncclCheck(ncclCommRevoke(sub, NCCL_REVOKE_DEFAULT))
  call ncclCheck(ncclCommDestroy(sub))

  ! Split, then abort.
  sub = c_null_ptr
  call ncclCheck(ncclCommSplit(comm, 0, 0, sub, config))
  call check_comm(sub, "second ncclCommSplit")
  call ncclCheck(ncclCommAbort(sub))

  ! Without config, the split takes the configuration of comm.
  sub = c_null_ptr
  call ncclCheck(ncclCommSplit(comm, 0, 0, sub))
  call check_comm(sub, "ncclCommSplit without config")
  call allreduce_check(sub, "ncclAllReduce on the split communicator without config")
  call ncclCheck(ncclCommDestroy(sub))

  call ncclCheck(ncclCommGetUniqueId(comm, grow_id))

  call ncclCheck(ncclCommDestroy(comm))

  ! Without config, ncclCommInitRankScalable uses the library defaults.
  call ncclCheck(ncclGetUniqueId(ids(1)))
  comm = c_null_ptr
  call ncclCheck(ncclCommInitRankScalable(comm, 1, 0, 1, ids))
  call check_comm(comm, "ncclCommInitRankScalable without config")
  call allreduce_check(comm, "ncclAllReduce on a communicator without config")
  call ncclCheck(ncclCommDestroy(comm))

  call hipCheck(hipStreamDestroy(stream))
  call hipCheck(hipFree(dsend))
  call hipCheck(hipFree(drecv))

  write(*,*) "PASSED!"

contains

  ! NCCL_CONFIG_INITIALIZER
  subroutine init_config(cfg)
    type(ncclConfig_t), intent(out) :: cfg
    cfg%size = c_sizeof(cfg)
    cfg%magic = NCCL_API_MAGIC
    cfg%version = NCCL_VERSION_CODE
    cfg%blocking = undef
    cfg%cgaClusterSize = undef
    cfg%minCTAs = undef
    cfg%maxCTAs = undef
    cfg%netName = c_null_ptr
    cfg%splitShare = undef
    cfg%trafficClass = undef
    cfg%commName = c_null_ptr
    cfg%collnetEnable = undef
    cfg%CTAPolicy = undef
    cfg%shrinkShare = undef
    cfg%nvlsCTAs = undef
    cfg%nChannelsPerNetPeer = undef
    cfg%nvlinkCentricSched = undef
    cfg%graphUsageMode = undef
    cfg%numRmaCtx = undef
    cfg%maxP2pPeers = undef
    cfg%graphStreamOrdering = undef
    cfg%launchOrderImplicit = undef
    cfg%numRmaSig = undef
    cfg%rmaEagerInit = undef
    cfg%hostCftMode = undef
    cfg%nvlsHostMode = undef
  end subroutine init_config

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

  ! A communicator of one rank, this one being rank 0.
  subroutine check_comm(c, label)
    type(c_ptr), intent(in) :: c
    character(len=*), intent(in) :: label
    if (.not. c_associated(c)) call fail(label // " returned a NULL communicator")
    call ncclCheck(ncclCommCount(c, nranks))
    call ncclCheck(ncclCommUserRank(c, rank))
    if (nranks /= 1 .or. rank /= 0) then
       write(*,*) "FAILED! ", label, ": ", nranks, " ranks, rank ", rank, " (expected 1, 0)"
       call exit(1)
    end if
  end subroutine check_comm

  ! A sum over one rank: the result is the input.
  subroutine allreduce_check(c, label)
    type(c_ptr), intent(in) :: c
    character(len=*), intent(in) :: label
    integer :: j
    call hipCheck(hipMemset(drecv, 0, Nbytes))
    call ncclCheck(ncclAllReduce(dsend, drecv, cnt, ncclFloat32, ncclSum, c, stream))
    call hipCheck(hipStreamSynchronize(stream))
    hy = 0.0
    call hipCheck(hipMemcpy(c_loc(hy), drecv, Nbytes, hipMemcpyDeviceToHost))
    do j = 1, N
       if (hy(j) /= hx(j)) then
          write(*,*) "FAILED! ", label, ": y(", j, ") = ", hy(j), " expected ", hx(j)
          call exit(1)
       end if
    end do
  end subroutine allreduce_check

end program rccl_comm_single
