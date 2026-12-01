.. meta::
  :description: hipSPARSE examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipSPARSE, sparse, Fortran, examples, tutorials

******************
hipSPARSE examples
******************

`hipSPARSE <https://rocm.docs.amd.com/projects/hipSPARSE/en/latest/>`_ runs on
top of rocSPARSE, with an API that follows cuSPARSE. This page covers sparse
products, the pointer mode, triangular solves, an incomplete LU factorization,
graph coloring and format conversions. The same operations written against
rocSPARSE directly are in the :doc:`rocSPARSE examples <rocsparse-examples>`.

Using hipSPARSE from hipFORT
============================

Three modules are involved. ``hipfort_hipsparse`` holds the interfaces,
``hipfort_hipsparse_enums`` the constants, and ``hipfort_enums`` the
``HIP_R_*`` and ``HIP_C_*`` data types of the generic API. The programs are in
``test/f2008/hipsparse``. Building them is covered in :ref:`hipfort-examples`.

Conventions
===========

A handle is created with ``hipsparseCreate`` at the start of each program and
released with ``hipsparseDestroy`` at the end.

* **Precisions.** Many routines exist in four precisions, ``s`` (real single),
  ``d`` (real double), ``c`` (complex single) and ``z`` (complex double). The
  programs shown are in double precision unless noted. The others only differ in
  the host data type, the precision letter after ``hipsparse`` and, in the
  generic API, the ``HIP_R_*`` or ``HIP_C_*`` value given to the descriptors.
* **Sparse formats.** Most programs store the matrix in CSR (compressed sparse
  row), with a row-pointer array, a column-index array and a values array. A few
  routines take COO row and column arrays.
* **Zero-based indices.** The programs use ``HIPSPARSE_INDEX_BASE_ZERO``, like
  the hipSPARSE C samples. The host arrays are ordinary Fortran arrays that
  start at 1, but the indices they hold start at 0.
* **Two APIs.** The generic API (SpMV, SpMM, SDDMM, SpSV, SpSM) takes
  descriptors for its operands (``hipsparseCreateCsr``,
  ``hipsparseCreateDnMat``, ``hipsparseCreateDnVec``) and runs in stages. You
  query the size of a workspace, run the preprocessing or analysis if any, then
  compute. The older API (``csrsv2``, ``csrilu02``) uses an info handle and a
  matrix descriptor (``hipsparseCreateMatDescr``). ``gemvi`` only needs a
  workspace buffer.
* **Empty workspaces.** When the workspace query of SpMV, SpMM or SDDMM returns
  0, pass a null pointer as the buffer. hipSPARSE returns
  ``HIPSPARSE_STATUS_INVALID_VALUE`` if it gets a non-null buffer for an empty
  workspace. These programs only allocate the buffer when its size is positive.

Sparse matrix-vector and matrix-matrix products
===============================================

``SpMV`` computes ``y = alpha*A*x + beta*y`` for a sparse ``A``. The program
describes ``A`` in CSR and ``x`` and ``y`` as dense vectors, then runs the
``SpMV_bufferSize`` and ``SpMV`` stages.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dspmv.f08
   :language: fortran
   :start-at: program hipsparse_dspmv

For a dense matrix ``B`` instead of a vector, ``SpMM`` computes
``C = alpha*A*B + beta*C``.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dspmm.f08
   :language: fortran
   :start-at: program hipsparse_dspmm

Scalars on the host or on the device
====================================

``alpha`` and ``beta`` are passed by address, and the pointer mode of the handle
says where that address points. A handle starts in host pointer mode, so the
programs on this page pass ``c_loc`` of host variables. This program checks
that default, then switches to device mode with ``hipsparseSetPointerMode`` and
back to host mode, reading the mode with ``hipsparseGetPointerMode`` after each
step.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_pointer_mode.f08
   :language: fortran
   :start-at: program hipsparse_pointer_mode

The trap is that the mode stays on the handle. After
``HIPSPARSE_POINTER_MODE_DEVICE``, every later call with that handle reads its
scalars at device addresses, and ``c_loc`` of a host variable is taken as one.
The scalars have to move to the device with the mode.

The next program, in Fortran 2003, does this for SpMV. It copies ``alpha`` and
``beta`` into ``hipMalloc`` buffers and passes those ``type(c_ptr)`` to
``SpMV_bufferSize`` and ``SpMV``. Several other routines have a device pointer
mode test in ``test/f2003/hipsparse`` too. :doc:`../how-to/fortran-interfaces`
lists the interface forms that take device scalars.

.. literalinclude:: ../../test/f2003/hipsparse/hipsparse_dspmv_devptr.f03
   :language: fortran
   :start-at: program hipsparse_dspmv_devptr

Sampled dense-dense matrix multiplication
=========================================

``SDDMM`` evaluates the dense product ``A*B`` only where the sparse ``C`` has
nonzeros, ``C = alpha * (A*B) .* spy(C) + beta*C``. ``A`` and ``B`` are dense
descriptors and ``C`` a CSR descriptor. The program runs the
``SDDMM_bufferSize``, ``SDDMM_preprocess`` and ``SDDMM`` stages.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dsddmm.f08
   :language: fortran
   :start-at: program hipsparse_dsddmm

