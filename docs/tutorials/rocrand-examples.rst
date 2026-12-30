.. meta::
  :description: rocRAND examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, rocRAND, random, Fortran, examples, tutorials

****************
rocRAND examples
****************

`rocRAND <https://rocm.docs.amd.com/projects/rocRAND/en/latest/>`_ generates
pseudo-random and quasi-random numbers directly in GPU memory. Below is one
program per generator, followed by the Poisson and log-normal distributions.
To build and run them, see :ref:`hipfort-examples`.

hipRAND offers the same generators through an API that follows cuRAND. See the
:doc:`hipRAND examples <hiprand-examples>`.

Using rocRAND from hipFORT
==========================

The programs import two modules: ``hipfort_rocrand`` for the interfaces and
``hipfort_rocrand_enums`` for the generator enumerators, such as
``ROCRAND_RNG_PSEUDO_PHILOX4_32_10``. They are in ``test/f2008/rocrand``, and
every one of them also exists in ``test/f2003/rocrand``.

.. _rocrand-program-steps:

Steps of a rocRAND program
==========================

A rocRAND program always takes the same steps:

#. Create a generator with ``rocrand_create_generator``. The enumerator you pass
   selects the algorithm.
#. Configure it. A pseudo-random generator takes a seed with
   ``rocrand_set_seed``. A quasi-random generator takes a number of dimensions
   with ``rocrand_set_quasi_random_generator_dimensions``.
#. Allocate a device buffer for the numbers.
#. Call the ``rocrand_generate_*`` routine of the distribution you want.
#. Call ``hipDeviceSynchronize`` before reading the results.
#. Copy the buffer back to the host.
#. Free the device memory and release the generator with
   ``rocrand_destroy_generator``.

The numbers land directly in device memory. The programs on this page, in
``test/f2008`` as well as in ``test/f2003``, call the raw C interface. It takes
the output buffer as a ``type(c_ptr)``, and the programs pass it
``c_loc(dx(1))``. rocRAND also has host generators, created with
``rocrand_create_generator_host``, but they are not covered here.

The ``rocrand_generate_*`` routines also have an array form, except the
``half``, ``char`` and ``short`` ones. It takes the device array itself, such
as one allocated with ``hipMalloc``. No test calls it. The lines below fill a
device array with uniform values through this form.

.. code-block:: fortran

   integer(c_size_t), parameter :: n = 1000
   real(c_float), pointer, dimension(:) :: dx

   call hipCheck(hipMalloc(dx, n))
   call rocrandCheck(rocrand_generate_uniform(gen, dx, n))

The array form accepts a scalar or a rank-1 array, not an array of higher rank.

The count argument is a number of elements, not of bytes. Its type is
``integer(c_size_t)``, in the array form as well. With a default ``integer``
count, no specific routine of the generic matches and the program does not
compile.

With a fixed seed the sequence is reproducible, so a statistical check passes
or fails the same way on every run. Errors are caught by ``rocrandCheck``.

.. _rocrand-output-distributions:

Output distributions
====================

Each generator below is tested with the same four combinations of distribution
and precision. Only the routine called and the type of the output buffer change.
The page shows one program per generator. The others are in
``test/f2008/rocrand``, named after the generator with the suffixes
``_uniform``, ``_uniform_double``, ``_normal`` and ``_normal_double``.

* ``rocrand_generate_uniform`` fills the buffer with ``real(c_float)`` values,
  uniformly distributed over ``(0, 1]``. A correct sample has a mean near 0.5.
  ``rocrand_generate_uniform_double`` is the ``real(c_double)`` form.
* ``rocrand_generate_normal`` also takes a mean and a standard deviation.
  ``rocrand_generate_normal_double`` is its double-precision form.

The Poisson and log-normal distributions are only tested with the Philox
generator. They have their own section at the end of the page.

Pseudo-random generators
========================

