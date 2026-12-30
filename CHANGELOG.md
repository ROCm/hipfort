# Changelog for hipfort

## hipfort 0.12.0 for ROCm 10.3.0

### Added

* Regenerated the bindings against the ROCm 10.3 API. This adds 12 HIP routines
  with their types and constants. They are `hipArrayGetPlane`,
  `hipArrayGetSparseProperties`, `hipArrayGetMemoryRequirements`,
  `hipDeviceGetExecAffinitySupport`, `hipExtMemcpyBatchAsync`, `hipGraphGetId`,
  `hipGraphExecGetId`, `hipGraphNodeGetLocalId`, `hipGraphNodeGetToolsId`,
  `hipKernelSetCacheConfig`, `hipMemcpyWithAttributesAsync` and
  `hipMemcpy3DWithAttributesAsync`.
* RCCL, the ROCm Communication Collectives Library, in the new `hipfort_rccl`
  module (`hipfort::rccl` CMake component), with `hipfort_rccl_enums`,
  `hipfort_rccl_types` and `ncclCheck` in `hipfort_check`. `ncclCheck` does not
  stop on `ncclInProgress`, which a non-blocking communicator returns. It is
  AMD-only. The communicators of `ncclCommInitAll`, the unique ids of
  `ncclCommInitRankScalable` and the descriptors of `ncclWaitSignal` are passed
  as whole arrays. The arguments RCCL accepts as NULL can be omitted. These are
  the `config` of the communicator routines and of the `nccl*Config`
  collectives, and the `uniqueId` of `ncclCommGrow`.
* `lbounds=` and `lbounds8=` for the `source=`, `mold=` and `dsource=` forms of
  `hipMalloc`, `hipMallocManaged` and `hipHostMalloc`. Without them the pointer
  starts at 1, as before.
* Tutorial pages for RCCL and ROCTx, and examples for the tests the tutorials
  did not show. They cover matrix inverse, condition number, selected and
  generalized eigenproblems and batched routines in rocSOLVER and hipSOLVER,
  memory pools, stream capture and copies between GPUs in the HIP runtime, and
  pointer mode, graph coloring, sorting and format conversions in rocSPARSE and
  hipSPARSE.
* Tests that call almost every bound routine and check its result, so that a
  broken binding fails a test.

### Changed

* **Breaking.** The HIP arguments that are arrays, with their count in another
  argument, are arrays in the generic interfaces. Pass the whole array (`nodes`,
  `args`) instead of its first element (`nodes(1)`, `args(1)`). This covers the
  dependencies of the graph routines, the kernel arguments of the launch
  routines, the option values, the external semaphores, the batch memory
  operations, the multi-device launches, the memory access descriptors, the
  module and library enumerations, the graphics resources, the results of the SM
  splits, and the attribute data of `hipDrvPointerGetAttributes` and
  `hipMemRangeGetAttributes`. Where HIP accepts NULL, the argument is optional.
  Omit it for a count query (`hipGraphGetNodes`,
  `hipDevSmResourceSplitByCount`), a node without dependencies, a kernel without
  parameters or launched with `extra`, or no options. Passing the first element
  or `c_null_ptr` no longer compiles. `c_null_ptr` by reference reached HIP as a
  non-NULL address, which `hipGraphAddMemFreeNode` and
  `hipStreamBeginCaptureToGraph` reject, and which a debug build of HIP aborts
  on for a launch with `extra`.
* On the AMD backend, every component of the derived types has a default value,
  the one `= {}` gives it in C++. This is zero, `c_null_ptr`, `c_null_funptr` or
  `c_null_char`, and 1 for `dim3`. The reserved fields of the HIP structs
  (`hipMemPoolProps`, ...) are zero, and the structure constructor can omit
  components. `ncclConfig_t`, `ncclCollConfig_t`, `ncclSimInfo_t` and
  `ncclEncryptionConfig_t` default to their `NCCL_*_INITIALIZER`, so a declared
  `ncclConfig_t` can be passed to `ncclCommInitRankConfig` as is.
  `NCCL_CONFIG_UNDEF_INT` resets a field to the library default.
