.. meta::
  :description: How to build and link a Fortran application against hipFORT
  :keywords: fortran, hipFORT, compiler, AMD, ROCm, usage guide

*********************************
Using hipFORT in your application
*********************************

This page lists the libraries hipFORT binds and shows how to build and link a
program against them.

Fortran interfaces
==================

hipFORT provides interfaces to the HIP runtime and to the ROCm libraries:

*  **HIP runtime and tooling**:

   *  HIP runtime
   *  ROCTx

*  **ROCm math libraries** (``roc*``):

   *  rocBLAS
   *  rocFFT
   *  rocRAND
   *  rocSOLVER
   *  rocSPARSE

*  **HIP math libraries** (``hip*``), whose APIs follow their NVIDIA
   counterparts:

   *  hipBLAS
   *  hipFFT
   *  hipFFTXt
   *  hipRAND
   *  hipSOLVER
   *  hipSPARSE

*  **FFTW3-compatible interface**:

   *  hipFFTW, whose routine names, planner flags and calling sequence follow
      FFTW3 rather than an NVIDIA library

*  **Communication**:

   *  RCCL, whose routine names follow NCCL

The interfaces you get depend on the Fortran compiler that built the hipFORT
modules and library. They use the ``iso_c_binding`` module, so the minimum is a
Fortran 2003 (``f2003``) compiler. With these interfaces you pass
``type(c_ptr)`` variables and byte counts to memory routines such as
``hipMalloc``, and ``type(c_ptr)`` variables to math routines such as
``hipblasDgemm``.

If your compiler supports Fortran 2008 (``f2008``), hipFORT adds interfaces that
take Fortran arrays and element counts instead of ``type(c_ptr)`` variables and
byte counts. The compiler then catches more mistakes, and the code is easier to
read. hipFORT enables them when it detects Fortran 2008 support, including the
``hipMalloc``, ``hipMemcpy`` and ``hipHostRegister`` array overloads. By
convention, sources that use them have the ``.f08`` extension, as in
``test/f2008``, and Fortran 2003 sources have ``.f03``.

:doc:`fortran-interfaces` compares the call sites and covers the ``hipMalloc``
``mold``, ``source`` and ``dsource`` overloads and the experimental Fortran 2018
assumed-rank mode.

``amdflang``, the LLVM Flang bundled with ROCm, is the recommended compiler.
``gfortran`` and the HPE Cray Fortran compiler are also supported. If you run
into problems, open an issue at https://github.com/ROCm/hipfort/issues.

.. _hipfort-modules:

Modules
-------

Each library has its own module, CMake component and ROCm library. Its
constants and C structures are in separate modules.

.. list-table::
   :header-rows: 1
   :widths: 22 14 26 38

   * - Module
     - CMake component
     - Link with
     - Constants and types
   * - ``hipfort``
     - ``hip``
     - ``-lamdhip64``
     - ``hipfort_enums``, ``hipfort_types``
   * - ``hipfort_check``
     - ``hip``
     - No ROCm library
     - None
   * - ``hipfort_roctx``
     - ``roctx``
     - ``-lrocprofiler-sdk-roctx``
     - None
   * - ``hipfort_rccl``
     - ``rccl``
     - ``-lrccl``
     - ``hipfort_rccl_enums``, ``hipfort_rccl_types``
   * - ``hipfort_rocblas``
     - ``rocblas``
     - ``-lrocblas``
     - ``hipfort_rocblas_enums``
   * - ``hipfort_rocsolver``
     - ``rocsolver``
     - ``-lrocsolver -lrocblas``
     - ``hipfort_rocsolver_enums``
   * - ``hipfort_rocsparse``
     - ``rocsparse``
     - ``-lrocsparse``
     - ``hipfort_rocsparse_enums``
   * - ``hipfort_rocfft``
     - ``rocfft``
     - ``-lrocfft``
     - ``hipfort_rocfft_enums``
   * - ``hipfort_rocrand``
     - ``rocrand``
     - ``-lrocrand``
     - ``hipfort_rocrand_enums``, ``hipfort_rocrand_types``
   * - ``hipfort_hipblas``
     - ``hipblas``
     - ``-lhipblas``
     - ``hipfort_hipblas_enums``
   * - ``hipfort_hipsolver``
     - ``hipsolver``
     - ``-lhipsolver``
     - ``hipfort_hipsolver_enums``
   * - ``hipfort_hipsparse``
     - ``hipsparse``
     - ``-lhipsparse``
     - ``hipfort_hipsparse_enums``
   * - ``hipfort_hipfft``
     - ``hipfft``
     - ``-lhipfft``
     - ``hipfort_hipfft_enums``
   * - ``hipfort_hipfftxt``
     - ``hipfftxt``
     - ``-lhipfft``
     - ``hipfort_hipfftxt_enums``, ``hipfort_hipfftxt_types``
   * - ``hipfort_hipfftw``
     - ``hipfftw``
     - ``-lhipfftw``
     - ``hipfort_hipfftw_enums``, ``hipfort_hipfftw_types``
   * - ``hipfort_hiprand``
     - ``hiprand``
     - ``-lhiprand``
     - ``hipfort_hiprand_enums``

