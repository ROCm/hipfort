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

! One MPI rank per GPU. Every rank adds its buffer to the others' with RCCL.
! A program that uses mpi_f08 cannot have the name of an MPI routine, hence
! rccl_mpi_allreduce and not mpi_allreduce.
program rccl_mpi_allreduce
  use iso_c_binding
  use mpi_f08
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types
  implicit none

  integer, parameter :: n = 1024
  type(MPI_Comm) :: node_comm
  integer :: rank, nranks, local_rank
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  real(c_float), pointer :: dx(:) => null()
  real(c_float) :: hx(n)

  call MPI_Init()
  call MPI_Comm_rank(MPI_COMM_WORLD, rank)
  call MPI_Comm_size(MPI_COMM_WORLD, nranks)

  ! Each rank drives one GPU, given by the rank's index among the ranks of its node.
  call MPI_Comm_split_type(MPI_COMM_WORLD, MPI_COMM_TYPE_SHARED, rank, MPI_INFO_NULL, node_comm)
  call MPI_Comm_rank(node_comm, local_rank)
  call hipCheck(hipSetDevice(local_rank))

  ! Rank 0 creates the identifier of the RCCL communicator and MPI sends it to
  ! the others. It is an opaque block of NCCL_UNIQUE_ID_BYTES bytes.
  if (rank == 0) call ncclCheck(ncclGetUniqueId(id))
  call MPI_Bcast(id, NCCL_UNIQUE_ID_BYTES, MPI_BYTE, 0, MPI_COMM_WORLD)

  ! Every rank joins the communicator with the same identifier and its own rank.
  call ncclCheck(ncclCommInitRank(comm, nranks, id, rank))

  ! The device buffer holds rank + 1 on each rank.
  call hipCheck(hipStreamCreate(stream))
  hx = real(rank + 1, c_float)
  call hipCheck(hipMalloc(dx, int(n, c_size_t)))
  call hipCheck(hipMemcpy(dx, hx, hipMemcpyHostToDevice))

  ! Sum over all ranks, in place. The collective is queued on the stream, so
  ! wait for the stream before reading the result.
  call ncclCheck(ncclAllReduce(c_loc(dx), c_loc(dx), int(n, c_size_t), ncclFloat32, ncclSum, comm, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(hx, dx, hipMemcpyDeviceToHost))

  ! 1 + 2 + ... + nranks
  if (any(hx /= real(nranks * (nranks + 1) / 2, c_float))) error stop "wrong sum"
  write(*,"(a,i0,a)") "rank ", rank, ": PASSED"

  call ncclCheck(ncclCommDestroy(comm))
  call hipCheck(hipFree(dx))
  call hipCheck(hipStreamDestroy(stream))
  call MPI_Finalize()
end program rccl_mpi_allreduce
