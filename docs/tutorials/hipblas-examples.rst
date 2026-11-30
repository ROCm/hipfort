.. meta::
  :description: hipBLAS examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipBLAS, BLAS, Fortran, examples, tutorials

****************
hipBLAS examples
****************

`hipBLAS <https://rocm.docs.amd.com/projects/hipBLAS/en/latest/>`_ provides the
BLAS through an API that follows cuBLAS. On AMD GPUs, it calls rocBLAS. The
examples are grouped by BLAS level. Level 1 works on vectors, Level 2 on a
matrix and a vector, and Level 3 on two matrices. The
:doc:`rocBLAS examples <rocblas-examples>` have the equivalent programs written
against rocBLAS directly.

Using hipBLAS from hipFORT
==========================

A program only needs ``use hipfort_hipblas``. That module follows the hipBLAS C
API one to one and re-exports ``hipfort_hipblas_enums``, where the constants
such as ``HIPBLAS_OP_N`` and ``HIPBLAS_FILL_MODE_LOWER`` live. The build setup
and the test directories are described in :ref:`hipfort-examples`. All the
programs below also exist in ``test/f2003/hipblas``, except ``stpsv``.

Structure of a hipBLAS program
==============================

#. Create a handle with ``hipblasCreate``.
#. Allocate device memory and copy the input data to it. Use
   ``hipMalloc`` and ``hipMemcpy``, or the Fortran 2008 shortcut
   ``hipMalloc(source=...)``, which does both in one call.
#. Call the hipBLAS routine.
#. Call ``hipDeviceSynchronize`` before reading a result, whether it is in a
   host scalar or in device memory.
#. Copy the device results back to the host.
#. Free the device memory and release the handle with ``hipblasDestroy``.

hipBLAS starts in host pointer mode. ``alpha``, ``beta`` and scalar results such
as a dot product are in host memory, with no setup call. A program only calls
``hipblasSetPointerMode`` to keep them on the device. This is the main practical
difference with the rocBLAS programs, most of which set the pointer mode
explicitly.

Matrices are stored by column, as in Fortran, so Fortran arrays are passed
without transposing. The leading dimension of a device matrix is usually its
first dimension, ``size(dA,1)``.

Most routines exist in four precisions: ``s`` (real single), ``d`` (real
double), ``c`` (complex single) and ``z`` (complex double). Each section shows
one of them and names the test files for the others.

Level 1: vector operations
==========================

Scaled vector update (axpy)
----------------------------

``hipblas?axpy`` computes ``y := alpha * x + y``. The program runs it in single
precision and checks the result.

.. literalinclude:: ../../test/f2008/hipblas/saxpy.f08
   :language: fortran
   :start-at: program hip_saxpy

``daxpy.f08``, ``caxpy.f08`` and ``zaxpy.f08`` in ``test/f2008/hipblas`` cover
the other precisions.

Vector scaling (scal)
---------------------

Scaling is done in place. ``hipblas?scal`` computes ``x := alpha * x``, so the
device vector is both input and output.

.. literalinclude:: ../../test/f2008/hipblas/dscal.f08
   :language: fortran
   :start-at: program hip_dscal

It is the only hipBLAS ``scal`` test. There is no single-precision or complex
version. The :doc:`rocBLAS examples <rocblas-examples>` cover the other
precisions, and the scaling of a complex vector by a real scalar.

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

The test suite only has single-precision versions of both, and no rocBLAS
version.

Dot products
------------

For two real vectors, ``hipblas?dot`` returns the dot product. In the default
host pointer mode, the result is written to an ordinary host variable.

.. literalinclude:: ../../test/f2008/hipblas/sdot.f08
   :language: fortran
   :start-at: program hip_sdot

``ddot.f08`` is the double-precision version.

Complex vectors have two dot products. ``hipblas?dotc`` conjugates the first
vector and ``hipblas?dotu`` does not. ``cdotc.f08`` and ``cdotu.f08``, and
``zdotc.f08`` and ``zdotu.f08`` in double precision, use the same input and
expect different results.

Euclidean norm (nrm2)
---------------------

The Euclidean norm comes from ``hipblas?nrm2``. Here too, the result goes to a
host variable.

.. literalinclude:: ../../test/f2008/hipblas/snrm2.f08
   :language: fortran
   :start-at: program hip_snrm2

