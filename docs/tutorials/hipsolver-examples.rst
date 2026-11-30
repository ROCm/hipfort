.. meta::
  :description: hipSOLVER examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipSOLVER, LAPACK, Fortran, examples, tutorials

******************
hipSOLVER examples
******************

`hipSOLVER <https://rocm.docs.amd.com/projects/hipSOLVER/en/latest/>`_ provides
dense linear algebra through an API that follows cuSOLVER. On AMD GPUs, it calls
rocSOLVER. This page covers LU and Cholesky factorizations, QR, and eigenvalue
and singular value problems, all in double precision. The
:doc:`rocSOLVER examples <rocsolver-examples>` have the same programs written
with the ``hipfort_rocsolver`` module.

Using hipSOLVER from hipFORT
============================

Use the ``hipfort_hipsolver`` module for the interfaces and
``hipfort_hipsolver_enums`` for the constants. :ref:`hipfort-examples` explains
how to build the programs and where the tests live. The double-precision
``getrs``, ``potrf``, ``syevd`` and ``gesvd`` programs shown here have no Fortran
2003 version.

Workspace and info
==================

hipSOLVER routines need a GPU workspace. Its size comes from a separate query,
not from a call with ``lwork = -1``. A call follows the same steps as in
cuSOLVER.

#. Create a handle with ``hipsolverCreate``.
#. Query the workspace size with the ``_bufferSize`` routine that goes with the
   routine, for example ``hipsolverDgetrf_bufferSize``. The query returns a
   number of *elements*, so allocate ``lwork * sizeof(element)`` bytes on the
   device. That is ``lwork * 8`` for a double-precision routine.
#. Call the routine with the workspace and its size.
#. Copy the device ``info`` output back to check for success.
#. Release the handle with ``hipsolverDestroy``.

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

``getrs`` solves ``A*X = B`` with the factors and pivots from ``getrf``. The
program forms ``b = A*x`` for a known ``x``, factorizes, solves, and checks that
it gets ``x`` back.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgetrs.f08
   :language: fortran

Cholesky factorization and solve
================================

The Cholesky factorization of a symmetric or Hermitian positive definite matrix
is done by ``potrf``. The factor goes into the triangle given by the fill
mode. The program uses ``HIPSOLVER_FILL_MODE_UPPER`` and checks the factor
against the known one.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dpotrf.f08
   :language: fortran

``potrs`` solves ``A*X = B`` with the factor from ``potrf``. The program forms
``b = A*x`` for a known ``x`` and checks that it gets ``x`` back.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dpotrs.f08
   :language: fortran

Batched Cholesky
================

``potrfBatched`` factorizes many matrices in one call. It takes ``A`` as an
array of device pointers, and that array is itself in *device* memory. The
program allocates each matrix on the device and collects their addresses in a
host array. It copies that array to a device buffer and passes the buffer as
``A``. ``info`` is a device array with one entry per matrix.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dpotrfbatched.f08
   :language: fortran

QR factorization
================

``geqrf`` computes ``A = Q*R``. ``R`` overwrites the upper triangle of ``A``,
and the Householder vectors that represent ``Q`` go below it. Their scalar
factors go to ``tau``.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgeqrf.f08
   :language: fortran

``geqrf`` does not form ``Q``. ``orgqr`` (``ungqr`` for complex) builds it from
the Householder vectors. ``ormqr`` (``unmqr`` for complex) multiplies a matrix by
``Q`` or ``Q**T`` without forming it.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dorgqr.f08
   :language: fortran

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dormqr.f08
   :language: fortran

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

``syevj`` and ``heevj`` solve the same problem with a Jacobi algorithm, often
faster on small matrices. With ``HIPSOLVER_EIG_MODE_VECTOR``, the eigenvectors
overwrite the matrix. The program checks ``A*v = lambda*v`` for each pair.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dsyevj.f08
   :language: fortran

Singular value decomposition
============================

The singular value decomposition ``A = U*S*V**T`` comes from ``gesvd``. Its
``character(c_char)`` job codes choose which singular vectors are computed. The
program asks for the singular values only (``'N'``). It checks
``sum(sigma_i**2) == ||A||_F**2``, which holds whatever the sign and order
conventions.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgesvd.f08
   :language: fortran

``gesvdj`` computes the same decomposition with a Jacobi algorithm. The program
asks for all the singular vectors and rebuilds ``A`` from the factors. This check
does not depend on the sign or order of the singular vectors.

.. literalinclude:: ../../test/f2008/hipsolver/hipsolver_dgesvdj.f08
   :language: fortran
