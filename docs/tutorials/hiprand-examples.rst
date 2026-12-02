.. meta::
  :description: hipRAND examples written with the hipFORT Fortran interfaces
  :keywords: hipFORT, ROCm, hipRAND, random, Fortran, examples, tutorials

****************
hipRAND examples
****************

`hipRAND <https://rocm.docs.amd.com/projects/hipRAND/en/latest/>`_ runs on top
of rocRAND, with an API that follows cuRAND. The hipRAND tests are the
:doc:`rocRAND examples <rocrand-examples>` with the routines renamed. They cover
the same generators and distributions and check the same statistics. This page
lists the hipRAND names and shows each program. The explanations are on the
rocRAND page. Building the programs is covered in :ref:`hipfort-examples`.

Using hipRAND from hipFORT
==========================

The interfaces are in ``hipfort_hiprand``, and the generator enumerators, such
as ``HIPRAND_RNG_PSEUDO_PHILOX4_32_10``, are in ``hipfort_hiprand_enums``.
The programs come from ``test/f2008/hiprand``. Each has a twin in
``test/f2003/hiprand``.

From rocRAND names to hipRAND names
===================================

A hipRAND program goes through the
:ref:`same steps as a rocRAND program <rocrand-program-steps>`, from creating
the generator to synchronizing the device and releasing the generator. Only the
names of the routines and enumerators differ:

================================================= ============================================
rocRAND                                           hipRAND
================================================= ============================================
``rocrand_create_generator``                      ``hiprandCreateGenerator``
``rocrand_create_generator_host``                 ``hiprandCreateGeneratorHost``
``rocrand_destroy_generator``                     ``hiprandDestroyGenerator``
``rocrand_set_seed``                              ``hiprandSetPseudoRandomGeneratorSeed``
``rocrand_set_quasi_random_generator_dimensions`` ``hiprandSetQuasiRandomGeneratorDimensions``
``rocrand_generate_uniform``                      ``hiprandGenerateUniform``
``rocrand_generate_uniform_double``               ``hiprandGenerateUniformDouble``
``rocrand_generate_normal``                       ``hiprandGenerateNormal``
``rocrand_generate_normal_double``                ``hiprandGenerateNormalDouble``
``rocrand_generate_poisson``                      ``hiprandGeneratePoisson``
``rocrand_generate_log_normal``                   ``hiprandGenerateLogNormal``
``rocrand_generate_log_normal_double``            ``hiprandGenerateLogNormalDouble``
``rocrand_get_version``                           ``hiprandGetVersion``
``ROCRAND_RNG_*``                                 ``HIPRAND_RNG_*``, with the same suffixes
``rocrandCheck``                                  ``hiprandCheck``
================================================= ============================================

Everything else works as in rocRAND. Numbers are generated in device memory.
The programs pass ``c_loc(dx(1))``. An overload that takes the array itself
also exists. Counts are numbers of elements of type ``integer(c_size_t)``. As with rocRAND, the host generators
are not covered here. The four output distributions are described in
:ref:`rocrand-output-distributions`.

Pseudo-random generators
========================

All four are seeded with ``hiprandSetPseudoRandomGeneratorSeed``.

XORWOW
------

The XORWOW program draws uniform single-precision values from
``HIPRAND_RNG_PSEUDO_XORWOW``. It checks their range, mean and standard
deviation.

.. literalinclude:: ../../test/f2008/hiprand/xorwow_uniform.f08
   :language: fortran
   :start-at: program hiprand_xorwow_uniform_test

``test/f2008/hiprand/xorwow_uniform_double.f08``, ``xorwow_normal.f08`` and
``xorwow_normal_double.f08`` cover the other distributions.

Philox
------

Philox is selected with ``HIPRAND_RNG_PSEUDO_PHILOX4_32_10``. This program
calls ``hiprandGenerateNormal``, which takes ``mean`` and ``stddev`` after the
count.

.. literalinclude:: ../../test/f2008/hiprand/philox_normal.f08
   :language: fortran
   :start-at: program hiprand_philox_normal_test

``test/f2008/hiprand/philox_uniform.f08``, ``philox_uniform_double.f08`` and
``philox_normal_double.f08`` cover the other distributions. The Poisson and
log-normal programs below also use Philox.

MRG32K3A
--------

The enumerator for MRG32k3a is ``HIPRAND_RNG_PSEUDO_MRG32K3A``.

.. literalinclude:: ../../test/f2008/hiprand/mrg32k3a_uniform.f08
   :language: fortran
   :start-at: program hiprand_mrg32k3a_uniform_test

``test/f2008/hiprand/mrg32k3a_uniform_double.f08``, ``mrg32k3a_normal.f08``
and ``mrg32k3a_normal_double.f08`` cover the other distributions.

MTGP32
------

This program draws normal values from the Mersenne Twister for graphics
processors, ``HIPRAND_RNG_PSEUDO_MTGP32``.

.. literalinclude:: ../../test/f2008/hiprand/mtgp32_normal.f08
   :language: fortran
   :start-at: program hiprand_mtgp32_normal_test

``test/f2008/hiprand/mtgp32_uniform.f08``, ``mtgp32_uniform_double.f08`` and
``mtgp32_normal_double.f08`` cover the other distributions.

Quasi-random generators
=======================

Sobol32
-------

``HIPRAND_RNG_QUASI_SOBOL32`` is a quasi-random generator. It takes a number
of dimensions instead of a seed, set with
``hiprandSetQuasiRandomGeneratorDimensions``.

.. literalinclude:: ../../test/f2008/hiprand/sobol32_uniform.f08
   :language: fortran
   :start-at: program hiprand_sobol32_uniform_test

``test/f2008/hiprand/sobol32_uniform_double.f08``, ``sobol32_normal.f08`` and
``sobol32_normal_double.f08`` cover the other distributions.

Poisson and log-normal distributions
====================================

As in the rocRAND tests, both distributions are only tested with Philox.

Poisson
-------

``hiprandGeneratePoisson`` produces **unsigned 32-bit integers**, so the
buffers are ``integer(c_int)``. Its parameter ``lambda`` is ``real(c_double)``.
The program checks that the sample mean and variance are both close to
``lambda``.

.. literalinclude:: ../../test/f2008/hiprand/philox_poisson.f08
   :language: fortran
   :start-at: program hiprand_philox_poisson_test

This is the only hipRAND Poisson program. Its Fortran 2003 version is
``test/f2003/hiprand/philox_poisson.f03``.

Log-normal
----------

The log-normal program takes the logarithm of the samples from
``hiprandGenerateLogNormal`` and checks the mean and standard deviation of the
result.

.. literalinclude:: ../../test/f2008/hiprand/philox_log_normal.f08
   :language: fortran
   :start-at: program hiprand_philox_log_normal_test

``hiprandGenerateLogNormalDouble`` is the double-precision form, tested in
``test/f2008/hiprand/philox_log_normal_double.f08``.

Querying the hipRAND version
============================

On ROCm, ``hiprandGetVersion`` returns the version of the underlying rocRAND
library, not of hipRAND. It is encoded as ``major*100000 + minor*100 + patch``
and written to an ``integer(c_int)`` argument, which the program passes
directly, not through ``c_loc``.

.. literalinclude:: ../../test/f2008/hiprand/hiprand_version.f08
   :language: fortran
   :start-at: program hiprand_version_test