``hipfort_hipfftxt`` uses ``hipfort_hipfft``, so ``use hipfort_hipfftxt`` alone
gives the whole hipFFT API. ``hipfort_check`` has the ``hipCheck``,
``hipblasCheck``, ... routines, which call no ROCm library. rocSOLVER takes a
rocBLAS handle, so a rocSOLVER program also links rocBLAS. ``-lamdhip64``, the
HIP runtime, is always needed.

.. _hipfort-cmake:

Building your application with CMake
------------------------------------

hipFORT installs a CMake package. Find it with ``find_package`` and link its
``hipfort::*`` targets. Each target brings the Fortran module (``.mod``) search
path, the hipFORT library and the ROCm library it wraps.

.. code-block:: cmake

   cmake_minimum_required(VERSION 3.18)
   # C is required by the CMake package of HIP, which finds Threads.
   project(my_app LANGUAGES Fortran C)

   find_package(hipfort REQUIRED COMPONENTS hip rocblas hipblas)

   add_executable(my_app main.f08)
   target_link_libraries(my_app PRIVATE hipfort::rocblas hipfort::hipblas hipfort::hip)

List the libraries your code uses as ``COMPONENTS`` (see :ref:`hipfort-modules`)
and link the matching ``hipfort::<component>`` targets. A
``hipfort::<component>`` target is only defined when that component is listed.
Enable the Fortran language before ``find_package(hipfort)``. If hipFORT is not
in a default location, point CMake at it with ``-Dhipfort_ROOT=/path/to/hipfort``
or ``CMAKE_PREFIX_PATH``.

.. _hipfort-without-cmake:

Building your application without CMake
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

ROCm does not ship hipFORT. Build and install it with the Fortran compiler of
your application (``cmake --install build --prefix <prefix>``). With the default
layout, the modules are in
``<prefix>/include/fortran/<compiler>/hipfort/amdgcn`` and the library is in
``<prefix>/<libdir>/fortran/<compiler>``, where ``<libdir>`` is ``lib`` or
``lib64`` depending on the platform and ``<compiler>`` is ``amdflang`` or
``gfortran``, for example.

A program that uses hipBLAS compiles and links with:

.. code-block:: shell

   amdflang main.f90 -o main \
     -I<prefix>/include/fortran/amdflang/hipfort/amdgcn \
     -L<prefix>/lib/fortran/amdflang -lhipfort-amdgcn \
     -L<rocm>/lib -lhipblas -lamdhip64 -Wl,-rpath,<rocm>/lib

* ``-I`` points the compiler at the hipFORT modules (``.mod`` files).
* ``-lhipfort-amdgcn`` is the hipFORT library. It holds the module procedures,
  which are the array forms of the routines (``hipblasSaxpy`` on Fortran
  arrays), the ``hipCheck``, ``hipblasCheck``, ... routines of
  ``hipfort_check``, and the ``hipMalloc`` and ``hipMemcpy`` overloads.
* Each module you ``use`` needs the ROCm library it binds, listed in the "Link
  with" column of :ref:`hipfort-modules`. ``-lamdhip64``, the HIP runtime, is
  always needed.
* ``-Wl,-rpath`` lets the program find the ROCm libraries at run time without
  ``LD_LIBRARY_PATH``.

With OpenMP offload, add ``-fopenmp`` and ``--offload-arch=<gfx>``. See
:doc:`openmp-offload`.

.. _hipfort-gc-sections:

Linking only the routines you call
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

Each hipFORT module compiles to one object file, and a linker takes whole object
files from an archive. A program that calls one rocBLAS routine therefore links
every rocBLAS wrapper of hipFORT. hipFORT compiles each procedure into its own
section, so linking with ``-Wl,--gc-sections`` keeps only the wrappers your
program calls, and the program is smaller.

The option also matters when hipFORT is newer than the installed ROCm, for
example when you build hipFORT from its ``develop`` branch against an older ROCm
release. A wrapper can then call a routine that the installed library does not
export. Without ``-Wl,--gc-sections``, that wrapper makes every link against the
library fail, even if your program never calls the routine. With it, your
program links as long as it only calls routines that the library exports.

On Linux, add the option to your executable:

.. code-block:: cmake

   if(NOT APPLE AND NOT WIN32)
     target_link_options(my_app PRIVATE -Wl,--gc-sections)
   endif()

Write ``-Wl,--gc-sections``, not ``LINKER:--gc-sections``. CMake 3.27 passes
the latter to ``amdflang`` without the ``-Wl,`` prefix, and the link fails.
Without CMake, add ``-Wl,--gc-sections`` to the command that links your program.

.. note::

   If your program uses OpenMP offload, also link it with
   ``-Wl,-z,nostart-stop-gc``. ``amdflang`` links with ``ld.lld``, which by
   default lets ``-Wl,--gc-sections`` remove the table of offload kernels, so
   the program aborts at its first ``target`` construct.

