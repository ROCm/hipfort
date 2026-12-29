.. meta::
  :description: hipFFTW examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipFFTW, FFTW, FFT, Fortran, examples, tutorials

****************
hipFFTW examples
****************

hipFFTW is the FFTW3-compatible interface shipped with
`hipFFT <https://rocm.docs.amd.com/projects/hipFFT/en/latest/>`_. It keeps the
FFTW3 routine names, planner flags and calling sequence, so existing FFTW code
needs few changes.

The difference from FFTW is memory. The ``in`` and ``out`` arguments must point
to memory that the GPU can access. A pointer from ``hipMalloc`` works, and so
does one from ``fftw_alloc_real`` or ``fftw_alloc_complex``, which return memory
that both the host and the GPU can access. A plain Fortran host array does not.

For the cuFFT-style interface to the same library, see the
:doc:`hipFFT examples <hipfft-examples>`. For direct access to rocFFT, see the
:doc:`rocFFT examples <rocfft-examples>`.

Using hipFFTW from hipFORT
==========================

The interfaces are in the ``hipfort_hipfftw`` module. It declares ``in`` and
``out`` as ``type(c_ptr)``, so device pointers pass straight through.

The programs are in ``test/f2003/hipfftw``. Unlike the other FFT libraries,
there is no Fortran 2008 version. The FFTW API uses pointers everywhere and
gains nothing from Fortran array pointers. The tests are only built when the
installed hipFFT is recent enough. They need hipFFT 1.0.22 or later, and 1.0.23
or later for the ``many`` and guru programs. The common build steps are in
:ref:`hipfort-examples`.

From FFTW to hipFFTW
====================

A program follows the usual FFTW3 sequence:

#. Allocate device memory with ``hipMalloc``, or memory that both the host and
   the GPU can access with ``fftw_alloc_real`` and ``fftw_alloc_complex``.
#. Build a plan with ``fftw_plan_dft_1d``, ``fftw_plan_dft_r2c_1d``,
   ``fftw_plan_many_dft`` or ``fftw_plan_guru_dft``.
#. Run it with the matching ``fftw_execute_dft``, ``fftw_execute_dft_r2c`` or
   ``fftw_execute_dft_c2r``.
#. Release the plan with ``fftw_destroy_plan``.

The planner flags are the standard FFTW values: ``FFTW_ESTIMATE``,
``FFTW_MEASURE``, ``FFTW_PATIENT``, ``FFTW_EXHAUSTIVE``, ``FFTW_WISDOM_ONLY``,
and the direction flags ``FFTW_FORWARD`` and ``FFTW_BACKWARD``. They come from
the ``hipfort_hipfftw_enums`` module, which ``hipfort_hipfftw`` re-exports. Do
not declare them again in your program. A local definition clashes with the
use-associated one.

Names and storage order are those of FFTW. The double-precision routines are
named ``fftw_*`` and the single-precision ones ``fftwf_*``. Multi-dimensional
transforms use the row-major order of C, so the last dimension is contiguous.
The output is not normalized, and a real forward transform stores ``N/2 + 1``
complex values, as explained on the :doc:`rocFFT page <rocfft-examples>`.

Complex-to-complex transform
============================

This program builds a one-dimensional complex-to-complex plan with
``fftw_plan_dft_1d`` over two device pointers and runs it once. The input is a
sum of two harmonics, so the output has energy in exactly two bins.

.. literalinclude:: ../../test/f2003/hipfftw/hipfftw_c2c.f03
   :language: fortran
   :start-at: program hipfftw_c2c_test

Real-to-complex and complex-to-real transforms
==============================================

``fftw_plan_dft_r2c_1d`` and ``fftw_plan_dft_c2r_1d`` build the two halves of a
real round trip. The complex side holds ``N/2 + 1`` elements.

.. literalinclude:: ../../test/f2003/hipfftw/hipfftw_r2c_c2r.f03
   :language: fortran
   :start-at: program hipfftw_r2c_c2r_test

Multi-dimensional transforms
============================

``fftw_plan_dft_2d`` takes the dimensions in C order, so the second argument
varies fastest in memory.

.. literalinclude:: ../../test/f2003/hipfftw/hipfftw_dft_2d.f03
   :language: fortran
   :start-at: program hipfftw_dft_2d_test

``test/f2003/hipfftw/hipfftw_dft_3d.f03`` does the same in three dimensions,
with ``fftw_plan_dft_3d``.

Batched transforms
==================

The ``_many`` planners transform a batch of signals with one plan. The
``inembed`` and ``onembed`` arguments describe the memory layout.
``istride`` and ``ostride`` give the gap between two elements of one transform.
``idist`` and ``odist`` give the gap between the starts of two consecutive
transforms. This program covers the complex-to-complex, real-to-complex and
complex-to-real cases.

.. literalinclude:: ../../test/f2003/hipfftw/hipfftw_many.f03
   :language: fortran
   :start-at: program hipfftw_many_test

The guru interface
==================

The guru interface describes a transform with arrays of ``fftw_iodim``, one
per dimension. Each one gives a length and its input and output strides. This
covers layouts that the simpler planners cannot describe.

The ``dims`` and ``howmany_dims`` dummy arguments are assumed-size arrays of
``type(fftw_iodim)``. The program passes its Fortran arrays directly, and the
routine receives the address of the contiguous array of structs.

.. literalinclude:: ../../test/f2003/hipfftw/hipfftw_guru.f03
   :language: fortran
   :start-at: program hipfftw_guru_test

Allocating buffers
==================

``fftw_alloc_real`` and ``fftw_alloc_complex``, and their single-precision
``fftwf_`` forms, return aligned buffers that both the host and the GPU can
access, and that a plan accepts as is. Use ``c_f_pointer`` to view them as
Fortran arrays. Release them with ``fftw_free``, or ``fftwf_free`` for the
single-precision buffers.

.. literalinclude:: ../../test/f2003/hipfftw/hipfftw_alloc.f03
   :language: fortran
   :start-at: program hipfftw_alloc_test
