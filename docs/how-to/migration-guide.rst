.. meta::
  :description: How to migrate from hipFORT to the Fortran bindings packaged with ROCm
  :keywords: fortran, hipFORT, migration, ROCm, bindings, rocBLAS, amdflang, deprecation

*************************************************
Migrating to the Fortran bindings shipped in ROCm
*************************************************

Who this is for
===============

You build **hipFORT** yourself and call ROCm through it, with lines such as
``use hipfort_rocblas`` and calls such as ``hipMalloc`` or ``rocblas_dgemm``.

In short, **the bindings move into ROCm itself (rocm-systems and
rocm-libraries), you rename your** ``use`` **statements and link a per-library
Fortran archive, and nothing else in your code changes.**

.. note::

   **Using a ROCm library's own Fortran module instead?** If you write
   ``use rocblas`` against ``/opt/rocm/include/rocblas/rocblas_module.f90``, or
   ``use rocsparse``, or ``use rocrand_m``, this page is not yours. Those
   modules ship with the library rather than with hipFORT, and their migration
   has a different deadline, different edits, and, unlike this one, call sites
   that do change. See :doc:`migration-guide-in-tree`.

   **Coming from CUDA Fortran?** See :doc:`migration-guide-cuda-fortran`.

Why the bindings are moving
===========================

hipFORT is a separate repository that you build and install next to ROCm. It
has always lagged behind ROCm. A routine added to rocBLAS reached Fortran only
when hipFORT was regenerated, which for several years did not happen at all, and
a hipFORT build had to be matched by hand to the ROCm it ran against. Moving the
bindings into ROCm fixes that at the root:

*  **Always complete and current.** Each binding is generated from the headers
   of the library it ships with, committed in the ``bindings/fortran/`` tree
   of the same repository, and kept in sync by CI whenever a header changes.
   Every entry point the ``.so`` exports is declared, and none that it does
   not.
*  **Nothing extra to build.** From production, the bindings arrive
   precompiled with ROCm, in TheRock's tarballs and, once their packaging is
   approved, in the proposed ``amdrocm-<family>-fortran-devel`` packages (see
   `Timeline`_). There is no
   separate project to clone, configure, and keep in step.
*  **Pay for what you use.** One module and one archive per library, built
   against that library in a separate stage and shipped in the family's Fortran
   package, instead of one hipFORT build for everything, so a code that only
   calls rocBLAS needs only rocBLAS's binding.
*  **One way to build and find them.** The same CMake options, install layout,
   and ``find_package`` pattern across all twelve bindings, where today each
   library that has a Fortran module does it differently.
*  **Easier to improve.** Because the bindings are generated, a request such as
   a typed overload, a missing routine, or a corrected argument type becomes a
   generator change that reaches every library at once, instead of a hand edit
   that has to be repeated in each.

The price is the migration on this page, which is two mechanical edits, done
once.

Are there breaking changes?
===========================

Yes, but they are limited and mechanical. Your code will not compile or link
unchanged. Two edits are required, and the CUDA backend is dropped.

*  **Source.** The module names change, so ``use hipfort_rocblas`` becomes
   ``use rocblas``.
*  **Build.** The link target changes, so ``find_package(hipfort)`` and
   ``hipfort::rocblas`` become ``find_package(rocblas-fortran)`` and
   ``roc::rocblas_fortran``.
*  **NVIDIA users.** The CUDA (``nvptx``) backend is not carried into the new
   bindings.

Everything at the call level (routine names, arguments, calling styles) is
unchanged, so the two edits are find-and-replace, not a rewrite. The details
are in `What you change`_.

Timeline
========

The new bindings come in two stages. A *tech preview* comes in one ROCm
release, currently targeted for ROCm 10.4, and *production* is expected one or
two releases later.

.. list-table::
   :header-rows: 1
   :widths: 20 80

   * - ROCm
     - What happens
   * - **Before the tech preview**
     - Nothing changes. Keep using hipFORT as today.
   * - **Tech preview**
     - The new bindings are in the libraries' repositories as a tech preview.
       They ship in neither TheRock's tarballs nor the OS packages, so you
       build the ones you use. Their interfaces can still change.
       **hipFORT is still maintained beside them.**
   * - **Production to the end of 10.x**
     - The new bindings are production. They ship in TheRock's tarballs and in
       the OS packages, with the full documentation and the compatibility
       promise below. hipFORT is still
       maintained, so both work and you can migrate at any point in this window.
       Aim for the start of it rather than the end.
   * - **11.0 or later**
     - hipFORT is removed, no earlier than 11.0. Be on the new bindings by
       11.0.

**Do I need to do anything now?** No. Today's hipFORT keeps working until it is
removed, no earlier than ROCm 11.0, and old and new share the same interfaces
underneath, so you migrate on your own schedule. Migrate early anyway. The edit
is mechanical, but if something does behave differently you want releases to
spare, and an early report gets fixed for everyone.

From production, a binding is versioned with its library and stays valid across
a major ROCm series in one direction. A production binding still links against
the libraries of any later 10.x, and the CMake package accepts any version with
the same major number. The tech preview carries no such promise. A binding
newer than the libraries it links against is another matter
(`Binding and library versions`_). You revisit your build at a major release,
not at every point release.

Codes that build on several ROCm versions
-----------------------------------------

If one code base has to build on systems that will not reach the release with
the tech preview for a while (a production machine frozen on ROCm 6.x, for
example) and on newer ones, you have two options:

*  **Stay on hipFORT until your oldest system reaches the tech preview.**
   hipFORT keeps working through the 10.x series, so a single hipFORT-based
   build covers everything until then. On each system, use the hipFORT release
   that matches its ROCm (hipFORT tags them ``rocm-<version>``, for example
   ``rocm-6.3.3``). A binding declares the entry points of the ROCm it was
   generated from, and a newer one can reference routines an older ``.so``
   does not export.
   hipFORT's ``develop`` branch is compiled with one section per procedure, so
   a program linked with ``-Wl,--gc-sections`` also builds against an older
   ROCm, as long as it calls only routines that ROCm exports.