Sparse triangular solves
========================

The generic ``SpSV`` solves a sparse triangular system for one right-hand side,
and ``SpSM`` for several right-hand sides at once. Both run an analysis stage
between the buffer size query and the solve.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dsptrsv.f08
   :language: fortran
   :start-at: program hipsparse_dsptrsv

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dsptrsm.f08
   :language: fortran
   :start-at: program hipsparse_dsptrsm

The older ``csrsv2`` solve uses an info handle instead. The program creates a
matrix descriptor and a ``csrsv2`` info object, queries the buffer size, runs
the analysis, then solves.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dcsrsv2.f08
   :language: fortran
   :start-at: program hipsparse_dcsrsv2

Sparse matrix-matrix multiplication
===================================

``csrgemm`` computes ``C = A*B`` for sparse ``A`` and ``B``. The pattern of
``C`` is not known in advance, so it takes two passes. The ``nnz`` pass computes
the number of nonzeros and the row pointers of ``C``, then the second pass fills
in its column indices and values.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dcsrgemm.f08
   :language: fortran
   :start-at: program hipsparse_dcsrgemm

Incomplete-LU preconditioner
============================

``csrilu02`` computes an incomplete LU factorization without fill-in, to use as
a preconditioner. It uses an info handle. The program queries the buffer size,
runs the analysis of the sparsity pattern, then the factorization. After either
phase, ``hipsparseXcsrilu02_zeroPivot`` reports a breakdown. This program does
not call it. The numeric boost program below calls it after the factorization.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dcsrilu02.f08
   :language: fortran
   :start-at: program hipsparse_dcsrilu02

``hipsparseDcsrilu02_numericBoost``, called between the analysis and the
factorization, replaces small pivots. A pivot within ``tol`` of zero becomes
``boost_val``, with the sign of the pivot. The program factors
``tridiag(-1, 4, -1)`` of size 5 twice, comparing with an LU computed on the
host. Boost is off the first time. The second time ``tol = 10`` and
``boost_val = 8``, so every pivot is replaced.

``tol`` and ``boost_val`` are optional arguments, left out when boost is off.
hipSPARSE keeps their addresses and reads them during ``hipsparseDcsrilu02``,
so they must outlive the factorization. This program is Fortran 2003 only.

.. literalinclude:: ../../test/f2003/hipsparse/hipsparse_dcsrilu02_boost_optional.f03
   :language: fortran
   :start-at: program hipsparse_dcsrilu02_boost_optional

Graph coloring
==============

``csrcolor`` assigns a color to each row of a matrix with a symmetric sparsity
pattern, such that rows joined by an off-diagonal nonzero differ in color. Rows
of the same color can then be updated independently. ``fractionToColor`` is the
share of rows to color, ``ncolors`` the number of colors found, and the optional
``reordering`` a permutation that groups rows by color.

The double-precision program colors the 5-point Laplacian of a 3 by 3 grid with
``fractionToColor = 1``. It calls ``hipsparseDcsrcolor`` once with
``reordering`` set to ``c_null_ptr`` and once with a ``hipMalloc`` buffer,
each time with a fresh color-info object. It checks the coloring after both
calls, and that the reordering is a permutation of the rows. The matrix and the
coloring are Fortran device arrays, ``fractionToColor`` and ``ncolors`` host
variables.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dcsrcolor_reordering_devptr.f08
   :language: fortran
   :start-at: program hipsparse_dcsrcolor_reordering_devptr

The single-precision program, ``hipsparse_scsrcolor_fraction_host``, colors a
5 by 5 tridiagonal matrix and passes ``reordering`` as a Fortran device array
like the other outputs.

Tridiagonal solver
==================

``gtsv2`` is a direct solver for a tridiagonal system, given its three
diagonals. The test suite only has it in single precision.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_sgtsv.f08
   :language: fortran
   :start-at: program hipsparse_sgtsv

Sparse vector operations
========================

``gthr`` gathers the entries of a dense vector ``y`` at given indices into a
sparse vector ``x_val``, and ``sctr`` scatters a sparse vector back into a dense
one.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dgthr.f08
   :language: fortran
   :start-at: program hipsparse_dgthr

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dsctr.f08
   :language: fortran
   :start-at: program hipsparse_dsctr

``gemvi`` computes ``y = alpha*A*x + beta*y`` for a dense ``A`` and a sparse
``x``. Its workspace size comes from a ``gemvi_bufferSize`` query.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dgemvi.f08
   :language: fortran
   :start-at: program hipsparse_dgemvi

Format conversions
==================

``csr2csc`` converts CSR to CSC, which amounts to transposing the matrix.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_dcsr2csc.f08
   :language: fortran
   :start-at: program hipsparse_dcsr2csc

``csr2coo`` and ``coo2csr`` convert between the row pointers of CSR and the row
indices of COO, the compressed and expanded forms of the same information. They
only touch indices, so each has a single ``X`` entry point instead of one per
precision.

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_xcsr2coo.f08
   :language: fortran
   :start-at: program hipsparse_xcsr2coo

.. literalinclude:: ../../test/f2008/hipsparse/hipsparse_xcoo2csr.f08
   :language: fortran
   :start-at: program hipsparse_xcoo2csr