* **Breaking.** On the AMD backend, a variable of a derived type of hipFORT can
  no longer be in a `common` block, because its components have default values.
  Declare such a variable in a module instead.
* hipFORT needs CMake 3.19 or newer instead of 3.18. CMake 3.18 cannot load the
  ROCTx package of ROCm. Building hipFORT with `amdflang` needs CMake 3.25 or
  newer and older versions now stop with a clear message.
* The documentation is rewritten in a plainer style, with the facts shared by
  all the tutorials stated once in *Using hipFORT*. The install page shows the
  HPE Cray compiler, including several compilers installed in one prefix. The
  OpenMP offload page says that hipFORT routines are called from host code, and
  that the device functions of rocPRIM, hipCUB and the rocRAND device API have
  no bindings.
* On the NVIDIA backend, `hipfort_check` no longer has the check routines of
  rocBLAS, rocFFT, rocRAND, rocSOLVER and rocSPARSE, which have no NVIDIA
  backend.

### Fixed

* The rank-2 overloads of `hipblasSetMatrix`, `hipblasGetMatrix`,
  `rocblas_set_matrix`, `rocblas_get_matrix` and their async versions take the
  leading dimension from the column stride. A submatrix such as `h(1:4,1:3)` was
  read with the wrong leading dimension, and Get wrote outside the section. A
  section whose rows are not next to each other, such as `h(1:8:2,:)`, has no
  leading dimension, and is rejected as an invalid size.
* The pointer from `hipMalloc`, `hipMallocManaged` and `hipHostMalloc` with
  `source=`, `mold=` or `dsource=` had a wrong extent past 2**31 - 1 elements,
  so a later copy moved only part of the array.
* `hipMalloc`, `hipMallocManaged` and `hipHostMalloc` return
  `hipErrorInvalidValue` for a negative length. Two negative lengths allocated
  memory and gave a pointer with negative extents.
* `hipMalloc`, `hipMallocManaged` and `hipHostMalloc` return
  `hipErrorInvalidValue` when the byte count does not fit a `c_size_t`, instead
  of allocating a few bytes for a pointer with huge extents. A zero length gives
  an empty allocation even when the other lengths are too large. A negative
  length is still rejected.
* `hipMemcpy`, `hipMemcpyAsync`, `hipMemcpy2D`, `hipMemcpy2DAsync` and
  `hipHostRegister` return `hipErrorInvalidValue` for a negative size or a byte
  count past a `c_size_t`. HIP got them as a wrong unsigned `size_t`.
* When the copy of `hipMalloc`, `hipMallocManaged` or `hipHostMalloc` with
  `source=` or `dsource=` fails, the allocation is freed and the pointer left
  unassociated. It used to stay associated to memory nobody freed.
* A reconfigure no longer appends the release flags again (`-funroll-loops -flto`
  twice after one reconfigure). A `CMAKE_Fortran_FLAGS_RELEASE` given on the
  command line is kept and the hipFORT flags are added to it.
* The tests build with `-DHIPFORT_USE_FPOINTER_INTERFACES=OFF`.
* `find_package(hipfort COMPONENTS ...)` works in a project that enables only
  Fortran. It enables C, which HIP's CMake package needs, and reports when no C
  compiler is found.
* Asking `find_package` for a component that hipFORT was built without, such as
  `rccl` when RCCL was not found, gives a message that says so instead of a
  CMake error. On the CUDA backend, asking for `rccl`, `roctx` or a `roc*`
  component says that it is AMD-only.

## hipfort 0.11.0 for ROCm 10.2.0

### Added

* Regenerated the bindings against the ROCm 10.2 API, adding 77 routines in
  HIP, hipSOLVER, rocSOLVER and rocSPARSE.
