.. meta::
  :description: rocBLAS examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, rocBLAS, BLAS, Fortran, examples, tutorials

****************
rocBLAS examples
****************

`rocBLAS <https://rocm.docs.amd.com/projects/rocBLAS/en/latest/>`_ is the BLAS
library of ROCm. Its examples are grouped like the BLAS itself. Level 1 works on
vectors, Level 2 on a matrix and a vector, and Level 3 on two matrices.

hipBLAS offers the same operations through an API that follows cuBLAS. See the
:doc:`hipBLAS examples <hipblas-examples>`. rocSOLVER uses the rocBLAS handle
type, so the same patterns apply to it. rocSPARSE has its own
``rocsparse_handle``.

Using rocBLAS from hipFORT
==========================

The ``hipfort_rocblas`` module follows the rocBLAS C API one to one. It
re-exports ``hipfort_rocblas_enums``, where the constants such as
``rocblas_operation_none``, ``rocblas_fill_lower``,
``rocblas_diagonal_non_unit`` and ``rocblas_side_left`` are defined. The
programs are in ``test/f2008/rocblas``, and :ref:`hipfort-examples` explains how
to build them.

Some of them, such as ``dgemv_batched`` and ``stpsv``, have no Fortran 2003
version. One more, ``test/f2018/rocblas/saxpy.f90``, uses the Fortran 2018
assumed-rank interfaces and is shown in `Arrays of rank greater than one`_.

Structure of a rocBLAS program
==============================

A rocBLAS program always goes through the same steps:

#. Create a handle with ``rocblas_create_handle``.
#. Optionally, choose where scalars live with ``rocblas_set_pointer_mode``.
   With ``rocblas_pointer_mode_host``, ``alpha``, ``beta`` and scalar results
   such as a dot product are in host memory. With
   ``rocblas_pointer_mode_device``, they are in device memory.
#. Allocate device memory and copy the input data to it. Use
   ``hipMalloc`` and ``hipMemcpy``, or the Fortran 2008 shortcut
   ``hipMalloc(source=...)``, which does both in one call.
#. Call the rocBLAS routine.
#. Call ``hipDeviceSynchronize`` before reading a result, whether it is in a
   host scalar or in device memory.
#. Copy the device results back to the host.
#. Free the device memory and release the handle with
   ``rocblas_destroy_handle``.

rocBLAS stores matrices by column, like Fortran, so Fortran arrays are passed
as they are, without transposing. The leading dimension of a device matrix is
usually its first dimension, ``size(dA,1)``.

Most routines exist in four precisions, ``s`` (real single), ``d`` (real
double), ``c`` (complex single) and ``z`` (complex double). Each section below
shows one precision and names the test files for the others.

Level 1: vector operations
==========================

Scaled vector update (axpy)
----------------------------

``rocblas_?axpy`` computes ``y := alpha * x + y``. The program runs it in single
precision and checks the result.

.. literalinclude:: ../../test/f2008/rocblas/saxpy.f08
   :language: fortran
   :start-at: program rocblas_saxpy_test

``daxpy.f08``, ``caxpy.f08`` and ``zaxpy.f08`` in ``test/f2008/rocblas`` cover
the other precisions.

Arrays of rank greater than one
--------------------------------

The Fortran 2008 array interfaces are generated for each rank, and vector
arguments only accept rank 1. A rank-3 array cannot be passed to
``rocblas_saxpy`` directly. With the ``HIPFORT_ASSUMED_RANK`` build option,
these overloads are replaced by a single Fortran 2018 wrapper with a
``dimension(..)`` argument, which accepts an array of any rank. The following
program passes rank-3 ``dx`` and ``dy`` to the same generic, and ``n`` counts
all their elements.

.. literalinclude:: ../../test/f2018/rocblas/saxpy.f90
   :language: fortran
   :start-at: ! Exercises the experimental F2018 assumed-rank interfaces: a rank-3 array is

It is the only assumed-rank test, and it is only built when
``HIPFORT_ASSUMED_RANK`` is enabled.

Vector scaling (scal)
---------------------

