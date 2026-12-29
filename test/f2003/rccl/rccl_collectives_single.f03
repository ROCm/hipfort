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
! RCCL collectives on a one-rank communicator (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! Creates a communicator of one rank on GPU 0 with ncclGetUniqueId and
! ncclCommInitRankConfig (a ncclConfig_t set as NCCL_CONFIG_INITIALIZER does).
! On one rank every collective copies its input, so each of these must give
! back the input: ncclReduce, ncclBcast (in place), ncclReduceScatter,
! ncclAllGather, ncclAlltoAll, ncclAlltoAllv, ncclGather, ncclScatter, a
! ncclSend and ncclRecv to itself in a group, and the per-call configured forms
! ncclAllReduceConfig, ncclBroadcastConfig, ncclReduceConfig,
! ncclAllGatherConfig, ncclReduceScatterConfig, ncclAlltoAllConfig,
! ncclGatherConfig and ncclScatterConfig (a ncclCollConfig_t set as
! NCCL_COLLCONFIG_INITIALIZER does). ncclAllReduceWithBias adds the bias, and
! an ncclAllReduce with the operation made by ncclRedOpCreatePreMulSum (scalar
! 2, host immediate) doubles the input before ncclRedOpDestroy frees it.
! ncclGroupSimulateEnd closes a group, ncclCommGetAsyncError must report
! ncclSuccess and ncclGetLastError must return a string. The communicator is
! closed with ncclCommFinalize and ncclCommDestroy.
! Needs one GPU.
!!!!!!!!!!!!!!
!
program rccl_collectives_single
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
  integer(c_int), parameter :: sim_magic = 1952993923      ! 0x74685283, NCCL_SIM_INFO_INITIALIZER

  real(c_float), target :: hx(N), hbias(N), hy(N), expected(N)
  real(c_float), target :: scalar = 2.0
  integer(c_size_t), target :: counts(1), displs(1)
  integer(kind(ncclSum)), target :: premul
  integer(kind(ncclSuccess)) :: async_err
  type(ncclUniqueId) :: id
  type(ncclConfig_t) :: config
  type(ncclCollConfig_t) :: cc
  type(ncclSimInfo_t) :: sim
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: dsend = c_null_ptr, drecv = c_null_ptr, dbias = c_null_ptr
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rccl_collectives_single' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call ncclCheck(ncclGetUniqueId(id))
  call init_config(config)
  call ncclCheck(ncclCommInitRankConfig(comm, 1, id, 0, config))

  do i = 1, N
     hx(i) = real(i, c_float)
     hbias(i) = real(1000 - i, c_float)
  end do
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dsend, Nbytes))
  call hipCheck(hipMalloc(drecv, Nbytes))
  call hipCheck(hipMalloc(dbias, Nbytes))
  call hipCheck(hipMemcpy(dsend, c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dbias, c_loc(hbias), Nbytes, hipMemcpyHostToDevice))

  expected = hx

  call clear()
  call ncclCheck(ncclReduce(dsend, drecv, cnt, ncclFloat32, ncclSum, 0, comm, stream))
  call check("ncclReduce")

  ! In place: the root's buffer is left as it is, so on one rank this only checks
  ! that the call succeeds and leaves the data intact. rccl_allreduce_multi
  ! checks that an in-place ncclBcast overwrites the other ranks' buffers.
  call hipCheck(hipMemcpy(drecv, c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  call ncclCheck(ncclBcast(drecv, cnt, ncclFloat32, 0, comm, stream))
  call check("ncclBcast")

  call clear()
  call ncclCheck(ncclReduceScatter(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream))
  call check("ncclReduceScatter")

  call clear()
  call ncclCheck(ncclAllGather(dsend, drecv, cnt, ncclFloat32, comm, stream))
  call check("ncclAllGather")

  call clear()
  call ncclCheck(ncclAlltoAll(dsend, drecv, cnt, ncclFloat32, comm, stream))
  call check("ncclAlltoAll")

  ! One peer: N elements from and to offset 0.
  counts = cnt
  displs = 0
  call clear()
  call ncclCheck(ncclAlltoAllv(dsend, c_loc(counts), c_loc(displs), drecv, c_loc(counts), c_loc(displs), &
                               ncclFloat32, comm, stream))
  call check("ncclAlltoAllv")

  call clear()
  call ncclCheck(ncclGather(dsend, drecv, cnt, ncclFloat32, 0, comm, stream))
  call check("ncclGather")

  call clear()
  call ncclCheck(ncclScatter(dsend, drecv, cnt, ncclFloat32, 0, comm, stream))
  call check("ncclScatter")

  call clear()
  call ncclCheck(ncclGroupStart())
  call ncclCheck(ncclSend(dsend, cnt, ncclFloat32, 0, comm, stream))
  call ncclCheck(ncclRecv(drecv, cnt, ncclFloat32, 0, comm, stream))
  call ncclCheck(ncclGroupEnd())
  call check("ncclSend/ncclRecv")

  ! Per-call configuration with every attribute left to RCCL.
  call init_coll_config(cc)

  call clear()
  call ncclCheck(ncclAllReduceConfig(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream, cc))
  call check("ncclAllReduceConfig")

  call clear()
  call ncclCheck(ncclBroadcastConfig(dsend, drecv, cnt, ncclFloat32, 0, comm, stream, cc))
  call check("ncclBroadcastConfig")

  call clear()
  call ncclCheck(ncclReduceConfig(dsend, drecv, cnt, ncclFloat32, ncclSum, 0, comm, stream, cc))
  call check("ncclReduceConfig")

  call clear()
  call ncclCheck(ncclAllGatherConfig(dsend, drecv, cnt, ncclFloat32, comm, stream, cc))
  call check("ncclAllGatherConfig")

  call clear()
  call ncclCheck(ncclReduceScatterConfig(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream, cc))
  call check("ncclReduceScatterConfig")

  call clear()
  call ncclCheck(ncclAlltoAllConfig(dsend, drecv, cnt, ncclFloat32, comm, stream, cc))
  call check("ncclAlltoAllConfig")

  call clear()
  call ncclCheck(ncclGatherConfig(dsend, drecv, cnt, ncclFloat32, 0, comm, stream, cc))
  call check("ncclGatherConfig")

  call clear()
  call ncclCheck(ncclScatterConfig(dsend, drecv, cnt, ncclFloat32, 0, comm, stream, cc))
  call check("ncclScatterConfig")

  ! The bias is reduced into the result with the same operation.
  expected = hx + hbias
  call clear()
  call ncclCheck(ncclAllReduceWithBias(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream, dbias))
  call check("ncclAllReduceWithBias")

  ! A sum of the inputs, each first multiplied by 2.
  expected = 2 * hx
  call ncclCheck(ncclRedOpCreatePreMulSum(premul, c_loc(scalar), ncclFloat32, ncclScalarHostImmediate, comm))
  call clear()
  call ncclCheck(ncclAllReduce(dsend, drecv, cnt, ncclFloat32, premul, comm, stream))
  call check("ncclAllReduce with ncclRedOpCreatePreMulSum")
  call ncclCheck(ncclRedOpDestroy(premul, comm))

  ! A group closed by a simulation of its launch.
  sim%size = c_sizeof(sim)
  sim%magic = sim_magic
  sim%version = NCCL_VERSION_CODE
  sim%estimatedTime = -1.0
  call ncclCheck(ncclGroupStart())
  call ncclCheck(ncclAllReduce(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream))
  call ncclCheck(ncclGroupSimulateEnd(sim))
  call hipCheck(hipStreamSynchronize(stream))

  async_err = ncclInternalError
  call ncclCheck(ncclCommGetAsyncError(comm, async_err))
  if (async_err /= ncclSuccess) then
     write(*,*) "FAILED! ncclCommGetAsyncError reported ", async_err
     call exit(1)
  end if
  if (.not. c_associated(ncclGetLastError(comm))) then
     write(*,*) "FAILED! ncclGetLastError returned NULL"
     call exit(1)
  end if

  call ncclCheck(ncclCommFinalize(comm))
  call ncclCheck(ncclCommDestroy(comm))
  call hipCheck(hipStreamDestroy(stream))
  call hipCheck(hipFree(dsend))
  call hipCheck(hipFree(drecv))
  call hipCheck(hipFree(dbias))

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

  ! NCCL_COLLCONFIG_INITIALIZER
  subroutine init_coll_config(cfg)
    type(ncclCollConfig_t), intent(out) :: cfg
    cfg%size = c_sizeof(cfg)
    cfg%magic = NCCL_API_MAGIC
    cfg%version = NCCL_VERSION_CODE
    cfg%ext = c_null_ptr
    cfg%minCTAs = undef
    cfg%maxCTAs = undef
    cfg%nvlsCTAs = undef
    cfg%cgaClusterSize = undef
    cfg%algSelection = c_null_ptr
    cfg%forceAlgSelection = 1
    cfg%CTAPolicy = undef
    cfg%userProfilerTag = 0
    cfg%launchCompletionEvent = c_null_ptr
  end subroutine init_coll_config

  subroutine clear()
    call hipCheck(hipMemset(drecv, 0, Nbytes))
  end subroutine clear

  ! Waits for the stream and compares the receive buffer with expected.
  subroutine check(label)
    character(len=*), intent(in) :: label
    integer :: j
    call hipCheck(hipStreamSynchronize(stream))
    hy = 0.0
    call hipCheck(hipMemcpy(c_loc(hy), drecv, Nbytes, hipMemcpyDeviceToHost))
    do j = 1, N
       if (hy(j) /= expected(j)) then
          write(*,*) "FAILED! ", label, ": y(", j, ") = ", hy(j), " expected ", expected(j)
          call exit(1)
       end if
    end do
  end subroutine check

end program rccl_collectives_single