*  **Switch per system with a thin wrapper module.** Both bindings export the
   same names, so a module of your own can pick one at compile time, and the
   rest of your code ``use``\ s the wrapper and never sees the difference:

   .. code-block:: fortran

      ! my_rocblas.F90 (capital F: preprocessed)
      module my_rocblas
      #ifdef HAVE_ROCM_FORTRAN
        use rocblas
      #else
        use hipfort_rocblas
        use hipfort_rocblas_enums
      #endif
      end module my_rocblas

   .. code-block:: cmake

      find_package(rocblas-fortran CONFIG QUIET)
      if(TARGET roc::rocblas_fortran)
        target_link_libraries(app PRIVATE roc::rocblas roc::rocblas_fortran)
        target_compile_definitions(app PRIVATE HAVE_ROCM_FORTRAN)
      else()
        find_package(hipfort REQUIRED)
        target_link_libraries(app PRIVATE hipfort::rocblas)
      endif()

   Test the target rather than ``rocblas-fortran_FOUND``, because the target
   is defined however the binding was found, by ``find_package(rocblas-fortran)``
   or by ``find_package(rocblas)`` when rocBLAS's config loads it.

If you need the new bindings on a ROCm older than the release with the tech
preview, `open an issue <https://github.com/ROCm/hipfort/issues>`_ saying which
release. The bindings are generated from a release's headers, and an older
release can be generated on request.

Do I need to build anything?
============================

Usually not. Find your case:

.. list-table::
   :header-rows: 1
   :widths: 45 55

   * - Your situation
     - What you build
   * - ROCm with the new bindings in production, compiling with ``amdflang``
     - **Nothing.** The ``.mod`` and ``.a`` files are installed with ROCm.
       Point your build at them (`Compile and link`_).
   * - ROCm with the new bindings in production, compiling with
       ``gfortran``, Cray ``ftn``, or any other compiler
     - **Each binding you use, once per compiler.** A ``.mod`` only works
       with the compiler that wrote it. The sources are installed with ROCm,
       so this is one short build per library (`Building a binding with your
       compiler`_). The C libraries are not rebuilt.
   * - ROCm with the new bindings as a tech preview
     - **Each binding you use.** ROCm does not ship them yet. Take them from
       the repository of your ROCm and build them as for another compiler
       (`Building a binding with your compiler`_).
   * - You build ROCm itself from source (Spack, EasyBuild, a distribution
       package)
     - **One more project per binding.** The bindings are not built with
       the libraries. Each is a project of its own, in the
       ``bindings/fortran/`` tree of the repository that holds its library,
       built after the library and against it (`Building a binding with
       your compiler`_). TheRock builds them all.
   * - ROCm older than the tech preview
     - **hipFORT, as today.** See `Codes that build on several ROCm versions`_.
   * - Windows
     - **Each binding you use, from the repository.** ROCm for Windows ships
       no Fortran compiler, so it ships neither the compiled bindings nor
       their sources. See `Windows`_.

Compile and link
================

Each library you ``use`` needs two things from the bindings, its ``.mod`` file
at compile time and its ``lib<lib>_fortran.a`` archive at link time. Both are
installed under a subdirectory named after the compiler that built them:

.. list-table::
   :header-rows: 1
   :widths: 25 75

   * - File
     - Location (stock ROCm install, ``amdflang``)
   * - ``rocblas.mod``, ``hip.mod``, ...
     - ``/opt/rocm/include/fortran/amdflang/``, the directory to pass to ``-I``
   * - ``librocblas_fortran.a``, ...
     - ``/opt/rocm/lib/fortran/amdflang/``, the directory to pass to ``-L``
   * - ``rocblas.F90``, ``hip.F90``, ...
     - ``/opt/rocm/share/<library>/fortran/``, the sources (see
       `The installed sources`_)

No C header is involved, because Fortran reads only the ``.mod``.

With CMake
----------

Enable Fortran in your project and ask for the ``<library>-fortran`` package of
each library you use. The target adds the ``-I`` and ``-L`` for your compiler
and pulls in the C library:

.. code-block:: cmake

   project(app LANGUAGES Fortran)

   find_package(hip-fortran REQUIRED)
   find_package(rocblas-fortran REQUIRED)

   add_executable(app app.f90)
   target_link_libraries(app PRIVATE hip::hip_fortran roc::rocblas_fortran)

If ROCm is not in ``/opt/rocm``, add its prefix to ``CMAKE_PREFIX_PATH``. If
you built a binding into a prefix of your own, add that prefix too.

Each target is in the namespace of its C library, next to it. For example,
``roc::rocblas_fortran`` sits next to ``roc::rocblas``, but
``hip::hiprand_fortran`` next to ``hip::hiprand``. To avoid spelling it, each
package also sets ``<library>_Fortran_LIBRARIES``, the target to link, and
``<library>_Fortran_INCLUDE_DIRS``, the directory of its ``.mod`` files, for a
build that passes the paths to another tool:

.. code-block:: cmake

   find_package(rocblas-fortran REQUIRED)
   target_link_libraries(app PRIVATE ${rocblas_Fortran_LIBRARIES})
   message(STATUS "rocBLAS modules: ${rocblas_Fortran_INCLUDE_DIRS}")

Without CMake
-------------

Point ``-I`` and ``-L`` at your compiler's subdirectory, and link the Fortran
archive of each library you ``use`` before the C libraries:

