.. meta::
  :description: hipFFT examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipFFT, FFT, Fortran, examples, tutorials

***************
hipFFT examples
***************

`hipFFT <https://rocm.docs.amd.com/projects/hipFFT/en/latest/>`_ runs its
transforms with rocFFT and exposes them through an API that follows cuFFT. The
examples go from a one-dimensional transform to multi-GPU transforms with the Xt
API. The FFT background (normalization, Hermitian symmetry of real transforms)
is the same as for rocFFT and is explained on the
:doc:`rocFFT examples <rocfft-examples>` page. For FFTW3-compatible code, see the
:doc:`hipFFTW examples <hipfftw-examples>`.

Using hipFFT from hipFORT
=========================

The interfaces are in the ``hipfort_hipfft`` module, and the constants in
``hipfort_hipfft_enums``. The Xt and multi-process APIs are in a separate
``hipfort_hipfftxt`` module, as CUDA Fortran does with ``cufft`` and
``cufftXt``. ``hipfort_hipfftxt`` uses ``hipfort_hipfft``, so
``use hipfort_hipfftxt`` alone gives the whole hipFFT API. It also uses
``hipfort_hipfftxt_types``, which holds the ``hipLibXtDesc`` and ``hipXtDesc``
types, and ``hipfort_hipfftxt_enums``, which holds the Xt constants
(``HIPFFT_XT_FORMAT_INPLACE``, ``HIPFFT_COPY_HOST_TO_DEVICE``, ...).

On the CMake side, the Xt API is a component of its own: add ``hipfftxt`` to
``find_package`` and link to ``hipfort::hipfftxt``. The Xt programs exist only in
Fortran 2003, in ``test/f2003/hipfftxt``. The other programs come from
``test/f2008/hipfft`` and are built as described in :ref:`hipfort-examples`.

Plans and transform types
=========================

The call sequence is the one of cuFFT:

#. Create a plan with ``hipfftPlan1d``, ``hipfftPlan2d``, ``hipfftPlan3d`` or
   ``hipfftPlanMany``. It takes the transform lengths and the transform type.
   ``hipfftPlan1d`` and ``hipfftPlanMany`` also take a batch count.
   ``hipfftPlan2d`` and ``hipfftPlan3d`` always describe a single transform.
#. Run the transform with the ``hipfftExec`` routine for the plan type:
   ``hipfftExecZ2Z`` and ``hipfftExecC2C`` for complex-to-complex,
   ``hipfftExecD2Z`` and ``hipfftExecR2C`` for real-to-complex,
   ``hipfftExecZ2D`` and ``hipfftExecC2R`` for complex-to-real.
#. Release the plan with ``hipfftDestroy``.

There is no precision argument. ``HIPFFT_Z2Z`` and ``HIPFFT_D2Z`` are double
precision, ``HIPFFT_C2C`` and ``HIPFFT_R2C`` are single precision. The type also
fixes the direction of a real transform. A complex-to-complex transform takes
it as an argument, ``HIPFFT_FORWARD`` or ``HIPFFT_BACKWARD``.

As with rocFFT, a forward then inverse transform of length ``N`` returns ``N``
times the input, and a real transform stores ``N/2 + 1`` complex values. The
order of the lengths is where the two libraries differ. Multi-dimensional hipFFT
plans take them in C order, with the **last** dimension contiguous, while rocFFT
takes the fastest-varying dimension first.

Complex-to-complex transform
============================

This program runs a one-dimensional complex-to-complex transform in double
precision, in place and on one signal. It runs a forward then an inverse
transform and checks that the result is ``N`` times the input.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_c2c_1d_z.f08
   :language: fortran
   :start-at: program hipfft_c2c_1d_z

A single-precision transform uses ``HIPFFT_C2C`` and ``complex(4)`` host data,
as in ``test/f2008/hipfft/hipfft_c2c_1d_c.f08``.

Real-to-complex and complex-to-real transforms
==============================================

