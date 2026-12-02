.. meta::
  :description: How to call hipFORT library routines on arrays mapped with OpenMP offload
  :keywords: hipFORT, ROCm, Fortran, OpenMP, offload, use_device_addr, amdflang, hipBLAS

*********************************
Using hipFORT with OpenMP offload
*********************************

Programs built with LLVM Flang (``amdflang`` in ROCm) and OpenMP offload often
manage GPU data with ``map`` clauses instead of ``hipMalloc`` and ``hipMemcpy``.
hipFORT routines can work directly on these mapped arrays. On a GPU without
unified memory, the library needs the device address of each array, not its host
address. The ``use_device_addr`` clause gives it.

The example on this page is adapted from one by Lynd Stringer.

The pattern
===========

This program computes ``y := alpha * x + y`` three times with
``hipblasSaxpy`` on arrays mapped to the device by OpenMP. The first two calls
use ``use_device_addr``, once through each interface. The third uses
``use_device_ptr``.

.. literalinclude:: ../../test/openmp/hipblas/test_hipblas_saxpy_device_addr.f90
   :language: fortran
   :start-at: program test_hipblas_saxpy_device_addr

The outer ``target data`` region copies ``x`` and ``y`` to the device, and copies
``y`` back to the host when it ends. In the inner region,
``use_device_addr(x, y)`` makes ``x`` and ``y`` refer to their device copies, so
hipBLAS reads and writes device memory. You can also write the two regions as
one construct,
``!$omp target data map(to: x) map(tofrom: y) use_device_addr(x, y)``.

hipBLAS routines are asynchronous. They return once the work is queued, so the
program must synchronize before the outer ``end target data``. Otherwise that
statement can copy ``y`` back before the GPU has written it. To keep it short,
the example waits for the whole device with ``hipDeviceSynchronize``. A real
program usually waits only for the handle's stream (``hipblasGetStream``,
then ``hipStreamSynchronize``).

Only arrays go in ``use_device_addr``. ``alpha`` stays on the host, and since
the handle uses the default host pointer mode, hipBLAS reads it from host
memory. To pass a device scalar instead, see :doc:`fortran-interfaces`.

The first two calls go through the same generic ``hipblasSaxpy`` but reach
different specific procedures. The first passes ``x`` and ``y`` as Fortran
arrays to the array overload, and hipFORT takes their addresses. The second
uses the raw interface, which follows the C API and only needs Fortran 2003.
Inside ``use_device_addr``, ``c_loc(x)`` is the device address, passed as a
``type(c_ptr)``.

The offload is done in a subroutine whose dummy arguments ``x(n)`` and ``y(n)``
are explicit-shape, to work around an ``amdflang`` limitation. An allocatable or
assumed-shape array carries a descriptor. With the ``amdflang`` versions tested
(ROCm 10.1 and 10.2), ``use_device_addr`` on such an array maps the descriptor
too. The host then reads the descriptor from device memory, which crashes on a
discrete GPU. Explicit-shape dummies have no descriptor and avoid the problem.
The third call shows another way, which works on the allocatables themselves.
It sets ``type(c_ptr)`` variables to ``c_loc(x)`` and ``c_loc(y)`` before the
region, lists them in ``use_device_ptr``, and passes them to the raw interface.

Build the program with the OpenMP offload flags, for example
``amdflang -fopenmp --offload-arch=gfx90a``. With CMake, link it against
``hipfort::hipblas``. Without CMake, :ref:`hipfort-without-cmake` lists the
options and the libraries to link. The hipFORT test suite builds and runs this
example when the Fortran compiler is LLVM Flang with OpenMP offload support. See
``test/openmp/README.openmp``.

If you link with ``-Wl,--gc-sections`` (see :ref:`hipfort-gc-sections`), also
link with ``-Wl,-z,nostart-stop-gc``. ``amdflang`` links with ``ld.lld``, which
by default lets ``-Wl,--gc-sections`` remove the table of offload kernels. The
program then aborts at its first ``target`` construct.

Where to call hipFORT routines
==============================

Call hipFORT routines from host code, outside ``target`` constructs, and pass
them device data as shown above. Each routine is a host API. It launches its own
GPU kernels, so it runs between OpenMP kernels, not inside one.

hipFORT has no bindings for device-side functions, the ones called from inside a
GPU kernel. Examples are the block and warp primitives of rocPRIM and hipCUB, and
the device API of rocRAND. These are C++ templates, instantiated at compile time
for each type and size. There is no fixed set of C functions to bind, and they
cannot be called from an OpenMP ``target`` region.

Unified memory
==============

On a system with unified memory, such as the MI300A, a program built with
``-fopenmp-force-usm`` can pass host arrays to the library directly. It then
needs no ``target data`` regions and no ``use_device_addr``. It still needs the
``hipDeviceSynchronize`` call before it reads the results on the host.

Run such a program with XNACK on (``HSA_XNACK=1``). With XNACK off, the GPU
cannot access host memory on demand, and the first library call faults. The same
holds for a program that passes host allocations to a library without
``-fopenmp-force-usm``. The ``test/openmp/<library>/test_*_host.f90`` programs of
the hipFORT test suite do exactly that, one per library. They only run in the
XNACK matrix described below.

To run the test suite in both XNACK modes, configure it with
``-DBUILD_TESTING=ON -DHIPFORT_XNACK_MATRIX=ON``. Every test then also runs with
``HSA_XNACK=1``. With LLVM Flang, each OpenMP offload test also runs as a
``-fopenmp-force-usm`` build. The option is off by default.
