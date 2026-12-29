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
!!!!!!!!!!!!!!
! RCCL with a non-blocking communicator (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! ncclCheck lets ncclInProgress through: a non-blocking communicator
! (ncclConfig_t%blocking = 0) returns it until the operation completes. A
! communicator of one rank is created that way with ncclCommInitRankConfig, an
! ncclAllReduce copies the send buffer, and the communicator is finalized and
! destroyed. Every call goes through ncclCheck, and its completion is polled
! with ncclCommGetAsyncError. Needs one GPU.
!!!!!!!!!!!!!!
!
program rccl_nonblocking_single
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

  type(ncclConfig_t) :: config
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: dsend = c_null_ptr, drecv = c_null_ptr
  real(c_float), target :: hx(N), hy(N)
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rccl_nonblocking_single' (Fortran 2003 interfaces) - "

  ! Returns: ncclInProgress is not a failure.
  call ncclCheck(ncclInProgress)

  call hipCheck(hipSetDevice(0))
  call ncclCheck(ncclGetUniqueId(id))
  config%blocking = 0
  call ncclCheck(ncclCommInitRankConfig(comm, 1, id, 0, config))
  if (.not. c_associated(comm)) call fail("ncclCommInitRankConfig returned a NULL communicator")
  call wait_for(comm, "ncclCommInitRankConfig")

  do i = 1, N
     hx(i) = real(i, c_float)
  end do
  hy = 0
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dsend, Nbytes))
  call hipCheck(hipMalloc(drecv, Nbytes))
  call hipCheck(hipMemcpy(dsend, c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(drecv, c_loc(hy), Nbytes, hipMemcpyHostToDevice))
  call ncclCheck(ncclAllReduce(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream))
  call wait_for(comm, "ncclAllReduce")
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(c_loc(hy), drecv, Nbytes, hipMemcpyDeviceToHost))
  if (any(hy /= hx)) call fail("ncclAllReduce on one rank did not copy the send buffer")

  call ncclCheck(ncclCommFinalize(comm))
  call wait_for(comm, "ncclCommFinalize")
  call ncclCheck(ncclCommDestroy(comm))

  call hipCheck(hipFree(dsend))
  call hipCheck(hipFree(drecv))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  ! Polls the communicator until the last operation is done, for at most a minute.
  subroutine wait_for(c, what)
    type(c_ptr), intent(in) :: c
    character(len=*), intent(in) :: what
    integer(kind(ncclSuccess)) :: state
    integer(8) :: t0, t, rate
    call system_clock(t0, rate)
    do
      call ncclCheck(ncclCommGetAsyncError(c, state))
      if (state /= ncclInProgress) exit
      call system_clock(t)
      if (t - t0 > 60 * rate) call fail(what // " still in progress after 60 s")
    end do
    if (state /= ncclSuccess) call fail(what // " failed")
  end subroutine wait_for

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

end program rccl_nonblocking_single
