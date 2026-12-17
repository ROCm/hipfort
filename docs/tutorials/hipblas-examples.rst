.. meta::
  :description: hipBLAS examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipBLAS, BLAS, Fortran, examples, tutorials

****************
hipBLAS examples
****************

`hipBLAS <https://rocm.docs.amd.com/projects/hipBLAS/en/latest/>`_ provides the
BLAS through an API that follows cuBLAS. It calls rocBLAS. The
:doc:`rocBLAS examples <rocblas-examples>` explain each operation, and the
programs below are their hipBLAS counterparts. This page only describes what
differs.

Using hipBLAS from hipFORT
==========================

A program only needs ``use hipfort_hipblas``. That module follows the hipBLAS C
API one to one and re-exports ``hipfort_hipblas_enums``, where the constants
such as ``HIPBLAS_OP_N`` and ``HIPBLAS_FILL_MODE_LOWER`` live. The build setup
and the test directories are described in :ref:`hipfort-examples`. All the
programs below also exist in ``test/f2003/hipblas``, except ``stpsv``.

A hipBLAS program has the same structure as a rocBLAS one. The handle is
created with ``hipblasCreate`` and released with ``hipblasDestroy``. The routine
names use a capital precision letter, as in ``hipblasSaxpy`` or
``hipblasIsamax``.

hipBLAS starts in host pointer mode. ``alpha``, ``beta`` and scalar results such
as a dot product are in host memory, with no setup call. A program only calls
``hipblasSetPointerMode`` to keep them on the device. Most rocBLAS programs set
the pointer mode explicitly instead.

``test/f2003/hipblas`` also has a ``*_variants.f03`` program for most routines.
These call the single, batched, strided-batched and ``_64`` forms in every
precision.

Level 1: vector operations
==========================

Scaled vector update (axpy)
----------------------------

.. literalinclude:: ../../test/f2008/hipblas/saxpy.f08
   :language: fortran
   :start-at: program hip_saxpy

``daxpy.f08``, ``caxpy.f08`` and ``zaxpy.f08`` in ``test/f2008/hipblas`` cover
the other precisions.

Vector scaling (scal)
---------------------

.. literalinclude:: ../../test/f2008/hipblas/dscal.f08
   :language: fortran
   :start-at: program hip_dscal

It is the only Fortran 2008 ``scal`` test. ``scal_variants.f03`` covers the
other precisions, and ``csscal_variants.f03`` the scaling of a complex vector by
a real scalar.

Vector copy and swap
--------------------

``hipblas?copy`` copies ``x`` into ``y`` on the device and leaves ``x``
unchanged.

.. literalinclude:: ../../test/f2008/hipblas/scopy.f08
   :language: fortran
   :start-at: program hip_scopy

``hipblas?swap`` exchanges the two vectors, so both change. The program checks
that ``x`` and ``y`` have swapped values.

.. literalinclude:: ../../test/f2008/hipblas/sswap.f08
   :language: fortran
   :start-at: program hip_sswap

Both programs are in single precision. ``copy_variants.f03`` and
``swap_variants.f03`` cover the other precisions.

Dot products
------------

In the default host pointer mode, the result of ``hipblas?dot`` is written to an
ordinary host variable.

.. literalinclude:: ../../test/f2008/hipblas/sdot.f08
   :language: fortran
   :start-at: program hip_sdot

``ddot.f08`` is the double-precision version. ``cdotc.f08``, ``cdotu.f08``,
``zdotc.f08`` and ``zdotu.f08`` cover the complex dot products.

Euclidean norm (nrm2)
---------------------

.. literalinclude:: ../../test/f2008/hipblas/snrm2.f08
   :language: fortran
   :start-at: program hip_snrm2

``dnrm2.f08`` is the double-precision version, and ``scnrm2.f08`` and
``dznrm2.f08`` (``hipblasScnrm2`` and ``hipblasDznrm2``) the complex ones.

Sum of absolute values (asum)
-----------------------------

.. literalinclude:: ../../test/f2008/hipblas/sasum.f08
   :language: fortran
   :start-at: program hip_sasum

``dasum.f08`` is the double-precision version, and ``scasum.f08`` and
``dzasum.f08`` the complex ones.

Index of the largest element (iamax)
--------------------------------------

As in rocBLAS, the index returned by ``hipblasI?amax`` starts at 1.

.. literalinclude:: ../../test/f2008/hipblas/isamax.f08
   :language: fortran
   :start-at: program hip_isamax

``idamax.f08``, ``icamax.f08`` and ``izamax.f08`` cover the other precisions.
``iamin_variants.f03`` covers ``hipblasI?amin``.

Level 2: matrix-vector operations
==================================

Matrix-vector multiplication
------------------------------

.. literalinclude:: ../../test/f2008/hipblas/sgemv.f08
   :language: fortran
   :start-at: program hip_sgemv

