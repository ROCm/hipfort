.. meta::
  :description: RCCL examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, RCCL, NCCL, collectives, all-reduce, multi-GPU, Fortran, examples, tutorials

*************
RCCL examples
*************

`RCCL <https://rocm.docs.amd.com/projects/rccl/en/latest/>`_, the ROCm
Communication Collectives Library, runs collective operations such as all-reduce
and broadcast across GPUs, in one process or across many. Its API keeps the
names of NVIDIA's NCCL, such as ``ncclAllReduce``, ``ncclCommInitRank`` and
``ncclSum``.

Using RCCL from hipFORT
=======================

The interfaces are in the ``hipfort_rccl`` module. The data types, reduction
operations and status codes are in ``hipfort_rccl_enums``, and ``ncclUniqueId``
and ``ncclConfig_t`` in ``hipfort_rccl_types``. The status of each RCCL call is
checked with ``ncclCheck``. With a non-blocking communicator
(``config%blocking = 0`` passed to ``ncclCommInitRankConfig``), a call returns
``ncclInProgress`` until it completes: ``ncclCheck`` lets it through, and
``ncclCommGetAsyncError`` tells when the operation is done, as in
``test/f2003/rccl/rccl_nonblocking_single.f03``. The programs come from
``test/f2008/rccl`` and ``test/f2003/rccl``. :ref:`hipfort-examples` explains how they are built.

Structure of an RCCL program
============================

#. Create one communicator per GPU that takes part. A single process that
   drives several GPUs creates them all at once with ``ncclCommInitAll``. With
   one process per GPU, as in an MPI code, rank 0 creates an ``ncclUniqueId``
   with ``ncclGetUniqueId`` and sends it to the other ranks, and every rank then
   calls ``ncclCommInitRank``.
#. Allocate the device buffers and create a stream per GPU.
#. Call the collective, for example ``ncclAllReduce``, on each GPU's stream.
#. Synchronize the stream before reading the result.
#. Destroy the communicators with ``ncclCommDestroy``.

The collectives take their buffers as ``type(c_ptr)``, because the element type
is an argument (``ncclFloat32``, ``ncclFloat64``, ``ncclInt32`` and so on). Pass
a pointer from ``hipMalloc``, or ``c_loc`` of a device array. The count is a
number of elements of kind ``c_size_t``, not a number of bytes.

Collectives are asynchronous and run on the stream you pass. When one thread
issues the collectives of several GPUs, put them between ``ncclGroupStart`` and
``ncclGroupEnd``. Otherwise the first call can block, waiting for GPUs whose
calls have not been issued yet.

One communicator per GPU
========================

This program creates one communicator per visible GPU with ``ncclCommInitAll``,
which writes them into an array of communicators. Each GPU's buffer holds its
rank plus one, so a sum over all GPUs leaves ``ndev*(ndev+1)/2`` in every
element. The program needs two GPUs and reports itself as skipped with fewer.

.. literalinclude:: ../../test/f2008/rccl/rccl_allreduce_multi.f08
   :language: fortran
   :start-at: program rccl_allreduce_multi

The Fortran 2003 version, ``test/f2003/rccl/rccl_allreduce_multi.f03``, uses
``type(c_ptr)`` device pointers and allocates in bytes.

A communicator from a unique ID
===============================

Here a communicator of one rank is built the way an MPI code builds one per
rank, with ``ncclGetUniqueId`` then ``ncclCommInitRank``, which takes the
``ncclUniqueId`` by value. The program checks the size, rank and device of the
communicator, then runs ``ncclAllReduce`` and ``ncclBroadcast``. One GPU is
enough.

.. literalinclude:: ../../test/f2003/rccl/rccl_allreduce_single.f03
   :language: fortran
   :start-at: program rccl_allreduce_single

With MPI, rank 0 calls ``ncclGetUniqueId`` and broadcasts the identifier, 128
bytes long (``NCCL_UNIQUE_ID_BYTES``). Every rank then selects its GPU and
creates its communicator. This excerpt is not part of the test suite. It assumes
one rank per GPU, with ``local_rank`` the index of the rank on its node.

.. code-block:: fortran

   use mpi_f08
   type(ncclUniqueId) :: id
   type(c_ptr) :: comm
   integer :: rank, nranks, local_rank

   call MPI_Comm_rank(MPI_COMM_WORLD, rank)
   call MPI_Comm_size(MPI_COMM_WORLD, nranks)
   if (rank == 0) call ncclCheck(ncclGetUniqueId(id))
   call MPI_Bcast(id, NCCL_UNIQUE_ID_BYTES, MPI_BYTE, 0, MPI_COMM_WORLD)
   call hipCheck(hipSetDevice(local_rank))
   call ncclCheck(ncclCommInitRank(comm, nranks, id, rank))

``test/f2003/rccl/rccl_version.f03`` calls ``ncclGetVersion``, and
``ncclGetErrorString``, which returns a C string.

Where RCCL accepts a NULL pointer, the argument is optional. Omit ``config`` in
``ncclCommSplit``, ``ncclCommShrink`` and ``ncclCommGrow`` to give the new
communicator the configuration of its parent, and in
``ncclCommInitRankScalable``, ``ncclCommInitRankConfig`` and the
``nccl*Config`` collectives to use the library defaults, as
``test/f2003/rccl/rccl_comm_single.f03``,
``test/f2003/rccl/rccl_allreduce_multi.f03`` and
``test/f2003/rccl/rccl_config_default.f03`` do. Arrays, such as the unique
identifiers of ``ncclCommInitRankScalable`` and the descriptors of
``ncclWaitSignal``, are passed whole, as in
``test/f2003/rccl/rccl_signal_single.f03``.
