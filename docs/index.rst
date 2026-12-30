
.. meta::
  :description: Fortran interfaces to the HIP runtime and the ROCm libraries
  :keywords: hipFORT, ROCm, API, documentation

*********************
hipFORT documentation
*********************

hipFORT provides Fortran interfaces to the HIP runtime and the ROCm libraries.
The interfaces are Fortran modules that call the C APIs through ``bind(c)``.

The source code is at `<https://github.com/ROCm/hipfort>`_.


.. grid:: 2
  :gutter: 3

  .. grid-item-card:: Install

     * :doc:`Quick start installation guide <./install/quick-start>`
     * :doc:`Detailed install <./install/install>`

  .. grid-item-card:: How to

     * :doc:`Use hipFORT <./how-to/using-hipfort>`
     * :doc:`Fortran interface variants <./how-to/fortran-interfaces>`
     * :doc:`Use hipFORT with OpenMP offload <./how-to/openmp-offload>`
     * :doc:`Migrate to the ROCm-packaged bindings <./how-to/migration-guide>`
     * :doc:`Migrate from a library's own Fortran module <./how-to/migration-guide-in-tree>`
     * :doc:`Migrate from CUDA Fortran <./how-to/migration-guide-cuda-fortran>`

  .. grid-item-card:: Tutorials

     * :doc:`HIP runtime examples <./tutorials/hip-examples>`
     * :doc:`ROCTx examples <./tutorials/roctx-examples>`
     * :doc:`rocBLAS examples <./tutorials/rocblas-examples>`
     * :doc:`rocFFT examples <./tutorials/rocfft-examples>`
     * :doc:`rocRAND examples <./tutorials/rocrand-examples>`
     * :doc:`rocSOLVER examples <./tutorials/rocsolver-examples>`
     * :doc:`rocSPARSE examples <./tutorials/rocsparse-examples>`
     * :doc:`hipBLAS examples <./tutorials/hipblas-examples>`
     * :doc:`hipFFT examples <./tutorials/hipfft-examples>`
     * :doc:`hipFFTW examples <./tutorials/hipfftw-examples>`
     * :doc:`hipRAND examples <./tutorials/hiprand-examples>`
     * :doc:`hipSOLVER examples <./tutorials/hipsolver-examples>`
     * :doc:`hipSPARSE examples <./tutorials/hipsparse-examples>`
     * :doc:`RCCL examples <./tutorials/rccl-examples>`

  .. grid-item-card:: API reference

     * :doc:`Supported APIs <./reference/index>`
     * :doc:`Modules <./doxygen/html/namespaces_modules>`
     * :doc:`Modules list <./doxygen/html/namespaces>`
     * :doc:`Data types list <./doxygen/html/annotated>`
     * :doc:`Files <./doxygen/html/files>`

To contribute to the documentation, see
`Contributing to ROCm <https://rocm.docs.amd.com/en/latest/contribute/contributing.html>`_.

For licensing information, see the
`Licensing <https://rocm.docs.amd.com/en/latest/about/license.html>`_ page.
