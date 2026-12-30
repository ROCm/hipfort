.. meta::
  :description: hipSOLVER examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipSOLVER, LAPACK, Fortran, examples, tutorials

******************
hipSOLVER examples
******************

`hipSOLVER <https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/>`_ provides
dense linear algebra through an API that follows cuSOLVER. It calls
rocSOLVER. This page covers LU and Cholesky factorizations, QR, least squares,
and eigenvalue and singular value problems, all in double precision. The
:doc:`rocSOLVER examples <rocsolver-examples>` have the same programs written
with the ``hipfort_rocsolver`` module.

Using hipSOLVER from hipFORT
============================

Use the ``hipfort_hipsolver`` module for the interfaces and
``hipfort_hipsolver_enums`` for the constants. :ref:`hipfort-examples` explains
how to build the programs and where the tests live. The double-precision
``getrs``, ``potrf``, ``syevd`` and ``gesvd`` programs shown here have no
Fortran 2003 version. The batched LU, QR and least squares programs shown here
are Fortran 2003 programs.

Workspace and info
==================

hipSOLVER routines need a GPU workspace. Its size comes from a separate query,
not from a call with ``lwork = -1``. A call follows the same steps as in
cuSOLVER.

#. Create a handle with ``hipsolverCreate``.
#. Query the workspace size with the ``_bufferSize`` routine that goes with the
   routine, for example ``hipsolverDgetrf_bufferSize``.
#. Allocate ``lwork * c_sizeof(x)`` bytes on the device, with ``x`` a variable
   of the element type. That is ``lwork * 8`` for a double-precision routine.
#. Call the routine with the workspace and the ``lwork`` returned by the query,
   unchanged.
#. Copy the device ``info`` output back to check for success.
#. Release the handle with ``hipsolverDestroy``.

The unit of ``lwork`` depends on the routine. On ROCm, the queries of
``getrf``, ``getrs``, ``potrf``, ``potrs``, ``potri``, ``geqrf``, ``gebrd``,
``gels`` and ``gesv``, of their batched forms and of ``getriBatched`` return a
number of bytes. The other queries return a number of elements, or a number of
bytes if the environment variable ``HIPSOLVER_BUFFERSIZE_RETURN_BYTES`` is set.
Each routine reads ``lwork`` in the unit of its own query, so pass it
unchanged. A buffer of ``lwork * c_sizeof(x)`` bytes is then large enough in
both cases. For the queries that return bytes, ``lwork`` bytes are enough. The
Fortran 2008 programs shown below still allocate ``lwork * 8`` bytes for them,
more than needed.

The work buffer is a plain ``type(c_ptr)``, in the Fortran 2008 programs as well.
``info`` is written to *device* memory, so allocate it on the device, not as a
host scalar. In the batched routines, it is a device array of ``batch_count``
integers.

Other details:

* Matrices are column-major, like Fortran arrays. A two-dimensional Fortran
  array is a matrix with leading dimension ``lda = size(A, 1)``.
* The ``s``, ``c`` and ``z`` versions of a routine only differ in the host data
  type and the letter after ``hipsolver``.
* ``HIPSOLVER_FILL_MODE_UPPER`` and ``HIPSOLVER_FILL_MODE_LOWER`` choose the
  stored triangle. ``HIPSOLVER_EIG_MODE_NOVECTOR`` and
  ``HIPSOLVER_EIG_MODE_VECTOR`` choose whether eigenvectors are computed.
* The job arguments of ``gesvd`` are ``character(c_char)`` codes (``'N'``,
  ``'A'``, ``'S'``, ``'O'``) passed by value.

LU factorization and solve
==========================

``getrf`` computes the LU factorization ``A = P*L*U`` with partial pivoting.
The factors overwrite ``A`` and the pivot indices go to ``ipiv``. The program
queries the workspace size with ``hipsolverDgetrf_bufferSize``, factorizes, and
checks the factors and pivots against reference values.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgetrf.f08
   :language: fortran
   :start-at: program hipsolver_dgetrf

