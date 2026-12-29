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

program nonblocking_example
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types
  implicit none
  integer, parameter :: n = 1024
  integer(c_size_t), parameter :: nbytes = n * 4_c_size_t
  real(c_float), target :: hx(n), hy(n)
  type(ncclConfig_t) :: config
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr, dx = c_null_ptr, dy = c_null_ptr
  integer :: i

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  hx = [(real(i, c_float), i = 1, n)]
  call hipCheck(hipMalloc(dx, nbytes))
  call hipCheck(hipMalloc(dy, nbytes))
  call hipCheck(hipMemcpy(dx, c_loc(hx), nbytes, hipMemcpyHostToDevice))

  ! A non-blocking communicator: RCCL calls may return ncclInProgress.
  config%blocking = 0
  call ncclCheck(ncclGetUniqueId(id))
  call check_started(ncclCommInitRankConfig(comm, 1, id, 0, config))
  call wait_for(comm)

  call check_started(ncclAllReduce(dx, dy, int(n, c_size_t), ncclFloat32, ncclSum, comm, stream))
  call wait_for(comm)
  ! The collective is now on the stream: synchronize it before reading the result.
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(c_loc(hy), dy, nbytes, hipMemcpyDeviceToHost))
  if (any(hy /= hx)) error stop "wrong all-reduce result"

  call check_started(ncclCommFinalize(comm))
  call wait_for(comm)
  call ncclCheck(ncclCommDestroy(comm))

  call hipCheck(hipFree(dx))
  call hipCheck(hipFree(dy))
  call hipCheck(hipStreamDestroy(stream))
  print *, "PASSED"

contains

  ! ncclInProgress is not an error: the call goes on in the background.
  subroutine check_started(status)
    integer(kind(ncclSuccess)), intent(in) :: status
    if (status /= ncclInProgress) call ncclCheck(status)
  end subroutine check_started

  ! Wait until the last call on comm is done, and stop on an error.
  subroutine wait_for(comm)
    type(c_ptr), intent(in) :: comm
    integer(kind(ncclSuccess)) :: state
    do
      call ncclCheck(ncclCommGetAsyncError(comm, state))
      if (state /= ncclInProgress) exit
    end do
    call ncclCheck(state)
  end subroutine wait_for
end program nonblocking_example
