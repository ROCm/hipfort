.. meta::
  :description: rocFFT examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, rocFFT, FFT, Fortran, examples, tutorials

***************
rocFFT examples
***************

`rocFFT <https://rocm.docs.amd.com/projects/rocFFT/en/latest/>`_ is the fast
Fourier transform library of ROCm. The programs on this page start with a
one-dimensional transform and end with callbacks and kernel caching. They also
introduce the FFT conventions that the hipFFT and hipFFTW pages rely on.

hipFFT offers the same transforms through an API that follows cuFFT. See the
:doc:`hipFFT examples <hipfft-examples>`, or the
:doc:`hipFFTW examples <hipfftw-examples>` for FFTW3-compatible code.

Using rocFFT from hipFORT
=========================

The ``hipfort_rocfft`` module follows the rocFFT C API one to one. The constants
are in ``hipfort_rocfft_enums``. Every program below comes from
``test/f2008/rocfft`` and has a Fortran 2003 twin in ``test/f2003/rocfft``.
Building them is covered in :ref:`hipfort-examples`.

Most programs are Fortran versions of the C++ samples shipped with rocFFT in
``clients/samples/rocfft``:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - rocFFT sample
     - hipFORT program
   * - ``rocfft_example_complexcomplex.cpp``
     - `Complex-to-complex transform`_, `Out-of-place transforms`_,
       `Managing the work buffer`_
   * - ``rocfft_example_realcomplex.cpp``
     - `Real-to-complex and complex-to-real transforms`_,
       `In-place real transforms`_
   * - ``rocfft_example_set_stream.cpp``
     - `Running on HIP streams`_
   * - ``rocfft_example_callback.cpp``
     - `Callbacks`_, in part: the sample registers a JIT callback compiled
       from HIP source with hipRTC, which this program does not do.

The others follow the rocFFT how-to guides: `Normalizing with a scale factor`_,
`Inspecting a plan`_ and `Reusing compiled kernels`_.

The field and brick API splits a transform across several devices. It is still
an experimental preview in rocFFT. ``test/f2008/rocfft/rocfft_field_brick_z.f08``
covers it and is the Fortran version of the ``clients/samples/multi_gpu``
sample. It splits a two-dimensional transform over two GPUs with
``rocfft_field_create``, ``rocfft_brick_create``,
``rocfft_plan_description_add_infield`` and
``rocfft_plan_description_add_outfield``. The test is skipped when fewer than
two GPUs are visible.

The MPI transforms have no Fortran program. They need a rocFFT built with MPI
support, so ``rocfft_plan_description_set_comm`` and the related routines are
generated and callable, but the test suite does not run them.

Plans and execution
===================

A rocFFT transform always goes through the same steps:

#. Call ``rocfft_setup`` once, before any other rocFFT call.
#. Optionally, create a plan description with ``rocfft_plan_description_create``
   to set a data layout, a scale factor or other advanced properties.
#. Create a plan with ``rocfft_plan_create``. It takes the placement (in place
   or not), the transform type, the precision, the rank, the transform lengths
   and the batch size.
#. Optionally, create an execution info handle with
   ``rocfft_execution_info_create`` to give a HIP stream or a work buffer.
#. Run the transform with ``rocfft_execute``.
#. Release the plan with ``rocfft_plan_destroy``. Call ``rocfft_cleanup`` when
   the application is done with rocFFT.

The transforms are not normalized. A forward transform followed by an inverse
transform of length ``N`` returns ``N`` times the original data, unless one of
the plans has a scale factor. The output of a real forward transform is
Hermitian symmetric, so only ``N/2 + 1`` complex values are stored. Size the
complex buffer for that.

The ``lengths`` array given to ``rocfft_plan_create`` starts with the
fastest-varying dimension. This matches the column-major storage of Fortran: an
``Nx`` by ``Ny`` transform has ``lengths = [Nx, Ny]``.

``rocfft_execute`` takes *arrays* of buffer pointers. A Fortran program passes a
``type(c_ptr)`` expression such as ``c_loc(dx)``, and the compiler passes its
address. For an in-place transform the output argument is ``c_null_ptr``.

Complex-to-complex transform
============================

This program runs a one-dimensional complex-to-complex transform in double
precision, in place and on one signal. It runs a forward then an inverse
transform and checks that the result is ``N`` times the input.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_c2c_1d_z.f08
   :language: fortran
   :start-at: program rocfft_c2c_1d_z

A single-precision transform uses ``rocfft_precision_single`` and
``complex(4)`` host data, as in ``test/f2008/rocfft/rocfft_c2c_1d_c.f08``.

Real-to-complex and complex-to-real transforms
==============================================

Real transforms use ``rocfft_transform_type_real_forward`` and
``rocfft_transform_type_real_inverse``. The complex buffer holds ``N/2 + 1``
elements.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_r2c_c2r_1d_d.f08
   :language: fortran
   :start-at: program rocfft_r2c_c2r_1d_d

In-place real transforms
========================

