.. meta::
  :description: rocSPARSE examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, rocSPARSE, sparse, Fortran, examples, tutorials

******************
rocSPARSE examples
******************

`rocSPARSE <https://rocm.docs.amd.com/projects/rocSPARSE/en/latest/>`_ is the
sparse linear algebra library of ROCm. The programs below cover its generic
API, its preconditioners, solvers and format conversions. For the same
operations through an API that follows cuSPARSE, see the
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
also takes ``alpha`` and ``beta`` by address (``c_loc(alpha)``). ``bsrmv`` and
``gemvi`` take them as host scalars.

Sparse matrix-vector and matrix-matrix products
===============================================

``spmv`` computes ``y = alpha*A*x + beta*y`` for a sparse ``A``. The program
describes ``A`` in CSR and ``x`` and ``y`` as dense vectors, then runs the
``buffer_size``, ``preprocess`` and ``compute`` stages.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dspmv.f08
   :language: fortran
   :start-at: program dspmv

With a dense matrix ``B`` in place of ``x``, ``spmm`` computes
``C = alpha*A*B + beta*C`` in the same three stages.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dspmm.f08
   :language: fortran
   :start-at: program dspmm

Scalars on the host or on the device
====================================

The generic routines read ``alpha`` and ``beta`` through an address. The pointer
mode of the handle decides whether that address is in host or device memory. A
new handle is in host pointer mode, which is why the programs on this page pass
``c_loc`` of ordinary Fortran variables. The next program sets the mode with
``rocsparse_set_pointer_mode`` and reads it back with
``rocsparse_get_pointer_mode``, going from host to device and back to host.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_pointer_mode.f08
   :language: fortran
   :start-at: program rocsparse_pointer_mode_test

The mode belongs to the handle, not to a call. Once it is
``rocsparse_pointer_mode_device``, every routine called with that handle takes
the scalar addresses as device addresses, including ``c_loc`` of a host
variable. A program that switches modes has to move its scalars as well.

The next program, in Fortran 2003, does the SpMV above in device pointer mode.
It copies ``alpha`` and ``beta`` to ``hipMalloc`` buffers and passes these
``type(c_ptr)`` to the three stages. Several other routines have a device
pointer mode test in ``test/f2003/rocsparse`` too.
:doc:`../how-to/fortran-interfaces` describes which interface forms accept
device scalars.

.. literalinclude:: ../../test/f2003/rocsparse/rocsparse_dspmv_devptr.f03
   :language: fortran
   :start-at: program dspmv_devptr

Sampled dense-dense matrix multiplication
=========================================

In ``sddmm``, the dense product ``A*B`` is only computed where the sparse ``C``
has nonzeros, ``C = alpha * (A*B) .* spy(C) + beta*C``. ``A`` and ``B`` are
dense descriptors and ``C`` a CSR descriptor.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsddmm.f08
   :language: fortran
   :start-at: program dsddmm

Sparse triangular solves
========================

``spsv`` solves ``op(A)*y = alpha*x`` for a sparse triangular ``A`` and one
right-hand side. Its preprocess stage analyzes the sparsity pattern once, and
the analysis can be reused for later solves.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsptrsv.f08
   :language: fortran
   :start-at: program dsptrsv

``spsm`` solves the same system for several right-hand sides at once, given as a
dense matrix.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsptrsm.f08
   :language: fortran
   :start-at: program dsptrsm

Sparse matrix arithmetic
========================

``csrgemm`` computes ``C = alpha*A*B`` for sparse ``A`` and ``B``. The pattern of
``C`` is not known in advance, so it takes two passes. The ``nnz`` pass computes
the number of nonzeros and the row pointers of ``C``, then the second pass fills
in its column indices and values.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrgemm.f08
   :language: fortran
   :start-at: program dcsrgemm

The sum ``C = alpha*A + beta*B`` is done by ``csrgeam``, in the same two
passes.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrgeam.f08
   :language: fortran
   :start-at: program dcsrgeam

Block-sparse matrix-vector products
===================================

``bsrmv`` multiplies a matrix in BSR (block sparse row) format by a dense vector.
BSR stores the nonzeros as small dense blocks, which suits matrices with a block
structure. The routine takes a matrix descriptor and a matrix-info handle.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dbsrmv.f08
   :language: fortran
   :start-at: program dbsrmv

``gebsrmv`` does the same in general BSR format, where the blocks can be
rectangular, with their own row and column dimensions. The program passes the
same value for both, so its blocks are square.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dgebsrmv.f08
   :language: fortran
   :start-at: program dgebsrmv

