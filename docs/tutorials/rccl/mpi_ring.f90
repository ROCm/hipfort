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

! One MPI rank per GPU. Every rank sends its buffer to the next rank with RCCL.
program rccl_mpi_ring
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
  integer :: rank, nranks, local_rank, next, prev
  type(ncclUniqueId) :: id
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  real(c_float), pointer :: dsend(:) => null(), drecv(:) => null()
  real(c_float) :: hx(n)

  ! Same setup as mpi_allreduce, with one GPU per rank and one RCCL communicator.
  call MPI_Init()
  call MPI_Comm_rank(MPI_COMM_WORLD, rank)
  call MPI_Comm_size(MPI_COMM_WORLD, nranks)
  call MPI_Comm_split_type(MPI_COMM_WORLD, MPI_COMM_TYPE_SHARED, rank, MPI_INFO_NULL, node_comm)
  call MPI_Comm_rank(node_comm, local_rank)
  call hipCheck(hipSetDevice(local_rank))
  if (rank == 0) call ncclCheck(ncclGetUniqueId(id))
  call MPI_Bcast(id, NCCL_UNIQUE_ID_BYTES, MPI_BYTE, 0, MPI_COMM_WORLD)
  call ncclCheck(ncclCommInitRank(comm, nranks, id, rank))

  call hipCheck(hipStreamCreate(stream))
  hx = real(rank, c_float)
  call hipCheck(hipMalloc(dsend, int(n, c_size_t)))
  call hipCheck(hipMalloc(drecv, int(n, c_size_t)))
  call hipCheck(hipMemcpy(dsend, hx, hipMemcpyHostToDevice))

  ! Send to the next rank and receive from the previous one. Both calls go in
  ! one group, so that RCCL starts them together. A send waits for the matching
  ! receive on the peer, and outside a group the ranks would wait on each other.
  next = modulo(rank + 1, nranks)
  prev = modulo(rank - 1, nranks)
  call ncclCheck(ncclGroupStart())
  call ncclCheck(ncclSend(c_loc(dsend), int(n, c_size_t), ncclFloat32, next, comm, stream))
  call ncclCheck(ncclRecv(c_loc(drecv), int(n, c_size_t), ncclFloat32, prev, comm, stream))
  call ncclCheck(ncclGroupEnd())
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipMemcpy(hx, drecv, hipMemcpyDeviceToHost))

  if (any(hx /= real(prev, c_float))) error stop "wrong data from the previous rank"
  write(*,"(a,i0,a,i0,a)") "rank ", rank, ": received from rank ", prev, ", PASSED"

  call ncclCheck(ncclCommDestroy(comm))
  call hipCheck(hipFree(dsend))
  call hipCheck(hipFree(drecv))
  call hipCheck(hipStreamDestroy(stream))
  call MPI_Finalize()
end program rccl_mpi_ring
