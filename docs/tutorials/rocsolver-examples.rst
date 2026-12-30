.. meta::
  :description: rocSOLVER examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, rocSOLVER, LAPACK, Fortran, examples, tutorials

******************
rocSOLVER examples
******************

`rocSOLVER <https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/>`_ is the
LAPACK library of ROCm. The programs on this page go from LU and Cholesky
factorizations to eigenvalue and singular value problems. For the same
operations through an API that follows cuSOLVER, see the
:doc:`hipSOLVER examples <hipsolver-examples>`.

Using rocSOLVER from hipFORT
============================

The interfaces are in ``hipfort_rocsolver``, which follows the rocSOLVER C API
one to one, and the constants are in ``hipfort_rocsolver_enums``. rocSOLVER is
built on rocBLAS and uses its handle type, so every program also uses
``hipfort_rocblas`` for ``rocblas_create_handle`` and the rocBLAS constants.
This is why the build needs the ``rocblas`` component as well:

.. code-block:: cmake

   find_package(hipfort REQUIRED COMPONENTS hip rocblas rocsolver)

   add_executable(my_solver rocsolver_dgetrf.f08)
   target_link_libraries(my_solver PRIVATE hipfort::rocsolver hipfort::rocblas hipfort::hip)

The rest of the setup is common to all the libraries and is covered in
:ref:`hipfort-examples`. The ``getrf_batched``, ``getrf_64``, ``potri``,
``gecon_lange`` and ``zhegvdx_nev`` programs on this page have no Fortran 2003
version.

Arguments and outputs
=====================

All the programs here are in double precision. The ``s``, ``c`` and ``z``
versions only differ in the host data type and the letter after
``rocsolver_``. Matrices are column-major, like Fortran arrays, so a
two-dimensional Fortran array is a rocSOLVER matrix with leading dimension
``lda = size(A, 1)``.

rocSOLVER writes the status ``info`` to *device* memory. The C binding declares
it as ``type(c_ptr)``, so pass ``c_loc(dInfo)`` for a device buffer ``dInfo``.
The array overloads declare it as ``integer(c_int)``, which must also be on the
device, for example a rank-0 pointer allocated with ``hipMalloc``. A host
integer compiles but makes the GPU fault. In the batched routines, ``info`` is
a device array of ``batch_count`` integers.

Other outputs such as ``ipiv`` are also written on the device and passed as
device buffers. ``ipiv`` holds the pivot indices or, in the QR routines, the
Householder scalars that LAPACK calls ``tau``.

The constants that choose between ``A`` and ``A**T``
(``rocblas_operation_none``, ``rocblas_operation_transpose``) and the stored
triangle (``rocblas_fill_upper``, ``rocblas_fill_lower``) come from
``hipfort_rocblas_enums``. The ``rocblas_evect_*`` and ``rocblas_svect_*``
values, which choose whether vectors are computed, belong to rocSOLVER despite
their prefix. They are in ``hipfort_rocsolver_enums``.

LU factorization and solve
==========================

``getrf`` computes the LU factorization ``A = P*L*U`` with partial pivoting.
The factors overwrite ``A`` and the pivot indices go to ``ipiv``. The program
checks both against reference values.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgetrf.f08
   :language: fortran
   :start-at: program dgetrf

``getrs`` solves ``A*X = B`` with the factors and pivots from ``getrf``. The
program forms ``b = A*x`` for a known ``x``, factorizes, solves, and checks that
it gets ``x`` back.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgetrs.f08
   :language: fortran
   :start-at: program dgetrs

``getrf_npvt`` factorizes without pivoting, which is valid when no row
interchanges are needed, as for a diagonally dominant matrix. ``getf2`` is the
unblocked kernel, with the same interface. See
``test/f2008/rocsolver/rocsolver_dgetrf_npvt.f08`` and
``rocsolver_dgetf2.f08``.

Batched LU
==========

rocSOLVER can factorize many matrices in one call, in two forms. The batched
form, ``getrf_batched``, takes ``A`` as a device array of device pointers, one
per matrix. ``ipiv`` is a single device buffer with a stride ``strideP`` between
matrices, and ``info`` is a device array with one entry per matrix.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgetrf_batched.f08
   :language: fortran
   :start-at: program dgetrf_batched

The strided batched form, ``getrf_strided_batched``, stores the matrices one
after the other in a single device buffer, at a fixed stride. There is no
pointer array to build. See
``test/f2008/rocsolver/rocsolver_dgetrf_strided_batched.f08``.

The 64-bit integer API
======================

The ``_64`` routines take 64-bit dimensions, pivots and ``info``, for problems
beyond the 32-bit range. ``getrf_64`` is ``getrf`` with ``integer(c_int64_t)``
dimensions. The program below does not use the Fortran array forms. It passes
all its device buffers as ``type(c_ptr)``, including the 64-bit ``ipiv`` and
``info``, so it calls the raw C interface.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgetrf_64.f08
   :language: fortran
   :start-at: program dgetrf_64