* The hipFFT Xt API, in the new `hipfort_hipfftxt` module (`hipfort::hipfftxt`
  CMake component). `use hipfort_hipfftxt` gives the whole hipFFT API.
  `hipfort_hipfft` keeps the `hipfft.h` API only. The multi-process routines
  exist only in a hipFFT built with MPI, which the ROCm packages are not.
* Array overloads for every routine with a data buffer, including the ILP64
  (`_64`) routines of rocBLAS, hipBLAS and rocSOLVER, with `_devptr` twins that
  take a `type(c_ptr)` wherever an argument may be a device pointer.
* `X_strided_rank` array overloads for the strided-batched routines of rocBLAS,
  hipBLAS, rocSOLVER and hipSOLVER, which take the batch as one more dimension,
  as in `A(lda, n, batch_count)`.
* The optional arguments of `hipStreamGetCaptureInfo_spt` and
  `hipStreamGetCaptureInfo_v2_spt`.

### Changed

* **Breaking.** Arguments are now classified against the C documentation.
  * The single values that rocSOLVER writes on the GPU (`info`, `nev`,
    `n_sweeps`, `residual`, `rcond`, ...) and the `info` of
    `hipsolverDnXpotrf` and `hipsolverDnXpotrs` are taken as one value on the
    device, not as an array.
  * Host values (the `info` of `hipblasXgeqrf` and `hipblasXgetrs`, and a few
    rocSPARSE and hipSPARSE arguments) lose their `_devptr` forms. Pass a
    Fortran variable.
  * The array overloads of the hipSOLVER batched routines take `devInfo` as an
    array of `batch_count` entries.

  Calls through the generic names with a `type(c_ptr)` compile as before, but a call
  to a specific procedure by name may need its `_devptr` form.
* **Breaking.** The array overloads of `hipMalloc`, `hipFree`, `hipMemcpy` and
  related routines are now part of the Fortran 2008 interfaces, so a build with
  `-DHIPFORT_USE_FPOINTER_INTERFACES=OFF` no longer has them.
* **Breaking.** `hipfftXtSetWorkArea` moves from `hipfort_hipfft` to the new
  `hipfort_hipfftxt` module, with the rest of the hipFFT Xt API. Code that calls
  it writes `use hipfort_hipfftxt`.
* **Breaking for calls by keyword.** The `hipblasSetVector`/`GetVector`/
  `SetMatrix`/`GetMatrix` families name their arguments as in the hipBLAS
  headers (`elemSize`, `AP`, `BP`).
* `hipblasXrotBatched` and `hipblasXrotStridedBatched` take `c` and `s` as
  scalars read per the pointer mode, as rocBLAS does.
* The archives are compiled with one section per procedure. Link with
  `-Wl,--gc-sections` to keep only the wrappers you call and to link against an
  older ROCm. A shared library also needs
  `-Wl,--exclude-libs,libhipfort-amdgcn.a`.
* The assumed-rank overloads (`-DHIPFORT_ASSUMED_RANK=ON`) no longer declare
  their arrays `contiguous`, like the per-rank ones, so a section is passed as
  it is, without a copy. A submatrix works when the leading dimension is that of
  the whole array, and a strided vector when the increment matches the stride.
* The modules compile 2 to 3 times faster with gfortran and amdflang, and much
  faster with the Cray compiler.

### Fixed

* On the CUDA backend, the GPUDirect RDMA device attributes had their HIP
  values instead of their CUDA values.
* A failed `hipMalloc`, `hipMallocManaged` or `hipHostMalloc` array overload
  now leaves its pointer unassociated.
* `-DHIPFORT_ASSUMED_RANK=ON` with nvfortran now falls back to the per-rank
  interfaces, since its `c_loc` of an assumed-rank argument is wrong.