``dnrm2.f08`` is the double-precision version. The norm of a complex vector is
real, so the complex routines name both types. ``hipblasScnrm2`` takes a
single-precision complex vector and returns a single-precision real, and
``hipblasDznrm2`` does the same in double precision. See ``scnrm2.f08`` and
``dznrm2.f08``.

Sum of absolute values (asum)
-----------------------------

``hipblas?asum`` sums the absolute values of the elements of a vector. For a
complex vector, the sum is over ``abs(real(x)) + abs(aimag(x))``, not the
modulus.

.. literalinclude:: ../../test/f2008/hipblas/sasum.f08
   :language: fortran
   :start-at: program hip_sasum

``dasum.f08`` is the double-precision version. ``scasum.f08`` and
``dzasum.f08`` are the complex versions, named like ``scnrm2``.

Index of the largest element (iamax)
--------------------------------------

``hipblasI?amax`` returns the index of the element with the largest absolute
value. The index starts at **1**, so it can subscript a Fortran array directly.

.. literalinclude:: ../../test/f2008/hipblas/isamax.f08
   :language: fortran
   :start-at: program hip_isamax

``idamax.f08``, ``icamax.f08`` and ``izamax.f08`` cover the other precisions.
There is no hipBLAS test for ``iamin``. The
:doc:`rocBLAS examples <rocblas-examples>` cover it.

Level 2: matrix-vector operations
==================================

Matrix-vector multiplication
------------------------------

``hipblas?gemv`` computes ``y := alpha * op(A) * x + beta * y``. The matrix and
the vector are constant, so the expected result is a constant vector.

.. literalinclude:: ../../test/f2008/hipblas/sgemv.f08
   :language: fortran
   :start-at: program hip_sgemv

``dgemv.f08``, ``cgemv.f08`` and ``zgemv.f08`` cover the other precisions.

Rank-1 update (ger)
-------------------

A rank-1 update adds the outer product of two vectors to a matrix in place.
``hipblas?ger`` computes ``A := alpha * x * y**T + A``. This program is in the Fortran 2008
directory but uses ``type(c_ptr)`` device pointers and byte counts, as in
Fortran 2003.

.. literalinclude:: ../../test/f2008/hipblas/sger.f08
   :language: fortran
   :start-at: program hip_sger

``dger.f08`` is the double-precision version. The complex versions ``gerc``
(conjugated) and ``geru`` (unconjugated) only have rocBLAS tests. See the
:doc:`rocBLAS examples <rocblas-examples>`.

Triangular solve
------------------

For a triangular ``A``, ``hipblas?trsv`` solves ``A * x = b`` in place. It takes
the fill mode (``HIPBLAS_FILL_MODE_LOWER`` or ``HIPBLAS_FILL_MODE_UPPER``), the
transpose operation and whether the diagonal is unit. ``dx`` holds ``b`` on
entry and ``x`` on exit.

.. literalinclude:: ../../test/f2008/hipblas/strsv.f08
   :language: fortran
   :start-at: program hip_strsv

``dtrsv.f08``, ``ctrsv.f08`` and ``ztrsv.f08`` cover the other precisions.

Packed triangular solve
--------------------------

``hipblas?tpsv`` is ``trsv`` with the matrix in packed storage. Only the
referenced triangle is kept, in a one-dimensional array, which halves the memory
for large matrices.

.. literalinclude:: ../../test/f2008/hipblas/stpsv.f08
   :language: fortran
   :start-at: program hipblas_stpsv_test

It is the only packed-storage test. There is no double-precision or complex
version.

Level 3: matrix-matrix operations
==================================

Matrix-matrix multiplication
------------------------------

``hipblas?gemm`` computes ``C := alpha * op(A) * op(B) + beta * C``. As for
``gemv``, the matrices are constant, so the exact result is a constant matrix.

.. literalinclude:: ../../test/f2008/hipblas/dgemm.f08
   :language: fortran
   :start-at: program hip_dgemm

``sgemm.f08``, ``cgemm.f08`` and ``zgemm.f08`` cover the other precisions.

Batched matrix multiplication
--------------------------------

``hipblas?gemmBatched`` runs several independent ``gemm`` in one launch, with
``A``, ``B`` and ``C`` each given as a device array of device pointers. The
Fortran 2008 array interfaces do not fit this argument. A plain array would give
hipBLAS a single pointer, not an array of device pointers. The program builds the
pointer array with ``type(c_ptr)``, as in the Fortran 2003 interfaces.