``getrs`` solves ``A*X = B`` with the factors and pivots from ``getrf``. The
right-hand side ``b`` is ``A*x`` for ``x = (1, 1, 1)``. The program factorizes,
solves, and checks that it gets ``x`` back.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgetrs.f08
   :language: fortran
   :start-at: program hipsolver_dgetrs

Cholesky factorization and solve
================================

The Cholesky factorization of a symmetric or Hermitian positive definite matrix
is done by ``potrf``. The factor goes into the triangle given by the fill
mode. The program uses ``HIPSOLVER_FILL_MODE_UPPER`` and checks the factor
against the known one.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dpotrf.f08
   :language: fortran
   :start-at: program hipsolver_dpotrf

``potrs`` solves ``A*X = B`` with the factor from ``potrf``. The program forms
``b = A*x`` for a known ``x`` and checks that it gets ``x`` back.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dpotrs.f08
   :language: fortran
   :start-at: program dpotrs

Batched Cholesky
================

``potrfBatched`` factorizes many matrices in one call. It takes ``A`` as an
array of device pointers, and that array is itself in *device* memory. The
program allocates each matrix on the device and collects their addresses in a
host array. It copies that array to a device buffer and passes the buffer as
``A``. ``info`` is a device array with one entry per matrix.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dpotrfbatched.f08
   :language: fortran
   :start-at: program dpotrfbatched

Batched LU, solve and inverse
=============================

``getrfBatched``, ``getrsBatched`` and ``getriBatched`` are hipSOLVER routines
with no cuSOLVER counterpart. They take the matrices as device arrays of device
pointers, like ``potrfBatched``. The pivots of all the matrices share one device
buffer, ``strideP`` apart. Their workspace query returns ``lwork`` as an
``integer(c_size_t)``, and the program allocates ``lwork`` bytes, one buffer
large enough for the three routines.

The status outputs differ between the three routines. ``getrfBatched`` and
``getriBatched`` write one ``info`` per matrix to a device array.
``getrsBatched`` writes a single ``info`` to a *host* integer, passed with
``c_loc``. The program factorizes two 3 by 3 matrices, solves ``A*x = b`` for
each, and checks ``x``. It then writes the inverses to a second set of matrices
and checks ``A * inv(A) == I``.

.. literalinclude:: ../../test/f2003/hipsolver/hipsolver_dgetrfbatched.f03
   :language: fortran
   :start-at: program dgetrfbatched

``hipsolver_dgetrfbatched_work.f08`` calls ``getrfBatched`` through the
Fortran 2008 interfaces, with ``ipiv`` and ``info`` as device arrays. Its second
call passes ``c_null_ptr`` as the workspace with ``lwork = 0``. rocSOLVER then
uses the workspace managed by the handle.

QR factorization
================

``geqrf`` computes ``A = Q*R``. ``R`` overwrites the upper triangle of ``A``,
and the Householder vectors that represent ``Q`` go below it. Their scalar
factors go to ``tau``.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgeqrf.f08
   :language: fortran
   :start-at: program dgeqrf

``geqrf`` does not form ``Q``. ``orgqr`` (``ungqr`` for complex) builds it from
the Householder vectors. ``ormqr`` (``unmqr`` for complex) multiplies a matrix by
``Q`` or ``Q**T`` without forming it.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dorgqr.f08
   :language: fortran
   :start-at: program dorgqr

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dormqr.f08
   :language: fortran
   :start-at: program dormqr

Batched QR and least squares
============================

``geqrfBatched`` factorizes many matrices in one call. Both ``A`` and ``tau``
are device arrays of device pointers, one matrix and one ``tau`` vector per
entry. Argument errors go to ``info``, a host integer. The program factorizes
two 4 by 3 matrices. For each, it rebuilds ``Q`` from the Householder vectors
and compares ``Q*R`` with the original matrix.

.. literalinclude:: ../../test/f2003/hipsolver/hipsolver_dgeqrfbatched.f03
   :language: fortran
   :start-at: program dgeqrfbatched