* Warnings with the Cray compiler.
* The `find_package` test on platforms that install to `lib64`.

## hipfort 0.10.0 for ROCm 10.1.0

### Added

* Regenerated all Fortran bindings against the ROCm 10.1 API, adding 59
  routines.
* Added seven ROCTx entry points to `hipfort_roctx`: `roctxProfilerPause`,
  `roctxProfilerResume`, `roctxGetThreadId` and the `roctxName*` family.
* Added the status name to the `hipfort_check` error message for every library,
  for example `HIPBLAS ERROR: HIPBLAS_STATUS_INVALID_VALUE (code 3)`.
* Added CMake option `HIPFORT_BUILD_AMDGCN` (default `ON`), the counterpart of
  `HIPFORT_BUILD_NVPTX`: `-DHIPFORT_BUILD_AMDGCN=OFF` gives a CUDA-only build.
* Added CMake option `HIPFORT_CODE_COVERAGE` (default `OFF`) for a gcov coverage
  report of the tests.
* Tutorial pages for rocBLAS, hipBLAS, rocRAND and hipRAND, and a *Fortran
  interface variants* how-to page.

### Changed

* **Breaking.** Code written for hipfort 0.9.0 that does any of the following
  must be updated:
  * `hipsolverRfBatchSetupHost`, `hipsolverRfBatchResetValues` and
    `hipsolverRfBatchSolve` take their array of host pointers as
    `type(c_ptr), value`: pass `c_loc(arr)`. **Passing `arr(1)` still compiles
    but now gives wrong results.**
  * Calling a `bind(C)` routine by its `<routine>_` name, such as
    `hipGetDevice_`, with a variable where the C API takes a pointer: call the
    generic name, or pass `c_loc`.
  * Passing a variable as hipSOLVER `devInfo` with `type(c_ptr)` buffers, as
    `nev` of `rocsolver_{c,z}hegvdx`, or as `alpha`/`tau` of
    `rocsolver_?larfg`/`?larf`: pass a device pointer.
  * Passing an element such as `dTau(1)` as `tau` to the hipSOLVER array
    overloads, or a scalar or `c_loc(dims)` as `dims` to the hipFFTW guru
    planners: pass the array.
  * Passing an address as `nev` and a variable as `lwork` to
    `hipsolverDsyevdx_bufferSize`: pass two variables or two addresses.
  * Passing a `character(kind=c_char)` array to `hipfort_roctx`: pass `c_loc`
    of it.
* Arguments the C API takes by pointer (pointer-mode `alpha`, `beta` and
  results of the BLAS and sparse libraries, host outputs such as buffer sizes
  and getters) accept either the Fortran variable or its address. Passing an
  address makes the device pointer mode usable:

  ```fortran
  st = rocblas_daxpy(handle, n, alpha, dx, incx, dy, incy)
  st = rocblas_daxpy(handle, n, c_loc(alpha), dx, incx, dy, incy)
  ```

  Each form is also available by name, as `<routine>_typed` and, for the
  rocSPARSE and hipSPARSE routines that take both `alpha`/`beta` and a host
  output, `<routine>_devptr`.
* `hipfort_roctx` now binds the rocprofiler-sdk ROCTx API instead of the legacy
  roctracer one. Its string arguments take a `character(kind=c_char)` string
  terminated by `c_null_char`, or a `type(c_ptr)`. It is now AMD-only.
* The hipFFTW guru planners now take `dims` and `howmany_dims` as
  `type(fftw_iodim)`/`type(fftw_iodim64)` arrays in every precision.
* Installation now follows `GNUInstallDirs` instead of a literal `lib`.
* The package now requires `hip-runtime-amd >= 6.0.0`.

### Removed

* **Breaking.** Removed the array overloads of `hipfftGetProperty`, whose
  `value` is a scalar: pass an integer.
* Removed `rocblas_set_optimal_device_memory_size_impl` and
  `rocblas_device_malloc_alloc`, variadic C helpers that Fortran cannot call.

