.. meta::
  :description: RCCL examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, RCCL, NCCL, collectives, all-reduce, multi-GPU, MPI, one-sided, Fortran, examples, tutorials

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
checked with ``ncclCheck``, from ``hipfort_check``. The programs of this page
are in ``docs/tutorials/rccl``. They are built and run with the other tests, the
MPI ones when CMake finds an MPI that works with the Fortran compiler. Each
section also names the test of ``test/f2003/rccl`` that covers the same routines
in more detail.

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

One rank per GPU with MPI
=========================

In an MPI code, each rank usually drives one GPU, chosen from its rank on the
node. Rank 0 creates the identifier of the RCCL communicator with
``ncclGetUniqueId``, and ``MPI_Bcast`` sends it to the other ranks as
``NCCL_UNIQUE_ID_BYTES`` bytes. Each rank then joins the communicator with
``ncclCommInitRank``, passing the same identifier and its own rank. The
collectives run on a HIP stream, so synchronize it before reading the result.

This program adds the buffers of all ranks with ``ncclAllReduce``, in place.
The buffers are Fortran 2008 device arrays from ``hipMalloc``, passed to RCCL
with ``c_loc``. Build it with the MPI compiler wrapper and the same Fortran
compiler as hipFORT, and run it with one rank per GPU, for example
``mpirun -np 2 ./mpi_allreduce``.

.. literalinclude:: rccl/mpi_allreduce.f90
   :language: fortran
   :start-at: ! One MPI rank per GPU

A program that uses ``mpi_f08`` cannot be named after an MPI routine, such as
``mpi_allreduce``, hence ``rccl_mpi_allreduce``.

One process for several GPUs
============================

A single process can also drive several GPUs. ``ncclCommInitAll`` creates one
communicator per GPU at once, in an array. The process then issues the calls of
every GPU between ``ncclGroupStart`` and ``ncclGroupEnd``. Otherwise the first
call can block, waiting for GPUs whose calls have not been issued yet. Each
GPU's buffer holds its rank plus one, so a sum over all GPUs leaves
``ndev*(ndev+1)/2`` in every element. The program needs two GPUs and reports
itself as skipped with fewer.

.. literalinclude:: ../../test/f2008/rccl/rccl_allreduce_multi.f08
   :language: fortran
   :start-at: program rccl_allreduce_multi

The Fortran 2003 version, ``test/f2003/rccl/rccl_allreduce_multi.f03``, uses
``type(c_ptr)`` device pointers and allocates in bytes.

What each collective computes
=============================

``count`` is always a number of elements of kind ``c_size_t``, never a number of
bytes. For the collectives that give each rank one block, ``count`` is the size
of one block, not of the whole buffer. In this table, ``nranks`` is the size of
the communicator.

.. list-table::
   :header-rows: 1
   :widths: 22 40 18 20

   * - Collective
     - Result
     - ``count``
     - Send and receive sizes
   * - ``ncclAllReduce``
     - Every rank gets the reduction of all the send buffers.
     - per rank
     - ``count`` and ``count``
   * - ``ncclBroadcast``
     - Every rank gets the send buffer of the root.
     - per rank
     - ``count`` (read on the root only) and ``count``
   * - ``ncclReduce``
     - The root gets the reduction of all the send buffers. The other ranks'
       receive buffers are not written.
     - per rank
     - ``count`` and ``count`` (written on the root only)
   * - ``ncclAllGather``
     - Every rank gets all the send buffers, one after the other, rank ``j``'s
       at offset ``j*count``.
     - sent by each rank
     - ``count`` and ``nranks*count``
   * - ``ncclReduceScatter``
     - The send buffers are reduced, and rank ``j`` gets block ``j`` of the
       result.
     - received by each rank
     - ``nranks*count`` and ``count``
   * - ``ncclAlltoAll``
     - Block ``j`` of rank ``r``'s send buffer goes to rank ``j``, which stores
       it as its block ``r``.
     - per peer
     - ``nranks*count`` and ``nranks*count``
   * - ``ncclGather``
     - The root gets all the send buffers, rank ``j``'s at offset ``j*count``.
     - sent by each rank
     - ``count`` and ``nranks*count`` (root only)
   * - ``ncclScatter``
     - Block ``j`` of the root's send buffer goes to rank ``j``.
     - received by each rank
     - ``nranks*count`` (root only) and ``count``

For example, with two ranks and blocks of three elements, ``ncclReduceScatter``
sums the six-element send buffers and gives elements 1 to 3 of the sum to rank 0
and elements 4 to 6 to rank 1:

.. code-block:: fortran

   integer(c_size_t), parameter :: n = 3   ! elements each rank receives
   type(c_ptr) :: dsend, drecv             ! dsend: 2*n elements, drecv: n

   ! Rank 0 sends 101, ..., 106 and rank 1 sends 201, ..., 206.
   call ncclCheck(ncclReduceScatter(dsend, drecv, n, ncclFloat32, ncclSum, comm, stream))
   call hipCheck(hipStreamSynchronize(stream))
   ! Rank 0 now holds 302, 304, 306 and rank 1 holds 308, 310, 312.

``ncclAlltoAllv`` takes a count and a displacement per peer, in host arrays
passed with ``c_loc``. ``ncclAllReduceWithBias`` adds a device buffer to the
result, and ``ncclRedOpCreatePreMulSum`` makes a reduction that multiplies each
input by a scalar before the sum. ``test/f2003/rccl/rccl_collectives_single.f03``
calls each of them.

