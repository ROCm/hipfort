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
! RCCL buffers from ncclMemAlloc and memory windows on one rank
! (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! Creates a communicator of one rank on GPU 0, allocates its send and receive
! buffers with ncclMemAlloc and checks an ncclAllReduce (a copy on one rank)
! between them. The send buffer is then registered as a window with
! ncclCommWindowRegister (NCCL_WIN_DEFAULT). RCCL may decline the registration
! (no symmetric memory support) and return a NULL window; otherwise
! ncclWinGetUserPtr must give back the registered buffer, or NULL when the
! communicator has no symmetric support. The reduction must still be right on
! the window, which ncclCommWindowDeregister then releases before ncclMemFree
! frees the buffers.
! Needs one GPU.
!!!!!!!!!!!!!!
!
program rccl_window_single
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types

  implicit none

  integer, parameter :: N = 1024
  integer(c_size_t), parameter :: cnt = int(N, c_size_t)
  integer(c_size_t), parameter :: Nbytes = cnt * 4   ! a multiple of NCCL_WIN_REQUIRED_ALIGNMENT

  real(c_float), target :: hx(N), hy(N)
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: dsend = c_null_ptr, drecv = c_null_ptr
  type(c_ptr) :: win = c_null_ptr, user_ptr = c_null_ptr
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rccl_window_single' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call ncclCheck(ncclGetUniqueId(id))
  call ncclCheck(ncclCommInitRank(comm, 1, id, 0))

  do i = 1, N
     hx(i) = real(i, c_float)
  end do
  call hipCheck(hipStreamCreate(stream))
  call ncclCheck(ncclMemAlloc(dsend, Nbytes))
  call ncclCheck(ncclMemAlloc(drecv, Nbytes))
  if (.not. c_associated(dsend) .or. .not. c_associated(drecv)) then
     write(*,*) "FAILED! ncclMemAlloc returned NULL"
     call exit(1)
  end if
  call hipCheck(hipMemcpy(dsend, c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  call allreduce_check("ncclAllReduce on ncclMemAlloc buffers")

  call ncclCheck(ncclCommWindowRegister(comm, dsend, Nbytes, win, NCCL_WIN_DEFAULT))
  if (c_associated(win)) then
     call ncclCheck(ncclWinGetUserPtr(comm, win, user_ptr))
     if (c_associated(user_ptr)) then
        if (.not. c_associated(user_ptr, dsend)) then
           write(*,*) "FAILED! ncclWinGetUserPtr does not return the registered buffer"
           call exit(1)
        end if
     end if
  end if
  call allreduce_check("ncclAllReduce on a window")
  call ncclCheck(ncclCommWindowDeregister(comm, win))

  call ncclCheck(ncclCommDestroy(comm))
  call hipCheck(hipStreamDestroy(stream))
  call ncclCheck(ncclMemFree(dsend))
  call ncclCheck(ncclMemFree(drecv))

  write(*,*) "PASSED!"

contains

  ! A sum over one rank: the result is the input.
  subroutine allreduce_check(label)
    character(len=*), intent(in) :: label
    integer :: j
    call hipCheck(hipMemset(drecv, 0, Nbytes))
    call ncclCheck(ncclAllReduce(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream))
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

end program rccl_window_single