### Fixed

* Fixed wrong byte counts in the array overloads of `hipMalloc`, `hipMemcpy` and
  related routines for more than 2^31 - 1 elements.
* Fixed the array overloads of `hipFree` and `hipHostFree`, which passed a wrong
  address when the lower bounds are not 1.
* Fixed the `source`/`dsource` forms of `hipMalloc`, `hipMallocManaged` and
  `hipHostMalloc`, which copied after a failed allocation and hid the failure.
* Fixed arguments passed the wrong way:
  * the device pointer arrays of `rocblas_?{tr,tp}mv_batched`;
  * `nev` of `rocsolver_{c,z}hegvdx`, and `alpha` and `tau` of
    `rocsolver_?larfg`/`?larf`;
  * `coloring` and `reordering` of the `csrcolor` array overloads;
  * the eight-byte integer overloads of the BLAS `Set`/`Get` `Vector`/`Matrix`
    routines on Windows.
* Fixed rocSPARSE's nullable `error` arguments, which are now `optional`.
* Fixed `c_funloc(kernel)` and similar constants requiring a text relocation in
  PIE executables.
* Fixed the `USE_CUDA_NAMES` bindings, whose enumerator values, entry points and
  structure layouts now match CUDA.
* Fixed the DEB package, which lacked the `find_package(hipfort)` config files,
  and `hipfort::hipblas`, which was skipped when ROCm was outside the default
  CMake prefixes.
* Fixed the compiler flags for NVHPC with `-DBUILD_NATIVE=ON` and for Intel in
  Release builds.

## hipfort 0.9.0 for ROCm 10.0.0

### Added

* Regenerated all Fortran bindings against the ROCm 10.0 API. This covers the HIP
  runtime and every math library, and exposes the functions, enumerators, and
  structures added since ROCm 7.14.0.
* Added `hipfort_rocrand_types`, a new module holding the rocRAND `uint4` and
  `rocrand_discrete_distribution_st` derived types.
* Added the `hipCpuDeviceId` and `hipInvalidDeviceId` device-id constants to
  `hipfort_enums`.
* Tutorial pages of complete, runnable Fortran programs for the HIP runtime, hipFFT,
  hipFFTW, hipSOLVER, rocSOLVER, hipSPARSE and rocSPARSE, a ROCTx page with its
  supported-API table, and documentation of the rocFFT callbacks.
* Experimental Fortran 2018 assumed-rank array interfaces, enabled with
  `-DHIPFORT_ASSUMED_RANK=ON`. Each array generic is then backed by a single
  `dimension(..)` overload accepting an actual of any rank;
  it is mutually exclusive with the classic per-rank interfaces, and only
  contiguous arrays may be passed.
* CMake option `HIPFORT_BUILD_NVPTX` (default `ON`) that controls whether the CUDA
  (nvptx) backend archive is built. `-DHIPFORT_BUILD_NVPTX=OFF` skips
  `libhipfort-nvptx` on ROCm-only systems, halving the build time.

### Changed

* hipfort no longer enables the C++ language. It is pure Fortran (C is enabled only
  because `hip-config.cmake` pulls in `FindThreads`), so a C++ compiler is no longer
  required to build it, and the bundled toolchain files no longer set
  `CMAKE_CXX_COMPILER`.
* Each per-backend archive now contains only the symbols its backend can resolve:
  `libhipfort-amdgcn.a` drops `hipfort_cuda_errors` and `libhipfort-nvptx.a`
  drops the AMD-only `roc*` API modules.

### Removed

