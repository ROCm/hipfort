.. meta::
  :description: Build, install and test hipFORT from source with CMake
  :keywords: install, hipFORT, AMD, ROCm, building, tests

*******************************
Installing and building hipFORT
*******************************

hipFORT is built from source with CMake. This page covers the build options, the
installed CMake package and the test suite.

.. _hipfort-prerequisites:

Prerequisites
=============

hipFORT needs a Fortran compiler that supports at least Fortran 2003. The
recommended compiler is ``amdflang``, the LLVM Flang shipped with ROCm.
``gfortran`` (see the `GFortran website
<https://fortran-lang.org/learn/os_setup/install_gfortran/>`_) and the HPE Cray
Fortran compiler are also supported. You also need a C compiler, because hipFORT
enables the C language in CMake to use ``hip-config.cmake``. CMake toolchain
files are provided for the common compilers. See :ref:`hipfort-toolchain-files`.
If you run into problems, open an issue at
https://github.com/ROCm/hipfort/issues.

.. _build-test-hipfort-from-source:

Building and testing hipFORT from source
========================================

#. Install a Fortran compiler and a C compiler (``amdflang`` and ``amdclang``, ``gfortran`` and ``gcc``, or the Cray ``ftn`` and ``cc``), ``git``, CMake 3.19 or newer (3.25 or newer with ``amdflang``) and :doc:`HIP <hip:index>`.
#. Build, install and test hipFORT:

   .. code-block:: shell

      git clone https://github.com/ROCm/hipfort.git
      cd hipfort
      cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/tmp/hipfort -DHIPFORT_BUILD_NVPTX=OFF -DBUILD_TESTING=ON
      cmake --build build
      cmake --install build
      ctest --test-dir build

   .. note::

      ``-DHIPFORT_BUILD_NVPTX=OFF`` builds only the ROCm backend
      (``hipfort-amdgcn``). The CUDA backend archive (``hipfort-nvptx``) is built
      by default, so leave the option out if you also want it.
      ``HIPFORT_BUILD_AMDGCN`` is the matching switch for the ROCm backend. The
      two are independent, so ``-DHIPFORT_BUILD_AMDGCN=OFF`` gives a CUDA-only
      build. Turning both off is an error.
      You do not need to set the ``HIP_PLATFORM`` environment variable to build
      hipFORT from source.

Customizing the build
---------------------

The ``FC`` environment variable selects the Fortran compiler, and ``FFLAGS``
holds the flags used to build hipFORT. These CMake cache variables are also
useful:

*  ``CMAKE_BUILD_TYPE``: Set to ``RELEASE``, ``TESTING``, or ``DEBUG``
*  ``CMAKE_AR``: Static archive command
*  ``CMAKE_RANLIB``: The ``ranlib`` used to create the static archive
*  ``CMAKE_INSTALL_PREFIX``: The install directory
*  ``ROCM_PATH``: The ROCm installation root, if it cannot be detected automatically
*  ``HIPFORT_BUILD_AMDGCN``: Build the ROCm (``amdgcn``) backend archive (``ON`` by default)
*  ``HIPFORT_BUILD_NVPTX``: Build the CUDA (``nvptx``) backend archive (``ON`` by default)
*  ``HIPFORT_USE_FPOINTER_INTERFACES``: Enable the Fortran 2008 array interfaces (``ON`` by default when the compiler supports Fortran 2008)
*  ``HIPFORT_ASSUMED_RANK``: Use the experimental Fortran 2018 assumed-rank array interfaces instead of the per-rank overloads (``OFF`` by default)
*  ``HIPFORT_MULTITOOLCHAIN_LAYOUT``: Install the modules and the library into compiler-specific subdirectories (``ON`` by default)
*  ``FORTRAN_LIBRARY_SUBDIR``: The subdirectory of the library and include directories that ``HIPFORT_MULTITOOLCHAIN_LAYOUT`` installs into (``fortran/<compiler>`` by default, where ``<compiler>`` is the file name of the Fortran compiler). ``find_package(hipfort)`` only looks in ``fortran/<compiler>``. With another value, set ``hipfort_DIR`` to ``<prefix>/<libdir>/<subdirectory>/cmake/hipfort``.
*  ``BUILD_NATIVE``: Optimize hipFORT for the CPU of the build machine, with a flag such as ``-march=native`` for ``gfortran``. The library may then not run on another CPU. It has no effect with the HPE Cray compiler (``OFF`` by default)
*  ``rocm_cmake_tag``: The tag of rocm-cmake that the build downloads from GitHub when CMake does not find rocm-cmake (``master`` by default)
*  ``BUILD_TESTING``: Build the CTest suite (``OFF`` by default)
*  ``HIPFORT_CODE_COVERAGE``: Instrument the bindings with gcov and add the ``coverage`` target, with ``gfortran`` only (``OFF`` by default)