Incomplete factorization preconditioners
========================================

An incomplete factorization gives approximate factors with the sparsity of the
input, to use as a preconditioner. Each routine runs an analysis stage, then the
factorization. ``csrilu0`` computes an incomplete LU factorization without
fill-in. On a matrix with no fill-in, such as a tridiagonal one, it gives the
exact LU, which the program checks.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrilu0.f08
   :language: fortran
   :start-at: program dcsrilu0

A zero pivot makes the factorization unusable. Numeric boost replaces the pivots
that fall within ``boost_tol`` of zero by ``boost_val``. It is turned on with
``rocsparse_dcsrilu0_numeric_boost``, between the analysis and the
factorization. The program below, in Fortran 2003 only, factors a tridiagonal
matrix whose first pivot is zero, with ``boost_tol = 1e-8`` and
``boost_val = 2``. It checks that the factors are those of the same matrix with
2 as first pivot.

The library keeps the addresses of ``boost_tol`` and ``boost_val`` in the info
object and reads them during ``rocsparse_dcsrilu0``, so both variables must
still exist at that point. When boost is off, the program leaves the two
optional arguments out.

.. literalinclude:: ../../test/f2003/rocsparse/rocsparse_dcsrilu0_numeric_boost_opt.f03
   :language: fortran
   :start-at: program rocsparse_dcsrilu0_numeric_boost_opt

``csric0`` is the incomplete Cholesky factorization of a symmetric positive
definite matrix.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsric0.f08
   :language: fortran
   :start-at: program dcsric0

``spildlt0`` computes an incomplete LDL\ :sup:`H` factorization with the generic
API. It creates a descriptor, sets the input, runs the analysis and the
factorization, then queries whether the matrix was found singular.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_spildlt0.f08
   :language: fortran
   :start-at: program spildlt0

Graph coloring
==============

``csrcolor`` colors the graph of a matrix with a symmetric sparsity pattern.
Two rows joined by an off-diagonal nonzero never get the same color, so the rows
of one color are independent of each other. The routine returns ``ncolors`` and
a 0-based color per row, and ``fraction_to_color`` sets the share of rows to
color. The optional ``reordering`` output is a permutation that groups the rows
by color.

The program colors the 5-point Laplacian of a 3 by 3 grid with
``fraction_to_color = 1``, using a color-info object from
``rocsparse_create_color_info``. It runs twice, once with ``reordering`` set to
``c_null_ptr`` and once with a device buffer. Each run checks that adjacent rows
have different colors and that every color is below ``ncolors``. The second one
also checks that ``reordering`` is a permutation. The matrix and ``coloring``
are Fortran device arrays, ``fraction_to_color`` and ``ncolors`` are host
variables, and ``reordering`` is a ``type(c_ptr)``.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsrcolor_reordering_devptr.f08
   :language: fortran
   :start-at: program rocsparse_dcsrcolor_reordering_devptr

Tridiagonal and pentadiagonal solvers
=====================================

``gtsv`` is a direct solver for a tridiagonal system, given its three diagonals.
The program below is in single precision. The Fortran 2003 program
``test/f2003/rocsparse/rocsparse_gtsv_variants.f03`` calls ``gtsv`` and
``gtsv_no_pivot`` in the four precisions, and
``test/f2003/rocsparse/rocsparse_gtsv_batch_variants.f03`` does the same for
``gtsv_no_pivot_strided_batch`` and ``gtsv_interleaved_batch``.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_sgtsv.f08
   :language: fortran
   :start-at: program rocsparse_sgtsv_test

``gpsv_interleaved_batch`` solves a batch of pentadiagonal systems stored
interleaved, so that the GPU reads the independent systems with coalesced
memory accesses. The program below is in complex double precision.
``test/f2003/rocsparse/rocsparse_gpsv_variants.f03`` covers the ``s``, ``d``
and ``c`` precisions.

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
   :start-at: program dgthr

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dsctr.f08
   :language: fortran
   :start-at: program dsctr

``doti`` computes the dot product of a sparse and a dense vector, and ``gemvi``
computes ``y = alpha*A*x + beta*y`` for a dense ``A`` and a sparse ``x``. The
``doti`` program switches the handle to device pointer mode, so the result goes
to a device scalar.

.. literalinclude:: ../../test/f2008/rocsparse/ddoti.f08
   :language: fortran
   :start-at: program rocsparse_ddoti_test

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dgemvi.f08
   :language: fortran
   :start-at: program dgemvi

Format conversions
==================