``rocblas_?scal`` computes ``x := alpha * x`` in place, so the device vector is
both input and output. The program copies the result into a second host array
to keep the input for the check.

.. literalinclude:: ../../test/f2008/rocblas/sscal.f08
   :language: fortran
   :start-at: program rocblas_sscal_test

The other precisions are in ``dscal.f08``, ``cscal.f08`` and ``zscal.f08``.

Complex vectors can also be scaled by a real ``alpha``. ``rocblas_csscal``
scales a single-precision complex vector by a single-precision real, and
``rocblas_zdscal`` does the same in double precision. See ``csscal.f08`` and
``zdscal.f08``.

Dot products
------------

``rocblas_?dot`` computes the dot product of two real vectors. The result is
written to host or device memory, depending on the pointer mode.

.. literalinclude:: ../../test/f2008/rocblas/sdot.f08
   :language: fortran
   :start-at: program rocblas_sdot_test

``ddot.f08`` is the double-precision version.

Complex vectors have two dot products. ``rocblas_?dotc`` conjugates the first
vector and ``rocblas_?dotu`` does not. ``cdotc.f08`` and ``cdotu.f08``, and
``zdotc.f08`` and ``zdotu.f08`` in double precision, use the same input and
expect different results.

Euclidean norm (nrm2)
---------------------

The Euclidean norm of a vector comes from ``rocblas_?nrm2``. As for the dot
product, the pointer mode decides where the result goes.

.. literalinclude:: ../../test/f2008/rocblas/snrm2.f08
   :language: fortran
   :start-at: program rocblas_snrm2_test

``dnrm2.f08`` is the double-precision version. The norm of a complex vector is
real, so the complex routines name both types. ``rocblas_scnrm2`` takes a
single-precision complex vector and returns a single-precision real, and
``rocblas_dznrm2`` does the same in double precision. See ``scnrm2.f08`` and
``dznrm2.f08``.

Sum of absolute values (asum)
-----------------------------

``rocblas_?asum`` sums the absolute values of the elements of a vector. For a
complex vector, it sums ``abs(real(x)) + abs(aimag(x))``, not the modulus.

.. literalinclude:: ../../test/f2008/rocblas/sasum.f08
   :language: fortran
   :start-at: program rocblas_sasum_test

``dasum.f08`` is the double-precision version. ``scasum.f08`` and
``dzasum.f08`` are the complex versions, named like ``scnrm2``.

Index of the largest or smallest element (iamax and iamin)
-----------------------------------------------------------

``rocblas_i?amax`` returns the index of the element with the largest absolute
value, and ``rocblas_i?amin`` the smallest. The index starts at 1, so it can
subscript a Fortran array directly.

.. literalinclude:: ../../test/f2008/rocblas/isamax.f08
   :language: fortran
   :start-at: program rocblas_isamax_test

Both exist in the four precisions, ``isamax.f08``, ``idamax.f08``,
``icamax.f08`` and ``izamax.f08`` for the maximum, and ``isamin.f08``,
``idamin.f08``, ``icamin.f08`` and ``izamin.f08`` for the minimum.

Level 2: matrix-vector operations
==================================

Matrix-vector multiplication
------------------------------

``rocblas_?gemv`` computes ``y := alpha * op(A) * x + beta * y``. The matrix and
the vector are constant, so the expected result is a constant vector.

.. literalinclude:: ../../test/f2008/rocblas/sgemv.f08
   :language: fortran
   :start-at: program rocblas_sgemv_test

See ``dgemv.f08``, ``cgemv.f08`` and ``zgemv.f08`` for the other precisions.

Batched matrix-vector multiplication
--------------------------------------

``rocblas_?gemv_batched`` runs several independent ``gemv`` in one launch.
``A``, ``x`` and ``y`` are each given as a device array of device pointers, one
per batch, not as a Fortran array. The program builds these pointer arrays and
copies them to the device.

.. literalinclude:: ../../test/f2008/rocblas/dgemv_batched.f08
   :language: fortran
   :start-at: program rocblas_dgemv_batched_test