* **Breaking.** `hipfort_rocsolver` no longer binds the eight rocSOLVER
  compatibility aliases: `rocsolver_create_handle`, `rocsolver_destroy_handle`,
  `rocsolver_set_stream`, `rocsolver_get_stream`, `rocsolver_set_vector`,
  `rocsolver_get_vector`, `rocsolver_set_matrix` and `rocsolver_get_matrix`.
  Each is a redirection to the rocBLAS routine of the same name, carries an
  upstream deprecation attribute, and lives in `rocsolver-aliases.h`, whose
  banner reads "THESE ALIASES ARE NOT MAINTAINED ANYMORE ... USE ROCBLAS TYPES
  AND FUNCTIONS DIRECTLY". Replace `rocsolver_` with `rocblas_` in the call: all
  eight targets are already bound in `hipfort_rocblas`, so nothing else changes.
  Note the aliases are still exported by `librocsolver.so`, so this is a
  source-level change only.

  Recorded after the fact. The binding disappeared in this release as a
  side effect of regenerating rocSOLVER, and went out with no entry here.

### Fixed

* Fixed several HIP derived types that had been emitted as opaque byte blobs
  now expose their named scalar fields (`resType`, `size`, `flags`, ...)
  alongside a correctly sized filler for the embedded C unions, so the
  layout stays exact.

## hipfort 0.8.0 for ROCm 7.14.0

### Added

* **Regenerated all Fortran bindings** against the ROCm 7.14.0 API. This covers the
  HIP runtime and every math library. It exposes the functions and enums added since
  the last release in rocBLAS, hipBLAS, rocSPARSE, hipSPARSE, rocSOLVER, hipSOLVER,
  rocFFT, hipFFT, rocRAND, hipRAND, and the HIP runtime, and carries the Doxygen
  documentation from the C headers onto the Fortran interfaces and derived-type fields.
* Added Fortran interfaces to the FFTW3-compatible hipFFTW library,
  in new `hipfort_hipfftw` modules, plus a `hipfort::hipfftw` CMake target.
* Added the `hiprandCheck` error-check helper for hipRAND status codes (`use hipfort_check`).
* Added example CMake toolchain files in `cmake/toolchains`.
  Select one with `-DCMAKE_TOOLCHAIN_FILE` to build hipfort with a different Fortran
  compiler or backend.
* Documented how to build hipfort applications with CMake, in the *Using hipFORT*
  how-to guide. It covers `find_package(hipfort)`, the exported `hipfort::*` targets,
  and the multiple-Fortran-toolchain install layout.
* Added a *rocFFT examples* documentation page that walks through complete Fortran
  programs for complex-to-complex, real, multi-dimensional, batched, and out-of-place
  transforms, scale factors, work buffers, HIP streams, plan introspection, the
  compiled-kernel cache, and the version query.

### Changed

* **Breaking: host scalar output arguments are now passed by reference.** Interfaces
  that write a single value into host memory through a pointer now take a plain
  `integer`/`real` scalar, instead of a `type(c_ptr), value`. This covers
  `hipDeviceGetAttribute`, `hipDeviceTotalMem`, `hipStreamGetDevice`, the
  `*_bufferSize`/`*_bufferSizeExt` queries, and the version and descriptor getters.
  Call them directly, for example `istat = hipDeviceGetAttribute(value, attr, dev)`,
  with no `C_LOC(value)`; existing code that passes `C_LOC(x)` must now pass `x`.
  Outputs that live on the device, such as rocSOLVER `info`, remain `type(c_ptr)`
  device pointers.
* hipfort now installs its libraries and Fortran module files into toolchain-specific
  subdirectories, `lib/fortran/<compiler>` and `include/fortran/<compiler>`, so several
  Fortran toolchains can coexist. This is controlled by the new
  `HIPFORT_MULTITOOLCHAIN_LAYOUT` CMake option (`ON` by default). The exported
  `hipfort::*` targets resolve the paths automatically.

### Removed

* Removed the deprecated `hipfc` compiler wrapper, the `Makefile.hipfort` include file,
  and the `mygpu`/`mymcpu`/`myarchgpu` GPU autodetection utilities. Build
  hipfort-based applications by invoking the Fortran and HIP compilers directly, and
  link against the exported `hipfort::*` CMake targets.