.. code-block:: shell

   amdflang app.f90 \
     -I/opt/rocm/include/fortran/amdflang \
     -L/opt/rocm/lib/fortran/amdflang -lrocblas_fortran -lhip_fortran \
     -L/opt/rocm/lib -lrocblas -lamdhip64 \
     -o app

With another compiler, replace ``amdflang`` in both paths with that compiler's
directory (``gfortran``, ``ftn``, and so on, as listed in
`Where the files install`_) and use the prefix you installed your build of the
bindings into.

Binding and library versions
----------------------------

A binding declares the routines of the headers it was generated from. Linked
against the libraries of its own release, or of a later 10.x, every routine it
declares exists. Linked against older libraries, it can declare routines they
do not export. This happens with a binding built from a newer branch, for
example, or with a newer ``<library>-fortran`` package found first on
``CMAKE_PREFIX_PATH``. Each
library's binding compiles to one object, and a linker takes whole objects
from an archive, so a single such routine makes every link against that
library fail, even if your program never calls it. Take a binding and its
library from the same release.

If you have to mix them, link your program with ``-Wl,--gc-sections``. The
archives ROCm ships are compiled with one section per procedure, so the linker
then keeps only the wrappers you call. The program links as long as it calls
only routines the libraries export, and it is smaller. A binding you build
with its CMake project is compiled the same way with ``amdflang`` and
``gfortran``. With another compiler, or by hand, add
``-ffunction-sections -fdata-sections`` or your compiler's equivalent
(`Building a binding with your compiler`_).

.. code-block:: cmake

   if(NOT APPLE AND NOT WIN32)
     target_link_options(app PRIVATE -Wl,--gc-sections)
   endif()

Write ``-Wl,--gc-sections`` rather than ``LINKER:--gc-sections``, because CMake
3.27 passes the latter to ``amdflang`` without the ``-Wl,`` prefix, and the link
fails. Without CMake, add ``-Wl,--gc-sections`` to the command that links your
program.

.. note::

   If your program uses OpenMP offload, also link it with
   ``-Wl,-z,nostart-stop-gc``. ``amdflang`` links with ``ld.lld``, which by
   default lets ``-Wl,--gc-sections`` remove the table of offload kernels, so
   the program aborts at its first ``target`` construct.

If you build a shared library rather than an executable, also link it with
``-Wl,--exclude-libs`` and the archive of each binding you use, separated by
colons, for example ``-Wl,--exclude-libs,librocblas_fortran.a:libhip_fortran.a``.
A shared library exports its global symbols by default, including the wrappers
it links, and the linker never removes an exported symbol, so
``-Wl,--gc-sections`` alone keeps them all. ``--exclude-libs`` keeps the wrappers
in your library, where your code calls them as before, but stops exporting them,
so the unused ones can be removed.

What you change
===============

You change two things, the modules you ``use`` and the Fortran library you
link. Your actual calls (routine names, arguments, calling style) do not change.

Rename your ``use`` statements
------------------------------

The ``hipfort_`` prefix is dropped, and each library collapses to a single
module named after the library. hipFFT is the exception, with a second module
for its Xt API (see below).