``gelsBatched`` solves ``min || A*x - c ||`` for each matrix of the batch.
``A`` and ``C`` are device arrays of device pointers, and the solution
overwrites the first ``n`` rows of each ``C``. The routine takes two status
outputs: ``hInfo``, a host integer for argument errors, and ``devInfo``, a
device array with one entry per matrix. The program solves two overdetermined
4 by 2 systems. Their right-hand sides are ``c = A*x``, so the least squares
solution is exactly ``x``.

.. literalinclude:: ../../test/f2003/hipsolver/hipsolver_dgelsbatched.f03
   :language: fortran
   :start-at: program dgelsbatched

Symmetric eigenvalues
=====================

For a symmetric matrix, ``syevd`` (``heevd`` for Hermitian matrices) computes
the eigenvalues, and optionally the eigenvectors, with a divide-and-conquer
algorithm. The ``HIPSOLVER_EIG_MODE_*`` argument selects whether the
eigenvectors are computed. The program asks for the eigenvalues only. It checks
their sum against the trace and the sum of their squares against
``||A||_F**2``.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dsyevd.f08
   :language: fortran
   :start-at: program hipsolver_dsyevd

``syevj`` and ``heevj`` solve the same problem with a Jacobi algorithm, often
faster on small matrices. With ``HIPSOLVER_EIG_MODE_VECTOR``, the eigenvectors
overwrite the matrix. The program checks ``A*v = lambda*v`` for each pair.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dsyevj.f08
   :language: fortran
   :start-at: program dsyevj

Selected eigenvalues
====================

``syevdx`` (``heevdx`` for Hermitian matrices) computes the eigenvalues in a
range, given by ``HIPSOLVER_EIG_RANGE_ALL``, ``HIPSOLVER_EIG_RANGE_V`` (values
in ``(vl, vu]``) or ``HIPSOLVER_EIG_RANGE_I`` (indices ``il`` to ``iu``). The
number found goes to ``nev``. Unlike ``info``, and unlike ``nev`` in rocSOLVER,
``nev`` is a *host* integer. The workspace query takes ``nev`` as well.

The program asks for the whole spectrum with eigenvectors, which overwrite
``A``. It checks ``nev == N``, ``A*v = lambda*v`` and ``||v|| = 1``.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dsyevdx.f08
   :language: fortran
   :start-at: program hipsolver_dsyevdx

``ssyevdx``, ``cheevdx`` and ``zheevdx`` cover the other precisions.

Generalized symmetric eigenvalues
=================================

``sygvd`` (``hegvd`` for Hermitian matrices) solves ``A*x = lambda*B*x`` for a
symmetric ``A`` and a symmetric positive definite ``B``.
``HIPSOLVER_EIG_TYPE_1`` selects this form, and ``HIPSOLVER_EIG_TYPE_2`` and
``HIPSOLVER_EIG_TYPE_3`` select ``A*B*x = lambda*x`` and ``B*A*x = lambda*x``.
With ``HIPSOLVER_EIG_MODE_VECTOR``, the eigenvectors overwrite ``A``. The
program checks ``A*v = lambda*B*v`` and ``v**T*B*v = 1`` for each pair.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dsygvd.f08
   :language: fortran
   :start-at: program hipsolver_dsygvd

``ssygvd``, ``chegvd`` and ``zhegvd`` cover the other precisions. ``sygvdx``
and ``hegvdx`` add the range selection of ``syevdx``, with ``nev`` on the host
again. See ``test/f2008/hipsolver/hipsolver_dsygvdx.f08``, which asks for the
whole spectrum.

Singular value decomposition
============================

The singular value decomposition ``A = U*S*V**T`` comes from ``gesvd``. Its
``character(c_char)`` job codes choose which singular vectors are computed. The
program asks for the singular values only (``'N'``). It checks
``sum(sigma_i**2) == ||A||_F**2``, which holds whatever the sign and order
conventions.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgesvd.f08
   :language: fortran
   :start-at: program hipsolver_dgesvd

``gesvdj`` computes the same decomposition with a Jacobi algorithm. The program
asks for all the singular vectors and rebuilds ``A`` from the factors. This check
does not depend on the sign or order of the singular vectors.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgesvdj.f08
   :language: fortran
   :start-at: program dgesvdj