Sending and receiving
=====================

``ncclSend`` and ``ncclRecv`` exchange a buffer between two ranks. Here each
rank sends to the next rank and receives from the previous one. A send waits
for the matching receive on the peer, so post both calls in one group, between
``ncclGroupStart`` and ``ncclGroupEnd``. Otherwise the ranks wait on each other.
The setup is the one of `One rank per GPU with MPI`_.

.. literalinclude:: rccl/mpi_ring.f90
   :language: fortran
   :start-at: ! Send to the next rank
   :end-before: call ncclCheck(ncclCommDestroy(comm))

The complete program is ``docs/tutorials/rccl/mpi_ring.f90``.

Configuring a communicator
==========================

A declared ``ncclConfig_t`` already holds what ``NCCL_CONFIG_INITIALIZER`` gives
in C, with every attribute left to RCCL. Set only the fields you want to change,
here the name and the maximum number of CTAs, and pass the structure to
``ncclCommInitRankConfig``. RCCL copies the structure but keeps the pointer to
the name, so the name must live as long as the communicator. Without
``config``, the communicator gets the library defaults.

.. literalinclude:: rccl/config.f90
   :language: fortran
   :start-at: program config_example

``ncclCollConfig_t``, the per-call configuration of the ``nccl*Config``
collectives such as ``ncclAllReduceConfig``, works the same way, and is also
optional. ``test/f2003/rccl/rccl_config_default.f03`` checks the default values
of the configuration types.

Non-blocking communicators
==========================

With ``config%blocking = 0``, RCCL calls on the communicator return as soon as
possible. A call that has not finished returns ``ncclInProgress``, which is not
an error. Before the next call on the communicator, poll
``ncclCommGetAsyncError`` until the state is no longer ``ncclInProgress``, then
check it like any status. The GPU work of a collective is still asynchronous on
its stream, so synchronize the stream before reading the result.
``ncclCommFinalize`` also returns ``ncclInProgress``, so wait for it before
``ncclCommDestroy``.

.. literalinclude:: rccl/nonblocking.f90
   :language: fortran
   :start-at: program nonblocking_example

The loop in ``wait_for`` spins. A real code can do other work between two
polls.

Splitting and ending communicators
==================================

``ncclCommSplit`` makes new communicators from the ranks of an existing one. The
ranks that pass the same ``color`` end up in the same new communicator, ordered
by ``key``. All the ranks of the parent take part in the call, so a thread that
drives several GPUs groups their calls. With a ``config``, the new communicator
gets those attributes. Without it, it inherits the configuration of its parent.

End a communicator normally with ``ncclCommFinalize``, which waits for its
pending work, then ``ncclCommDestroy``. Use ``ncclCommAbort`` after an error,
since it frees the communicator at once, without waiting for the pending work or
the other ranks. This program needs two GPUs, and reports itself as skipped
with fewer.

.. literalinclude:: rccl/split.f90
   :language: fortran
   :start-at: program split_example

``test/f2003/rccl/rccl_comm_single.f03`` also covers ``ncclCommRegister``,
``ncclCommSuspend`` and ``ncclCommResume``, ``ncclCommRevoke``, and
``ncclCommInitRankScalable``, which takes its unique identifiers as an array
passed whole.

One-sided communication
=======================

One-sided operations let a rank write into another rank's memory without a
matching receive. Each rank allocates a buffer of the same size with
``ncclMemAlloc`` and registers it with ``ncclCommWindowRegister``. Registration
is collective, and the window handle it returns stands for that buffer on every
rank, so a rank passes its own handle to name the peer's window.

``ncclPutSignal`` copies ``count`` elements from a buffer inside the local
window to a byte offset in the peer's window, then raises signal ``sigIdx`` of
context ``ctx`` on the peer. The peer waits with ``ncclWaitSignal``, which takes
an array of ``ncclWaitSignalDesc_t`` passed whole, each saying how many signals
(``opCnt``) to wait for from which peer, signal and context. It then reads the
data once its stream is synchronized.

Use one process per GPU, as with MPI, and register with
``NCCL_WIN_COLL_SYMMETRIC``, which systems with symmetric memory require. Free
the buffers with ``ncclMemFree``, after ``ncclCommWindowDeregister``, which is
collective too. The program runs on two ranks, one GPU each, and reports
itself as skipped otherwise.

.. literalinclude:: rccl/rma.f90
   :language: fortran
   :start-at: ! Every rank allocates a buffer of the same size

The complete program is ``docs/tutorials/rccl/rma.f90``. ``ncclSignal`` raises a
signal without data. Before the first window is registered, it needs
``config%rmaEagerInit = 1``, as in ``test/f2003/rccl/rccl_signal_single.f03``.

Version, errors and parameters
==============================

``test/f2003/rccl/rccl_version.f03`` calls ``ncclGetVersion``, and
``ncclGetErrorString``, which returns a C string. After an error,
``ncclGetLastError`` gives the last message of a communicator, and
``ncclCommGetAsyncError`` the state of its background work.
``test/f2003/rccl/rccl_param.f03`` reads RCCL's runtime parameters with
``ncclParamBind`` and the typed getters such as ``ncclParamGetU32`` and
``ncclParamGetStr``.