``csr2csc`` converts CSR to CSC, which amounts to transposing the matrix.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dcsr2csc.f08
   :language: fortran
   :start-at: program dcsr2csc

``csr2coo`` and ``coo2csr`` convert between the row pointers of CSR and the row
indices of COO, the compressed and expanded forms of the same information.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_csr2coo.f08
   :language: fortran
   :start-at: program csr2coo

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_coo2csr.f08
   :language: fortran
   :start-at: program coo2csr

``gebsr2gebsc`` is the block version of ``csr2csc``. It converts a general BSR
matrix, here with 2 by 3 blocks, to BSC (block sparse column). The blocks are
reordered by column and their values are copied unchanged, which the program
checks. The workspace size comes from ``rocsparse_dgebsr2gebsc_buffer_size``,
which writes it to a host ``integer(c_size_t)``.

.. literalinclude:: ../../test/f2008/rocsparse/rocsparse_dgebsr2gebsc_buffer_size_host.f08
   :language: fortran
   :start-at: program rocsparse_dgebsr2gebsc_buffer_size_host

``dense_to_sparse`` goes from a dense matrix descriptor to a sparse one, here
from a 3 by 4 column-major matrix to CSR. The number of nonzeros is not known in
advance, so the CSR descriptor starts with its row pointers only. The program
calls the routine three times, and the arguments select the stage.

1. Without a buffer, it returns the buffer size.
2. With a buffer and no ``buffer_size``, it runs the analysis. Then
   ``rocsparse_spmat_get_size`` gives the number of nonzeros, and the program
   allocates the column indices and values and attaches them with
   ``rocsparse_csr_set_pointers``.
3. With both, it fills the CSR arrays.

There is only a Fortran 2003 program. ``buffer_size`` is an optional argument of
its interface, so the analysis call leaves it out and passes ``temp_buffer`` by
keyword.

.. literalinclude:: ../../test/f2003/rocsparse/rocsparse_ddense_to_sparse_buffer_size_opt.f03
   :language: fortran
   :start-at: program rocsparse_ddense_to_sparse_buffer_size_opt

Sorting sparse matrices
=======================

``spsort`` sorts the indices of a sparse matrix and moves the values with them.
It has its own descriptor, created with ``rocsparse_spsort_descr_create`` and
configured with ``rocsparse_spsort_set_input``, which takes the address and size
of each input. The descriptor has no default algorithm, so the program sets
``rocsparse_spsort_alg_default`` on each one. A sort runs an analysis stage and
a compute stage, each with a buffer sized by ``rocsparse_spsort_buffer_size``.

The program sorts a CSR matrix whose column indices are scrambled within each
row, in place, by passing the same matrix descriptor as source and target. It
then sorts a COO matrix out of place, by column and then by row, with
``rocsparse_direction_column`` as the direction input. It checks the indices and
values of both, and that the COO source is unchanged. A stage that needs no
workspace gets ``c_null_ptr``, because ``rocsparse_spsort`` rejects a non-null
buffer of size zero. ``spsort`` was added in ROCm 10.2, and the test is Fortran
2003 only.

.. literalinclude:: ../../test/f2003/rocsparse/rocsparse_spsort.f03
   :language: fortran
   :start-at: program spsort

Copying and transposing dense matrices
======================================

``rocsparse_dnmat_copy_data`` copies the data of one dense matrix descriptor into
another, and ``rocsparse_dnmat_transpose`` writes the transpose. Both take a
scaling factor ``alpha`` that is not a scalar but a dense vector descriptor. A
descriptor created with ``rocsparse_dnvec_descr_create_scalar`` holds one factor
and records whether it is in host or device memory. A descriptor created with
``rocsparse_create_dnvec_descr`` over device memory can hold one factor per
batch, with its batch count and stride set by
``rocsparse_dnvec_set_strided_batch``. The pointer mode of the handle does not
apply to ``alpha``. The program uses descriptors of length 1 over device memory,
so one factor scales the whole matrix.

Starting from a 2 by 3 column-major matrix ``X``, the program copies ``X``
without scaling by passing ``c_null_ptr`` as ``alpha``. It then copies ``2*X``
into a row-major descriptor over the same output buffer, so the layout changes
during the copy, and finally writes ``-X^T`` into a 3 by 2 matrix. Like
``spsort``, these routines came with ROCm 10.2 and the test is Fortran 2003
only.

.. literalinclude:: ../../test/f2003/rocsparse/rocsparse_dnmat_copy_transpose.f03
   :language: fortran
   :start-at: program dnmat_copy_transpose
