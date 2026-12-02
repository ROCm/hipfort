.. meta::
  :description: HIP runtime examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, HIP, runtime, Fortran, examples, tutorials

********************
HIP runtime examples
********************

The `HIP runtime <https://rocm.docs.amd.com/projects/HIP/en/latest/>`_ manages
devices, memory, streams, events, graphs and kernel launches. The Fortran
programs below exercise each of these. Unlike most library pages, this one shows
the Fortran 2003 programs. :ref:`hipfort-examples` explains how the tests are
built.

Using the HIP runtime from hipFORT
==================================

The interfaces are in the ``hipfort`` module. The constants are in
``hipfort_enums``, the derived types in ``hipfort_types``, and the status checks
in ``hipfort_check``. A few routines have their own module, which ``hipfort``
re-exports: ``hipGetDeviceProperties`` in ``hipfort_auxiliary``,
``hipMemcpy2DAsync`` in ``hipfort_hipmemcpy`` and ``hipHostRegister`` in
``hipfort_hiphostregister``.

The programs come from ``test/f2003/hip``, except the kernel launch example,
which is in ``test/f2003/vecadd``. The programs that gain from Fortran array
pointers also have a Fortran 2008 version in ``test/f2008/hip``
(``test/f2008/vecadd`` for the kernel launch). That directory also has tests
with no Fortran 2003 version, such as ``malloc_failure.f08``, which checks that
a failed ``hipMalloc`` leaves the pointer unassociated.

In the Fortran 2003 programs, device memory is a ``type(c_ptr)`` and sizes are
byte counts, as in ``hipMalloc(dx, nbytes)`` and
``hipMemcpy(dx, c_loc(hx(1)), nbytes, hipMemcpyHostToDevice)``. The array
overloads take a Fortran array pointer and a shape instead, as in
``hipMalloc(dx, n)`` or ``hipMalloc(dx, source=hx)``. As in the math libraries,
these overloads only exist when the Fortran 2008 interfaces are enabled. A build
with ``-DHIPFORT_USE_FPOINTER_INTERFACES=OFF`` only has the ``type(c_ptr)``
forms.

The array overloads also take lower bounds. ``hipMalloc(dp, dims=[m,n],
lbounds=[0,0])`` returns a pointer indexed from ``(0,0)``, and ``hipFree(dp)``
releases it. ``test/f2008/hip/malloc_lbounds.f08``, which has no Fortran 2003
version, checks the bounds and frees both device and pinned host arrays
indexed from zero.

Status codes and callbacks
==========================

On failure, ``hipCheck`` prints the status name and code, for example
``HIP ERROR: hipErrorInvalidDevice (code 101)``, then stops with exit code 1.
Some calls keep their status in a variable instead. This happens when a
non-success status is expected, such as ``hipEventQuery`` returning
``hipErrorNotReady``. It also happens when the error is what the program tests,
such as the invalid ``hipSetDevice`` in the error handling example.

Declare status variables as ``integer(kind(hipSuccess))``, so that they have the
kind the interfaces return.

Host callbacks and kernel stubs are passed as ``c_funloc`` of a procedure
declared ``bind(c)``.

Device management
=================

The program counts the visible GPUs, selects one for the calling thread, and
reads its limits and free memory.

.. literalinclude:: ../../test/f2003/hip/device_management.f03
   :language: fortran
   :start-at: program device_management

``hipGetDeviceProperties`` returns the same information in one
``hipDeviceProp_t`` structure. ``test/f2003/hip/device_properties.f03`` reads it
and compares a few fields with ``hipDeviceGetAttribute``.

Memory copies and fills
=======================

Besides ``hipMemcpy`` and ``hipMemset``, the runtime has pitched
two-dimensional operations, typed fills, and asynchronous forms that take
a stream.

.. literalinclude:: ../../test/f2003/hip/memory_ops.f03
   :language: fortran
   :start-at: program memory_ops

``test/f2003/hip/memcpy2d.f03`` covers ``hipMemcpy2D`` on a column-major matrix,
and ``test/f2003/hip/memcpy_async.f03`` covers ``hipMemcpyAsync`` and
``hipMemcpyWithStream``.

Pinned and managed memory
=========================

``hipHostMalloc`` allocates page-locked host memory. The GPU copies to and
from it without a staging buffer.

.. literalinclude:: ../../test/f2003/hip/host_malloc.f03
   :language: fortran
   :start-at: program host_malloc

``hipHostRegister`` page-locks an existing host array in place
(``test/f2003/hip/host_register.f03``). ``hipMallocManaged``
(``test/f2003/hip/malloc_managed.f03``) allocates memory that the host and the
device both address directly. ``test/f2003/hip/mem_advise.f03`` adds migration
hints to it. ``test/f2003/hip/pointer_attributes.f03`` queries which of the
three kinds a pointer belongs to.

Virtual memory management
=========================

The virtual memory API separates an address range from the physical memory
behind it. You reserve a range, create a physical allocation, map it onto the
range, then give the device access. An allocation can then grow without
changing the pointer the program already holds.

.. literalinclude:: ../../test/f2003/hip/virtual_memory.f03
   :language: fortran
   :start-at: program virtual_memory

Stream-ordered allocation
=========================

``hipMallocAsync`` and ``hipFreeAsync`` allocate and free device memory in
stream order, from a memory pool. Each device has a default pool, returned by
``hipDeviceGetDefaultMemPool``. The program checks with ``hipMemPoolGetAccess``
that device 0 has read and write access to its default pool. It then takes
1 MiB on a stream, copies a pattern to it and back, and frees it on the same
stream.

.. literalinclude:: ../../test/f2003/hip/mem_pool.f03
   :language: fortran
   :start-at: program mem_pool