``dgemv.f08``, ``cgemv.f08`` and ``zgemv.f08`` cover the other precisions.

Rank-1 update (ger)
-------------------

This program is in the Fortran 2008 directory but uses ``type(c_ptr)`` device
pointers and byte counts, as in Fortran 2003.

.. literalinclude:: ../../test/f2008/hipblas/sger.f08
   :language: fortran
   :start-at: program hip_sger

``dger.f08`` is the double-precision version. ``ger_variants.f03`` and
``geru_variants.f03`` cover the complex ``gerc`` and ``geru``.

Triangular solve
------------------

The fill mode is ``HIPBLAS_FILL_MODE_LOWER`` or ``HIPBLAS_FILL_MODE_UPPER``.
``dx`` holds ``b`` on entry and ``x`` on exit.

.. literalinclude:: ../../test/f2008/hipblas/strsv.f08
   :language: fortran
   :start-at: program hip_strsv

``dtrsv.f08``, ``ctrsv.f08`` and ``ztrsv.f08`` cover the other precisions.

Packed triangular solve
--------------------------

.. literalinclude:: ../../test/f2008/hipblas/stpsv.f08
   :language: fortran
   :start-at: program hipblas_stpsv_test

It is the only Fortran 2008 packed-storage test. ``tpsv_variants.f03`` covers
``tpsv`` in all four precisions.

Level 3: matrix-matrix operations
==================================

Matrix-matrix multiplication
------------------------------

.. literalinclude:: ../../test/f2008/hipblas/dgemm.f08
   :language: fortran
   :start-at: program hip_dgemm

``sgemm.f08``, ``cgemm.f08`` and ``zgemm.f08`` cover the other precisions.

Batched matrix multiplication
--------------------------------

As in rocBLAS, ``hipblas?gemmBatched`` takes ``A``, ``B`` and ``C`` as device
arrays of device pointers, so the program builds them with ``type(c_ptr)``.

.. literalinclude:: ../../test/f2008/hipblas/dgemm_batched.f08
   :language: fortran
   :start-at: program hip_dgemm_batched

``sgemm_batched.f08``, ``cgemm_batched.f08`` and ``zgemm_batched.f08`` cover the
other precisions.

Strided-batched matrix multiplication
-----------------------------------------

.. literalinclude:: ../../test/f2008/hipblas/dgemm_strided_batched.f08
   :language: fortran
   :start-at: program hip_dgemm_strided_batched

``sgemm_strided_batched.f08``, ``cgemm_strided_batched.f08`` and
``zgemm_strided_batched.f08`` cover the other precisions.

Triangular solve with multiple right-hand sides
----------------------------------------------------

``dB`` holds ``B`` on entry and the solution ``X`` on exit.

.. literalinclude:: ../../test/f2008/hipblas/dtrsm.f08
   :language: fortran
   :start-at: program hip_dtrsm

``strsm.f08``, ``ctrsm.f08`` and ``ztrsm.f08`` cover the other precisions.

Triangular matrix multiplication
------------------------------------

.. literalinclude:: ../../test/f2008/hipblas/strmm.f08
   :language: fortran
   :start-at: program hip_strmm

``dtrmm.f08``, ``ctrmm.f08`` and ``ztrmm.f08`` cover the other precisions.

Rank-k update (syrk)
------------------------

.. literalinclude:: ../../test/f2008/hipblas/ssyrk.f08
   :language: fortran
   :start-at: program hip_ssyrk

``dsyrk.f08``, ``csyrk.f08`` and ``zsyrk.f08`` cover the other precisions.
``herk_variants.f03`` covers the Hermitian version ``herk``.

Symmetric matrix product (symm)
-----------------------------------

.. literalinclude:: ../../test/f2008/hipblas/ssymm.f08
   :language: fortran
   :start-at: program hip_ssymm

``dsymm.f08``, ``csymm.f08`` and ``zsymm.f08`` cover the other precisions.
``hemm_variants.f03`` covers the Hermitian version ``hemm``.

Matrix addition and transposition (geam)
--------------------------------------------

.. literalinclude:: ../../test/f2008/hipblas/sgeam.f08
   :language: fortran
   :start-at: program hip_sgeam

``dgeam.f08``, ``cgeam.f08`` and ``zgeam.f08`` cover the other precisions.

Extended-precision matrix multiplication (GemmEx)
------------------------------------------------------

Unlike ``rocblas_gemm_ex``, ``hipblasGemmEx`` has no separate output ``D``. It
computes ``C := alpha * op(A) * op(B) + beta * C``. The buffer types are
``hipDataType`` values such as ``HIP_R_32F``, and the compute type is a
``hipblasComputeType_t`` such as ``HIPBLAS_COMPUTE_32F``.

.. literalinclude:: ../../test/f2008/hipblas/gemmex.f08
   :language: fortran
   :start-at: program hip_gemmex

The file is ``gemmex.f08``, without the underscore of the rocBLAS
``gemm_ex.f08``.