* Removed the `rocblas_hgemm_kernel_name`, `rocblas_sgemm_kernel_name`, and
  `rocblas_dgemm_kernel_name` interfaces. The corresponding rocBLAS API functions were
  removed in ROCm 7.1.0.
* Removed the unused legacy `lib/modules-amdgcn` modules (`hip_blas`, `rocblas_module`,
  `rocfft`, `rocsparse_module`, and related enum modules).

### Fixed

* `hipGetDeviceProperties` now binds the `hipGetDevicePropertiesR0600` symbol, which
  matches the ROCm 6.0+ `hipDeviceProp_t` layout. It previously bound the legacy
  symbol, whose older layout produced wrong device-property field values.
* Batched rocBLAS, hipBLAS, and rocSOLVER routines now pass their array of device
  pointers by value. The array holds device pointers and lives on the device, so it is
  passed directly, not by reference.
* `use hipfort` now re-exports the host-register helpers (`hipHostRegister`,
  `hipHostGetDevicePointer`, `hipHostUnregister`); they previously required an
  explicit `use hipfort_hiphostregister`.

## hipfort 0.7.2 for ROCm 7.13.0

### Added

* Regenerated all Fortran bindings against the ROCm 7.13 API.
* This release is a backport to ROCm 7.13. If possible, upgrade directly to
  ROCm 10.2 and the hipfort release for it instead, to limit the disruption.

## hipfort 0.7.1 for ROCm 7.1.0

### Added

* Support for building with CMake 4.0.

### Resolved issues

* Fixed a potential integer overflow issue in `hipMalloc` interfaces.

## hipfort 0.7.0 for ROCm 7.0.0

### Added

* Added documentation clarifying how hipfort is built for the NVIDIA
  platform. Thanks @fluidnumerics-joe!

### Changed

* Updated and reorganized documentation for clarity and consistency.

## hipfort 0.6.0 for ROCm 6.4.0

### Upcoming changes

* The hipfc compiler wrapper has been deprecated and will be removed
  in a future release. Users are encouraged to directly invoke their
  Fortran or HIP compilers as appropriate for each source file.

## hipfort 0.5.1 for ROCm 6.3.2

### Added

* Support for building with LLVM Flang

### Resolved issues

* Fixed the exported `hipfort::hipsparse` CMake target

## hipfort 0.5.0 for ROCm 6.3.0

### Added

* Added roctx to the hipfort interfaces

### Changed

* Updated the hipsolver bindings

## hipfort 0.4-0 for ROCm 6.0.1

### Resolved issues

- Included hipfort-config.cmake in the deb and rpm packages

## hipfort 0.4-0 for ROCm 6.0.0

### Additions

- Added an exported hipfort-config.cmake with the following targets:
  - `hipfort::hip`
  - `hipfort::rocblas`
  - `hipfort::hipblas`
  - `hipfort::rocfft`
  - `hipfort::hipfft`
  - `hipfort::rocsolver`
  - `hipfort::hipsolver`
  - `hipfort::rocrand`
  - `hipfort::hiprand`
  - `hipfort::rocsparse`
  - `hipfort::hipsparse`

## hipfort 0.4-0 for ROCm 5.7.0

### Additions

- Added `rocm_agent_enumerator` fallback for hipfc architecture autodetection

### Changes

- Updated documentation to use the Sphinx toolchain and publish to ReadTheDocs
- Updated `HIP_PLATFORM` from 'nvcc' to 'nvidia'

## hipfort 0.4-0 for ROCm 5.6.0

### Additions

- Added hipfc architecture autodetection for gx1101 devices

## hipfort 0.4-0 for ROCm 5.5.0

### Fixes

- Fixed hipfc architecture autodetection for gfx90a devices that were
  previously unrecognized