Real transforms use ``HIPFFT_D2Z`` and ``HIPFFT_Z2D``. The complex buffer holds
``N/2 + 1`` elements.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_r2c_c2r_1d_d.f08
   :language: fortran
   :start-at: program hipfft_r2c_c2r_1d_d

``test/f2008/hipfft/hipfft_r2c_c2r_1d_s.f08`` does the same in single
precision, with ``HIPFFT_R2C`` and ``HIPFFT_C2R``.

Multi-dimensional transforms
============================

A two-dimensional transform uses ``hipfftPlan2d``. hipFFT takes the
dimensions in C order, the last one contiguous, so a Fortran array
``a(Nx, Ny)`` needs ``hipfftPlan2d(plan, Ny, Nx, type)``. The program checks
the order with a single harmonic, whose peak lands in a known bin.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_c2c_2d_z.f08
   :language: fortran
   :start-at: program hipfft_c2c_2d_z

``test/f2008/hipfft/hipfft_c2c_3d_z.f08`` does the same in three dimensions,
with ``hipfftPlan3d``.

Batched transforms
==================

``hipfftPlanMany`` transforms many signals with one plan, given the batch
count. The ``inembed`` and ``onembed`` arrays describe the memory layout. Null
pointers select the contiguous default.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_c2c_1d_batched_z.f08
   :language: fortran
   :start-at: program hipfft_c2c_1d_batched_z

Advanced data layout
====================

``hipfftPlanMany`` also describes strided and interleaved data. The stride is
the gap between two consecutive elements of one transform. The distance is the
gap between the starts of two consecutive transforms. This program batches a
two-dimensional transform.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_planmany_2d_z2z.f08
   :language: fortran
   :start-at: program hipfft_planmany_2d_z2z

Querying the work area size
===========================

hipFFT needs scratch memory, and its size depends on the transform.
``hipfftEstimate1d`` and the related routines give an upper bound before any
plan exists. ``hipfftGetSize1d`` and the related routines refine it for a given
handle and set of parameters. ``hipfftGetSize`` gives the exact size for a plan
that is already made.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_estimate_getsize_d.f08
   :language: fortran
   :start-at: program hipfft_estimate_getsize_d

Managing the work area
======================

A plan allocates its own work area by default. To give your own buffer, call
``hipfftSetAutoAllocation`` with ``0`` before making the plan, then
``hipfftSetWorkArea``. Several plans can then share one allocation, and the
application decides when the memory is allocated. Such plans are built with
``hipfftCreate`` and ``hipfftMakePlanMany`` instead of ``hipfftPlanMany``.
Auto-allocation has to be turned off between these two calls, and the work area
size is only known once ``hipfftMakePlanMany`` has returned it.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_makeplanmany_z.f08
   :language: fortran
   :start-at: program hipfft_makeplanmany_z

Running on HIP streams
======================

hipFFT runs on the null stream by default. To overlap independent transforms,
attach your own stream to a plan with ``hipfftSetStream``. Synchronize each
stream before reading its results. This program runs two plans, each on its own
stream. Their inputs have different harmonics, so a swapped stream would show
in the output.

.. literalinclude:: ../../test/f2008/hipfft/hipfft_setstream_z.f08
   :language: fortran
   :start-at: program hipfft_setstream_z

Transforms on hipDataType with the Xt API
=========================================

``hipfftXtMakePlanMany`` describes a batched transform like
``hipfftMakePlanMany``, with two differences. It takes 64-bit lengths, strides
and distances. It also gives the input, output and execution data types as
``hipDataType`` values (``HIP_C_32F``, ``HIP_C_64F``, ``HIP_R_32F``, ...)
instead of a transform type. ``hipfftXtGetSizeMany`` returns the work area size
for the same parameters. ``hipfftXtExec`` runs the plan for any data types, and
takes the direction of complex transforms.

.. literalinclude:: ../../test/f2003/hipfftxt/hipfftxt_makeplanmany_c.f03
   :language: fortran
   :start-at: program hipfftxt_makeplanmany_c

Multi-GPU transforms
====================

A plan can be spread over several GPUs of the same process. The data is then
in a descriptor that hipFFT allocates and distributes, not in your own buffer.
The steps are the following.