Streams
=======

Work queued on one stream runs in order, and work on different streams may
overlap. A stream can be created with flags, and with a priority in the range
the device reports.

.. literalinclude:: ../../test/f2003/hip/stream_flags.f03
   :language: fortran
   :start-at: program stream_flags

``test/f2003/hip/stream.f03`` shows the basic create, synchronize and destroy
sequence.

Host functions on a stream
==========================

``hipStreamAddCallback`` and ``hipLaunchHostFunc`` run a host procedure once the
work queued before it on the stream is done.

.. literalinclude:: ../../test/f2003/hip/stream_callback.f03
   :language: fortran
   :start-at: program stream_callback

Events
======

Events mark a point in a stream. They time device work and make one stream wait
for another.

.. literalinclude:: ../../test/f2003/hip/event_timing.f03
   :language: fortran
   :start-at: program event_timing

``test/f2003/hip/event.f03`` shows the shorter form: record, synchronize and
read the elapsed time.

Graphs
======

A graph records a sequence of operations and their dependencies once. Later
runs of the graph skip the launch overhead of each call. The simplest way to
build a graph is to capture a stream.

.. literalinclude:: ../../test/f2003/hip/graph.f03
   :language: fortran
   :start-at: program test_graph

A graph can also be built node by node, with explicit dependencies.

.. literalinclude:: ../../test/f2003/hip/graph_nodes.f03
   :language: fortran
   :start-at: program graph_nodes

``test/f2003/hip/graph_memset_node.f03`` adds a memset node from a
``hipMemsetParams`` structure, and ``test/f2003/hip/graph_empty_node.f03``
builds a diamond shape that fans out from an empty node and rejoins at the
device-to-host copy.

Inspecting a stream capture
===========================

During a capture, the work queued on the stream is recorded into a graph
instead of running. ``hipStreamIsCapturing`` and ``hipStreamGetCaptureInfo``
return the capture status, and ``hipStreamGetCaptureInfo_v2`` also returns the
graph being built and its current dependencies. The program queries the status
before, during and after the capture of one memset. It then adds an empty node
to the captured graph and checks the type of both nodes with
``hipGraphNodeGetType``.

.. literalinclude:: ../../test/f2003/hip/stream_capture_info.f03
   :language: fortran
   :start-at: program stream_capture_info

The outputs of ``hipStreamGetCaptureInfo_v2`` after the status are optional
arguments, and an omitted one is passed to HIP as a null pointer.
``test/f2003/hip/stream_capture_info_spt_opt.f03`` calls it that way, together
with the per-thread forms ``hipStreamGetCaptureInfo_spt`` and
``hipStreamGetCaptureInfo_v2_spt``.

Launching a kernel
==================

The kernels are written in HIP C++. The Fortran program calls a small
``bind(c)`` launcher, built by the HIP compiler next to it.

.. literalinclude:: ../../test/f2003/vecadd/main.f03
   :language: fortran
   :start-at: program fortran_hip

The kernel and its launcher:

.. literalinclude:: ../../test/f2003/vecadd/hip_implementation.cpp
   :language: cpp
   :start-at: #include <hip/hip_runtime.h>

Loading a code object
=====================

The module API loads a kernel from a code object at run time, so no HIP C++ is
linked into the Fortran program. Build the code object with ``hipcc --genco``
and look up the kernel by its mangled name.

.. literalinclude:: ../../test/f2003/hip/module_kernel.f03
   :language: fortran
   :start-at: program module_kernel

``test/f2003/hip/library_module.f03`` loads the same code object with
``hipLibraryLoadFromFile``. It gets the module behind the library with
``hipLibraryGetModule``, lists its kernels with ``hipModuleEnumerateFunctions``
and launches the one it finds.

Occupancy
=========

The occupancy calculator reports how many blocks of a given size fit at once
on a compute unit, and suggests the block size with the highest occupancy. Both
routines take the host stub of a kernel.

.. literalinclude:: ../../test/f2003/hip/occupancy.f03
   :language: fortran
   :start-at: program occupancy

``hipModuleOccupancyMaxActiveBlocksPerMultiprocessor`` answers the same
question for a kernel loaded from a code object.

Cooperative launch
==================

In a cooperative launch, all the blocks of the grid are resident at the same
time, so the kernel can synchronize across the whole grid. The grid size is then
limited to the occupancy of the kernel times the number of compute units. A
larger grid is rejected.

.. literalinclude:: ../../test/f2003/hip/cooperative_launch.f03
   :language: fortran
   :start-at: program cooperative_launch

Error handling and version queries
==================================

HIP records the last error of each thread. ``hipPeekAtLastError`` reads it,
and ``hipGetLastError`` reads and clears it. Any status code has a short name
and a description.

.. literalinclude:: ../../test/f2003/hip/error_version.f03
   :language: fortran
   :start-at: program error_version

Peer access
===========

On a host with several GPUs, one device can address the memory of another
once peer access is enabled between them.

.. literalinclude:: ../../test/f2003/hip/peer_access.f03
   :language: fortran
   :start-at: program peer_access

Copies between GPUs
===================

``hipMemcpyPeer`` and ``hipMemcpyPeerAsync`` copy between the memory of two
devices, with or without peer access. Peer access only changes the path the
data takes. The program copies a buffer from GPU 0 to GPU 1 and back to a
second buffer on GPU 0, checking the data each time. It also checks that
``hipDeviceGetP2PAttribute`` agrees with ``hipDeviceCanAccessPeer``.

With fewer than two GPUs, the program stops with exit code 77, which CTest
reports as a skipped test.

.. literalinclude:: ../../test/f2003/hip/peer_copy.f03
   :language: fortran
   :start-at: program peer_copy
