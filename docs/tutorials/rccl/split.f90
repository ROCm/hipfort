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

program split_example
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types
  implicit none
  integer(c_int), parameter :: ndev = 2
  type(c_ptr) :: comms(ndev) = c_null_ptr, alone(ndev) = c_null_ptr, reversed(ndev) = c_null_ptr
  type(ncclConfig_t) :: config
  integer(c_int) :: i, nranks, rank, ngpus

  call hipCheck(hipGetDeviceCount(ngpus))
  if (ngpus < ndev) then
    print *, "SKIPPED (needs two GPUs)"
    stop 77
  end if

  ! One communicator per GPU, all driven by this process.
  call ncclCheck(ncclCommInitAll(comms, ndev, c_null_ptr))

  ! A different color per rank, so each GPU gets a communicator of its own.
  ! The ranks of a split call it together, so one thread groups the calls.
  config%maxCTAs = 8
  call ncclCheck(ncclGroupStart())
  do i = 1, ndev
    call ncclCheck(ncclCommSplit(comms(i), i - 1, 0, alone(i), config))
  end do
  call ncclCheck(ncclGroupEnd())

  ! The same color for all, so one communicator of both GPUs, ranked by key,
  ! here in the reverse order. Without config, it inherits the parent's.
  call ncclCheck(ncclGroupStart())
  do i = 1, ndev
    call ncclCheck(ncclCommSplit(comms(i), 0, ndev - i, reversed(i)))
  end do
  call ncclCheck(ncclGroupEnd())

  do i = 1, ndev
    call ncclCheck(ncclCommCount(alone(i), nranks))
    if (nranks /= 1) error stop "a one-color split should have one rank"
    call ncclCheck(ncclCommCount(reversed(i), nranks))
    call ncclCheck(ncclCommUserRank(reversed(i), rank))
    if (nranks /= ndev .or. rank /= ndev - i) error stop "wrong rank in the reversed split"
  end do

  ! The normal end. ncclCommFinalize waits for the pending work, then
  ! ncclCommDestroy frees the communicator. Group the calls of one clique.
  call ncclCheck(ncclGroupStart())
  do i = 1, ndev
    call ncclCheck(ncclCommFinalize(reversed(i)))
  end do
  call ncclCheck(ncclGroupEnd())
  do i = 1, ndev
    call ncclCheck(ncclCommDestroy(reversed(i)))
    call ncclCheck(ncclCommDestroy(alone(i)))
  end do

  ! On an error, ncclCommAbort frees a communicator at once, without waiting
  ! for its pending work or for the other ranks.
  do i = 1, ndev
    call ncclCheck(ncclCommAbort(comms(i)))
  end do
  print *, "PASSED"
end program split_example