.. literalinclude:: ../../test/f2008/hipblas/dgemm_batched.f08
   :language: fortran
   :start-at: program hip_dgemm_batched

``sgemm_batched.f08``, ``cgemm_batched.f08`` and ``zgemm_batched.f08`` cover the
other precisions.

Strided-batched matrix multiplication
-----------------------------------------

The strided form, ``hipblas?gemmStridedBatched``, also runs several ``gemm`` in
one launch. Here
``A``, ``B`` and ``C`` are contiguous device arrays, with a fixed stride between
the matrices of two consecutive batches. When the batches are already contiguous
in memory, it is simpler to set up than the batched form.

.. literalinclude:: ../../test/f2008/hipblas/dgemm_strided_batched.f08
   :language: fortran
   :start-at: program hip_dgemm_strided_batched

``sgemm_strided_batched.f08``, ``cgemm_strided_batched.f08`` and
``zgemm_strided_batched.f08`` cover the other precisions.

Triangular solve with multiple right-hand sides
----------------------------------------------------

The matrix version of ``trsv`` is ``hipblas?trsm``. It solves
``A * X = alpha * B`` in place for a triangular ``A`` and a matrix ``B`` of
right-hand sides.
``dB`` holds ``B`` on entry and the solution ``X`` on exit.

.. literalinclude:: ../../test/f2008/hipblas/dtrsm.f08
   :language: fortran
   :start-at: program hip_dtrsm

``strsm.f08``, ``ctrsm.f08`` and ``ztrsm.f08`` cover the other precisions.

Triangular matrix multiplication
------------------------------------

``hipblas?trmm`` computes ``C := alpha * op(A) * B``, or the same product with
``A`` on the right, for a triangular ``A``. Only the triangle given by the fill
mode is referenced.

.. literalinclude:: ../../test/f2008/hipblas/strmm.f08
   :language: fortran
   :start-at: program hip_strmm

``dtrmm.f08``, ``ctrmm.f08`` and ``ztrmm.f08`` cover the other precisions.

Rank-k update (syrk)
------------------------

``hipblas?syrk`` computes ``C := alpha * op(A) * op(A)**T + beta * C`` for a
symmetric ``C``. Only the triangle given by the fill mode is referenced.

.. literalinclude:: ../../test/f2008/hipblas/ssyrk.f08
   :language: fortran
   :start-at: program hip_ssyrk

``dsyrk.f08``, ``csyrk.f08`` and ``zsyrk.f08`` cover the other precisions. There
is no hipBLAS test for the Hermitian version ``herk``. The
:doc:`rocBLAS examples <rocblas-examples>` cover it.

Symmetric matrix product (symm)
-----------------------------------

``hipblas?symm`` computes ``C := alpha * A * B + beta * C`` for a symmetric
``A``, or ``A`` on the right, depending on the ``side`` argument. As for
``syrk``, only one triangle of ``A`` is referenced.

.. literalinclude:: ../../test/f2008/hipblas/ssymm.f08
   :language: fortran
   :start-at: program hip_ssymm

``dsymm.f08``, ``csymm.f08`` and ``zsymm.f08`` cover the other precisions. The
Hermitian version ``hemm`` also only has rocBLAS tests.

Matrix addition and transposition (geam)
--------------------------------------------

Matrix addition is ``hipblas?geam``, which computes
``C := alpha * op(A) + beta * op(B)``. Each operand
has its own transpose flag and either scalar can be zero, so the routine also
does an out-of-place transpose or a scaled copy.

.. literalinclude:: ../../test/f2008/hipblas/sgeam.f08
   :language: fortran
   :start-at: program hip_sgeam

``dgeam.f08``, ``cgeam.f08`` and ``zgeam.f08`` cover the other precisions.

Extended-precision matrix multiplication (GemmEx)
------------------------------------------------------

``hipblasGemmEx`` computes ``C := alpha * op(A) * op(B) + beta * C``. The type of
each buffer and the compute type are arguments instead of being part of the
routine name, which makes it the routine for mixed precision.

.. literalinclude:: ../../test/f2008/hipblas/gemmex.f08
   :language: fortran
   :start-at: program hip_gemmex

The types are run-time arguments, so there is a single ``GemmEx`` test instead
of one per precision. The file is ``gemmex.f08``, without the underscore of the
rocBLAS ``gemm_ex.f08``.