The ``_64`` routines have the same array forms as the 32-bit ones, with
``integer(c_int64_t)`` in place of ``integer(c_int)`` for ``ipiv`` and
``info``. With device arrays allocated by ``hipMalloc``, the ``getrf_64`` call
of the program above becomes the one below. As in the ``getrf`` program,
``info`` is passed with ``c_loc``.

.. code-block:: fortran

   real(c_double), pointer :: dA(:,:)
   integer(c_int64_t), pointer :: dIpiv(:)
   integer(c_int64_t), pointer :: dInfo(:)

   call hipCheck(hipMalloc(dA, source=hA))
   call hipCheck(hipMalloc(dIpiv, N))
   call hipCheck(hipMalloc(dInfo, 1))
   call rocsolverCheck(rocsolver_dgetrf_64(handle, M, N, dA, lda, dIpiv, c_loc(dInfo)))

Cholesky factorization and solve
================================

For a symmetric or Hermitian positive definite matrix, ``potrf`` computes the
Cholesky factorization. The factor goes into the triangle given by the fill
mode. The program uses ``rocblas_fill_upper`` and checks the factor against the
known one.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dpotrf.f08
   :language: fortran
   :start-at: program dpotrf

``potrs`` solves ``A*X = B`` with the factor from ``potrf``. ``posv`` does the
factorization and the solve in one call. See
``test/f2008/rocsolver/rocsolver_dpotrs.f08`` and ``rocsolver_dposv.f08``.

Matrix inverse
==============

``getri`` computes ``inv(A)`` from the LU factors and pivots of ``getrf``, and
writes it over ``A``. The program inverts a 3 by 3 matrix whose determinant is
1, so the exact inverse has integer entries, and compares the result with it.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgetri.f08
   :language: fortran
   :start-at: program dgetri

``getri_npvt`` does the same from the factors of ``getrf_npvt`` and takes no
``ipiv``. See ``test/f2008/rocsolver/rocsolver_dgetri_npvt.f08``, which inverts
a diagonally dominant matrix and checks ``A * inv(A) == I``.

For a symmetric positive definite matrix, ``potri`` computes the inverse from
the Cholesky factor of ``potrf``. Only the triangle given by the fill mode is
written. The program copies the upper triangle into the lower one before it
checks ``A * inv(A) == I``.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dpotri.f08
   :language: fortran
   :start-at: program dpotri

Condition number
================

``gecon`` estimates the reciprocal condition number ``rcond`` of ``A`` from its
LU factors and the norm of the original matrix, which ``lange`` computes. Both
routines write their result on the device, and ``gecon`` also reads ``anorm``
there, so the norm goes from one call to the next without a copy. The program
uses the 1-norm (``rocsolver_norm_type_one``) on a 2 by 2 matrix and compares
``rcond`` with the value computed from the explicit inverse.

The device scalars are rank-0 pointers allocated with ``hipMalloc``. The program
makes the calls twice, first with the pointers themselves, then with ``c_loc``
of them. The Fortran array overloads accept both forms for the scalar outputs of
rocSOLVER, ``info`` included.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgecon_lange.f08
   :language: fortran
   :start-at: program dgecon_lange

QR factorization
================

``geqrf`` computes ``A = Q*R``. ``R`` overwrites the upper triangle of ``A``,
and the Householder vectors that represent ``Q`` go below it. Their scalar
factors go to the argument that rocSOLVER calls ``ipiv`` (``tau`` in LAPACK).

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgeqrf.f08
   :language: fortran
   :start-at: program dgeqrf

``geqrf`` does not form ``Q``. ``orgqr`` (``ungqr`` for complex) builds it from
the Householder vectors. ``ormqr`` (``unmqr`` for complex) multiplies a matrix by
``Q`` or ``Q**T`` without forming it. See
``test/f2008/rocsolver/rocsolver_dorgqr.f08`` and ``rocsolver_dormqr.f08``.

Linear least squares
====================

To solve the least squares problem ``min || A*X - B ||``, ``gels`` uses a QR or
LQ factorization. For an underdetermined system, it solves the minimum norm
problem. The program solves a square nonsingular system and checks that ``B`` is
overwritten with the known solution.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgels.f08
   :language: fortran
   :start-at: program dgels

Symmetric eigenvalues
=====================

The eigenvalues of a symmetric matrix, and optionally its eigenvectors, come
from ``syev`` (``heev`` for Hermitian matrices). ``rocblas_evect_none`` or
``rocblas_evect_original`` selects whether the eigenvectors are computed. The
program asks for the eigenvalues only.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dsyev.f08
   :language: fortran
   :start-at: program dsyev

``syevd`` and ``heevd`` solve the same problem with a divide-and-conquer
algorithm, and ``syevj`` and ``heevj`` with a Jacobi algorithm. See
``test/f2008/rocsolver/rocsolver_dsyevd.f08`` and ``rocsolver_dsyevj.f08``.
``syevj`` also writes the final ``residual`` and the number of sweeps
``n_sweeps`` on the device. ``rocsolver_dsyevj_sweeps.f08`` reads them back and
checks them.