Apart from the enumerator passed at creation, the four pseudo-random programs
are identical in structure. All of them are seeded with ``rocrand_set_seed``.

XORWOW
------

``ROCRAND_RNG_PSEUDO_XORWOW`` selects XORWOW, a generator based on xorshift.
This program generates uniform single-precision values. It checks that they lie
in ``(0, 1]`` and that the sample mean and standard deviation are close to 0.5
and 1/sqrt(12).

.. literalinclude:: ../../test/f2008/rocrand/xorwow_uniform.f08
   :language: fortran
   :start-at: program rocrand_xorwow_uniform_test

Philox
------

``ROCRAND_RNG_PSEUDO_PHILOX4_32_10`` selects Philox, a counter-based generator.
This program uses the normal distribution, with its extra ``mean`` and
``stddev`` arguments. It checks the sample standard deviation as well as the
mean, because a generator with the right mean and the wrong spread would
otherwise pass.

.. literalinclude:: ../../test/f2008/rocrand/philox_normal.f08
   :language: fortran
   :start-at: program rocrand_philox_normal_test

The Poisson and log-normal programs below also use Philox.

MRG32K3A
--------

``ROCRAND_RNG_PSEUDO_MRG32K3A`` selects the combined multiple recursive
generator MRG32k3a.

.. literalinclude:: ../../test/f2008/rocrand/mrg32k3a_uniform.f08
   :language: fortran
   :start-at: program rocrand_mrg32k3a_uniform_test

MTGP32
------

``ROCRAND_RNG_PSEUDO_MTGP32`` selects the Mersenne Twister for graphics
processors. This program uses the normal distribution.

.. literalinclude:: ../../test/f2008/rocrand/mtgp32_normal.f08
   :language: fortran
   :start-at: program rocrand_mtgp32_normal_test

Quasi-random generators
=======================

Sobol32
-------

``ROCRAND_RNG_QUASI_SOBOL32`` produces a low-discrepancy sequence, which covers
the sample space more evenly than a pseudo-random one. It takes a number of
dimensions instead of a seed. The program calls
``rocrand_set_quasi_random_generator_dimensions`` in place of
``rocrand_set_seed``, and the rest is the same.

.. literalinclude:: ../../test/f2008/rocrand/sobol32_uniform.f08
   :language: fortran
   :start-at: program rocrand_sobol32_uniform_test

Poisson and log-normal distributions
====================================

Both distributions are tested with Philox only.

Poisson
-------

``rocrand_generate_poisson`` draws from a Poisson distribution with parameter
``lambda``. It produces unsigned 32-bit integers, not floating-point values.
The host and device buffers are therefore ``integer(c_int)``, while ``lambda``
is ``real(c_double)``. The mean and the variance of a Poisson distribution are
both ``lambda``, and the program checks both.

.. literalinclude:: ../../test/f2008/rocrand/philox_poisson.f08
   :language: fortran
   :start-at: program rocrand_philox_poisson_test

This is the only rocRAND Poisson program. Its Fortran 2003 version is
``test/f2003/rocrand/philox_poisson.f03``.

Log-normal
----------

``rocrand_generate_log_normal`` produces values whose logarithm follows a
normal distribution with the given mean and standard deviation. All samples
are therefore positive. The program takes their logarithm and checks the mean
and standard deviation of the result.

.. literalinclude:: ../../test/f2008/rocrand/philox_log_normal.f08
   :language: fortran
   :start-at: program rocrand_philox_log_normal_test

``rocrand_generate_log_normal_double`` is the double-precision form, tested in
``test/f2008/rocrand/philox_log_normal_double.f08``.

Querying the rocRAND version
============================

``rocrand_get_version`` writes the library version to an ``integer(c_int)``
argument. The program passes the variable itself, not its ``c_loc``. The value
is ``major*100000 + minor*100 + patch``.

.. literalinclude:: ../../test/f2008/rocrand/rocrand_version.f08
   :language: fortran
   :start-at: program rocrand_version_test
