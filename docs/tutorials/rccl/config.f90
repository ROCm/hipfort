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

program config_example
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types
  implicit none
  ! RCCL keeps a pointer to the name, so it must outlive the communicator.
  character(kind=c_char, len=9), target :: comm_name = "tutorial" // c_null_char
  type(ncclConfig_t) :: config
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, comm_default = c_null_ptr
  integer(c_int) :: nranks

  call hipCheck(hipSetDevice(0))

  ! config already holds NCCL_CONFIG_INITIALIZER: set only what you change.
  config%commName = c_loc(comm_name)
  config%maxCTAs = 16
  call ncclCheck(ncclGetUniqueId(id))
  call ncclCheck(ncclCommInitRankConfig(comm, 1, id, 0, config))

  ! Without config, the communicator gets the library defaults.
  call ncclCheck(ncclGetUniqueId(id))
  call ncclCheck(ncclCommInitRankConfig(comm_default, 1, id, 0))

  call ncclCheck(ncclCommCount(comm, nranks))
  if (nranks /= 1) error stop "wrong communicator size"

  call ncclCheck(ncclCommDestroy(comm))
  call ncclCheck(ncclCommDestroy(comm_default))
  print *, "PASSED"
end program config_example