Selected eigenvalues
====================

``syevdx`` (``heevdx`` for Hermitian matrices) computes a subset of the
eigenvalues and, optionally, their eigenvectors. With ``rocblas_erange_value``
the subset is the eigenvalues in ``(vl, vu]``. With ``rocblas_erange_index`` it
is the ``il``-th to ``iu``-th, in increasing order. The eigenvectors go to a
separate matrix ``Z``. The number of eigenvalues found, ``nev``, is written on
the device, like ``info``.

The program asks for indices 1 to ``N``, the full spectrum. It checks
``nev == N``, ``A*z = lambda*z`` and ``||z|| = 1`` for each pair.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dsyevdx.f08
   :language: fortran
   :start-at: program dsyevdx

``ssyevdx``, ``cheevdx`` and ``zheevdx`` cover the other precisions.

Generalized symmetric eigenvalues
=================================

``sygvd`` (``hegvd`` for Hermitian matrices) solves ``A*x = lambda*B*x`` for a
symmetric ``A`` and a symmetric positive definite ``B``. ``rocblas_eform_ax``
selects this form. ``rocblas_eform_abx`` and ``rocblas_eform_bax`` select
``A*B*x = lambda*x`` and ``B*A*x = lambda*x``. The eigenvalues go to ``D`` in
increasing order. ``E`` is a device array of size ``n`` that the routine uses
internally. On exit, ``B`` holds its Cholesky factor.

With ``rocblas_evect_original``, the eigenvectors overwrite ``A``. The program
checks ``A*v = lambda*B*v`` and ``v**T*B*v = 1`` for each pair.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dsygvd.f08
   :language: fortran
   :start-at: program dsygvd

``ssygvd``, ``chegvd`` and ``zhegvd`` cover the other precisions.

``sygvdx`` and ``hegvdx`` combine the generalized problem with the selection of
``syevdx``. This program asks ``zhegvdx`` for eigenvalues 2 to 4 of a 5 by 5
Hermitian tridiagonal matrix, with ``B = I``. The matrix is unitarily similar
to ``tridiag(-1, 2, -1)``, so the program knows the eigenvalues. It checks
``nev == 3``, the three eigenvalues, and ``A*z = lambda*z``. ``nev`` and
``info`` are rank-0 device pointers, passed both directly and as ``c_loc``.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_zhegvdx_nev.f08
   :language: fortran
   :start-at: program zhegvdx_nev

``rocsolver_ssygvdx.f08``, ``rocsolver_dsygvdx.f08``, ``rocsolver_chegvdx.f08``
and ``rocsolver_zhegvdx.f08`` use the same routines on the full spectrum.

Singular value decomposition
============================

The singular value decomposition ``A = U*S*V**T`` is computed by ``gesvd``. The
``rocblas_svect_*`` arguments choose which singular vectors are computed. The
program asks for all of them and rebuilds ``A`` from the factors. rocSOLVER
returns ``V**T``, not ``V``.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgesvd.f08
   :language: fortran
   :start-at: program dgesvd

``gesvdj`` computes the same decomposition with a Jacobi algorithm, often
faster on small matrices. See
``test/f2008/rocsolver/rocsolver_dgesvdj.f08``.

Symmetric indefinite factorization
==================================

``sytrf`` computes the Bunch-Kaufman factorization of a symmetric indefinite
matrix, and ``sytrs`` solves ``A*X = B`` with it. The program factorizes with
``rocblas_fill_upper`` and checks the solution.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dsytrs.f08
   :language: fortran
   :start-at: program dsytrs

Triangular inverse
==================

``trtri`` inverts a triangular matrix in place. The program inverts an upper
triangular matrix and checks ``U * inv(U) == I``.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dtrtri.f08
   :language: fortran
   :start-at: program dtrtri

Reductions to condensed form
============================

Some routines reduce a matrix to a condensed form, or solve the condensed
problem. They are the building blocks of the eigenvalue and SVD algorithms.

* ``gebrd`` reduces a general matrix to bidiagonal form.
* ``sytrd`` reduces a symmetric matrix to tridiagonal form, and ``latrd``
  reduces a leading block of it.
* ``sterf`` computes the eigenvalues of a symmetric tridiagonal matrix, and
  ``steqr`` and ``stedc`` compute its eigenvalues and eigenvectors.
* ``larft`` forms the triangular factor of a block of Householder reflectors.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dgebrd.f08
   :language: fortran
   :start-at: program dgebrd

``sterf`` only takes the diagonal and the off-diagonal of the tridiagonal
matrix.

.. literalinclude:: ../../test/f2008/rocsolver/rocsolver_dsterf.f08
   :language: fortran
   :start-at: program dsterf

See ``test/f2008/rocsolver`` for the ``sytrd``, ``latrd``, ``steqr``,
``stedc``, and ``larft`` programs.