These cache variables only affect the tests:

*  ``HIPFORT_OFFLOAD_ARCH``: The GPU architecture of the tests that build GPU code, such as ``gfx942``. By default, the first GPU that ``rocm_agent_enumerator`` reports. Without a GPU, these tests are skipped.
*  ``HIPFORT_XNACK_MATRIX``: Also run every test with ``HSA_XNACK=1`` (``OFF`` by default)
*  ``HIPFORT_EXTENDED_TESTS``: Build the per-library symbol tests and link each backend archive into a shared library, failing on undefined symbols. Needs a complete ROCm install (``OFF`` by default).
*  ``HIPFORT_ROCM_LIB_DIR`` and ``HIPFORT_CUDA_LIB_DIR``: The runtime library directories of the shared-link checks of ``HIPFORT_EXTENDED_TESTS``. By default, ``<ROCM_PATH>/lib`` and the directory found by ``find_package(CUDAToolkit)``.

Measuring the test coverage
---------------------------

The ``coverage`` target builds hipFORT and its tests with gcov, runs the test
suite once and reports how much of the bindings ran. It needs ``gfortran``, the
``gcov`` of the same major version, and a GPU. With a second GPU, the multi-GPU
tests of RCCL, rocFFT and hipFFTXt run too.

.. code-block:: shell

   cmake -S . -B build -DCMAKE_Fortran_COMPILER=gfortran -DBUILD_TESTING=ON -DHIPFORT_CODE_COVERAGE=ON
   cmake --build build --target coverage

The report has one row per library:

*  Routines: how many of the library's ``bind(C)`` routines ran.
*  Variants: how many of the generated array and typed wrappers ran.

The terminal output ends with the table, followed by the routines whose
wrappers did not all run. The table is also in ``build/lcoverage/index.html``,
and the numbers per library in ``build/lcoverage/variant_coverage.json``. To print
the table again without running the tests, run
``python3 test/coverage/variant_coverage.py --build build --partial``.

.. _hipfort-toolchain-files:

Toolchain files
---------------

Instead of setting the compiler cache variables by hand, you can pass one of the
toolchain files in ``cmake/toolchains/`` with ``-DCMAKE_TOOLCHAIN_FILE``:

.. code-block:: shell

   cmake -S . -B build -DHIPFORT_BUILD_NVPTX=OFF -DCMAKE_TOOLCHAIN_FILE=cmake/toolchains/amdflang.cmake

Each file only sets the Fortran and C compilers, so you can combine it with the
options above. hipFORT is pure Fortran and needs no C++ compiler.

The files ``amdflang.cmake``, ``gnu.cmake`` and ``cray.cmake`` cover the
officially supported compilers.

.. _hipfort-cray-example:

Example with the HPE Cray compiler
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

On an HPE Cray system, the ``cray.cmake`` toolchain file uses the compiler
wrappers ``ftn`` and ``cc``. Load the Cray programming environment and ROCm as
your site documents first, so that the wrappers and ``ROCM_PATH`` are set.
``ctest`` needs a node with an AMD GPU.

.. code-block:: shell

   cmake -S . -B build-cray -DHIPFORT_BUILD_NVPTX=OFF -DBUILD_TESTING=ON \
         -DCMAKE_TOOLCHAIN_FILE=cmake/toolchains/cray.cmake \
         -DCMAKE_INSTALL_PREFIX=$HOME/hipfort
   cmake --build build-cray -j 8
   ctest --test-dir build-cray
   cmake --install build-cray

The modules and the library are installed for this compiler only, in
``$HOME/hipfort/include/fortran/ftn`` and
``$HOME/hipfort/<libdir>/fortran/ftn``, where ``<libdir>`` is ``lib`` or
``lib64`` depending on the platform. The directory is named after the compiler
executable. You can install a build with another compiler in the same prefix,
for example ``amdflang``, which lands in ``fortran/amdflang`` next to it.

An application then finds hipFORT with its own Fortran compiler. The CMake
package installed in ``$HOME/hipfort/<libdir>/cmake/hipfort`` reads the name of
the application's Fortran compiler and loads the matching installation.
Configure the application with the same wrappers:

