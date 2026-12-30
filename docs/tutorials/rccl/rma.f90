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

! One-sided communication with RCCL. Rank 0 writes its buffer into the
! window of rank 1 with ncclPutSignal, and rank 1 waits for the signal that
! comes with the data. Run with two MPI ranks, one GPU each.
program rma
  use iso_c_binding
  use mpi_f08
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types
  implicit none
  integer, parameter :: n = 1024
  integer(c_size_t), parameter :: nbytes = n * 4_c_size_t
  real(c_float), target :: h(n)
  type(MPI_Comm) :: node
  type(ncclUniqueId) :: id
  type(ncclWaitSignalDesc_t) :: desc(1)
  type(c_ptr) :: comm = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: buf = c_null_ptr, win = c_null_ptr
  integer :: rank, nranks, local_rank, i
  integer(c_int) :: ngpus
  logical :: have_gpu, have_gpus

  ! One rank per GPU, selected by the rank's index on its node.
  call MPI_Init()
  call MPI_Comm_rank(MPI_COMM_WORLD, rank)
  call MPI_Comm_size(MPI_COMM_WORLD, nranks)
  call MPI_Comm_split_type(MPI_COMM_WORLD, MPI_COMM_TYPE_SHARED, rank, MPI_INFO_NULL, node)
  call MPI_Comm_rank(node, local_rank)

  ! The example needs two ranks, one GPU each. The ranks decide together, so
  ! that none waits for a rank that stopped.
  call hipCheck(hipGetDeviceCount(ngpus))
  have_gpu = local_rank < ngpus
  call MPI_Allreduce(have_gpu, have_gpus, 1, MPI_LOGICAL, MPI_LAND, MPI_COMM_WORLD)
  if (nranks /= 2 .or. .not. have_gpus) then
     if (rank == 0) write(*,*) "SKIPPED (needs two ranks, one GPU each)"
     call MPI_Finalize()
     stop 77
  end if
  call hipCheck(hipSetDevice(local_rank))

  if (rank == 0) call ncclCheck(ncclGetUniqueId(id))
  call MPI_Bcast(id, NCCL_UNIQUE_ID_BYTES, MPI_BYTE, 0, MPI_COMM_WORLD)
  call ncclCheck(ncclCommInitRank(comm, nranks, id, rank))
  call hipCheck(hipStreamCreate(stream))

  ! Every rank allocates a buffer of the same size with ncclMemAlloc, and
  ! registers it as a window. Registration is collective. All the ranks of
  ! the communicator call it, and the window handle stands for the buffer of
  ! every rank.
  call ncclCheck(ncclMemAlloc(buf, nbytes))
  if (rank == 0) then
     h = [(real(i, c_float), i = 1, n)]
  else
     h = 0
  end if
  call hipCheck(hipMemcpy(buf, c_loc(h), nbytes, hipMemcpyHostToDevice))
  call ncclCheck(ncclCommWindowRegister(comm, buf, nbytes, win, NCCL_WIN_COLL_SYMMETRIC))

  if (rank == 0) then
     ! Write n floats from the local window into the window of rank 1, at
     ! byte offset 0, then raise signal 0 of context 0 on rank 1. Rank 1
     ! does not post a receive.
     call ncclCheck(ncclPutSignal(buf, int(n, c_size_t), ncclFloat32, 1, win, 0_c_size_t, &
                                  0, 0, 0, comm, stream))
  else if (rank == 1) then
     ! Wait for one signal from rank 0 on signal 0 of context 0. The
     ! descriptors are an array, passed whole, with their count.
     desc(1) = ncclWaitSignalDesc_t(opCnt=1, peer=0, sigIdx=0, ctx=0)
     call ncclCheck(ncclWaitSignal(1, desc, comm, stream))
  end if
  call hipCheck(hipStreamSynchronize(stream))

  if (rank == 1) then
     call hipCheck(hipMemcpy(c_loc(h), buf, nbytes, hipMemcpyDeviceToHost))
     if (any(h /= [(real(i, c_float), i = 1, n)])) then
        write(*,*) "rank 1: wrong data in the window"
        call MPI_Abort(MPI_COMM_WORLD, 1)
     end if
     write(*,*) "rank 1: received", n, "floats from rank 0"
  end if

  ! Deregistration is collective too.
  call ncclCheck(ncclCommWindowDeregister(comm, win))
  call ncclCheck(ncclMemFree(buf))
  call ncclCheck(ncclCommDestroy(comm))
  call hipCheck(hipStreamDestroy(stream))
  call MPI_Finalize()
end program rma