An in-place real transform reads real values and writes ``N/2 + 1`` complex
values into the same allocation. The real buffer must therefore be padded to
``2*(N/2 + 1)`` reals. That is two extra reals in the contiguous dimension when
``N`` is even, and one when it is odd. The program sets the input and output
array types on a plan description with
``rocfft_plan_description_set_data_layout``.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_r2c_c2r_1d_inplace_d.f08
   :language: fortran
   :start-at: program rocfft_r2c_c2r_1d_inplace_d

Multi-dimensional transforms
============================

A multi-dimensional transform only differs in the rank and in the size of the
``lengths`` array. The first entry is the fastest-varying dimension.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_c2c_2d_z.f08
   :language: fortran
   :start-at: program rocfft_c2c_2d_z

``test/f2008/rocfft/rocfft_c2c_3d_z.f08`` does the same in three dimensions.

Batched transforms
==================

One plan can transform many signals. Pass the batch count as the
``number_of_transforms`` argument and describe the memory layout with
``rocfft_plan_description_set_data_layout``. The distance is the number of
elements between the starts of two consecutive signals.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_c2c_1d_batched_z.f08
   :language: fortran
   :start-at: program rocfft_c2c_1d_batched_z

Out-of-place transforms
=======================

With ``rocfft_placement_notinplace``, the result goes to a separate buffer,
the third argument of ``rocfft_execute``. rocFFT may overwrite the input buffer
of an out-of-place transform, so do not rely on its contents afterwards.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_c2c_1d_notinplace_z.f08
   :language: fortran
   :start-at: program rocfft_c2c_1d_notinplace_z

Normalizing with a scale factor
===============================

A scale factor on a plan description avoids a separate scaling kernel. rocFFT
multiplies every output element by the factor. With ``1/N`` on the inverse plan,
the round trip gives back the input.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_scale_factor_z.f08
   :language: fortran
   :start-at: program rocfft_scale_factor_z

Managing the work buffer
========================

Large transforms need scratch memory. rocFFT allocates and frees it on every
``rocfft_execute`` call, unless the application gives it a buffer. Query the
size with ``rocfft_plan_get_work_buffer_size`` and pass the buffer with
``rocfft_execution_info_set_work_buffer``. You then control when it is
allocated, and several plans can share it.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_work_buffer_z.f08
   :language: fortran
   :start-at: program rocfft_work_buffer_z

Running on HIP streams
======================

rocFFT runs on the null stream by default. To overlap independent transforms,
set your own stream on an execution info handle. Pass the handle to every
``rocfft_execute`` call that should use the stream, and synchronize the stream
before reading its results. This program runs two independent transforms on two
streams.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_stream_z.f08
   :language: fortran
   :start-at: program rocfft_stream_z

Callbacks
=========

A load callback runs on every element rocFFT reads, and a store callback on
every element it writes. They put pre- and post-processing inside the
transform. Both are set on an execution info handle with
``rocfft_execution_info_set_load_callback`` and
``rocfft_execution_info_set_store_callback``, as arrays of exactly one function
pointer. A null array selects the default plain load or store and clears any
previous callback. ``shared_mem_bytes`` must be 0, because rocFFT allocates no
shared memory for callbacks.

These function-pointer callbacks are deprecated in rocFFT and cannot be combined
with fields. rocFFT recommends JIT callbacks instead, set on a plan description
with ``rocfft_plan_description_set_load_callback`` and
``rocfft_plan_description_set_store_callback``.

The callback functions have to be device code. A Fortran program cannot give a
function pointer to one, so this program only sets the default callbacks. The
JIT interface takes the callback as a symbol name and a buffer of device
bitcode compiled separately, for example from HIP source.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_callback_z.f08
   :language: fortran
   :start-at: program rocfft_callback_z

Inspecting a plan
=================

``rocfft_plan_get_print`` prints a summary of a plan to stdout. It shows the
precision, the transform type, the placement, the array types, and the strides,
offsets and distances that rocFFT derived from the plan description. This is
the quickest way to check a data layout. The call writes from C, so flush the
Fortran output unit first to keep the two outputs in order.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_plan_print_z.f08
   :language: fortran
   :start-at: program rocfft_plan_print_z

Reusing compiled kernels
========================

rocFFT ships kernels for common problems and compiles the others when a plan
is created. It keeps the compiled kernels in memory until the process ends.
``rocfft_cache_serialize`` copies this cache into a buffer allocated by rocFFT.
The application can save the buffer and give it to ``rocfft_cache_deserialize``
in a later process, which then does not compile the same kernels again. Release
the buffer with ``rocfft_cache_buffer_free``.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_cache_z.f08
   :language: fortran
   :start-at: program rocfft_cache_z

Without any code, you get the same result by setting the
``ROCFFT_RTC_CACHE_PATH`` environment variable to a writable file. rocFFT then
saves the compiled kernels there.

Querying the rocFFT version
===========================

``rocfft_get_version_string`` fills a C string buffer of at least 30
characters. Pass the address of the first element of a
``character(kind=c_char)`` array and its length, then copy the result up to the
terminating NUL.

.. literalinclude:: ../../test/f2008/rocfft/rocfft_version.f08
   :language: fortran
   :start-at: program rocfft_version