#. Create an empty plan with ``hipfftCreate``. List the GPUs with
   ``hipfftXtSetGPUs`` **before** making the plan.
#. Make the plan with ``hipfftMakePlan2d``, ``hipfftMakePlan3d`` or
   ``hipfftMakePlanMany``. A multi-GPU plan writes one work area size per GPU.
   Use the ``type(c_ptr)`` form and pass ``c_loc`` of an
   ``integer(c_size_t), target`` array with one entry per GPU. The form that
   takes an ``integer(c_size_t)`` variable is for a plan on one GPU.
#. Allocate the data with ``hipfftXtMalloc``. It returns the address of a
   ``hipLibXtDesc`` in a ``type(c_ptr)``.
#. Copy the host data in and out with ``hipfftXtMemcpy``, with that
   ``type(c_ptr)`` on the device side. Run the transform with the
   ``hipfftXtExecDescriptor`` routine for the plan type
   (``hipfftXtExecDescriptorZ2Z``, ``hipfftXtExecDescriptorC2C``, ...).
#. Release the descriptor with ``hipfftXtFree``, then the plan with
   ``hipfftDestroy``.

hipFFT owns the descriptor. Use ``c_f_pointer`` to associate a
``type(hipLibXtDesc), pointer`` with the address returned by
``hipfftXtMalloc``, and pass that pointer to ``hipfftXtExecDescriptor*`` and
``hipfftXtFree``. Never pass a copy of the type, or ``hipfftXtFree`` releases
the wrong address. In the same way, the ``descriptor`` field leads to a
``hipXtDesc``. Its ``nGPUs``, ``GPUs``, ``data`` and ``size`` fields tell where
each part of the data is.

On AMD GPUs, a descriptor needs a plan over two or more GPUs, and unbatched
one-dimensional transforms are not supported. This program runs a
two-dimensional transform on two GPUs, forward then inverse, and compares the
result with the input. On a machine with fewer than two GPUs, it says so and the
test is skipped.

.. literalinclude:: ../../test/f2003/hipfftxt/hipfftxt_descriptor_z.f03
   :language: fortran
   :start-at: program hipfftxt_descriptor_z

Multi-process transforms with MPI
=================================

``hipfftMpAttachComm``, ``hipfftXtSetDistribution`` and
``hipfftXtSetSubformatDefault`` distribute a transform over the ranks of an MPI
communicator. They are bound in ``hipfort_hipfftxt``, but they only exist in a
hipFFT built with MPI support (``HIPFFT_MPI_ENABLE``). The ROCm packages are not
built that way. With them, a program that calls these routines fails to link.

``hipfftMpAttachComm`` takes a ``type(c_ptr)`` to a **C** ``MPI_Comm``, not a
Fortran communicator handle. The size and layout of ``MPI_Comm`` depend on the
MPI implementation. Build it in C from the Fortran handle with
``MPI_Comm_f2c``, for example with this helper.

.. code-block:: c

   #include <mpi.h>
   #include <stdlib.h>

   /* The C communicator for a Fortran one, in storage the caller frees. */
   void* c_comm_from_fortran(MPI_Fint fcomm)
   {
     MPI_Comm* comm = malloc(sizeof *comm);
     *comm = MPI_Comm_f2c(fcomm);
     return comm;
   }

.. code-block:: fortran

   use iso_c_binding
   use mpi_f08
   use hipfort_check
   use hipfort_hipfftxt

   interface
     function c_comm_from_fortran(fcomm) bind(c, name="c_comm_from_fortran")
       import :: c_ptr, c_int
       integer(c_int), value :: fcomm
       type(c_ptr) :: c_comm_from_fortran
     end function
   end interface

   type(c_ptr) :: comm

   comm = c_comm_from_fortran(MPI_COMM_WORLD%MPI_VAL)
   call hipfftCheck(hipfftMpAttachComm(plan, HIPFFT_COMM_MPI, comm))

hipFFT keeps the pointer, not a copy of the communicator, so the storage it
points to must outlive the plan. Attach the plan to the communicator before
making it.
