.. meta::
  :description: rocSPARSE examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, rocSPARSE, sparse, Fortran, examples, tutorials

******************
rocSPARSE examples
******************

`rocSPARSE <https://rocm.docs.amd.com/projects/rocSPARSE/en/latest/>`_ is the
sparse linear algebra library of ROCm. The programs below go from sparse
matrix-vector products to incomplete factorizations. For the same operations
through an API that follows cuSPARSE, see the
:doc:`hipSPARSE examples <hipsparse-examples>`.

Using rocSPARSE from hipFORT
============================

The ``hipfort_rocsparse`` module follows the rocSPARSE C API one to one. Its
constants are in ``hipfort_rocsparse_enums``. The programs come from
``test/f2008/rocsparse``, and :ref:`hipfort-examples` explains how they are
built and checked.

Handles, formats and indices
============================

Every program creates a handle with ``rocsparse_create_handle`` and releases it
with ``rocsparse_destroy_handle``. Most programs store the matrix in CSR
(compressed sparse row), with a row-pointer array, a column-index array and a
values array. The block routines use BSR, and a few routines take COO row and
column arrays.

The programs use ``rocsparse_index_base_zero``, like the C samples. The host
arrays are ordinary Fortran arrays that start at 1, but the indices they hold
start at 0.

Many routines exist in four precisions, ``s`` (real single), ``d`` (real
double), ``c`` (complex single) and ``z`` (complex double). Unless a section
says otherwise, the program shown is the ``d`` one. The others only differ in
the host data type, the precision letter after ``rocsparse_`` and, in the
generic API, the ``rocsparse_datatype_*`` value given to the descriptors.

SpMV, SpMM, SDDMM, SpSV and SpSM belong to the generic API. They take
descriptors for their operands (``rocsparse_create_csr_descr``,
``rocsparse_create_dnmat_descr``, ``rocsparse_create_dnvec_descr``) and run in
stages. You query the size of a workspace, run the preprocessing or analysis if
any, then compute. The descriptor constructors only take ``type(c_ptr)``, so the
Fortran 2008 programs pass ``c_loc`` of their device arrays. The generic API
also takes ``alpha`` and ``beta`` by address (``c_loc(alpha)``). The older
routines such as ``bsrmv`` and ``gemvi`` take them as host scalars.

Sparse matrix-vector and matrix-matrix products
===============================================

``spmv`` computes ``y = alpha*A*x + beta*y`` for a sparse ``A``. The program
describes ``A`` in CSR and ``x`` and ``y`` as dense vectors, then runs the
``buffer_size``, ``preprocess`` and ``compute`` stages.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dspmv.f08
   :language: fortran

With a dense matrix ``B`` in place of ``x``, ``spmm`` computes
``C = alpha*A*B + beta*C`` in the same three stages.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dspmm.f08
   :language: fortran

Sampled dense-dense matrix multiplication
=========================================

In ``sddmm``, the dense product ``A*B`` is only computed where the sparse ``C``
has nonzeros, ``C = alpha * (A*B) .* spy(C) + beta*C``. It is the core of
attention and graph neural network kernels. ``A`` and ``B`` are dense
descriptors and ``C`` a CSR descriptor.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsddmm.f08
   :language: fortran

Sparse triangular solves
========================

``spsv`` solves ``op(A)*y = alpha*x`` for a sparse triangular ``A`` and one
right-hand side. Its preprocess stage analyzes the sparsity pattern once, and
the analysis can be reused for later solves.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsptrsv.f08
   :language: fortran

``spsm`` solves the same system for several right-hand sides at once, given as a
dense matrix.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsptrsm.f08
   :language: fortran

Sparse matrix arithmetic
========================

``csrgemm`` computes ``C = alpha*A*B`` for sparse ``A`` and ``B``. The pattern of
``C`` is not known in advance, so it takes two passes. The ``nnz`` pass computes
the number of nonzeros and the row pointers of ``C``, then the second pass fills
in its column indices and values.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrgemm.f08
   :language: fortran

The sum ``C = alpha*A + beta*B`` is done by ``csrgeam``, in the same two
passes.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrgeam.f08
   :language: fortran

Block-sparse matrix-vector products
===================================

``bsrmv`` multiplies a matrix in BSR (block sparse row) format by a dense vector.
BSR stores the nonzeros as small dense blocks, which suits matrices with a block
structure. The routine takes a matrix descriptor and a matrix-info handle.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dbsrmv.f08
   :language: fortran

``gebsrmv`` does the same with rectangular blocks, which have their own row and
column dimensions.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dgebsrmv.f08
   :language: fortran

Incomplete factorization preconditioners
========================================

An incomplete factorization gives approximate factors with the sparsity of the
input, to use as a preconditioner. Each routine runs an analysis stage, then the
factorization. ``csrilu0`` computes an incomplete LU factorization without
fill-in. On a matrix with no fill-in, such as a tridiagonal one, it gives the
exact LU, which the program checks.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrilu0.f08
   :language: fortran

``csric0`` is the incomplete Cholesky factorization of a symmetric positive
definite matrix.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsric0.f08
   :language: fortran

``spildlt0`` computes an incomplete LDL\ :sup:`H` factorization with the generic
API. It creates a descriptor, sets the input, runs the analysis and the
factorization, then queries whether the matrix was found singular.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_spildlt0.f08
   :language: fortran

Tridiagonal and pentadiagonal solvers
=====================================

``gtsv`` is a direct solver for a tridiagonal system, given its three diagonals.
Only its single-precision program is in the test suite.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_sgtsv.f08
   :language: fortran

``gpsv_interleaved_batch`` solves a batch of pentadiagonal systems stored
interleaved, so that the GPU reads the independent systems with coalesced
memory accesses.

.. literalinclude:: ../../test/f2008/rocsparse/zgpsv_interleaved_batch.f08
   :language: fortran
   :start-at: program rocsparse_zgpsv_interleaved_batch_test

Sparse vector operations
========================

``gthr`` gathers the entries of a dense vector ``y`` at given indices into a
sparse vector ``x_val``, and ``sctr`` scatters a sparse vector back into a dense
one.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dgthr.f08
   :language: fortran

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsctr.f08
   :language: fortran

``doti`` computes the dot product of a sparse and a dense vector, and ``gemvi``
computes ``y = alpha*A*x + beta*y`` for a dense ``A`` and a sparse ``x``.

.. literalinclude:: ../../test/f2008/rocsparse/ddoti.f08
   :language: fortran
   :start-at: program rocsparse_ddoti_test

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dgemvi.f08
   :language: fortran

Format conversions
==================

``csr2csc`` converts CSR to CSC, which amounts to transposing the matrix.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsr2csc.f08
   :language: fortran

``csr2coo`` and ``coo2csr`` convert between the row pointers of CSR and the row
indices of COO, the compressed and expanded forms of the same information.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_csr2coo.f08
   :language: fortran

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_coo2csr.f08
   :language: fortran