.. list-table::
   :header-rows: 1
   :widths: 38 16 26 20

   * - Old ``use`` (``hipfort_`` prefix, split modules)
     - New ``use``
     - Link (CMake target)
     - CMake package
   * - ``use hipfort`` (HIP runtime, plus ``hipfort_types`` and ``hipfort_enums``)
     - ``use hip``
     - ``hip::hip_fortran``
     - ``hip-fortran``
   * - ``use hipfort_roctx``
     - ``use roctx``
     - ``roc::roctx_fortran``
     - ``roctx-fortran``
   * - ``use hipfort_rocblas`` (plus ``_enums``)
     - ``use rocblas``
     - ``roc::rocblas_fortran``
     - ``rocblas-fortran``
   * - ``use hipfort_hipblas`` (plus ``_enums``)
     - ``use hipblas``
     - ``roc::hipblas_fortran``
     - ``hipblas-fortran``
   * - ``use hipfort_rocsparse`` (plus ``_enums``)
     - ``use rocsparse``
     - ``roc::rocsparse_fortran``
     - ``rocsparse-fortran``
   * - ``use hipfort_hipsparse`` (plus ``_enums``)
     - ``use hipsparse``
     - ``roc::hipsparse_fortran``
     - ``hipsparse-fortran``
   * - ``use hipfort_rocfft`` (plus ``_enums``)
     - ``use rocfft``
     - ``roc::rocfft_fortran``
     - ``rocfft-fortran``
   * - ``use hipfort_hipfft`` (plus ``_enums``, ``_types``)
     - ``use hipfft``
     - ``hip::hipfft_fortran``
     - ``hipfft-fortran``
   * - ``use hipfort_hipfftxt`` (plus ``_enums``, ``_types``)
     - ``use hipfftxt``
     - ``hip::hipfft_fortran``
     - ``hipfft-fortran``
   * - ``use hipfort_hipfftw`` (plus ``_enums``, ``_types``)
     - ``use hipfftw``
     - ``hip::hipfftw_fortran``
     - ``hipfftw-fortran`` (built by hipFFT's binding project)
   * - ``use hipfort_rocsolver`` (plus ``_enums``)
     - ``use rocsolver``
     - ``roc::rocsolver_fortran``
     - ``rocsolver-fortran``
   * - ``use hipfort_hipsolver`` (plus ``_enums``)
     - ``use hipsolver``
     - ``roc::hipsolver_fortran``
     - ``hipsolver-fortran``
   * - ``use hipfort_rocrand`` (plus ``_enums``, ``_types``)
     - ``use rocrand``
     - ``roc::rocrand_fortran``
     - ``rocrand-fortran``
   * - ``use hipfort_hiprand`` (plus ``_enums``)
     - ``use hiprand``
     - ``hip::hiprand_fortran``
     - ``hiprand-fortran``

hipFFT's binding has two modules in one archive, as CUDA Fortran has
``cufft`` and ``cufftXt``. Every ``hipfftXt*`` and ``hipfftMp*`` routine is in
``hipfftxt``, including ``hipfftXtSetWorkArea``, and every other ``hipfft*``
routine is in ``hipfft``. ``hipfftxt`` uses and re-exports ``hipfft``, so a file
that calls the Xt API writes ``use hipfftxt`` alone. hipFORT 0.11.0 has the
same split, into ``hipfort_hipfft`` and ``hipfort_hipfftxt``. Code that calls
the Xt API, through ``hipfort_hipfftxt`` or, before hipFORT 0.11.0,
``hipfort_hipfft``, moves to ``use hipfftxt``.

The HIP memory helpers you might ``use`` directly (``hipfort_hipmalloc``,
``hipfort_hipmemcpy``, ``hipfort_hiphostregister``) fold into ``use hip`` as
well.

The shared helper modules go away. Delete these ``use`` lines. Their symbols
now come from the library module you already ``use``:

.. list-table::
   :header-rows: 1
   :widths: 35 65

   * - Old
     - Where the symbols are now
   * - ``use hipfort_check``
     - In each library module (``hipCheck`` in ``hip``, ``rocblasCheck`` in
       ``rocblas``, and so on)
   * - ``use hipfort_auxiliary``
     - In ``hip`` (``hipGetDeviceProperties``)

``hipfort_cuda_errors`` (the CUDA-backend error enum) has no new equivalent.
It is tied to the dropped CUDA backend and retires with hipFORT.

``hipfort_rccl`` (in hipFORT's next release) has no counterpart either, because
ROCm has no RCCL binding yet. RCCL users keep ``use hipfort_rccl`` until ROCm
ships an RCCL binding.

A rename looks like this, and the calls in between are untouched:

.. code-block:: fortran

   ! before
   use hipfort
   use hipfort_check
   use hipfort_rocblas

   ! after
   use hip          ! runtime + hipCheck
   use rocblas

This is a replacement, not an addition. Delete the old ``use hipfort_rocblas``
line.

.. warning::

   Do **not** keep ``use hipfort_rocblas`` and ``use rocblas`` in the same
   scope. Both export the same public names (``rocblas_dgemm``,
   ``rocblasCheck``, the enums, and so on), so the compiler cannot tell which
   one you mean and the file will not compile.

Different files in the same program can still migrate independently, because
the clash is only within a single scope (see the `FAQ`_).

Doing the rename automatically
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

The rename is regular enough to script, so you do not have to walk a large
codebase by hand. On a Git tree, this rewrites every ``use`` line in place:

.. code-block:: shell

   libs='roctx|rocblas|hipblas|rocsparse|hipsparse|hipfftw|hipfftxt|rocfft|hipfft|rocsolver|hipsolver|rocrand|hiprand'

   sed -i -E \
     -e "/^[[:space:]]*use[[:space:]]+hipfort_($libs)_(enums|types)\b/Id" \
     -e "/^[[:space:]]*use[[:space:]]+hipfort_(check|auxiliary|types|enums)\b/Id" \
     -e "s/^([[:space:]]*use[[:space:]]+)hipfort_($libs)\b/\1\2/I" \
     -e "s/^([[:space:]]*use[[:space:]]+)hipfort_(hipmalloc|hipmemcpy|hiphostregister)\b/\1hip/I" \
     -e "s/^([[:space:]]*use[[:space:]]+)hipfort\b/\1hip/I" \
     $(git ls-files '*.f90' '*.F90')

The first two rules delete the modules that fold away, and the last three
rename what is left.

The recipe needs GNU ``sed``, because ``\b`` and the ``I`` flag are GNU
extensions and BSD ``sed -i`` takes a suffix argument. On macOS, install GNU sed
(``brew install gnu-sed``) and run the same command with ``gsed``.

The rules cannot step on each other, because ``_`` is a word character. For
example, ``hipfort_rocblas_enums`` is deleted by rule 1 rather than renamed to
``rocblas_enums`` by rule 3. The ``I`` flag covers ``USE HIPFORT_ROCBLAS`` as
well, and ``only:`` clauses survive the rename
(``use hipfort_rocblas, only: rocblas_dgemm`` becomes
``use rocblas, only: rocblas_dgemm``).

Then read the diff, because a few things are deliberately left to you:

*  A file might end up with two ``use hip`` lines (from ``use hipfort`` and
   ``use hipfort_hipmalloc``, for example). That is valid Fortran and compiles
   fine. Collapse them if you prefer.
*  A file that used ``hipfort_check``, ``hipfort_auxiliary``,
   ``hipfort_types`` or ``hipfort_enums`` without ever using ``hipfort`` itself
   loses those symbols, because the delete rules take
   the whole line. Add ``use hip`` there.
*  ``use hipfort_cuda_errors`` and ``use hipfort_rccl`` are left untouched on
   purpose. Neither has a new equivalent (see above).
*  A file that calls hipFFT's Xt API through ``use hipfort_hipfft`` becomes
   ``use hipfft``, which does not have it. Change that line to
   ``use hipfftxt``.
*  ``HIPFFT_INVERSE`` is gone. hipFORT dropped it in ROCm 7.13, and ``use
   hipfft`` does not have it either. Write ``HIPFFT_BACKWARD``, which has the
   same value.
*  Fixed-form sources, continuation lines, and ``use`` lines behind
   preprocessor guards are not covered.
   ``grep -rniE 'use[[:space:]]+hipfort' .`` finds whatever the rules missed.

The recipe above is the whole of what a migration tool would do. If you would
rather have the tool, `open an issue <https://github.com/ROCm/hipfort/issues>`_.

Link the per-library Fortran archive
------------------------------------

Instead of one ``libhipfort-*.a`` for everything, each library ships its own
Fortran archive and CMake target. The target sits in the C library's own
namespace (``roc::`` or ``hip::``) with a ``_fortran`` suffix, and it lives in
its own config package, ``<lib>-fortran``, which pulls the C library in for
you:

.. code-block:: cmake

   # before
   find_package(hipfort REQUIRED)
   target_link_libraries(app PRIVATE hipfort::rocblas)

   # after
   find_package(rocblas-fortran REQUIRED)   # find_dependency()s rocblas itself
   target_link_libraries(app PRIVATE roc::rocblas roc::rocblas_fortran)

The two spellings are deliberate. ROCm hyphenates *package* names
(``hipblas-common``) and underscores *targets* and archives
(``librocblas_fortran.a``). ``find_package(rocblas)`` alone does not define
``roc::rocblas_fortran``. Ask for ``rocblas-fortran``.

The package and target for each library are in the table under
`Rename your use statements`_, and the raw archive is
``lib<lib>_fortran.a`` (for example ``librocblas_fortran.a``) if you link
without CMake (`Without CMake`_).

Compiler support
================

Which compiler?
---------------

``amdflang`` (ROCm's bundled LLVM Flang) is the reference compiler and the
recommended default, and ``gfortran`` is supported. The bindings also build
with Cray CCE (``ftn``), which is tested locally but not in CI. Each binding's
project carries toolchain files for Intel (``ifx``, ``ifort``) and NVIDIA HPC
(``nvfortran``) as a convenience, but these compilers are not supported. If you
use them anyway, the tests need ``-DCMAKE_Fortran_FLAGS=-free`` with ``ifx``
and ``ifort``, and one HIP test does not compile with ``nvfortran`` because of
a compiler bug. Any compiler with Fortran 2003 ``iso_c_binding`` should work
for the raw ``type(c_ptr)`` forms. The default array overloads need Fortran
2008.

One catch is worth knowing. There is no portable Fortran ABI, so a ``.mod``
(and its compiled ``.a``) is tied to one compiler, and even one compiler
version. Two compilers cannot share a ``.mod``. ROCm therefore ships the
bindings precompiled for ``amdflang`` only, and with any other compiler you
build the bindings you use (see `Do I need to build anything?`_).

.. note::

   **Mixing amdflang versions.** A ``.mod`` is tied to the compiler *version*
   too. From ROCm 10.1, the opt-in ``-fmodule-mismatch-check=warn`` lets
   ``amdflang`` read a ``.mod`` written by another ``amdflang`` version,
   warning instead of erroring. It covers version skew inside ``amdflang``
   only. Nothing lets ``gfortran`` read an ``amdflang`` ``.mod``. Rebuild when
   you can, because the warning means the two artifacts were not built
   together.

The C libraries you link (``libamdhip64.so``, ``librocblas.so``, and so on) are
the stable, compiler-agnostic ABI. Only the thin Fortran layer is
compiler-specific.

Windows
-------

The bindings are Linux-first. ROCm for Windows ships no Fortran compiler, so
``BUILD_FORTRAN_BINDINGS`` defaults to ``OFF`` there, and a Windows install
contains no ``.mod``, no ``lib<lib>_fortran`` archive, and no installed
``.F90``. Nothing in the bindings is Linux-specific, though, because they are
plain ``iso_c_binding`` code. With a Fortran compiler of your own, take the
binding's directory,
``bindings/fortran/<library>`` (in rocm-libraries for the math libraries, in
rocm-systems for HIP and ROCTx), from the repository at the tag of your ROCm and
build it as in
`Building a binding with your compiler`_. This path is not tested yet. If you
try it, please `report how it went <https://github.com/ROCm/hipfort/issues>`_.

Where the files install
-----------------------

Because the artifacts are compiler-specific, they install under a per-compiler
subdirectory. The ``.mod`` files go in ``<includedir>/fortran/<compiler>/`` and
the ``.a`` files in ``<libdir>/fortran/<compiler>/``. Several compilers can
therefore share one prefix, and a CMake ``find_package`` picks your compiler's
subdirectory automatically. If you link with raw flags, point ``-I`` and ``-L``
at it.

``<libdir>`` and ``<includedir>`` are the platform's own, for example ``lib64``
on Fedora, RHEL and SUSE, and ``lib/<triplet>`` on Debian multiarch. A stock ROCm install
gives ``/opt/rocm/include/fortran/amdflang/`` and
``/opt/rocm/lib/fortran/amdflang/``. Elsewhere, check the packager's
``CMAKE_INSTALL_LIBDIR`` before writing a path by hand.

``<compiler>`` is the name you would type, not the CMake compiler ID:

.. list-table::
   :header-rows: 1
   :widths: 50 50

   * - Compiler
     - ``<compiler>``
   * - ROCm's LLVM Flang
     - ``amdflang``
   * - GNU
     - ``gfortran``
   * - Cray
     - ``ftn``
   * - Intel LLVM / Intel Classic
     - ``ifx`` / ``ifort``
   * - NVIDIA HPC
     - ``nvfortran``

Anything else falls back to the basename of ``CMAKE_Fortran_COMPILER``,
lowercased. The name ignores the compiler version, so two versions of one
compiler would share a directory. ``<LIB>_FORTRAN_COMPILER_DIR`` (for example
``-DROCBLAS_FORTRAN_COMPILER_DIR=gfortran-13``) gives a build its own, and the
CMake package finds it.

If nothing is installed for your compiler, the package fails and names what is,
so that you can tell a rebuild from a redirect:

.. code-block:: none

   This project builds with gfortran, but no rocrand.mod for it is installed
   under /opt/rocm/include/fortran. Available: amdflang. A Fortran .mod cannot
   be shared across compilers; rebuild the bindings with gfortran, or set
   ROCRAND_FORTRAN_COMPILER_DIR to the directory to use.

The installed sources
=====================

Every binding installs, beside the compiled module, the Fortran source it was
compiled from:

.. code-block:: shell

   <datadir>/<library>/fortran/<library>.F90

which on a stock install is, for example,
``/opt/rocm/share/rocblas/fortran/rocblas.F90``:

.. list-table::
   :header-rows: 1
   :widths: 30 70

   * - Binding
     - Installed source
   * - HIP
     - ``share/hip/fortran/hip.F90``
   * - ROCTx
     - ``share/roctx/fortran/roctx.F90``
   * - hipFFT
     - ``share/hipfft/fortran/hipfft.F90``, ``hipfftxt.F90`` and
       ``hipfftw.F90``
   * - Every other library
     - ``share/<library>/fortran/<library>.F90`` (``rocblas``, ``hipblas``,
       ``rocsparse``, ``hipsparse``, ``rocfft``, ``rocsolver``, ``hipsolver``,
       ``rocrand``, ``hiprand``)

The source is there for three reasons:

*  **Any compiler can use ROCm.** The ``.mod`` and ``.a`` only serve
   ``amdflang``. The ``.F90`` serves every compiler. Nothing to clone, no
   other repository to track.
*  **It cannot disagree with your libraries.** It was generated from the same
   headers as the installed ``.so`` and ships in the same release, so it
   declares exactly the entry points your ROCm exports. A copy taken from a
   later release or a branch can declare routines your ``.so`` does not have,
   and then fails at link time (`Binding and library versions`_).
*  **It is the reference.** It is the authoritative list of what the binding
   declares, with the argument types, readable without a ``.mod`` viewer. It
   carries no documentation comments. The C headers' documentation applies.

It sits under ``share/`` rather than ``include/`` because it is
compiler-independent. Everything under ``<includedir>/fortran/`` is
partitioned by compiler, so a source file there would be read as naming one.

Building a binding with your compiler
-------------------------------------

The ``.F90`` is self-contained Fortran. Compiling it needs only a Fortran
compiler, no C headers and no ``.so``, since the vendor symbols resolve when
you link your application. The C libraries are not rebuilt.

**By hand**, compile each source you need into a ``.mod`` and an object file.
The array overloads are behind ``-DUSE_ASSUMED_SHAPE=1`` (or
``-DUSE_ASSUMED_RANK=1`` for the assumed-rank variants). Without either, you
get no array overloads, only the raw ``type(c_ptr)`` forms and the forms with
optional arguments:

.. code-block:: shell

   mkdir -p mods
   for lib in hip rocblas; do
     gfortran -c -DUSE_ASSUMED_SHAPE=1 -Jmods \
       /opt/rocm/share/$lib/fortran/$lib.F90 -o mods/$lib.o
   done

   gfortran app.f90 -Imods mods/rocblas.o mods/hip.o \
     -L/opt/rocm/lib -lrocblas -lamdhip64 -o app

To keep only the wrappers you call, add ``-ffunction-sections -fdata-sections``
to the first command and ``-Wl,--gc-sections`` to the second
(`Binding and library versions`_).

**With CMake**, which also installs the result in the per-compiler layout with
its CMake package, so that ``find_package(rocblas-fortran)`` works as for the
shipped bindings. Each binding's directory is a self-contained project. Build
it against your installed ROCm, into a prefix of your own:

.. code-block:: shell

   cmake -S <rocm-libraries>/bindings/fortran/rocblas -B build/rocblas-fortran \
     -DCMAKE_Fortran_COMPILER=gfortran \
     -DCMAKE_PREFIX_PATH=/opt/rocm \
     -DCMAKE_INSTALL_PREFIX=$HOME/rocm-fortran
   cmake --build build/rocblas-fortran
   cmake --install build/rocblas-fortran

The project compiles one section per procedure with the compilers that accept
the flags, for a program linked with ``-Wl,--gc-sections``
(`Binding and library versions`_).

The bindings live in their own ``bindings/fortran/`` tree, apart from the
libraries, one directory per library. They are in
`rocm-libraries <https://github.com/ROCm/rocm-libraries>`_ under
``bindings/fortran/<library>`` for the math libraries, and in
`rocm-systems <https://github.com/ROCm/rocm-systems>`_ under
``bindings/fortran/hip`` and ``bindings/fortran/roctx`` (for example
``cmake -S <rocm-systems>/bindings/fortran/hip -B build/hip-fortran`` with the
same options). Check out the tag of the ROCm
you have installed (both repositories tag releases as ``therock-<version>``),
for the reason given above.

Then compile your application with ``-I$HOME/rocm-fortran/include/fortran/gfortran``
and ``-L$HOME/rocm-fortran/lib/fortran/gfortran``, or add
``$HOME/rocm-fortran`` to ``CMAKE_PREFIX_PATH``.

A binding that ``use``\ s another needs the other's ``.mod``, built with the
same compiler, so build in dependency order. Today that is one case. rocSOLVER
``use``\ s rocBLAS, so build rocBLAS's binding first, and put its prefix on
``CMAKE_PREFIX_PATH`` (or the ``-I`` line) when you build rocSOLVER's.

Build options
=============

**Skip this section if you only use ROCm's precompiled bindings.** These
options control how the bindings are *built*. They matter if you build ROCm
from source, or build a binding yourself as above. They replace the
``HIPFORT_*`` options you passed to hipFORT's build, which you no longer run.

Each binding is a standalone CMake project, in the ``bindings/fortran/`` tree
of ``rocm-systems`` or ``rocm-libraries``, built against the installed library.
No library build adds it. The options below are those of these projects.

``BUILD_FORTRAN_BINDINGS`` replaces "do I build hipFORT at all". Each binding
project exposes it, ``ON`` by default on Linux (``OFF`` on Windows, where ROCm
ships no Fortran compiler) but guarded. The binding is built when a Fortran
compiler is present and skipped with a ``STATUS`` message when one is not.
``-DBUILD_FORTRAN_BINDINGS=OFF`` opts out.

.. list-table::
   :header-rows: 1
   :widths: 40 60

   * - Old hipFORT option
     - New equivalent
   * - (build hipFORT, or do not)
     - ``BUILD_FORTRAN_BINDINGS``, ``ON`` on Linux but guarded
   * - ``HIPFORT_USE_FPOINTER_INTERFACES`` (``ON`` with F2008) and
       ``HIPFORT_ASSUMED_RANK`` (``OFF``)
     - Both fold into one tri-state ``FORTRAN_ARRAY_INTERFACES``, which is
       ``none``, ``assumed-shape`` (the default), or ``assumed-rank``
       (ROCTx has no array overloads and ignores it)
   * - ``HIPFORT_MULTITOOLCHAIN_LAYOUT`` (``ON``)
     - Gone. The per-compiler layout is unconditional (see
       `Where the files install`_)
   * - ``HIPFORT_BUILD_NVPTX`` (``ON``)
     - Gone, with the CUDA backend
   * - ``HIPFORT_COMPILER``, ``HIPFORT_AR``, ``HIPFORT_RANLIB``,
       ``HIPFORT_COMPILER_FLAGS``, ``HIPFORT_BUILD_TYPE``,
       ``HIPFORT_INSTALL_DIR`` (already deprecated)
     - Gone. Use the plain ``CMAKE_*`` variables, as hipFORT already tells you
       to
   * - ``BUILD_TESTING``, ``HIPFORT_ROCM_LIB_DIR``, ``HIPFORT_CUDA_LIB_DIR``
     - ``BUILD_FORTRAN_CLIENTS`` (``ON``). hipFORT's single suite splits into
       each binding's ``test/``
   * - ``HIPFORT_EXTENDED_TESTS``
     - Gone, with both link-time audits it gated, which checked the bindings
       themselves rather than your code. What you build is the runtime suite,
       under ``BUILD_FORTRAN_CLIENTS``

``<LIB>_FORTRAN_COMPILER_DIR`` (for example ``ROCBLAS_FORTRAN_COMPILER_DIR``)
overrides the per-compiler subdirectory name (`Where the files install`_).

The array tiers themselves are unchanged. Raw ``type(c_ptr)`` (Fortran 2003)
is always present, array overloads (2008) are on, and assumed-rank (2018) is
opt-in. One option now selects between them instead of two, because
assumed-rank *replaces* the per-rank variants rather than adding to them. An
assumed-rank dummy is not distinguishable by rank from the per-rank specifics, so the two
cannot legally coexist in one generic, and two booleans could express that
illegal combination. See :doc:`fortran-interfaces` for the call sites side by
side. The shipped bindings use the default, ``assumed-shape``, which is what
hipFORT gives you today.

Each binding project has its own ``BUILD_FORTRAN_CLIENTS``, ``ON`` by default,
which builds its ``test/``. Asking for it when the binding was not built is a
skip, not an error. The library option of the same name, in rocBLAS, hipBLAS
and rocSPARSE, is unrelated. It still builds the Fortran part of the library's
``clients/``.

To test from CMake whether a binding is available, use
``if(TARGET roc::rocblas_fortran)`` after ``find_package(rocblas-fortran)``.

Trying the bindings before the tech preview
===========================================

The bindings are under review in one pull request per library. Until they ship
in a ROCm release, you can try them by building a binding from its pull request
branch against a recent ROCm, such as ROCm 10.2 or a TheRock nightly, with the
commands in `Building a binding with your compiler`_. A branch can be newer
than your nightly, so link with ``-Wl,--gc-sections``
(`Binding and library versions`_). A routine the nightly does not have yet then
fails only if you call it. Build HIP's binding first, because the other
bindings' tests ``use hip``. HIP's and ROCTx's bindings are in rocm-systems'
``bindings/fortran/hip/`` and ``bindings/fortran/roctx/``.

.. list-table::
   :header-rows: 1
   :widths: 30 70

   * - Library
     - Pull request
   * - HIP
     - `rocm-systems#11923 <https://github.com/ROCm/rocm-systems/pull/11923>`_
   * - ROCTx
     - `rocm-systems#14024 <https://github.com/ROCm/rocm-systems/pull/14024>`_
   * - rocBLAS
     - `rocm-libraries#12533 <https://github.com/ROCm/rocm-libraries/pull/12533>`_
   * - hipBLAS
     - `rocm-libraries#12370 <https://github.com/ROCm/rocm-libraries/pull/12370>`_
   * - rocSOLVER
     - `rocm-libraries#12582 <https://github.com/ROCm/rocm-libraries/pull/12582>`_
   * - hipSOLVER
     - `rocm-libraries#12581 <https://github.com/ROCm/rocm-libraries/pull/12581>`_
   * - rocSPARSE
     - `rocm-libraries#12514 <https://github.com/ROCm/rocm-libraries/pull/12514>`_
   * - hipSPARSE
     - `rocm-libraries#12368 <https://github.com/ROCm/rocm-libraries/pull/12368>`_
   * - rocFFT
     - `rocm-libraries#12366 <https://github.com/ROCm/rocm-libraries/pull/12366>`_
   * - hipFFT, hipFFTW
     - `rocm-libraries#12367 <https://github.com/ROCm/rocm-libraries/pull/12367>`_
   * - rocRAND
     - `rocm-libraries#12505 <https://github.com/ROCm/rocm-libraries/pull/12505>`_
   * - hipRAND
     - `rocm-libraries#12506 <https://github.com/ROCm/rocm-libraries/pull/12506>`_

Once they are merged, TheRock builds them when configured with
``-DTHEROCK_FLAG_FORTRAN_BINDINGS=ON``, and its CI builds and tests them in a
separate stage after the libraries. They reach its nightly tarballs, precompiled, once TheRock
enables them in its release builds, and the OS packages once the proposed
``amdrocm-<family>-fortran-devel`` packages are approved. Reports from trying a
real code are especially welcome at this stage, so please
`open an issue <https://github.com/ROCm/hipfort/issues>`_.

What does not change
====================

*  **Your calls.** ``hipMalloc``, ``rocblas_dgemm``, ``hipblasDgemm``, the enum
   and type names, and ``hipCheck`` keep their names and signatures. Only the
   module you ``use`` changes. The bindings come from the same generator as
   current hipFORT. If you are on an older hipFORT release, a few argument
   types have since been corrected (an output scalar typed by reference instead
   of ``type(c_ptr)``, for example), and the compiler points at each one.
*  **Calling styles.** Raw ``type(c_ptr)`` still works (including for OpenMP
   target data), handles are still ``type(c_ptr)``, and ``const char*``
   results are still returned as ``type(c_ptr)``. Every routine ``X`` is still
   a generic around a ``bind(C)`` specific ``X_``, so the array overloads
   resolve under the same name and ``X_`` stays callable. Arguments that C
   accepts as ``NULL`` can be omitted (they are ``optional``). ROCTx also
   accepts a ``character(kind=c_char)`` string. Append ``c_null_char``
   yourself (``'zone'//c_null_char``).
*  **The vendor libraries.** You still link the same ``.so``
   (``libamdhip64.so``, ``librocblas.so``, and so on). Only the Fortran ``.a``
   and ``.mod`` change.

Special cases
=============

The in-tree Fortran modules that rocBLAS, hipSPARSE, hipRAND and the others
shipped themselves have collisions of their own at the tech preview. Those are
covered in :doc:`migration-guide-in-tree`, not here.

**If you build for NVIDIA (CUDA)**, the ``nvptx`` backend is dropped from the
new bindings. It survives only in old hipFORT, until hipFORT is removed.

**If you port code from CUDA Fortran**, the ``hip*`` modules follow the names
of NVIDIA's CUDA Fortran modules. See :doc:`migration-guide-cuda-fortran`.

FAQ
===

**Will I be warned before old hipFORT is removed?**

Yes. Configuring hipFORT prints a CMake deprecation warning that points to
this guide. ``-Wno-deprecated`` silences it. A warning when your project calls
``find_package(hipfort)`` is planned for the last release before 11.0. Old
hipFORT keeps compiling and working through the 10.x series, and nothing is
removed before ROCm 11.0, so a build that works today keeps working until then.

**Can I install both the old and new bindings at once?**

Yes. Nothing collides, so you can migrate one file at a time:

.. list-table::
   :header-rows: 1
   :widths: 20 30 30 20

   * - Axis
     - Old hipFORT
     - New bindings
     - Clash?
   * - Module names
     - ``hipfort``, ``hipfort_rocblas``, ...
     - ``hip``, ``rocblas``, ...
     - No (prefixed versus bare)
   * - ``.mod`` files
     - ``<includedir>/fortran/<compiler>/hipfort/<backend>/``
     - ``<includedir>/fortran/<compiler>/``
     - No (different subpaths)
   * - Archives
     - ``libhipfort-amdgcn.a``
     - ``librocblas_fortran.a``, ...
     - No (different filenames)
   * - Symbols in the ``.a``
     - Mangled ``__hipfort_rocblas_MOD_...``
     - Mangled ``__rocblas_MOD_...``
     - No (mangled per module name)
   * - CMake package
     - ``find_package(hipfort)`` gives ``hipfort::rocblas``
     - ``find_package(rocblas-fortran)`` gives ``roc::rocblas_fortran``
     - No

Two rules apply. Build both with the same compiler as your application, and
never
``use`` both bindings for the same library in one scope. The clash is
*source*-level only. The archives coexist fine, because symbols are mangled
per module name, which is why migrating one file at a time works.

.. note::

   **This answer is about hipFORT**, and the first row of the table is why it
   cannot extend to a library's own in-tree module. That one is already named
   ``rocblas``, not ``hipfort_rocblas``, so there is no prefixed-versus-bare
   distinction to keep the two apart. Same module name, no coexistence, no
   file-by-file window. See :doc:`migration-guide-in-tree`.

**My code is old fixed-form Fortran. Can I use these bindings?**

Yes. Fixed form is not an old *standard*. A ``.f`` file with ``DO ...
CONTINUE``, implicit typing and a 72-column layout can ``use hip`` like any
other source. The requirement is on the compiler, which must handle Fortran
2003's ``iso_c_binding``, not on how your code looks.

The exception is a compiler limited to Fortran 95 or older, which has no
``iso_c_binding`` to call C with. hipFORT never had a path for that either. If you
are stuck there, `open an issue <https://github.com/ROCm/hipfort/issues>`_
rather than hand-writing glue. A C shim with Fortran 77 linkage could be
generated from the same headers.

**Will my calls break?**

Your *calls* will not. Routine names, arguments, and calling styles stay the
same. But your code will not compile or link until you make the two edits
(rename the ``use`` line, change the link target). That is the breaking part,
and it is the whole of the migration.

**Where do I get the new bindings?**

From production, they ship precompiled for ``amdflang`` with ROCm, in TheRock's
tarballs and in the OS packages, where you install
``amdrocm-<family>-fortran-devel`` (for example
``amdrocm-blas-fortran-devel``), or ``amdrocm-fortran`` for all of them. In
the tech preview, and for another compiler, build them as in `Building a
binding with your compiler`_. Before the tech preview, see `Trying the bindings
before the tech preview`_.
