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
! RCCL with the default config structs (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! A declared ncclConfig_t, ncclCollConfig_t, ncclSimInfo_t and
! ncclEncryptionConfig_t hold what their NCCL_*_INITIALIZER macro gives in C:
! the size of the struct, the version, NCCL_API_MAGIC, and
! NCCL_CONFIG_UNDEF_INT or a null pointer for the other fields. A communicator
! of one rank is then created with ncclCommInitRankConfig and the default
! ncclConfig_t, and an ncclAllReduceConfig with the default ncclCollConfig_t
! copies the send buffer. Both are then done again without config, which passes
! NULL for the same defaults. Needs one GPU.
!!!!!!!!!!!!!!
!
program rccl_config_default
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
  type(ncclCollConfig_t) :: coll
  type(ncclSimInfo_t) :: sim
  type(ncclEncryptionConfig_t) :: enc
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: dsend = c_null_ptr, drecv = c_null_ptr
  real(c_float), target :: hx(N), hy(N)
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rccl_config_default' (Fortran 2003 interfaces) - "

  if (config%size /= c_sizeof(config) .or. config%magic /= NCCL_API_MAGIC .or. &
      config%version /= NCCL_VERSION_CODE) call fail("ncclConfig_t header")
  if (config%blocking /= NCCL_CONFIG_UNDEF_INT .or. config%nvlsHostMode /= NCCL_CONFIG_UNDEF_INT .or. &
      c_associated(config%netName) .or. c_associated(config%commName)) call fail("ncclConfig_t fields")
  if (coll%size /= c_sizeof(coll) .or. coll%magic /= NCCL_API_MAGIC .or. &
      coll%version /= NCCL_VERSION_CODE .or. coll%minCTAs /= NCCL_CONFIG_UNDEF_INT) call fail("ncclCollConfig_t")
  if (sim%size /= c_sizeof(sim) .or. sim%version /= NCCL_VERSION_CODE) call fail("ncclSimInfo_t")
  if (enc%size /= c_sizeof(enc) .or. enc%magic /= NCCL_API_MAGIC .or. &
      enc%version /= NCCL_VERSION_CODE .or. c_associated(enc%psk)) call fail("ncclEncryptionConfig_t")

  call hipCheck(hipSetDevice(0))
  call ncclCheck(ncclGetUniqueId(id))
  call ncclCheck(ncclCommInitRankConfig(comm, 1, id, 0, config))
  if (.not. c_associated(comm)) call fail("ncclCommInitRankConfig returned a NULL communicator")

  do i = 1, N
     hx(i) = real(i, c_float)
  end do
  hy = 0
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dsend, Nbytes))
  call hipCheck(hipMalloc(drecv, Nbytes))
  call hipCheck(hipMemcpy(dsend, c_loc(hx), Nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(drecv, c_loc(hy), Nbytes, hipMemcpyHostToDevice))
  call ncclCheck(ncclAllReduceConfig(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream, coll))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(c_loc(hy), drecv, Nbytes, hipMemcpyDeviceToHost))
  if (any(hy /= hx)) call fail("ncclAllReduceConfig on one rank did not copy the send buffer")

  call ncclCheck(ncclCommDestroy(comm))

  ! Without config, which passes NULL for the same defaults.
  call ncclCheck(ncclGetUniqueId(id))
  comm = c_null_ptr
  call ncclCheck(ncclCommInitRankConfig(comm, 1, id, 0))
  if (.not. c_associated(comm)) call fail("ncclCommInitRankConfig without config returned a NULL communicator")
  hy = 0
  call hipCheck(hipMemcpy(drecv, c_loc(hy), Nbytes, hipMemcpyHostToDevice))
  call ncclCheck(ncclAllReduceConfig(dsend, drecv, cnt, ncclFloat32, ncclSum, comm, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(c_loc(hy), drecv, Nbytes, hipMemcpyDeviceToHost))
  if (any(hy /= hx)) call fail("ncclAllReduceConfig without config did not copy the send buffer")
  call ncclCheck(ncclCommDestroy(comm))

  call hipCheck(hipFree(dsend))
  call hipCheck(hipFree(drecv))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

end program rccl_config_default