It is the only Fortran 2008 batched ``gemv`` test.
``test/f2003/rocblas/rocblas_gemv_variants.f03`` calls the batched and
strided-batched ``gemv`` in all four precisions.

Rank-1 update (ger)
-------------------

To add the outer product of two vectors to a matrix in place, ``rocblas_?ger``
computes ``A := alpha * x * y**T + A``.

.. literalinclude:: ../../test/f2008/rocblas/sger.f08
   :language: fortran
   :start-at: program rocblas_sger_test

``dger.f08`` is the double-precision version. For complex vectors, the routine
is split in two, as for ``dotc`` and ``dotu``. ``rocblas_?gerc`` conjugates
``y`` and forms ``x * y**H``, and ``rocblas_?geru`` forms ``x * y**T``. See
``cgerc.f08``, ``cgeru.f08``, ``zgerc.f08`` and ``zgeru.f08``.

Triangular solve
------------------

``rocblas_?trsv`` solves ``A * x = b`` in place for a triangular ``A``. It takes
the fill mode (``rocblas_fill_lower`` or ``rocblas_fill_upper``), the transpose
operation and whether the diagonal is unit. ``dx`` holds ``b`` on entry and
``x`` on exit.

.. literalinclude:: ../../test/f2008/rocblas/strsv.f08
   :language: fortran
   :start-at: program rocblas_strsv_test

``dtrsv.f08``, ``ctrsv.f08`` and ``ztrsv.f08`` are the other precisions.

Packed triangular solve
--------------------------

``rocblas_?tpsv`` solves the same system as ``trsv`` with the matrix in packed
storage. Only the referenced triangle is kept, in a one-dimensional array, which
halves the memory for large matrices.

.. literalinclude:: ../../test/f2008/rocblas/stpsv.f08
   :language: fortran
   :start-at: program rocblas_stpsv_test

It is the only Fortran 2008 packed-storage test.
``test/f2003/rocblas/rocblas_tpsv_variants.f03`` covers ``tpsv`` in all four
precisions.

Level 3: matrix-matrix operations
==================================

Matrix-matrix multiplication
------------------------------

``rocblas_?gemm`` computes ``C := alpha * op(A) * op(B) + beta * C``. As for
``gemv``, the matrices are constant, so the exact result is a constant matrix.

.. literalinclude:: ../../test/f2008/rocblas/dgemm.f08
   :language: fortran
   :start-at: program rocblas_dgemm_test

The single-precision and complex versions are ``sgemm.f08``, ``cgemm.f08`` and
``zgemm.f08``.

Batched matrix multiplication
--------------------------------

``rocblas_?gemm_batched`` runs several independent ``gemm`` in one launch, with
``A``, ``B`` and ``C`` each given as a device array of device pointers. The
Fortran 2008 array interfaces do not fit this argument. A plain array would give
rocBLAS a single pointer, not an array of device pointers. The program builds the
pointer array with ``type(c_ptr)``, as in the Fortran 2003 interfaces. Only the
allocation of each batch uses ``hipMalloc(source=...)``.

.. literalinclude:: ../../test/f2008/rocblas/dgemm_batched.f08
   :language: fortran
   :start-at: ! Note: rocblas_?gemm_batched takes A, B and C as device arrays of device

``sgemm_batched.f08``, ``cgemm_batched.f08`` and ``zgemm_batched.f08`` cover the
other precisions.

Strided-batched matrix multiplication
-----------------------------------------

``rocblas_?gemm_strided_batched`` also runs several ``gemm`` in one launch.
Here ``A``, ``B`` and ``C`` are contiguous device arrays, with a fixed stride
between the matrices of two consecutive batches. When the batches are already
contiguous in memory, it is simpler to set up than ``gemm_batched``.

.. literalinclude:: ../../test/f2008/rocblas/dgemm_strided_batched.f08
   :language: fortran
   :start-at: program rocblas_dgemm_strided_batched_test

``sgemm_strided_batched.f08``, ``cgemm_strided_batched.f08`` and
``zgemm_strided_batched.f08`` cover the other precisions.

Triangular matrix multiplication
------------------------------------

