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
! RCCL all-reduce over every visible GPU (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! Creates one communicator per GPU from a single process with ncclCommInitAll,
! which fills an array of communicators. Each GPU holds a buffer filled with its
! rank plus one. An in-place ncclAllReduce sum, issued for every GPU between
! ncclGroupStart and ncclGroupEnd, leaves ndev*(ndev+1)/2 everywhere. An
! in-place ncclBcast from rank 0 then overwrites the poisoned buffers of the
! other ranks. ncclCommShrink without config then excludes the last rank: the
! other ranks call it together, and each gets a communicator of ndev - 1 ranks
! that takes the configuration of its parent. Needs two GPUs: with fewer it
! stops with 77, which CTest reports as skipped.
!!!!!!!!!!!!!!
!
program rccl_allreduce_multi
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums

  implicit none

  integer, parameter :: N = 1024
  integer(c_size_t), parameter :: Nbytes = int(N, c_size_t) * 4

  real(c_float), target :: hx(N)
  integer(c_int), allocatable, target :: devlist(:)
  type(c_ptr), allocatable :: comms(:), streams(:), dbuf(:), shrunk(:)
  integer(c_int), target :: exclude(1)
  integer(c_int) :: ndev, r, nranks, rank
  real(c_float) :: expected
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'RCCL all-reduce on every GPU' (Fortran 2003 interfaces) - "

  call hipCheck(hipGetDeviceCount(ndev))
  if (ndev < 2) then
     write(*,*) "SKIPPED (needs two GPUs, found ", ndev, ")"
     stop 77
  end if

  allocate(devlist(ndev), comms(ndev), streams(ndev), dbuf(ndev))
  devlist = [(r, r = 0, ndev - 1)]
  comms = c_null_ptr
  call ncclCheck(ncclCommInitAll(comms, ndev, c_loc(devlist)))

  do r = 1, ndev
     call hipCheck(hipSetDevice(devlist(r)))
     call hipCheck(hipStreamCreate(streams(r)))
     call hipCheck(hipMalloc(dbuf(r), Nbytes))
     hx = real(r, c_float)
     call hipCheck(hipMemcpy(dbuf(r), c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  end do

  ! One collective per device, grouped so that a single thread can issue them all.
  call ncclCheck(ncclGroupStart())
  do r = 1, ndev
     call ncclCheck(ncclAllReduce(dbuf(r), dbuf(r), int(N, c_size_t), ncclFloat32, ncclSum, &
                                  comms(r), streams(r)))
  end do
  call ncclCheck(ncclGroupEnd())

  expected = real(ndev * (ndev + 1) / 2, c_float)
  do r = 1, ndev
     call hipCheck(hipSetDevice(devlist(r)))
     call hipCheck(hipStreamSynchronize(streams(r)))
     hx = 0.0
     call hipCheck(hipMemcpy(c_loc(hx), dbuf(r), Nbytes, hipMemcpyDeviceToHost))
     do i = 1, N
        if (hx(i) /= expected) then
           write(*,*) "FAILED! GPU ", devlist(r), ": x(", i, ") = ", hx(i), " expected ", expected
           call exit(1)
        end if
     end do
  end do

  ! In-place ncclBcast from rank 0: the root holds 1, 2, ..., N, every other rank
  ! a poison value, which the broadcast must overwrite.
  do i = 1, N
     hx(i) = real(i, c_float)
  end do
  call hipCheck(hipSetDevice(devlist(1)))
  call hipCheck(hipMemcpy(dbuf(1), c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  hx = -1.0
  do r = 2, ndev
     call hipCheck(hipSetDevice(devlist(r)))
     call hipCheck(hipMemcpy(dbuf(r), c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  end do
  call ncclCheck(ncclGroupStart())
  do r = 1, ndev
     call ncclCheck(ncclBcast(dbuf(r), int(N, c_size_t), ncclFloat32, 0, comms(r), streams(r)))
  end do
  call ncclCheck(ncclGroupEnd())
  do r = 1, ndev
     call hipCheck(hipSetDevice(devlist(r)))
     call hipCheck(hipStreamSynchronize(streams(r)))
     hx = 0.0
     call hipCheck(hipMemcpy(c_loc(hx), dbuf(r), Nbytes, hipMemcpyDeviceToHost))
     do i = 1, N
        if (hx(i) /= real(i, c_float)) then
           write(*,*) "FAILED! ncclBcast on GPU ", devlist(r), ": x(", i, ") = ", hx(i), " expected ", i
           call exit(1)
        end if
     end do
  end do

  ! Shrink without config, excluding the last rank. The excluded rank does not call.
  allocate(shrunk(ndev - 1))
  shrunk = c_null_ptr
  exclude(1) = ndev - 1
  call ncclCheck(ncclGroupStart())
  do r = 1, ndev - 1
     call ncclCheck(ncclCommShrink(comms(r), c_loc(exclude), 1, shrunk(r), shrinkFlags=NCCL_SHRINK_DEFAULT))
  end do
  call ncclCheck(ncclGroupEnd())
  do r = 1, ndev - 1
     call ncclCheck(ncclCommCount(shrunk(r), nranks))
     call ncclCheck(ncclCommUserRank(shrunk(r), rank))
     if (nranks /= ndev - 1 .or. rank /= r - 1) then
        write(*,*) "FAILED! ncclCommShrink on GPU ", devlist(r), ": ", nranks, " ranks, rank ", rank, &
                   " (expected ", ndev - 1, ", ", r - 1, ")"
        call exit(1)
     end if
     call ncclCheck(ncclCommDestroy(shrunk(r)))
  end do

  do r = 1, ndev
     call ncclCheck(ncclCommDestroy(comms(r)))
     call hipCheck(hipSetDevice(devlist(r)))
     call hipCheck(hipStreamDestroy(streams(r)))
     call hipCheck(hipFree(dbuf(r)))
  end do

  write(*,"(a,i0,a)") " PASSED! (", ndev, " GPUs)"

end program rccl_allreduce_multi
