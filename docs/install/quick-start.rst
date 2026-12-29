.. meta::
  :description: Quick start guide to build hipFORT from source.
  :keywords: install, hipFORT, AMD, ROCm, quick start


Quick start installation guide
******************************

This page shows the shortest way to build hipFORT from source.

Prerequisites
=============

``amdflang``, the LLVM Flang shipped with ROCm, is the recommended compiler.
:ref:`hipfort-prerequisites` lists the other supported compilers.

Building and testing hipFORT from source
========================================

1. Install a Fortran compiler and the matching C compiler (``amdflang``/``amdclang``, ``gfortran``/``gcc`` or the Cray ``ftn``/``cc``), ``git``, ``cmake`` and :doc:`HIP <hip:index>`.
2. Build, install and test hipFORT:

   .. code-block:: shell

      git clone https://github.com/ROCm/hipfort.git
      cd hipfort
      cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/tmp/hipfort -DHIPFORT_BUILD_NVPTX=OFF -DBUILD_TESTING=ON
      cmake --build build
      cmake --install build
      ctest --test-dir build

To build with a given compiler, pass one of the toolchain files in
``cmake/toolchains/``, for example
``-DCMAKE_TOOLCHAIN_FILE=cmake/toolchains/amdflang.cmake``. See
:ref:`hipfort-toolchain-files`.