For a triangular ``A``, ``rocblas_?trmm`` computes ``C := alpha * op(A) * B``,
or the same product with ``A`` on the right. The result goes to ``C``, and
``B`` is left unchanged. Passing ``B`` as ``C`` computes the product in place.

.. literalinclude:: ../../test/f2008/rocblas/dtrmm.f08
   :language: fortran
   :start-at: program rocblas_dtrmm_test

It is the only Fortran 2008 ``trmm`` test. ``test/f2003/rocblas/dtrmm.f03``
is the Fortran 2003 version, and ``rocblas_trmm_variants.f03`` covers the other
precisions and the batched forms.

Triangular solve with multiple right-hand sides
----------------------------------------------------

``rocblas_?trsm`` solves ``A * X = alpha * B`` in place for a triangular ``A``
and a matrix ``B`` of right-hand sides. It is the matrix version of ``trsv``.
``dB`` holds ``B`` on entry and the solution ``X`` on exit.

.. literalinclude:: ../../test/f2008/rocblas/dtrsm.f08
   :language: fortran
   :start-at: program rocblas_dtrsm_test

``strsm.f08``, ``ctrsm.f08`` and ``ztrsm.f08`` hold the other precisions.

Rank-k update (syrk and herk)
--------------------------------

``rocblas_?syrk`` computes ``C := alpha * op(A) * op(A)**T + beta * C`` for a
symmetric ``C``. Only the triangle given by the fill mode is referenced.

.. literalinclude:: ../../test/f2008/rocblas/ssyrk.f08
   :language: fortran
   :start-at: program rocblas_ssyrk_test

``dsyrk.f08``, ``csyrk.f08`` and ``zsyrk.f08`` cover the other precisions. For
complex data, the Hermitian version ``rocblas_?herk`` uses ``A * A**H`` and gives
a matrix with a real diagonal. See ``cherk.f08`` and ``zherk.f08``.

Symmetric and Hermitian matrix product (symm and hemm)
---------------------------------------------------------

With a symmetric ``A``, ``rocblas_?symm`` computes
``C := alpha * A * B + beta * C``, or the product with ``A`` on the right,
depending on the ``side`` argument. As for
``syrk``, only one triangle of ``A`` is referenced.

.. literalinclude:: ../../test/f2008/rocblas/ssymm.f08
   :language: fortran
   :start-at: program rocblas_ssymm_test

The other precisions are in ``dsymm.f08``, ``csymm.f08`` and ``zsymm.f08``.
``rocblas_?hemm`` is the Hermitian version for complex data. See ``chemm.f08``
and ``zhemm.f08``.

Matrix addition and transposition (geam)
--------------------------------------------

``rocblas_?geam`` computes ``C := alpha * op(A) + beta * op(B)``. Each operand
has its own transpose flag and either scalar can be zero, so the routine also
does an out-of-place transpose or a scaled copy.

.. literalinclude:: ../../test/f2008/rocblas/sgeam.f08
   :language: fortran
   :start-at: program rocblas_sgeam_test

``dgeam.f08``, ``cgeam.f08`` and ``zgeam.f08`` cover the other precisions.

Extended-precision matrix multiplication (gemm_ex)
------------------------------------------------------

``rocblas_gemm_ex`` computes ``D := alpha * op(A) * op(B) + beta * C``. The type
of each buffer and the compute type are given as ``rocblas_datatype_*``
arguments, which makes it the routine for mixed precision. It writes to a
separate ``D`` and leaves ``C`` unchanged. A ``rocblas_gemm_algo_*`` argument
selects the algorithm. The program uses ``rocblas_datatype_f32_r`` everywhere,
which gives an ordinary single-precision ``gemm``.

.. literalinclude:: ../../test/f2008/rocblas/gemm_ex.f08
   :language: fortran
   :start-at: program rocblas_gemm_ex_test

The types are run-time arguments, so ``gemm_ex.f08`` is not repeated for each
precision. ``dgemm_ex_fitness_query.f08`` calls ``rocblas_gemm_ex``
with the solution fitness query turned on, and
``test/f2003/rocblas/rocblas_gemm_ex_variants.f03`` covers the batched forms.