.. note::

   If you build a shared library rather than an executable, also link it with
   ``-Wl,--exclude-libs,libhipfort-amdgcn.a``. A shared library exports its
   global symbols by default, including the hipFORT wrappers it links. The
   linker never removes an exported symbol, so ``-Wl,--gc-sections`` alone keeps
   them all. ``--exclude-libs`` keeps the wrappers in your library, where your
   code calls them as before, but stops exporting them. The unused ones can
   then be removed.

Multiple Fortran toolchains
~~~~~~~~~~~~~~~~~~~~~~~~~~~

Fortran ``.mod`` files are specific to a compiler, so a hipFORT build only works
with the compiler that produced it. To let several toolchains coexist, hipFORT
installs its modules and libraries in one subdirectory per compiler
(``include/fortran/<compiler>`` and ``<libdir>/fortran/<compiler>``). The
``HIPFORT_MULTITOOLCHAIN_LAYOUT`` CMake option controls this and is ``ON`` by
default. The ``hipfort::*`` targets point to these paths, so your application
gets the right modules and library from the hipFORT installation built with its
Fortran compiler.

To build hipFORT with a given compiler, pass one of the toolchain files in
``cmake/toolchains`` with ``-DCMAKE_TOOLCHAIN_FILE=...``.

.. _hipfort-examples:

Examples
--------

The tutorials walk through complete programs, one page per library:

* the :doc:`HIP runtime examples <../tutorials/hip-examples>` and, for
  profiler annotations, the :doc:`ROCTx examples <../tutorials/roctx-examples>`,
* for the ROCm math libraries, the
  :doc:`rocBLAS examples <../tutorials/rocblas-examples>`, the
  :doc:`rocFFT examples <../tutorials/rocfft-examples>`, the
  :doc:`rocRAND examples <../tutorials/rocrand-examples>`, the
  :doc:`rocSOLVER examples <../tutorials/rocsolver-examples>` and the
  :doc:`rocSPARSE examples <../tutorials/rocsparse-examples>`,
* for the ``hip*`` libraries, whose APIs follow their NVIDIA counterparts, the
  :doc:`hipBLAS examples <../tutorials/hipblas-examples>`, the
  :doc:`hipFFT examples <../tutorials/hipfft-examples>`, the
  :doc:`hipRAND examples <../tutorials/hiprand-examples>`, the
  :doc:`hipSOLVER examples <../tutorials/hipsolver-examples>` and the
  :doc:`hipSPARSE examples <../tutorials/hipsparse-examples>`,
* for the FFTW3-compatible interface, the
  :doc:`hipFFTW examples <../tutorials/hipfftw-examples>`,
* for collectives across GPUs, the
  :doc:`RCCL examples <../tutorials/rccl-examples>`.

Each of these programs is a test from the hipFORT test suite, so it builds and
runs as shown. Most pages show the Fortran 2008 version from ``test/f2008``,
written with Fortran arrays. Most programs also have a Fortran 2003 version in
``test/f2003``, with ``type(c_ptr)`` device pointers and byte counts.

Every call returns a status. The programs check it with the routines of the
``hipfort_check`` module (``hipCheck``, ``rocblasCheck``, ``hipsparseCheck`` and
so on), which print the error and stop the program.

To build one of them, list the components it uses in ``find_package`` and link
their targets, as in :ref:`hipfort-cmake`.

Supported HIP and ROCm APIs
---------------------------

The hipFORT interfaces follow ROCm 10.2.0. An older ROCm lacks some of these
routines. Link with ``-Wl,--gc-sections`` (see :ref:`hipfort-gc-sections`), and
your program still links as long as it does not call them. The supported APIs
are listed in these tables:

* :doc:`HIP API <../doxygen/html/md_input_2supported__api__hip>`
* :doc:`hipBLAS API <../doxygen/html/md_input_2supported__api__hipblas>`
* :doc:`hipFFT API <../doxygen/html/md_input_2supported__api__hipfft>`
* :doc:`hipFFT Xt API <../doxygen/html/md_input_2supported__api__hipfftxt>`
* :doc:`hipFFTW API <../doxygen/html/md_input_2supported__api__hipfftw>`
* :doc:`hipRAND API <../doxygen/html/md_input_2supported__api__hiprand>`
* :doc:`hipSOLVER API <../doxygen/html/md_input_2supported__api__hipsolver>`
* :doc:`hipSPARSE API <../doxygen/html/md_input_2supported__api__hipsparse>`
* :doc:`rocBLAS API <../doxygen/html/md_input_2supported__api__rocblas>`
* :doc:`rocFFT API <../doxygen/html/md_input_2supported__api__rocfft>`
* :doc:`rocRAND API <../doxygen/html/md_input_2supported__api__rocrand>`
* :doc:`rocSOLVER API <../doxygen/html/md_input_2supported__api__rocsolver>`
* :doc:`rocSPARSE API <../doxygen/html/md_input_2supported__api__rocsparse>`
* :doc:`ROCTx API <../doxygen/html/md_input_2supported__api__roctx>`
* :doc:`RCCL API <../doxygen/html/md_input_2supported__api__rccl>`

.. note::

   To find the arguments of an interface, use **Search** in the hipFORT table of
   contents.