.. code-block:: shell

   cmake -S my_app -B my_app/build \
         -DCMAKE_Fortran_COMPILER=ftn -DCMAKE_C_COMPILER=cc \
         -DCMAKE_PREFIX_PATH=$HOME/hipfort

If hipFORT was not built with that compiler, ``find_package(hipfort)`` fails and
lists the compilers that are installed. The ``HIPFORT_MULTITOOLCHAIN_LAYOUT``
option, ``ON`` by default, controls this layout. See
:doc:`../how-to/using-hipfort` for the application side.

Linking against hipFORT
=======================

To use hipFORT, compile your code with your Fortran compiler and link it against
hipFORT and the ROCm libraries it calls. hipFORT exports CMake targets such as
``hipfort::hip``, ``hipfort::rocblas`` and ``hipfort::hipblas``:

.. code-block:: cmake

   # find_package(hipfort) enables C, which the CMake package of HIP needs.
   project(my_app LANGUAGES Fortran)

   find_package(hipfort REQUIRED COMPONENTS hip hipblas)
   add_executable(my_app main.f08)
   target_link_libraries(my_app PRIVATE hipfort::hipblas hipfort::hip)

List each library you use under ``COMPONENTS``. A ``hipfort::<component>`` target
is only defined when its component is requested. Enable the Fortran language
before ``find_package(hipfort)``. See :doc:`../how-to/using-hipfort` for the full
list of components.

A component is only exported if CMake found its library when hipFORT was built.
For example, a hipFORT built where RCCL was not found has no ``rccl`` component.
Requesting it, even with ``OPTIONAL_COMPONENTS``, makes
``find_package(hipfort)`` fail with a message that hipFORT was built without it.

On Linux, link your executable with ``-Wl,--gc-sections``. The linker then keeps
only the hipFORT wrappers your program calls. Your program can also link against
a ROCm release older than hipFORT, as long as it does not call the newer
routines. See :ref:`hipfort-gc-sections`.

The installed CMake package uses the backend the components were exported for.
On ROCm, ``hipfort-config.cmake`` pulls in ``libhipfort-amdgcn`` and finds each
component in its ROCm package. On a host where HIP does not target the AMD
platform, it pulls in ``libhipfort-nvptx`` instead, provided the CUDA Toolkit is
found and the ``nvptx`` archive is built. It then offers only the ``hip``,
``hipblas``, ``hipfft``, ``hipfftxt``, ``hiprand``, ``hipsolver`` and
``hipsparse`` components, and resolves them against ``CUDAToolkit``.

With the ``nvptx`` archive, a ``complex(8)`` host scalar passed by address, such
as ``alpha`` or ``beta`` given as ``c_loc(alpha)``, must be 16-byte aligned. The
CUDA libraries read and write a ``cuDoubleComplex`` with aligned loads and
stores, but a Fortran ``complex(8)`` variable is only guaranteed 8-byte
alignment. Declare the scalar ``allocatable`` to place it on the heap, which is
16-byte aligned.

Examples and tests
==================

The programs in the ``f2003`` and ``f2008`` subdirectories of ``test`` are both
examples and tests. The two sets largely overlap, but some tests exist in only
one of them. The ``f2008`` tests need a compiler that supports Fortran 2008 or
newer. The ``f2003`` tests only need Fortran 2003. Each directory has one
subdirectory per library it tests.

The ``f2018`` subdirectory holds an experimental example of the Fortran 2018
assumed-rank interfaces. CTest only registers it when hipFORT is configured with
``-DHIPFORT_ASSUMED_RANK=ON`` (off by default). The ``openmp`` subdirectory holds
OpenMP target-offload tests. They need a compiler that can offload (LLVM Flang).
The two ``rocsolver_zhegvdx`` tests also need a host LAPACK.

Building and running the tests
------------------------------

The tests run with CTest. Configure the build with ``-DBUILD_TESTING=ON``, build
hipFORT, and run ``ctest`` (see :ref:`build-test-hipfort-from-source`).

The tests need the ROCm math libraries. CMake finds the ROCm root from
``ROCM_PATH``, from ``hipcc`` on your ``PATH``, or else uses ``/opt/rocm``.
Set ``-DROCM_PATH=`` to override it.

.. code-block:: shell

   cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/tmp/hipfort -DHIPFORT_BUILD_NVPTX=OFF -DBUILD_TESTING=ON
   cmake --build build
   ctest --test-dir build

To run a single test, give its name to the ``-R`` filter of ``ctest``:

.. code-block:: shell

   ctest --test-dir build -R hipfort_test_f2008_hipblas_dgemm
