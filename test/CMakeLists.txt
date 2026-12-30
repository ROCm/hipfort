###############################################################################
# Copyright (C) 2020-2026 Advanced Micro Devices, Inc. All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
# THE SOFTWARE.
#
###############################################################################

#
# File: test/CMakeLists.txt

# Each test is contained in its own subdirectory of this test directory.
# The tests are driven by CTest; build the test suite with -DBUILD_TESTING=ON
# and run it with `ctest`.

cmake_minimum_required(VERSION 3.19..4.0 FATAL_ERROR)
if ("${CMAKE_SOURCE_DIR}" STREQUAL "${CMAKE_CURRENT_SOURCE_DIR}")
  project(test-hipfort)
endif()

# cmake-based test infrastructure

if(BUILD_TESTING)
  # The Intel compilers (ifx/ifort) do not recognize the .f03/.f08 source
  # extensions and skip such files ("no action performed"). Force Fortran
  # compilation by inserting -Tf immediately before the source in the compile
  # rule (set_source_files_properties(LANGUAGE Fortran) alone is not enough).
  # hipfort sets CMAKE_Fortran_PREPROCESS, so with Ninja every source first goes
  # through a separate preprocessing rule, which needs the same -Tf: without it
  # no preprocessed file is written and no test builds.
  if(CMAKE_Fortran_COMPILER_ID MATCHES "Intel")
    string(REPLACE "<SOURCE>" "-Tf <SOURCE>"
           CMAKE_Fortran_COMPILE_OBJECT "${CMAKE_Fortran_COMPILE_OBJECT}")
    string(REPLACE "<SOURCE>" "-Tf <SOURCE>"
           CMAKE_Fortran_PREPROCESS_SOURCE "${CMAKE_Fortran_PREPROCESS_SOURCE}")
  endif()

  # Keep only the binding wrappers a test calls (the archives are built with one
  # section per procedure), so a test links even when another wrapper names a C
  # symbol the installed library does not export. Spelled -Wl, rather than
  # LINKER:, which CMake 3.27 passes to LLVMFlang as a bare --gc-sections.
  if(NOT APPLE AND NOT WIN32)
    add_link_options(-Wl,--gc-sections)
  endif()

  # clang appends <rocm>/include after /usr/include, so a distro HIP in
  # /usr/include/hip shadows the headers matching the compiler. CMake drops
  # ROCM_PATH/include from the target include directories since clang reports
  # it as implicit, hence a raw -isystem to put it first for the HIP sources.
  if(ROCM_PATH)
    add_compile_options("$<$<COMPILE_LANGUAGE:HIP>:SHELL:-isystem ${ROCM_PATH}/include>")
  endif()

  # Which backend the tests link: hipfort::hip carries the archive of the one
  # lib/ built the components for (nvptx when HIPFORT_BUILD_AMDGCN is OFF, even on
  # an AMD host). On the CUDA backend the symbol tests are compiled with
  # -DUSE_CUDA_NAMES and the ROCm-only tests below are skipped. Without the
  # in-tree target (test/ configured on its own), fall back to HIP_PLATFORM, as
  # lib/CMakeLists.txt does: CUDAToolkit alone is often found on an AMD box too.
  set(_hipfort_cuda_backend FALSE)
  if(TARGET hipfort-hip)
    get_target_property(_hipfort_hip_links hipfort-hip INTERFACE_LINK_LIBRARIES)
    if("hipfort-nvptx" IN_LIST _hipfort_hip_links)
      set(_hipfort_cuda_backend TRUE)
    endif()
  else()
    find_package(hip QUIET PATHS ${ROCM_PATH})
    find_package(CUDAToolkit QUIET)
    if(NOT HIP_PLATFORM STREQUAL "amd" AND CUDAToolkit_FOUND)
      set(_hipfort_cuda_backend TRUE)
    endif()
  endif()

  # Tests that only build on the ROCm backend. Under USE_CUDA_NAMES a routine
  # with no CUDA counterpart of the same signature is left out of the bindings
  # (see audit_cuda_mappings.jl in rocm-fortran), and so is the typed form of a
  # routine bound to the CUDA driver API; a test calling one cannot compile there.
  # Keyed <dir>/<lib>/<test>, since the f2003 and f2008 variants differ.
  set(HIPFORT_TESTS_ROCM_ONLY
    # hipSOLVER compat API (hipsolverX, no Dn): getrf, getrs, potrs, potrfBatched
    # and gesvd_bufferSize take a workspace cuSOLVER does not, the Rf getter
    # hipsolverRfGet_Algs has no cuSOLVER counterpart, and the gels, geqrf and
    # getrf/getrs/getri Batched routines are hipSOLVER's own.
    f2003/hipsolver/hipsolver_cgesvd
    f2003/hipsolver/hipsolver_cgetrf
    f2003/hipsolver/hipsolver_cpotrfbatched
    f2003/hipsolver/hipsolver_cpotrs
    f2003/hipsolver/hipsolver_dgetrf
    f2003/hipsolver/hipsolver_dpotrfbatched
    f2003/hipsolver/hipsolver_dpotrs
    f2003/hipsolver/hipsolver_rf_params
    f2003/hipsolver/hipsolver_sgesvd
    f2003/hipsolver/hipsolver_sgetrf
    f2003/hipsolver/hipsolver_spotrfbatched
    f2003/hipsolver/hipsolver_spotrs
    f2003/hipsolver/hipsolver_zgesvd
    f2003/hipsolver/hipsolver_zgetrf
    f2003/hipsolver/hipsolver_zpotrfbatched
    f2003/hipsolver/hipsolver_zpotrs
    f2003/hipsolver/hipsolver_dgelsbatched
    f2003/hipsolver/hipsolver_dgeqrfbatched
    f2003/hipsolver/hipsolver_dgetrfbatched
    f2003/hipsolver/hipsolver_getrf_batched_variants
    f2003/hipsolver/hipsolver_geqrf_gels_batched_variants
    f2003/hipsolver/hipsolver_potrs_batched_variants
    # The compat {SS,DD,CC,ZZ}gesv/gels size queries take no workspace argument;
    # the batched Rf API is not implemented on ROCm (the test expects NOT_SUPPORTED);
    # hipsolverSp{S,C}csrlsvqr take a double tolerance where cuSOLVER takes a float.
    f2003/hipsolver/hipsolver_gesv_gels_variants
    f2003/hipsolver/hipsolver_rf_batch_test
    f2003/hipsolver/hipsolver_sp_csrlsvqr_sc_test
    f2008/hipsolver/hipsolver_cgesvd
    f2008/hipsolver/hipsolver_cgetrf
    f2008/hipsolver/hipsolver_cpotrfbatched
    f2008/hipsolver/hipsolver_cpotrs
    f2008/hipsolver/hipsolver_dgesvd
    f2008/hipsolver/hipsolver_dgetrf
    f2008/hipsolver/hipsolver_dgetrfbatched_work
    f2008/hipsolver/hipsolver_dgetrs
    f2008/hipsolver/hipsolver_dpotrfbatched
    f2008/hipsolver/hipsolver_dpotrs
    f2008/hipsolver/hipsolver_rf_params
    f2008/hipsolver/hipsolver_sgesvd
    f2008/hipsolver/hipsolver_sgetrf
    f2008/hipsolver/hipsolver_spotrfbatched
    f2008/hipsolver/hipsolver_spotrs
    f2008/hipsolver/hipsolver_zgesvd
    f2008/hipsolver/hipsolver_zgetrf
    f2008/hipsolver/hipsolver_zpotrfbatched
    f2008/hipsolver/hipsolver_zpotrs
    # hipSPARSE routines cuSPARSE 12 removed: csrsv2, csrgemm, gthr, sctr,
    # csr2csc; and hipsparseGetGitRevision, which is hipSPARSE's own.
    f2003/hipsparse/hipsparse_ccsr2csc
    f2003/hipsparse/hipsparse_ccsrgemm
    f2003/hipsparse/hipsparse_ccsrsv2
    f2003/hipsparse/hipsparse_ccsrsv2_devptr
    f2003/hipsparse/hipsparse_cgthr
    f2003/hipsparse/hipsparse_csctr
    f2003/hipsparse/hipsparse_dcsr2csc
    f2003/hipsparse/hipsparse_dcsrgemm
    f2003/hipsparse/hipsparse_dcsrsv2
    f2003/hipsparse/hipsparse_dcsrsv2_devptr
    f2003/hipsparse/hipsparse_dgthr
    f2003/hipsparse/hipsparse_dsctr
    f2003/hipsparse/hipsparse_scsrgemm
    f2003/hipsparse/hipsparse_scsrsv2
    f2003/hipsparse/hipsparse_scsrsv2_devptr
    f2003/hipsparse/hipsparse_sgthr
    f2003/hipsparse/hipsparse_ssctr
    f2003/hipsparse/hipsparse_version
    f2003/hipsparse/hipsparse_zcsr2csc
    f2003/hipsparse/hipsparse_zcsrgemm
    f2003/hipsparse/hipsparse_zcsrsv2
    f2003/hipsparse/hipsparse_zcsrsv2_devptr
    f2003/hipsparse/hipsparse_zcsrsv2_typed
    f2003/hipsparse/hipsparse_zgthr
    f2003/hipsparse/hipsparse_zsctr
    f2008/hipsparse/hipsparse_ccsr2csc
    f2008/hipsparse/hipsparse_ccsrgemm
    f2008/hipsparse/hipsparse_ccsrsv2
    f2008/hipsparse/hipsparse_cgthr
    f2008/hipsparse/hipsparse_csctr
    f2008/hipsparse/hipsparse_dcsr2csc
    f2008/hipsparse/hipsparse_dcsrgemm
    f2008/hipsparse/hipsparse_dcsrsv2
    f2008/hipsparse/hipsparse_dgthr
    f2008/hipsparse/hipsparse_dsctr
    f2008/hipsparse/hipsparse_scsr2csc
    f2008/hipsparse/hipsparse_scsrgemm
    f2008/hipsparse/hipsparse_scsrsv2
    f2008/hipsparse/hipsparse_sgthr
    f2008/hipsparse/hipsparse_ssctr
    f2008/hipsparse/hipsparse_version
    f2008/hipsparse/hipsparse_zcsr2csc
    f2008/hipsparse/hipsparse_zcsrgemm
    f2008/hipsparse/hipsparse_zcsrsv2
    f2008/hipsparse/hipsparse_zgthr
    f2008/hipsparse/hipsparse_zsctr
    # hipFFT Xt tests: not validated on the CUDA backend.
    f2003/hipfftxt/hipfftxt_descriptor_z
    f2003/hipfftxt/hipfftxt_makeplanmany_c
    # hipBLAS routines cuBLAS lacks: rotStridedBatched with c and s per the pointer
    # mode, a non-batched geqrf, getrfStridedBatched; and hipSPARSE size queries
    # without a cuSPARSE 12 twin (csrsm2, prune).
    f2008/hipblas/srot_strided_batched_cs
    f2008/hipblas/sgeqrf_info_host
    f2008/hipblas/sgetrf_strided_batched_info
    # hipBLAS *_variants / *_test: batched and _64 forms (no cuBLAS binding under
    # USE_CUDA_NAMES), rocBLAS-only Ex routines and handle state
    f2003/hipblas/csrot_variants
    f2003/hipblas/csscal_variants
    f2003/hipblas/dotcex_variants
    f2003/hipblas/dotex_variants
    f2003/hipblas/geru_variants
    f2003/hipblas/get_aux_test
    f2003/hipblas/getri_variants
    f2003/hipblas/getrs_variants
    f2003/hipblas/hbmv_variants
    f2003/hipblas/hemm_variants
    f2003/hipblas/hemv_variants
    f2003/hipblas/her2_variants
    f2003/hipblas/her2k_variants
    f2003/hipblas/her_variants
    f2003/hipblas/herk_variants
    f2003/hipblas/herkx_variants
    f2003/hipblas/herkex_test
    f2003/hipblas/hpmv_variants
    f2003/hipblas/hpr2_variants
    f2003/hipblas/hpr_variants
    f2003/hipblas/iamin_variants
    f2003/hipblas/nrm2ex_variants
    f2003/hipblas/rotex_variants
    f2003/hipblas/rotg_variants
    f2003/hipblas/rotm_variants
    f2003/hipblas/rotmg_variants
    f2003/hipblas/sbmv_variants
    f2003/hipblas/spmv_variants
    f2003/hipblas/spr2_variants
    f2003/hipblas/spr_variants
    f2003/hipblas/symv_variants
    f2003/hipblas/syr2_variants
    f2003/hipblas/syr2k_variants
    f2003/hipblas/syr_variants
    f2003/hipblas/syrkex_test
    f2003/hipblas/syrkx_variants
    f2003/hipblas/tbmv_variants
    f2003/hipblas/tbsv_variants
    f2003/hipblas/tpmv_variants
    f2003/hipblas/trmv_variants
    f2003/hipblas/trsmex_variants
    f2003/hipblas/trtri_variants
    # hipBLAS variant tests: batched, strided batched, half, bfloat16, Ex, grouped and
    # handle-state routines are hipBLAS-only (left out under USE_CUDA_NAMES).
    f2003/hipblas/asum_variants
    f2003/hipblas/nrm2_variants
    f2003/hipblas/iamax_variants
    f2003/hipblas/axpy_variants
    f2003/hipblas/copy_variants
    f2003/hipblas/dot_variants
    f2003/hipblas/scal_variants
    f2003/hipblas/swap_variants
    f2003/hipblas/rot_variants
    f2003/hipblas/gemv_variants
    f2003/hipblas/ger_variants
    f2003/hipblas/gbmv_variants
    f2003/hipblas/trsv_variants
    f2003/hipblas/tpsv_variants
    f2003/hipblas/gemm_variants
    f2003/hipblas/gemm_ex_variants
    f2003/hipblas/geam_variants
    f2003/hipblas/dgmm_variants
    f2003/hipblas/symm_variants
    f2003/hipblas/syrk_variants
    f2003/hipblas/trmm_variants
    f2003/hipblas/trsm_variants
    f2003/hipblas/getrf_variants
    f2003/hipblas/geqrf_variants
    f2003/hipblas/gels_variants
    f2003/hipblas/axpy_ex_test
    f2003/hipblas/scal_ex_test
    f2003/hipblas/gemm_grouped_test
    f2003/hipblas/hipblas_set_test
    f2008/hipsparse/hipsparse_size_query_scalars
    # hipSPARSE HybMat, Csrgemm2Info and CooAoS have no CUDA binding, SpGEAM needs CUDA 13.3.
    f2003/hipsparse/hipsparse_rocm_only_create_destroy
    f2003/hipsparse/hipsparse_spgemm_spgeam_descr
    # hipSPARSE routines the CUDA bindings leave out (legacy level 1/2/3, dense, HYB,
    # csrsm2, csrgeam, csrgemm2, prune, size_t buffer sizes, copyMatDescr, CooAoS,
    # SpSM_solve_ex) or that need CUDA 13.3 (SpGEAM).
    f2003/hipsparse/hipsparse_level1_variants
    f2003/hipsparse/hipsparse_descr_rocm_only_test
    f2003/hipsparse/hipsparse_dense_conversion_variants
    f2003/hipsparse/hipsparse_csrmv_csrmm_variants
    f2003/hipsparse/hipsparse_hyb_variants
    f2003/hipsparse/hipsparse_csrsm2_bufferext_variants
    f2003/hipsparse/hipsparse_csrgeam_csrgemm2_variants
    f2003/hipsparse/hipsparse_gebsr_rocm_only_variants
    f2003/hipsparse/hipsparse_prune_variants
    f2003/hipsparse/hipsparse_generic_rocm_only_test
    # hipfftExtPlanScaleFactor, the hipRAND half/char/short generators: no CUDA counterpart.
    f2003/hipfft/hipfft_many64_variants
    f2003/hiprand/hiprand_generate_variants
    f2003/hipfftxt/hipfftxt_callback_variants   # cuFFT callbacks need static linking
    # HIP runtime
    f2003/hip/device_management              # hipDeviceTotalMem typed form (driver API: c_ptr form only)
    f2003/hip/device_properties              # hipDeviceProp_t%clockRate (gone from CUDA 13)
    f2003/hip/event_timing                   # hipMemcpyWithStream
    f2003/hip/graph_empty_node               # hipGraphAddDependencies (CUDA 13 adds edgeData)
    f2003/hip/graph_nodes                    # hipGraphAddDependencies (CUDA 13 adds edgeData)
    f2003/hip/mem_advise                     # hipMemAdvise, hipMemPrefetchAsync (CUDA 13 takes a location)
    f2003/hip/memcpy_async                   # hipMemcpyWithStream
    f2003/hip/pointer_attributes             # hipPointerAttribute_t%isManaged
    f2003/hip/stream_capture_info            # hipStreamGetCaptureInfo (CUDA 13 takes 6 arguments)
    f2003/hip/stream_capture_info_spt_opt    # hipStreamGetCaptureInfo_v2_spt: driver API only (cuStreamGetCaptureInfo_v2_ptsz)
    f2003/hip/virtual_memory                 # typed hipMemGetAllocationGranularity (driver API)
    f2003/hip/array_texture_surface          # hipArray*, hipTexObject*, hipMipmappedArray*: driver API
    f2003/hip/context_stream_ext             # hipCtxCreate, hipExtStreamCreateWithCUMask, hipGetStreamDeviceId: ROCm only
    f2003/hip/drv_error_strings              # hipDrvGetErrorName, hipDrvGetErrorString: ROCm only
    f2003/hip/ext_logging                    # hipExtEnableLogging and friends: ROCm only
    f2003/hip/hip_device_variants                # hipCtx*, hipApiName, hipExtGetLastError: ROCm only
    f2003/hip/hip_memcpy_variants                # hipMemcpyParam2D*, hipDrvMemcpy2DUnaligned, hipDrvMemcpy3D*: ROCm only
    f2003/hip/hip_host_memory_variants           # hipExtMallocWithFlags, hipMemPtrGetInfo, hipDrvPointerGetAttributes: ROCm only
    f2003/hip/hip_stream_value_variants          # hipExtMallocWithFlags: ROCm only
    f2003/hip/hip_stream_capture_deps_variants   # hipStreamUpdateCaptureDependencies (CUDA 13 adds edgeData)
    f2003/hip/hip_graph_node_variants            # hipGraphGetEdges & co (CUDA 13 adds edgeData), hipDrvGraph*
    f2003/hip/hip_array_variants                 # hipArray*, hipMipmappedArray*: driver API
    f2003/hip/hip_texture_query_variants         # hipTexObject*, hipResourceDesc: driver API
    f2003/hip/hip_execution_ctx_variants         # hipExecutionCtx*, hipDevSmResourceSplit*: ROCm only
    f2003/hip/hip_batch_memop_variants           # hipExtMallocWithFlags: ROCm only
    f2003/hip/hip_memcpy_batch_variants          # hipDrvGraph*MemcpyNode*, hipExtStreamGetCUMask: ROCm only
    f2003/hip/hip_prefetch_batch_variants        # hipMem*BatchAsync with HIP locations: ROCm only
    f2003/hip/hip_vmm_query_variants             # typed hipMemGetAllocationGranularity (driver API)
    f2003/hip/hip_entry_point_variants           # hipGetProcAddress, hipInitDevice: ROCm only
    f2008/hip/mem_advise                     # hipMemAdvise, hipMemPrefetchAsync (CUDA 13 takes a location)
    f2008/hip/pointer_attributes             # hipPointerAttribute_t%isManaged
  )

  # Run the suite in both HSA_XNACK modes. CI enables it on the MI300A nodes.
  option(HIPFORT_XNACK_MATRIX "Also run every test with HSA_XNACK=1" OFF)

  # The GPU architecture of the tests that build GPU code: the HIP kernels of
  # vecadd, occupancy, cooperative_launch, roctx and the module_kernel code
  # object, and the OpenMP offload tests. An explicit HIPFORT_OFFLOAD_ARCH or
  # CMAKE_HIP_ARCHITECTURES wins, and otherwise the first GPU that
  # rocm_agent_enumerator reports. It stays a bare gfxNNN: the :xnack suffix
  # that --offload-arch=native and `rocm_agent_enumerator -name` append pins a
  # code object to one XNACK mode, and the tests run in both. With no GPU and
  # no architecture given, as on a login node, these tests are skipped: built
  # for the compiler's default architecture, they would fail on the GPU they
  # later run on.
  # Detection runs again while the value is empty: an empty result is not cached,
  # so a build directory configured once without a GPU picks the GPU up later.
  if(NOT HIPFORT_OFFLOAD_ARCH)
    set(_hipfort_arch "")
    if(CMAKE_HIP_ARCHITECTURES)
      list(GET CMAKE_HIP_ARCHITECTURES 0 _hipfort_arch)
    else()
      find_program(HIPFORT_AGENT_ENUMERATOR rocm_agent_enumerator
                   HINTS ${ROCM_PATH}/bin /opt/rocm/bin)
      if(HIPFORT_AGENT_ENUMERATOR)
        execute_process(COMMAND ${HIPFORT_AGENT_ENUMERATOR}
                        OUTPUT_VARIABLE _hipfort_agents
                        OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET)
        string(REGEX MATCHALL "gfx[0-9a-z]+" _hipfort_gpus "${_hipfort_agents}")
        list(REMOVE_ITEM _hipfort_gpus "gfx000")   # the CPU agent
        if(_hipfort_gpus)
          list(GET _hipfort_gpus 0 _hipfort_arch)
        endif()
      endif()
    endif()
    # A feature suffix (gfx942:xnack+, gfx90a:sramecc-:xnack-) is dropped.
    string(REGEX REPLACE ":.*$" "" _hipfort_arch "${_hipfort_arch}")
    if(_hipfort_arch)
      set(HIPFORT_OFFLOAD_ARCH "${_hipfort_arch}" CACHE STRING
        "XNACK-agnostic AMD GPU architecture of the tests that build GPU code" FORCE)
    else()
      unset(HIPFORT_OFFLOAD_ARCH CACHE)
      set(HIPFORT_OFFLOAD_ARCH "")
    endif()
  endif()
  # An explicit value keeps its cache entry, but the tests use it without suffix.
  string(REGEX REPLACE ":.*$" "" HIPFORT_OFFLOAD_ARCH "${HIPFORT_OFFLOAD_ARCH}")
  if(HIPFORT_OFFLOAD_ARCH AND NOT CMAKE_HIP_ARCHITECTURES)
    set(CMAKE_HIP_ARCHITECTURES "${HIPFORT_OFFLOAD_ARCH}")
  endif()
  if(NOT HIPFORT_OFFLOAD_ARCH)
    message(STATUS "No GPU found and no HIPFORT_OFFLOAD_ARCH or CMAKE_HIP_ARCHITECTURES "
                   "given: skipping the tests that build GPU code")
  endif()

  function(hipfort_add_test lib func dir)
    # The f2008 tests exercise the per-rank array overloads and
    # the f2018 tests the assumed-rank overloads; skip each when its interface
    # level is disabled so a plain C-binding build still tests cleanly.
    if(dir STREQUAL "f2008" AND NOT HIPFORT_USE_FPOINTER_INTERFACES)
      return()
    endif()
    if(dir STREQUAL "f2018" AND NOT HIPFORT_ASSUMED_RANK)
      return()
    endif()
    if(_hipfort_cuda_backend AND "${dir}/${lib}/${func}" IN_LIST HIPFORT_TESTS_ROCM_ONLY)
      return()
    endif()
    if(dir STREQUAL "f2008")
      set(ext "f08")
    elseif(dir STREQUAL "f2018")
      # F2018 sources use .f90; .f18 would require compiler-dependent flags.
      set(ext "f90")
    else()
      set(ext "f03")
    endif()
    # Build absolute source path and fail early if checkout is incomplete.
    set(src "${CMAKE_CURRENT_SOURCE_DIR}/${dir}/${lib}/${func}.${ext}")
    if(NOT EXISTS "${src}")
      message(FATAL_ERROR "Missing test source: ${src}")
    endif()

    # Force language detection for .f03/.f08 in toolchains where CMake misses it.
    set_source_files_properties("${src}" PROPERTIES LANGUAGE Fortran)
    add_executable(hipfort_test_${dir}_${lib}_${func} "${src}")
    set_target_properties(hipfort_test_${dir}_${lib}_${func}
      PROPERTIES LINKER_LANGUAGE Fortran)
    target_link_libraries(hipfort_test_${dir}_${lib}_${func} PRIVATE hipfort::${lib} hipfort::hip)

    # the tests call EXIT, which is a GNU extension in gfortran
    target_compile_options(hipfort_test_${dir}_${lib}_${func} PRIVATE $<$<COMPILE_LANG_AND_ID:Fortran,GNU>:-std=gnu>)
    
    add_test(
      NAME hipfort_test_${dir}_${lib}_${func}
      COMMAND hipfort_test_${dir}_${lib}_${func}
    )
    if(HIPFORT_XNACK_MATRIX)
      set_tests_properties(hipfort_test_${dir}_${lib}_${func}
        PROPERTIES ENVIRONMENT "HSA_XNACK=0")
      add_test(
        NAME hipfort_test_${dir}_${lib}_${func}_xnack
        COMMAND hipfort_test_${dir}_${lib}_${func}
      )
      set_tests_properties(hipfort_test_${dir}_${lib}_${func}_xnack
        PROPERTIES ENVIRONMENT "HSA_XNACK=1")
    endif()
  endfunction()

  # Extended, exhaustive per-library "symbol" tests (test_<lib>.F03),
  # auto-generated by the rocm-fortran generator
  # (src/tools/gen_symbol_tests.jl, run with LAYOUT=hipfort). Each references
  # *every* bind(c) routine of a library through its generic name, guarded
  # so nothing executes: the point is purely to prove each interface compiles
  # and each C symbol links. Because they reference every symbol, enabling them
  # turns an undefined-symbol (missing in the installed ROCm) into a build error
  # -- handy to audit a specific ROCm version, but off by default so a
  # partial/older ROCm does not break the normal test build. Reuses the
  # HIPFORT_EXTENDED_TESTS option declared in the top-level CMakeLists.txt:
  # like the undefined-symbol shared-link test it gates, this needs a recent,
  # complete ROCm/CUDA install to be certain it passes.
  #
  # The sources are preprocessed .F03: routines with no CUDA counterpart are
  # wrapped in #ifndef USE_CUDA_NAMES, so the same file also builds on the NVIDIA
  # backend, where the interfaces bind to cu* symbols. On that backend the test
  # must be compiled with -DUSE_CUDA_NAMES to match the nvptx library it links.
  #
  # The backend comes from _hipfort_cuda_backend, set above. The symbol tests
  # build whenever HIPFORT_EXTENDED_TESTS is on and the backend's runtime
  # libraries are found (the per-test if(TARGET hipfort::<lib>) guards handle
  # that); the backend only decides the symbol naming.
  function(hipfort_add_symbol_test lib)
    if(NOT HIPFORT_EXTENDED_TESTS)
      return()
    endif()
    set(src "${CMAKE_CURRENT_SOURCE_DIR}/f2003/${lib}/test_${lib}.F03")
    if(NOT EXISTS "${src}")
      message(FATAL_ERROR "Missing symbol test source: ${src}")
    endif()
    set(tgt hipfort_test_f2003_${lib}_test_${lib})
    set_source_files_properties("${src}" PROPERTIES
      LANGUAGE Fortran Fortran_PREPROCESS ON)
    add_executable(${tgt} "${src}")
    set_target_properties(${tgt} PROPERTIES LINKER_LANGUAGE Fortran)
    target_link_libraries(${tgt} PRIVATE hipfort::${lib} hipfort::hip)
    if(_hipfort_cuda_backend)
      target_compile_definitions(${tgt} PRIVATE USE_CUDA_NAMES)
      # The HIP runtime maps ~50 routines to the CUDA *driver* API (cu*), which
      # live in libcuda, not libcudart (hipfort::hip -> CUDA::cudart). Link the
      # driver stub so the exhaustive runtime symbol test resolves them.
      if(lib STREQUAL "hip" AND TARGET CUDA::cuda_driver)
        target_link_libraries(${tgt} PRIVATE CUDA::cuda_driver)
      endif()
    endif()
    add_test(NAME ${tgt} COMMAND ${tgt})
  endfunction()

  if(TARGET hipfort::hipblas)
    hipfort_add_symbol_test(hipblas)
    hipfort_add_test(hipblas cgemm f2003)
    hipfort_add_test(hipblas dgemm f2003)
    hipfort_add_test(hipblas sgemm f2003)
    hipfort_add_test(hipblas sgemm_typed f2003)
    hipfort_add_test(hipblas zgemm f2003)
    hipfort_add_test(hipblas sgemm_batched f2003)
    hipfort_add_test(hipblas dgemm_batched f2003)
    hipfort_add_test(hipblas cgemm_batched f2003)
    hipfort_add_test(hipblas zgemm_batched f2003)
    hipfort_add_test(hipblas sgemm_strided_batched f2003)
    hipfort_add_test(hipblas dgemm_strided_batched f2003)
    hipfort_add_test(hipblas cgemm_strided_batched f2003)
    hipfort_add_test(hipblas zgemm_strided_batched f2003)
    hipfort_add_test(hipblas dger f2003)
    hipfort_add_test(hipblas dscal f2003)
    hipfort_add_test(hipblas saxpy f2003)
    hipfort_add_test(hipblas daxpy f2003)
    hipfort_add_test(hipblas caxpy f2003)
    hipfort_add_test(hipblas zaxpy f2003)
    hipfort_add_test(hipblas zaxpy_typed f2003)
    hipfort_add_test(hipblas scopy f2003)
    hipfort_add_test(hipblas sgemv f2003)
    hipfort_add_test(hipblas dgemv f2003)
    hipfort_add_test(hipblas cgemv f2003)
    hipfort_add_test(hipblas zgemv f2003)
    hipfort_add_test(hipblas strsv f2003)
    hipfort_add_test(hipblas dtrsv f2003)
    hipfort_add_test(hipblas ctrsv f2003)
    hipfort_add_test(hipblas ztrsv f2003)
    hipfort_add_test(hipblas strsm f2003)
    hipfort_add_test(hipblas dtrsm f2003)
    hipfort_add_test(hipblas ctrsm f2003)
    hipfort_add_test(hipblas ztrsm f2003)
    hipfort_add_test(hipblas snrm2 f2003)
    hipfort_add_test(hipblas snrm2_typed f2003)
    hipfort_add_test(hipblas dnrm2 f2003)
    hipfort_add_test(hipblas scnrm2 f2003)
    hipfort_add_test(hipblas dznrm2 f2003)
    hipfort_add_test(hipblas sasum f2003)
    hipfort_add_test(hipblas dasum f2003)
    hipfort_add_test(hipblas scasum f2003)
    hipfort_add_test(hipblas dzasum f2003)
    hipfort_add_test(hipblas isamax f2003)
    hipfort_add_test(hipblas idamax f2003)
    hipfort_add_test(hipblas icamax f2003)
    hipfort_add_test(hipblas izamax f2003)
    hipfort_add_test(hipblas ssyrk f2003)
    hipfort_add_test(hipblas ssymm f2003)
    hipfort_add_test(hipblas strmm f2003)
    hipfort_add_test(hipblas sgeam f2003)
    hipfort_add_test(hipblas dsyrk f2003)
    hipfort_add_test(hipblas dsymm f2003)
    hipfort_add_test(hipblas dtrmm f2003)
    hipfort_add_test(hipblas dgeam f2003)
    hipfort_add_test(hipblas csyrk f2003)
    hipfort_add_test(hipblas csymm f2003)
    hipfort_add_test(hipblas ctrmm f2003)
    hipfort_add_test(hipblas cgeam f2003)
    hipfort_add_test(hipblas zsyrk f2003)
    hipfort_add_test(hipblas zsymm f2003)
    hipfort_add_test(hipblas ztrmm f2003)
    hipfort_add_test(hipblas zgeam f2003)
    hipfort_add_test(hipblas gemmex f2003)
    hipfort_add_test(hipblas snrm2 f2008)
    hipfort_add_test(hipblas dnrm2 f2008)
    hipfort_add_test(hipblas scnrm2 f2008)
    hipfort_add_test(hipblas dznrm2 f2008)
    hipfort_add_test(hipblas sasum f2008)
    hipfort_add_test(hipblas dasum f2008)
    hipfort_add_test(hipblas scasum f2008)
    hipfort_add_test(hipblas dzasum f2008)
    hipfort_add_test(hipblas isamax f2008)
    hipfort_add_test(hipblas idamax f2008)
    hipfort_add_test(hipblas icamax f2008)
    hipfort_add_test(hipblas izamax f2008)
    hipfort_add_test(hipblas ssyrk f2008)
    hipfort_add_test(hipblas ssymm f2008)
    hipfort_add_test(hipblas strmm f2008)
    hipfort_add_test(hipblas sgeam f2008)
    hipfort_add_test(hipblas dsyrk f2008)
    hipfort_add_test(hipblas dsymm f2008)
    hipfort_add_test(hipblas dtrmm f2008)
    hipfort_add_test(hipblas dgeam f2008)
    hipfort_add_test(hipblas csyrk f2008)
    hipfort_add_test(hipblas csymm f2008)
    hipfort_add_test(hipblas ctrmm f2008)
    hipfort_add_test(hipblas cgeam f2008)
    hipfort_add_test(hipblas zsyrk f2008)
    hipfort_add_test(hipblas zsymm f2008)
    hipfort_add_test(hipblas ztrmm f2008)
    hipfort_add_test(hipblas zgeam f2008)
    hipfort_add_test(hipblas gemmex f2008)
    hipfort_add_test(hipblas sdot  f2003)
    hipfort_add_test(hipblas ddot  f2003)
    hipfort_add_test(hipblas cdotu f2003)
    hipfort_add_test(hipblas cdotc f2003)
    hipfort_add_test(hipblas zdotu f2003)
    hipfort_add_test(hipblas zdotc f2003)
    hipfort_add_test(hipblas sger f2003)
    hipfort_add_test(hipblas sswap f2003)

    hipfort_add_test(hipblas cgemm f2008)
    hipfort_add_test(hipblas dgemm f2008)
    hipfort_add_test(hipblas sgemm f2008)
    hipfort_add_test(hipblas zgemm f2008)
    hipfort_add_test(hipblas sgemm_batched f2008)
    hipfort_add_test(hipblas dgemm_batched f2008)
    hipfort_add_test(hipblas cgemm_batched f2008)
    hipfort_add_test(hipblas zgemm_batched f2008)
    hipfort_add_test(hipblas sgemm_strided_batched f2008)
    hipfort_add_test(hipblas dgemm_strided_batched f2008)
    hipfort_add_test(hipblas cgemm_strided_batched f2008)
    hipfort_add_test(hipblas zgemm_strided_batched f2008)
    hipfort_add_test(hipblas dger f2008)
    hipfort_add_test(hipblas dscal f2008)
    hipfort_add_test(hipblas saxpy f2008)
    hipfort_add_test(hipblas daxpy f2008)
    hipfort_add_test(hipblas caxpy f2008)
    hipfort_add_test(hipblas zaxpy f2008)
    hipfort_add_test(hipblas scopy f2008)
    hipfort_add_test(hipblas sgemv f2008)
    hipfort_add_test(hipblas dgemv f2008)
    hipfort_add_test(hipblas cgemv f2008)
    hipfort_add_test(hipblas zgemv f2008)
    hipfort_add_test(hipblas strsv f2008)
    hipfort_add_test(hipblas dtrsv f2008)
    hipfort_add_test(hipblas ctrsv f2008)
    hipfort_add_test(hipblas ztrsv f2008)
    hipfort_add_test(hipblas strsm f2008)
    hipfort_add_test(hipblas dtrsm f2008)
    hipfort_add_test(hipblas ctrsm f2008)
    hipfort_add_test(hipblas ztrsm f2008)
    hipfort_add_test(hipblas sdot  f2008)
    hipfort_add_test(hipblas ddot  f2008)
    hipfort_add_test(hipblas cdotu f2008)
    hipfort_add_test(hipblas cdotc f2008)
    hipfort_add_test(hipblas zdotu f2008)
    hipfort_add_test(hipblas zdotc f2008)
    hipfort_add_test(hipblas sger f2008)
    hipfort_add_test(hipblas sswap f2008)
    hipfort_add_test(hipblas stpsv f2008)

    # Device pointer mode variants: the same math, but alpha/beta live in
    # device memory and the handle is switched to HIPBLAS_POINTER_MODE_DEVICE.
    # The expected result is still computed from the host scalars, so a library
    # that read them from host memory produces a wrong answer rather than
    # passing. f2003 only: the f2008 array wrappers take a host scalar and
    # c_loc() it themselves, so a device scalar is unreachable through them.
    # test/check_devptr_tests.sh audits the structure of every one of these.
    hipfort_add_test(hipblas caxpy_devptr f2003)
    hipfort_add_test(hipblas cgeam_devptr f2003)
    hipfort_add_test(hipblas cgemm_batched_devptr f2003)
    hipfort_add_test(hipblas cgemm_devptr f2003)
    hipfort_add_test(hipblas cgemm_strided_batched_devptr f2003)
    hipfort_add_test(hipblas cgemv_devptr f2003)
    hipfort_add_test(hipblas csymm_devptr f2003)
    hipfort_add_test(hipblas csyrk_devptr f2003)
    hipfort_add_test(hipblas ctrmm_devptr f2003)
    hipfort_add_test(hipblas ctrsm_devptr f2003)
    hipfort_add_test(hipblas daxpy_devptr f2003)
    hipfort_add_test(hipblas dgeam_devptr f2003)
    hipfort_add_test(hipblas dgemm_batched_devptr f2003)
    hipfort_add_test(hipblas dgemm_devptr f2003)
    hipfort_add_test(hipblas dgemm_strided_batched_devptr f2003)
    hipfort_add_test(hipblas dgemv_devptr f2003)
    hipfort_add_test(hipblas dger_devptr f2003)
    hipfort_add_test(hipblas dscal_devptr f2003)
    hipfort_add_test(hipblas dsymm_devptr f2003)
    hipfort_add_test(hipblas dsyrk_devptr f2003)
    hipfort_add_test(hipblas dtrmm_devptr f2003)
    hipfort_add_test(hipblas dtrsm_devptr f2003)
    hipfort_add_test(hipblas gemmex_devptr f2003)
    hipfort_add_test(hipblas saxpy_devptr f2003)
    hipfort_add_test(hipblas sgeam_devptr f2003)
    hipfort_add_test(hipblas sgemm_batched_devptr f2003)
    hipfort_add_test(hipblas sgemm_devptr f2003)
    hipfort_add_test(hipblas sgemm_strided_batched_devptr f2003)
    hipfort_add_test(hipblas sgemv_devptr f2003)
    hipfort_add_test(hipblas sger_devptr f2003)
    hipfort_add_test(hipblas ssymm_devptr f2003)
    hipfort_add_test(hipblas ssyrk_devptr f2003)
    hipfort_add_test(hipblas strmm_devptr f2003)
    hipfort_add_test(hipblas strsm_devptr f2003)
    hipfort_add_test(hipblas zaxpy_devptr f2003)
    hipfort_add_test(hipblas zgeam_devptr f2003)
    hipfort_add_test(hipblas zgemm_batched_devptr f2003)
    hipfort_add_test(hipblas zgemm_devptr f2003)
    hipfort_add_test(hipblas zgemm_strided_batched_devptr f2003)
    hipfort_add_test(hipblas zgemv_devptr f2003)
    hipfort_add_test(hipblas zsymm_devptr f2003)
    hipfort_add_test(hipblas zsyrk_devptr f2003)
    hipfort_add_test(hipblas ztrmm_devptr f2003)
    hipfort_add_test(hipblas ztrsm_devptr f2003)
    # Library/handle query routines: the version number and the handle state
    # (pointer mode, atomics mode, stream) read back through the getters.
    hipfort_add_test(hipblas hipblas_version f2003)
    hipfort_add_test(hipblas hipblas_version f2008)
    hipfort_add_test(hipblas hipblas_pointer_mode f2003)
    hipfort_add_test(hipblas hipblas_pointer_mode f2008)
    hipfort_add_test(hipblas hipblas_handle_state f2003)
    hipfort_add_test(hipblas hipblas_handle_state f2008)
    # Every precision of a family in its plain, _64, batched, batched_64, strided_batched
    # and strided_batched_64 forms, plus the Ex, grouped and data/handle helper routines.
    hipfort_add_test(hipblas asum_variants f2003)
    hipfort_add_test(hipblas nrm2_variants f2003)
    hipfort_add_test(hipblas iamax_variants f2003)
    hipfort_add_test(hipblas axpy_variants f2003)
    hipfort_add_test(hipblas copy_variants f2003)
    hipfort_add_test(hipblas dot_variants f2003)
    hipfort_add_test(hipblas scal_variants f2003)
    hipfort_add_test(hipblas swap_variants f2003)
    hipfort_add_test(hipblas rot_variants f2003)
    hipfort_add_test(hipblas gemv_variants f2003)
    hipfort_add_test(hipblas ger_variants f2003)
    hipfort_add_test(hipblas gbmv_variants f2003)
    hipfort_add_test(hipblas trsv_variants f2003)
    hipfort_add_test(hipblas tpsv_variants f2003)
    hipfort_add_test(hipblas gemm_variants f2003)
    hipfort_add_test(hipblas gemm_ex_variants f2003)
    hipfort_add_test(hipblas geam_variants f2003)
    hipfort_add_test(hipblas dgmm_variants f2003)
    hipfort_add_test(hipblas symm_variants f2003)
    hipfort_add_test(hipblas syrk_variants f2003)
    hipfort_add_test(hipblas trmm_variants f2003)
    hipfort_add_test(hipblas trsm_variants f2003)
    hipfort_add_test(hipblas getrf_variants f2003)
    hipfort_add_test(hipblas geqrf_variants f2003)
    hipfort_add_test(hipblas gels_variants f2003)
    hipfort_add_test(hipblas axpy_ex_test f2003)
    hipfort_add_test(hipblas scal_ex_test f2003)
    hipfort_add_test(hipblas gemm_grouped_test f2003)
    hipfort_add_test(hipblas hipblas_set_test f2003)
    # rot's c and s per the pointer mode, geqrf's host info, getrf's info per batch entry
    hipfort_add_test(hipblas srot_strided_batched_cs f2008)
    hipfort_add_test(hipblas sgeqrf_info_host f2008)
    hipfort_add_test(hipblas sgetrf_strided_batched_info f2008)
    # the rank-2 Set/Get Matrix overloads on submatrices. The assumed-rank tier has
    # no such overload because its Set/Get Matrix forms take lda and ldb.
    if(NOT HIPFORT_ASSUMED_RANK)
      hipfort_add_test(hipblas set_get_matrix_section f2008)
    endif()
    # every transa/transb (gemm) and trans (gemv) value, on rectangular padded data
    foreach(std IN ITEMS f2003 f2008)
      foreach(prec IN ITEMS s d c z)
        hipfort_add_test(hipblas ${prec}gemm_trans ${std})
        hipfort_add_test(hipblas ${prec}gemv_trans ${std})
      endforeach()
    endforeach()
    # every precision and every form (_64, batched, strided batched) of the
    # level 1-3 families, solvers and Ex routines; ROCm only, see HIPFORT_TESTS_ROCM_ONLY
    foreach(hipblas_test IN ITEMS
        csrot_variants
        csscal_variants
        dotcex_variants
        dotex_variants
        geru_variants
        get_aux_test
        getri_variants
        getrs_variants
        hbmv_variants
        hemm_variants
        hemv_variants
        her2_variants
        her2k_variants
        her_variants
        herk_variants
        herkx_variants
        herkex_test
        hpmv_variants
        hpr2_variants
        hpr_variants
        iamin_variants
        nrm2ex_variants
        rotex_variants
        rotg_variants
        rotm_variants
        rotmg_variants
        sbmv_variants
        spmv_variants
        spr2_variants
        spr_variants
        symv_variants
        syr2_variants
        syr2k_variants
        syr_variants
        syrkex_test
        syrkx_variants
        tbmv_variants
        tbsv_variants
        tpmv_variants
        trmv_variants
        trsmex_variants
        trtri_variants)
      hipfort_add_test(hipblas ${hipblas_test} f2003)
    endforeach()
  endif()

  if(TARGET hipfort::hipfft)
    hipfort_add_symbol_test(hipfft)
    hipfort_add_test(hipfft hipfft f2003)
    hipfort_add_test(hipfft hipfft f2008)
    hipfort_add_test(hipfft hipfft_c2c_1d_z f2003)
    hipfort_add_test(hipfft hipfft_c2c_1d_z f2008)
    hipfort_add_test(hipfft hipfft_c2c_1d_c f2003)
    hipfort_add_test(hipfft hipfft_c2c_1d_c f2008)
    hipfort_add_test(hipfft hipfft_r2c_c2r_1d_d f2003)
    hipfort_add_test(hipfft hipfft_r2c_c2r_1d_d f2008)
    hipfort_add_test(hipfft hipfft_r2c_c2r_1d_s f2003)
    hipfort_add_test(hipfft hipfft_r2c_c2r_1d_s f2008)
    hipfort_add_test(hipfft hipfft_c2c_2d_z f2003)
    hipfort_add_test(hipfft hipfft_c2c_2d_z f2008)
    hipfort_add_test(hipfft hipfft_c2c_3d_z f2003)
    hipfort_add_test(hipfft hipfft_c2c_3d_z f2008)
    hipfort_add_test(hipfft hipfft_c2c_1d_batched_z f2003)
    hipfort_add_test(hipfft hipfft_c2c_1d_batched_z f2008)
    hipfort_add_test(hipfft hipfft_planmany_2d_z2z f2003)
    hipfort_add_test(hipfft hipfft_planmany_2d_z2z f2008)
    hipfort_add_test(hipfft hipfft_makeplanmany_z f2003)
    hipfort_add_test(hipfft hipfft_makeplanmany_z f2008)
    hipfort_add_test(hipfft hipfft_estimate_getsize_d f2003)
    hipfort_add_test(hipfft hipfft_estimate_getsize_d f2008)
    hipfort_add_test(hipfft hipfft_setstream_z f2003)
    hipfort_add_test(hipfft hipfft_setstream_z f2008)
    hipfort_add_test(hipfft hipfft_version f2003)
    hipfort_add_test(hipfft hipfft_version f2008)
    hipfort_add_test(hipfft hipfft_many64_variants f2003)
  endif()

  if(TARGET hipfort::hipfftxt)
    hipfort_add_symbol_test(hipfftxt)
    # The Xt API: a hipDataType plan on one GPU, and multi-GPU descriptors.
    hipfort_add_test(hipfftxt hipfftxt_makeplanmany_c f2003)
    hipfort_add_test(hipfftxt hipfftxt_descriptor_z f2003)
    # Needs two visible GPUs, else exits 77: reported as skipped, not passed.
    if(TEST hipfort_test_f2003_hipfftxt_hipfftxt_descriptor_z)
      set_tests_properties(hipfort_test_f2003_hipfftxt_hipfftxt_descriptor_z
        PROPERTIES SKIP_RETURN_CODE 77)
    endif()
    hipfort_add_test(hipfftxt hipfftxt_callback_variants f2003)
    hipfort_add_test(hipfftxt hipfftxt_descriptor_variants f2003)
    # Needs two visible GPUs, else exits 77.
    foreach(_t hipfort_test_f2003_hipfftxt_hipfftxt_descriptor_variants
               hipfort_test_f2003_hipfftxt_hipfftxt_descriptor_variants_xnack)
      if(TEST ${_t})
        set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
  endif()

  if(TARGET hipfort::hipfftw)
    hipfort_add_symbol_test(hipfftw)
    # Detect hipfftw API features based on hipfft version.
    # Version-to-feature mapping (based on ROCm releases):
    #   hipfft < 1.0.21: no hipfftw library
    #   hipfft 1.0.21:   hipfftw exists but no fftw_execute_dft (ROCm 7.1)
    #   hipfft 1.0.22:   adds fftw_execute_dft (ROCm 7.2)
    #   hipfft 1.0.23+:  adds fftw_plan_many_dft and fftw_plan_guru_dft
    #                    (therock/ROCm 7.3+)
    set(HIPFFTW_HAS_EXECUTE_DFT FALSE)
    set(HIPFFTW_HAS_PLAN_MANY_DFT FALSE)

    # hipfft's config doesn't export hipfft_VERSION, so extract it from the version file
    set(_hipfft_version_file "${hipfft_DIR}/hipfft-config-version.cmake")
    if(EXISTS "${_hipfft_version_file}")
      file(STRINGS "${_hipfft_version_file}" _hipfft_version_line
           REGEX "^set\\(PACKAGE_VERSION \"[0-9]+\\.[0-9]+\\.[0-9]+\"\\)")
      if(_hipfft_version_line)
        string(REGEX REPLACE ".*\"([0-9]+\\.[0-9]+\\.[0-9]+)\".*" "\\1"
               _hipfft_version "${_hipfft_version_line}")
        message(STATUS "Detected hipfft version: ${_hipfft_version}")
        if(_hipfft_version VERSION_GREATER_EQUAL "1.0.22")
          set(HIPFFTW_HAS_EXECUTE_DFT TRUE)
        endif()
        if(_hipfft_version VERSION_GREATER_EQUAL "1.0.23")
          set(HIPFFTW_HAS_PLAN_MANY_DFT TRUE)
        endif()
      endif()
    else()
      message(STATUS "hipfft version file not found, cannot detect hipfftw features")
    endif()

    if(HIPFFTW_HAS_EXECUTE_DFT)
      hipfort_add_test(hipfftw hipfftw_c2c f2003)
      hipfort_add_test(hipfftw hipfftw_r2c_c2r f2003)
      hipfort_add_test(hipfftw hipfftw_dft_2d f2003)
      hipfort_add_test(hipfftw hipfftw_dft_3d f2003)
      hipfort_add_test(hipfftw hipfftw_alloc f2003)
    else()
      message(STATUS "Skipping hipfftw c2c/r2c_c2r/dft_2d/dft_3d tests (requires hipfft >= 1.0.22)")
    endif()

    if(HIPFFTW_HAS_PLAN_MANY_DFT)
      hipfort_add_test(hipfftw hipfftw_many f2003)
      hipfort_add_test(hipfftw hipfftw_many_vs_individual f2003)
      hipfort_add_test(hipfftw hipfftw_guru f2003)
      hipfort_add_test(hipfftw hipfftw_guru64 f2003)
      hipfort_add_test(hipfftw hipfftw_double_variants f2003)
      hipfort_add_test(hipfftw hipfftw_float_variants f2003)
    else()
      message(STATUS "Skipping hipfftw_many/hipfftw_guru tests (requires hipfft >= 1.0.23)")
    endif()
  endif()

  if(TARGET hipfort::hipsolver)
    hipfort_add_symbol_test(hipsolver)
    hipfort_add_test(hipsolver hipsolver_sgetrf f2003)
    hipfort_add_test(hipsolver hipsolver_dgetrf f2003)
    hipfort_add_test(hipsolver hipsolver_cgetrf f2003)
    hipfort_add_test(hipsolver hipsolver_zgetrf f2003)
    hipfort_add_test(hipsolver hipsolver_sgetrf f2008)
    hipfort_add_test(hipsolver hipsolver_dgetrf f2008)
    hipfort_add_test(hipsolver hipsolver_cgetrf f2008)
    hipfort_add_test(hipsolver hipsolver_zgetrf f2008)
    hipfort_add_test(hipsolver hipsolver_dpotrf f2008)
    hipfort_add_test(hipsolver hipsolver_spotrfbatched f2003)
    hipfort_add_test(hipsolver hipsolver_spotrfbatched f2008)
    hipfort_add_test(hipsolver hipsolver_dpotrfbatched f2003)
    hipfort_add_test(hipsolver hipsolver_dpotrfbatched f2008)
    hipfort_add_test(hipsolver hipsolver_cpotrfbatched f2003)
    hipfort_add_test(hipsolver hipsolver_cpotrfbatched f2008)
    hipfort_add_test(hipsolver hipsolver_zpotrfbatched f2003)
    hipfort_add_test(hipsolver hipsolver_zpotrfbatched f2008)
    hipfort_add_test(hipsolver hipsolver_dsyevd f2008)
    hipfort_add_test(hipsolver hipsolver_ssyevd f2008)
    hipfort_add_test(hipsolver hipsolver_cheevd f2008)
    hipfort_add_test(hipsolver hipsolver_zheevd f2008)
    hipfort_add_test(hipsolver hipsolver_ssyevd f2003)
    hipfort_add_test(hipsolver hipsolver_cheevd f2003)
    hipfort_add_test(hipsolver hipsolver_zheevd f2003)
    hipfort_add_test(hipsolver hipsolver_sgesvd f2008)
    hipfort_add_test(hipsolver hipsolver_cgesvd f2008)
    hipfort_add_test(hipsolver hipsolver_zgesvd f2008)
    hipfort_add_test(hipsolver hipsolver_sgesvd f2003)
    hipfort_add_test(hipsolver hipsolver_cgesvd f2003)
    hipfort_add_test(hipsolver hipsolver_zgesvd f2003)
    hipfort_add_test(hipsolver hipsolver_ssyevdx f2008)
    hipfort_add_test(hipsolver hipsolver_dsyevdx f2008)
    hipfort_add_test(hipsolver hipsolver_cheevdx f2008)
    hipfort_add_test(hipsolver hipsolver_zheevdx f2008)
    hipfort_add_test(hipsolver hipsolver_ssygvd f2008)
    hipfort_add_test(hipsolver hipsolver_dsygvd f2008)
    hipfort_add_test(hipsolver hipsolver_chegvd f2008)
    hipfort_add_test(hipsolver hipsolver_zhegvd f2008)
    hipfort_add_test(hipsolver hipsolver_ssygvdx f2008)
    hipfort_add_test(hipsolver hipsolver_dsygvdx f2008)
    hipfort_add_test(hipsolver hipsolver_chegvdx f2008)
    hipfort_add_test(hipsolver hipsolver_zhegvdx f2008)
    hipfort_add_test(hipsolver hipsolver_ssyevdx f2003)
    hipfort_add_test(hipsolver hipsolver_dsyevdx f2003)
    hipfort_add_test(hipsolver hipsolver_cheevdx f2003)
    hipfort_add_test(hipsolver hipsolver_zheevdx f2003)
    hipfort_add_test(hipsolver hipsolver_ssygvd f2003)
    hipfort_add_test(hipsolver hipsolver_dsygvd f2003)
    hipfort_add_test(hipsolver hipsolver_chegvd f2003)
    hipfort_add_test(hipsolver hipsolver_zhegvd f2003)
    hipfort_add_test(hipsolver hipsolver_ssygvdx f2003)
    hipfort_add_test(hipsolver hipsolver_dsygvdx f2003)
    hipfort_add_test(hipsolver hipsolver_chegvdx f2003)
    hipfort_add_test(hipsolver hipsolver_zhegvdx f2003)
    hipfort_add_test(hipsolver hipsolver_dgetrs f2008)
    hipfort_add_test(hipsolver hipsolver_dgesvd f2008)
    hipfort_add_test(hipsolver hipsolver_sgeqrf f2003)
    hipfort_add_test(hipsolver hipsolver_sgeqrf f2008)
    hipfort_add_test(hipsolver hipsolver_dgeqrf f2003)
    hipfort_add_test(hipsolver hipsolver_dgeqrf f2008)
    hipfort_add_test(hipsolver hipsolver_cgeqrf f2003)
    hipfort_add_test(hipsolver hipsolver_cgeqrf f2008)
    hipfort_add_test(hipsolver hipsolver_zgeqrf f2003)
    hipfort_add_test(hipsolver hipsolver_zgeqrf f2008)
    hipfort_add_test(hipsolver hipsolver_sorgqr f2003)
    hipfort_add_test(hipsolver hipsolver_sorgqr f2008)
    hipfort_add_test(hipsolver hipsolver_dorgqr f2003)
    hipfort_add_test(hipsolver hipsolver_dorgqr f2008)
    hipfort_add_test(hipsolver hipsolver_cungqr f2003)
    hipfort_add_test(hipsolver hipsolver_cungqr f2008)
    hipfort_add_test(hipsolver hipsolver_zungqr f2003)
    hipfort_add_test(hipsolver hipsolver_zungqr f2008)
    hipfort_add_test(hipsolver hipsolver_spotrs f2003)
    hipfort_add_test(hipsolver hipsolver_spotrs f2008)
    hipfort_add_test(hipsolver hipsolver_dpotrs f2003)
    hipfort_add_test(hipsolver hipsolver_dpotrs f2008)
    hipfort_add_test(hipsolver hipsolver_cpotrs f2003)
    hipfort_add_test(hipsolver hipsolver_cpotrs f2008)
    hipfort_add_test(hipsolver hipsolver_zpotrs f2003)
    hipfort_add_test(hipsolver hipsolver_zpotrs f2008)
    hipfort_add_test(hipsolver hipsolver_ssyevj f2003)
    hipfort_add_test(hipsolver hipsolver_ssyevj f2008)
    hipfort_add_test(hipsolver hipsolver_dsyevj f2003)
    hipfort_add_test(hipsolver hipsolver_dsyevj f2008)
    hipfort_add_test(hipsolver hipsolver_sgesvdj f2003)
    hipfort_add_test(hipsolver hipsolver_sgesvdj f2008)
    hipfort_add_test(hipsolver hipsolver_dgesvdj f2003)
    hipfort_add_test(hipsolver hipsolver_dgesvdj f2008)
    hipfort_add_test(hipsolver hipsolver_cgesvdj f2003)
    hipfort_add_test(hipsolver hipsolver_cgesvdj f2008)
    hipfort_add_test(hipsolver hipsolver_zgesvdj f2003)
    hipfort_add_test(hipsolver hipsolver_zgesvdj f2008)
    hipfort_add_test(hipsolver hipsolver_dormqr f2003)
    hipfort_add_test(hipsolver hipsolver_dormqr f2008)
    hipfort_add_test(hipsolver hipsolver_sormqr f2003)
    hipfort_add_test(hipsolver hipsolver_sormqr f2008)
    hipfort_add_test(hipsolver hipsolver_cunmqr f2003)
    hipfort_add_test(hipsolver hipsolver_cunmqr f2008)
    hipfort_add_test(hipsolver hipsolver_zunmqr f2003)
    hipfort_add_test(hipsolver hipsolver_zunmqr f2008)
    # Handle/info state read back through the getters.
    hipfort_add_test(hipsolver hipsolver_deterministic_mode f2003)
    hipfort_add_test(hipsolver hipsolver_deterministic_mode f2008)
    hipfort_add_test(hipsolver hipsolver_syevj_info f2003)
    hipfort_add_test(hipsolver hipsolver_syevj_info f2008)
    hipfort_add_test(hipsolver hipsolver_rf_params f2003)
    hipfort_add_test(hipsolver hipsolver_rf_params f2008)
    # The 64-bit API's devInfo on the device
    hipfort_add_test(hipsolver hipsolver_dnxpotrf_info f2008)
    # A batched routine's device workspace by value, and NULL (handle-managed)
    hipfort_add_test(hipsolver hipsolver_dgetrfbatched_work f2008)
    # Added in ROCm 10.2
    hipfort_add_test(hipsolver hipsolver_dgetrfbatched f2003)
    hipfort_add_test(hipsolver hipsolver_dgeqrfbatched f2003)
    hipfort_add_test(hipsolver hipsolver_dgelsbatched f2003)
    hipfort_add_test(hipsolver hipsolver_dnxtrtri f2003)
    hipfort_add_test(hipsolver hipsolver_dn_info_create_destroy f2003)
    hipfort_add_test(hipsolver hipsolver_sp_handle f2003)
    foreach(_t hipfort_test_f2003_hipsolver_hipsolver_sp_handle hipfort_test_f2003_hipsolver_hipsolver_sp_handle_xnack)
      if(TEST ${_t})
        set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
    # Every precision, size query and batched form of a family in one test
    hipfort_add_test(hipsolver hipsolver_dn_getrf_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_potrf_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_geqrf_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_sytrd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_gebrd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_sytrf_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_syevd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_sygvd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_gesvd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dn_gesv_gels_variants f2003)
    hipfort_add_test(hipsolver hipsolver_dnx_variants f2003)
    hipfort_add_test(hipsolver hipsolver_getrf_batched_variants f2003)
    hipfort_add_test(hipsolver hipsolver_geqrf_gels_batched_variants f2003)
    hipfort_add_test(hipsolver hipsolver_potrs_batched_variants f2003)
    hipfort_add_test(hipsolver hipsolver_potri_variants f2003)
    hipfort_add_test(hipsolver hipsolver_sytrd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_gebrd_variants f2003)
    hipfort_add_test(hipsolver hipsolver_sytrf_variants f2003)
    hipfort_add_test(hipsolver hipsolver_syevj_heevj_variants f2003)
    hipfort_add_test(hipsolver hipsolver_gesvdj_batched_variants f2003)
    hipfort_add_test(hipsolver hipsolver_gesv_gels_variants f2003)
    hipfort_add_test(hipsolver hipsolver_rf_test f2003)
    hipfort_add_test(hipsolver hipsolver_rf_batch_test f2003)
    # The sparse solvers take a hipSPARSE matrix descriptor, and exit 77
    # (skipped) when hipsolverSpCreate reports no sparse support.
    if(TARGET hipfort::hipsparse)
      foreach(_s hipsolver_sp_csrlsv_test hipsolver_sp_csrlsvqr_sc_test)
        hipfort_add_test(hipsolver ${_s} f2003)
        if(TARGET hipfort_test_f2003_hipsolver_${_s})
          target_link_libraries(hipfort_test_f2003_hipsolver_${_s} PRIVATE hipfort::hipsparse)
        endif()
        foreach(_t hipfort_test_f2003_hipsolver_${_s} hipfort_test_f2003_hipsolver_${_s}_xnack)
          if(TEST ${_t})
            set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
          endif()
        endforeach()
      endforeach()
    endif()
  endif()

  if(TARGET hipfort::hipsparse)
    hipfort_add_symbol_test(hipsparse)
    hipfort_add_test(hipsparse hipsparse_sgtsv f2008)
    hipfort_add_test(hipsparse hipsparse_scsr2csc f2008)
    hipfort_add_test(hipsparse hipsparse_xcsr2coo f2008)
    hipfort_add_test(hipsparse hipsparse_xcsr2coo f2003)
    hipfort_add_test(hipsparse hipsparse_xcoo2csr f2003)
    hipfort_add_test(hipsparse hipsparse_xcoo2csr f2008)
    hipfort_add_test(hipsparse hipsparse_sgthr f2003)
    hipfort_add_test(hipsparse hipsparse_sgthr f2008)
    hipfort_add_test(hipsparse hipsparse_dgthr f2003)
    hipfort_add_test(hipsparse hipsparse_dgthr f2008)
    hipfort_add_test(hipsparse hipsparse_cgthr f2003)
    hipfort_add_test(hipsparse hipsparse_cgthr f2008)
    hipfort_add_test(hipsparse hipsparse_zgthr f2003)
    hipfort_add_test(hipsparse hipsparse_zgthr f2008)
    hipfort_add_test(hipsparse hipsparse_ssctr f2003)
    hipfort_add_test(hipsparse hipsparse_ssctr f2008)
    hipfort_add_test(hipsparse hipsparse_dsctr f2003)
    hipfort_add_test(hipsparse hipsparse_dsctr f2008)
    hipfort_add_test(hipsparse hipsparse_csctr f2003)
    hipfort_add_test(hipsparse hipsparse_csctr f2008)
    hipfort_add_test(hipsparse hipsparse_zsctr f2003)
    hipfort_add_test(hipsparse hipsparse_zsctr f2008)
    hipfort_add_test(hipsparse hipsparse_sgemvi f2003)
    hipfort_add_test(hipsparse hipsparse_sgemvi f2008)
    hipfort_add_test(hipsparse hipsparse_dgemvi f2003)
    hipfort_add_test(hipsparse hipsparse_dgemvi_typed f2003)
    hipfort_add_test(hipsparse hipsparse_dgemvi f2008)
    hipfort_add_test(hipsparse hipsparse_cgemvi f2003)
    hipfort_add_test(hipsparse hipsparse_cgemvi f2008)
    hipfort_add_test(hipsparse hipsparse_zgemvi f2003)
    hipfort_add_test(hipsparse hipsparse_zgemvi f2008)
    hipfort_add_test(hipsparse hipsparse_scsrsv2 f2003)
    hipfort_add_test(hipsparse hipsparse_scsrsv2 f2008)
    hipfort_add_test(hipsparse hipsparse_dcsrsv2 f2003)
    hipfort_add_test(hipsparse hipsparse_dcsrsv2 f2008)
    hipfort_add_test(hipsparse hipsparse_ccsrsv2 f2003)
    hipfort_add_test(hipsparse hipsparse_ccsrsv2 f2008)
    hipfort_add_test(hipsparse hipsparse_zcsrsv2 f2003)
    hipfort_add_test(hipsparse hipsparse_zcsrsv2_typed f2003)
    hipfort_add_test(hipsparse hipsparse_zcsrsv2 f2008)
    hipfort_add_test(hipsparse hipsparse_scsrilu02 f2003)
    hipfort_add_test(hipsparse hipsparse_scsrilu02 f2008)
    hipfort_add_test(hipsparse hipsparse_dcsrilu02 f2003)
    hipfort_add_test(hipsparse hipsparse_dcsrilu02 f2008)
    hipfort_add_test(hipsparse hipsparse_ccsrilu02 f2003)
    hipfort_add_test(hipsparse hipsparse_ccsrilu02 f2008)
    hipfort_add_test(hipsparse hipsparse_zcsrilu02 f2003)
    hipfort_add_test(hipsparse hipsparse_zcsrilu02 f2008)
    hipfort_add_test(hipsparse hipsparse_sspmv f2003)
    hipfort_add_test(hipsparse hipsparse_sspmv f2008)
    hipfort_add_test(hipsparse hipsparse_dspmv f2003)
    hipfort_add_test(hipsparse hipsparse_dspmv f2008)
    hipfort_add_test(hipsparse hipsparse_cspmv f2003)
    hipfort_add_test(hipsparse hipsparse_cspmv f2008)
    hipfort_add_test(hipsparse hipsparse_zspmv f2003)
    hipfort_add_test(hipsparse hipsparse_zspmv f2008)
    hipfort_add_test(hipsparse hipsparse_sspmm f2003)
    hipfort_add_test(hipsparse hipsparse_sspmm f2008)
    hipfort_add_test(hipsparse hipsparse_dspmm f2003)
    hipfort_add_test(hipsparse hipsparse_dspmm f2008)
    hipfort_add_test(hipsparse hipsparse_cspmm f2003)
    hipfort_add_test(hipsparse hipsparse_cspmm f2008)
    hipfort_add_test(hipsparse hipsparse_zspmm f2003)
    hipfort_add_test(hipsparse hipsparse_zspmm f2008)
    hipfort_add_test(hipsparse hipsparse_ssddmm f2003)
    hipfort_add_test(hipsparse hipsparse_ssddmm f2008)
    hipfort_add_test(hipsparse hipsparse_dsddmm f2003)
    hipfort_add_test(hipsparse hipsparse_dsddmm f2008)
    hipfort_add_test(hipsparse hipsparse_csddmm f2003)
    hipfort_add_test(hipsparse hipsparse_csddmm f2008)
    hipfort_add_test(hipsparse hipsparse_zsddmm f2003)
    hipfort_add_test(hipsparse hipsparse_zsddmm f2008)
    hipfort_add_test(hipsparse hipsparse_scsrgemm f2003)
    hipfort_add_test(hipsparse hipsparse_scsrgemm f2008)
    hipfort_add_test(hipsparse hipsparse_dcsrgemm f2003)
    hipfort_add_test(hipsparse hipsparse_dcsrgemm f2008)
    hipfort_add_test(hipsparse hipsparse_ccsrgemm f2003)
    hipfort_add_test(hipsparse hipsparse_ccsrgemm f2008)
    hipfort_add_test(hipsparse hipsparse_zcsrgemm f2003)
    hipfort_add_test(hipsparse hipsparse_zcsrgemm f2008)
    hipfort_add_test(hipsparse hipsparse_ssptrsv f2003)
    hipfort_add_test(hipsparse hipsparse_ssptrsv f2008)
    hipfort_add_test(hipsparse hipsparse_dsptrsv f2003)
    hipfort_add_test(hipsparse hipsparse_dsptrsv f2008)
    hipfort_add_test(hipsparse hipsparse_csptrsv f2003)
    hipfort_add_test(hipsparse hipsparse_csptrsv f2008)
    hipfort_add_test(hipsparse hipsparse_zsptrsv f2003)
    hipfort_add_test(hipsparse hipsparse_zsptrsv f2008)
    hipfort_add_test(hipsparse hipsparse_ssptrsm f2003)
    hipfort_add_test(hipsparse hipsparse_ssptrsm f2008)
    hipfort_add_test(hipsparse hipsparse_dsptrsm f2003)
    hipfort_add_test(hipsparse hipsparse_dsptrsm f2008)
    hipfort_add_test(hipsparse hipsparse_csptrsm f2003)
    hipfort_add_test(hipsparse hipsparse_csptrsm f2008)
    hipfort_add_test(hipsparse hipsparse_zsptrsm f2003)
    hipfort_add_test(hipsparse hipsparse_zsptrsm f2008)
    hipfort_add_test(hipsparse hipsparse_dcsr2csc f2003)
    hipfort_add_test(hipsparse hipsparse_dcsr2csc f2008)
    hipfort_add_test(hipsparse hipsparse_ccsr2csc f2003)
    hipfort_add_test(hipsparse hipsparse_ccsr2csc f2008)
    hipfort_add_test(hipsparse hipsparse_zcsr2csc f2003)
    hipfort_add_test(hipsparse hipsparse_zcsr2csc f2008)

    # Device pointer mode variants, see the hipblas block above.
    hipfort_add_test(hipsparse hipsparse_ccsrsv2_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_cgemvi_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_csddmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_cspmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_cspmv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_csptrsm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_csptrsv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dcsrsv2_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dgemvi_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dsddmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dspmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dspmv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dsptrsm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_dsptrsv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_scsrsv2_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_sgemvi_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_ssddmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_sspmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_sspmv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_ssptrsm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_ssptrsv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zcsrsv2_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zgemvi_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zsddmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zspmm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zspmv_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zsptrsm_devptr f2003)
    hipfort_add_test(hipsparse hipsparse_zsptrsv_devptr f2003)
    # Library/descriptor query routines: version, handle pointer mode, and the
    # descriptor getters that return the values the descriptor was built with.
    hipfort_add_test(hipsparse hipsparse_version f2003)
    hipfort_add_test(hipsparse hipsparse_version f2008)
    hipfort_add_test(hipsparse hipsparse_pointer_mode f2003)
    hipfort_add_test(hipsparse hipsparse_pointer_mode f2008)
    hipfort_add_test(hipsparse hipsparse_descr_get f2003)
    hipfort_add_test(hipsparse hipsparse_descr_get f2008)
    # csrcolor's host fraction; the scalars of the csrsm2 and prune size queries
    hipfort_add_test(hipsparse hipsparse_scsrcolor_fraction_host f2008)
    hipfort_add_test(hipsparse hipsparse_size_query_scalars f2008)
    # numericBoost's optional tol and boost_val; csrcolor's reordering as a device pointer
    hipfort_add_test(hipsparse hipsparse_dcsrilu02_boost_optional f2003)
    hipfort_add_test(hipsparse hipsparse_dcsrcolor_reordering_devptr f2008)
    # Simple API: error strings, stream, and create/destroy of info structures and descriptors
    hipfort_add_test(hipsparse hipsparse_error_strings f2003)
    hipfort_add_test(hipsparse hipsparse_stream f2003)
    hipfort_add_test(hipsparse hipsparse_info_create_destroy f2003)
    hipfort_add_test(hipsparse hipsparse_spmat_create f2003)
    hipfort_add_test(hipsparse hipsparse_const_vec_mat_create f2003)
    hipfort_add_test(hipsparse hipsparse_spgemm_spgeam_descr f2003)
    hipfort_add_test(hipsparse hipsparse_rocm_only_create_destroy f2003)
    # Precision variants and the remaining routines: level 1, conversions, BSR/GEBSR,
    # tridiagonal solvers, incomplete factorizations, sorting, generic API, accessors.
    hipfort_add_test(hipsparse hipsparse_level1_variants f2003)
    hipfort_add_test(hipsparse hipsparse_spvec_test f2003)
    hipfort_add_test(hipsparse hipsparse_descr_accessors_test f2003)
    hipfort_add_test(hipsparse hipsparse_descr_rocm_only_test f2003)
    hipfort_add_test(hipsparse hipsparse_dense_conversion_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csrmv_csrmm_variants f2003)
    hipfort_add_test(hipsparse hipsparse_hyb_variants f2003)
    hipfort_add_test(hipsparse hipsparse_bsr_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csr_compress_variants f2003)
    hipfort_add_test(hipsparse hipsparse_sort_test f2003)
    hipfort_add_test(hipsparse hipsparse_csru2csr_variants f2003)
    hipfort_add_test(hipsparse hipsparse_gtsv2_variants f2003)
    hipfort_add_test(hipsparse hipsparse_interleaved_batch_variants f2003)
    hipfort_add_test(hipsparse hipsparse_bsrsv2_bsrsm2_variants f2003)
    hipfort_add_test(hipsparse hipsparse_bsric02_bsrilu02_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csric02_csrilu02_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csrcolor_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csrsm2_bufferext_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csrgeam2_variants f2003)
    hipfort_add_test(hipsparse hipsparse_csrgeam_csrgemm2_variants f2003)
    hipfort_add_test(hipsparse hipsparse_gebsr_variants f2003)
    hipfort_add_test(hipsparse hipsparse_gebsr_rocm_only_variants f2003)
    hipfort_add_test(hipsparse hipsparse_prune_variants f2003)
    hipfort_add_test(hipsparse hipsparse_generic_conversion_test f2003)
    hipfort_add_test(hipsparse hipsparse_spgemm_test f2003)
    hipfort_add_test(hipsparse hipsparse_generic_rocm_only_test f2003)
  endif()

  if(TARGET hipfort::rocblas)
    hipfort_add_symbol_test(rocblas)
    hipfort_add_test(rocblas saxpy f2003)
    hipfort_add_test(rocblas daxpy f2003)
    hipfort_add_test(rocblas caxpy f2003)
    hipfort_add_test(rocblas caxpy_typed f2003)
    hipfort_add_test(rocblas zaxpy f2003)
    hipfort_add_test(rocblas dtrmm f2003)
    hipfort_add_test(rocblas saxpy f2008)
    hipfort_add_test(rocblas daxpy f2008)
    hipfort_add_test(rocblas saxpy f2018)
    hipfort_add_test(rocblas caxpy f2008)
    hipfort_add_test(rocblas zaxpy f2008)
    hipfort_add_test(rocblas dtrmm f2008)
    hipfort_add_test(rocblas sgemm f2003)
    hipfort_add_test(rocblas dgemm f2003)
    hipfort_add_test(rocblas dgemm_typed f2003)
    hipfort_add_test(rocblas cgemm f2003)
    hipfort_add_test(rocblas zgemm f2003)
    hipfort_add_test(rocblas sgemm f2008)
    hipfort_add_test(rocblas dgemm f2008)
    hipfort_add_test(rocblas cgemm f2008)
    hipfort_add_test(rocblas zgemm f2008)
    hipfort_add_test(rocblas sgemm_batched f2003)
    hipfort_add_test(rocblas dgemm_batched f2003)
    hipfort_add_test(rocblas cgemm_batched f2003)
    hipfort_add_test(rocblas zgemm_batched f2003)
    hipfort_add_test(rocblas sgemm_strided_batched f2003)
    hipfort_add_test(rocblas dgemm_strided_batched f2003)
    hipfort_add_test(rocblas cgemm_strided_batched f2003)
    hipfort_add_test(rocblas zgemm_strided_batched f2003)
    hipfort_add_test(rocblas sgemm_batched f2008)
    hipfort_add_test(rocblas dgemm_batched f2008)
    hipfort_add_test(rocblas cgemm_batched f2008)
    hipfort_add_test(rocblas zgemm_batched f2008)
    hipfort_add_test(rocblas sgemm_strided_batched f2008)
    hipfort_add_test(rocblas dgemm_strided_batched f2008)
    hipfort_add_test(rocblas cgemm_strided_batched f2008)
    hipfort_add_test(rocblas zgemm_strided_batched f2008)
    hipfort_add_test(rocblas sgemv f2003)
    hipfort_add_test(rocblas dgemv f2003)
    hipfort_add_test(rocblas cgemv f2003)
    hipfort_add_test(rocblas zgemv f2003)
    hipfort_add_test(rocblas sgemv f2008)
    hipfort_add_test(rocblas dgemv f2008)
    hipfort_add_test(rocblas cgemv f2008)
    hipfort_add_test(rocblas zgemv f2008)
    hipfort_add_test(rocblas strsv f2003)
    hipfort_add_test(rocblas dtrsv f2003)
    hipfort_add_test(rocblas ctrsv f2003)
    hipfort_add_test(rocblas ztrsv f2003)
    hipfort_add_test(rocblas strsv f2008)
    hipfort_add_test(rocblas dtrsv f2008)
    hipfort_add_test(rocblas ctrsv f2008)
    hipfort_add_test(rocblas ztrsv f2008)
    hipfort_add_test(rocblas stpsv f2008)
    hipfort_add_test(rocblas strsm f2003)
    hipfort_add_test(rocblas dtrsm f2003)
    hipfort_add_test(rocblas ctrsm f2003)
    hipfort_add_test(rocblas ztrsm f2003)
    hipfort_add_test(rocblas strsm f2008)
    hipfort_add_test(rocblas dtrsm f2008)
    hipfort_add_test(rocblas ctrsm f2008)
    hipfort_add_test(rocblas ztrsm f2008)
    hipfort_add_test(rocblas sger f2003)
    hipfort_add_test(rocblas dger f2003)
    hipfort_add_test(rocblas cgeru f2003)
    hipfort_add_test(rocblas cgerc f2003)
    hipfort_add_test(rocblas zgeru f2003)
    hipfort_add_test(rocblas zgerc f2003)
    hipfort_add_test(rocblas ssyrk f2003)
    hipfort_add_test(rocblas dsyrk f2003)
    hipfort_add_test(rocblas csyrk f2003)
    hipfort_add_test(rocblas zsyrk f2003)
    hipfort_add_test(rocblas cherk f2003)
    hipfort_add_test(rocblas zherk f2003)
    hipfort_add_test(rocblas ssymm f2003)
    hipfort_add_test(rocblas dsymm f2003)
    hipfort_add_test(rocblas csymm f2003)
    hipfort_add_test(rocblas zsymm f2003)
    hipfort_add_test(rocblas chemm f2003)
    hipfort_add_test(rocblas zhemm f2003)
    hipfort_add_test(rocblas sgeam f2003)
    hipfort_add_test(rocblas dgeam f2003)
    hipfort_add_test(rocblas cgeam f2003)
    hipfort_add_test(rocblas zgeam f2003)
    hipfort_add_test(rocblas gemm_ex f2003)
    hipfort_add_test(rocblas sger f2008)
    hipfort_add_test(rocblas dger f2008)
    hipfort_add_test(rocblas cgeru f2008)
    hipfort_add_test(rocblas cgerc f2008)
    hipfort_add_test(rocblas zgeru f2008)
    hipfort_add_test(rocblas zgerc f2008)
    hipfort_add_test(rocblas ssyrk f2008)
    hipfort_add_test(rocblas dsyrk f2008)
    hipfort_add_test(rocblas csyrk f2008)
    hipfort_add_test(rocblas zsyrk f2008)
    hipfort_add_test(rocblas cherk f2008)
    hipfort_add_test(rocblas zherk f2008)
    hipfort_add_test(rocblas ssymm f2008)
    hipfort_add_test(rocblas dsymm f2008)
    hipfort_add_test(rocblas csymm f2008)
    hipfort_add_test(rocblas zsymm f2008)
    hipfort_add_test(rocblas chemm f2008)
    hipfort_add_test(rocblas zhemm f2008)
    hipfort_add_test(rocblas sgeam f2008)
    hipfort_add_test(rocblas dgeam f2008)
    hipfort_add_test(rocblas cgeam f2008)
    hipfort_add_test(rocblas zgeam f2008)
    hipfort_add_test(rocblas gemm_ex f2008)
    hipfort_add_test(rocblas snrm2  f2003)
    hipfort_add_test(rocblas dnrm2  f2003)
    hipfort_add_test(rocblas scnrm2 f2003)
    hipfort_add_test(rocblas dznrm2 f2003)
    hipfort_add_test(rocblas snrm2  f2008)
    hipfort_add_test(rocblas dnrm2  f2008)
    hipfort_add_test(rocblas scnrm2 f2008)
    hipfort_add_test(rocblas dznrm2 f2008)
    hipfort_add_test(rocblas sasum  f2003)
    hipfort_add_test(rocblas dasum  f2003)
    hipfort_add_test(rocblas scasum f2003)
    hipfort_add_test(rocblas dzasum f2003)
    hipfort_add_test(rocblas sasum  f2008)
    hipfort_add_test(rocblas dasum  f2008)
    hipfort_add_test(rocblas scasum f2008)
    hipfort_add_test(rocblas dzasum f2008)
    hipfort_add_test(rocblas isamax f2003)
    hipfort_add_test(rocblas idamax f2003)
    hipfort_add_test(rocblas icamax f2003)
    hipfort_add_test(rocblas izamax f2003)
    hipfort_add_test(rocblas isamax f2008)
    hipfort_add_test(rocblas idamax f2008)
    hipfort_add_test(rocblas icamax f2008)
    hipfort_add_test(rocblas izamax f2008)
    hipfort_add_test(rocblas isamin f2003)
    hipfort_add_test(rocblas idamin f2003)
    hipfort_add_test(rocblas icamin f2003)
    hipfort_add_test(rocblas izamin f2003)
    hipfort_add_test(rocblas isamin f2008)
    hipfort_add_test(rocblas idamin f2008)
    hipfort_add_test(rocblas icamin f2008)
    hipfort_add_test(rocblas izamin f2008)
    hipfort_add_test(rocblas sdot  f2003)
    hipfort_add_test(rocblas ddot  f2003)
    hipfort_add_test(rocblas ddot_typed f2003)
    hipfort_add_test(rocblas cdotu f2003)
    hipfort_add_test(rocblas cdotc f2003)
    hipfort_add_test(rocblas zdotu f2003)
    hipfort_add_test(rocblas zdotc f2003)
    hipfort_add_test(rocblas sdot  f2008)
    hipfort_add_test(rocblas ddot  f2008)
    hipfort_add_test(rocblas cdotu f2008)
    hipfort_add_test(rocblas cdotc f2008)
    hipfort_add_test(rocblas zdotu f2008)
    hipfort_add_test(rocblas zdotc f2008)
    hipfort_add_test(rocblas sscal  f2003)
    hipfort_add_test(rocblas dscal  f2003)
    hipfort_add_test(rocblas cscal  f2003)
    hipfort_add_test(rocblas zscal  f2003)
    hipfort_add_test(rocblas csscal f2003)
    hipfort_add_test(rocblas zdscal f2003)
    hipfort_add_test(rocblas sscal  f2008)
    hipfort_add_test(rocblas dscal  f2008)
    hipfort_add_test(rocblas cscal  f2008)
    hipfort_add_test(rocblas zscal  f2008)
    hipfort_add_test(rocblas csscal f2008)
    hipfort_add_test(rocblas zdscal f2008)
    hipfort_add_test(rocblas dgemv_batched f2008)

    # Device pointer mode variants, see the hipblas block above.
    hipfort_add_test(rocblas caxpy_devptr f2003)
    hipfort_add_test(rocblas cgeam_devptr f2003)
    hipfort_add_test(rocblas cgemm_batched_devptr f2003)
    hipfort_add_test(rocblas cgemm_devptr f2003)
    hipfort_add_test(rocblas cgemm_strided_batched_devptr f2003)
    hipfort_add_test(rocblas cgemv_devptr f2003)
    hipfort_add_test(rocblas cgerc_devptr f2003)
    hipfort_add_test(rocblas cgeru_devptr f2003)
    hipfort_add_test(rocblas chemm_devptr f2003)
    hipfort_add_test(rocblas cherk_devptr f2003)
    hipfort_add_test(rocblas cscal_devptr f2003)
    hipfort_add_test(rocblas csscal_devptr f2003)
    hipfort_add_test(rocblas csymm_devptr f2003)
    hipfort_add_test(rocblas csyrk_devptr f2003)
    hipfort_add_test(rocblas ctrsm_devptr f2003)
    hipfort_add_test(rocblas daxpy_devptr f2003)
    hipfort_add_test(rocblas dgeam_devptr f2003)
    hipfort_add_test(rocblas dgemm_batched_devptr f2003)
    hipfort_add_test(rocblas dgemm_devptr f2003)
    hipfort_add_test(rocblas dgemm_strided_batched_devptr f2003)
    hipfort_add_test(rocblas dgemv_devptr f2003)
    hipfort_add_test(rocblas dger_devptr f2003)
    hipfort_add_test(rocblas dscal_devptr f2003)
    hipfort_add_test(rocblas dsymm_devptr f2003)
    hipfort_add_test(rocblas dsyrk_devptr f2003)
    hipfort_add_test(rocblas dtrmm_devptr f2003)
    hipfort_add_test(rocblas dtrsm_devptr f2003)
    hipfort_add_test(rocblas gemm_ex_devptr f2003)
    hipfort_add_test(rocblas saxpy_devptr f2003)
    hipfort_add_test(rocblas sgeam_devptr f2003)
    hipfort_add_test(rocblas sgemm_batched_devptr f2003)
    hipfort_add_test(rocblas sgemm_devptr f2003)
    hipfort_add_test(rocblas sgemm_strided_batched_devptr f2003)
    hipfort_add_test(rocblas sgemv_devptr f2003)
    hipfort_add_test(rocblas sger_devptr f2003)
    hipfort_add_test(rocblas sscal_devptr f2003)
    hipfort_add_test(rocblas ssymm_devptr f2003)
    hipfort_add_test(rocblas ssyrk_devptr f2003)
    hipfort_add_test(rocblas strsm_devptr f2003)
    hipfort_add_test(rocblas zaxpy_devptr f2003)
    hipfort_add_test(rocblas zdscal_devptr f2003)
    hipfort_add_test(rocblas zgeam_devptr f2003)
    hipfort_add_test(rocblas zgemm_batched_devptr f2003)
    hipfort_add_test(rocblas zgemm_devptr f2003)
    hipfort_add_test(rocblas zgemm_strided_batched_devptr f2003)
    hipfort_add_test(rocblas zgemv_devptr f2003)
    hipfort_add_test(rocblas zgerc_devptr f2003)
    hipfort_add_test(rocblas zgeru_devptr f2003)
    hipfort_add_test(rocblas zhemm_devptr f2003)
    hipfort_add_test(rocblas zherk_devptr f2003)
    hipfort_add_test(rocblas zscal_devptr f2003)
    hipfort_add_test(rocblas zsymm_devptr f2003)
    hipfort_add_test(rocblas zsyrk_devptr f2003)
    hipfort_add_test(rocblas ztrsm_devptr f2003)
    # Library/handle query routines: the version string and the handle state
    # (pointer mode, atomics mode, math mode, stream, batch strides).
    hipfort_add_test(rocblas rocblas_version f2003)
    hipfort_add_test(rocblas rocblas_version f2008)
    hipfort_add_test(rocblas rocblas_handle_modes f2003)
    hipfort_add_test(rocblas rocblas_handle_modes f2008)
    hipfort_add_test(rocblas rocblas_handle_query f2003)
    hipfort_add_test(rocblas rocblas_handle_query f2008)
    # _full_rank and _strided_rank of a strided-batched routine; per-batch results
    # and rotm's param in host and device pointer mode, as arrays and as pointers.
    hipfort_add_test(rocblas dgemm_strided_batched_ranks f2008)
    hipfort_add_test(rocblas ddot_strided_batched_result f2008)
    hipfort_add_test(rocblas drotm_param f2008)
    # The optional fitness of the solution fitness query: present, then absent (off)
    hipfort_add_test(rocblas dgemm_ex_fitness_query f2008)
    # every transa/transb (gemm) and trans (gemv) value, on rectangular padded data
    foreach(std IN ITEMS f2003 f2008)
      foreach(prec IN ITEMS s d c z)
        hipfort_add_test(rocblas ${prec}gemm_trans ${std})
        hipfort_add_test(rocblas ${prec}gemv_trans ${std})
      endforeach()
    endforeach()
    # Every precision of a family in its plain, _64, batched, batched_64, strided_batched
    # and strided_batched_64 forms, plus the ex routines and the handle memory setters.
    hipfort_add_test(rocblas rocblas_asum_variants f2003)
    hipfort_add_test(rocblas rocblas_nrm2_variants f2003)
    hipfort_add_test(rocblas rocblas_iamax_variants f2003)
    hipfort_add_test(rocblas rocblas_iamin_variants f2003)
    hipfort_add_test(rocblas rocblas_axpy_variants f2003)
    hipfort_add_test(rocblas rocblas_dot_variants f2003)
    hipfort_add_test(rocblas rocblas_dotc_variants f2003)
    hipfort_add_test(rocblas rocblas_bfdot_test f2003)
    hipfort_add_test(rocblas rocblas_scal_variants f2003)
    hipfort_add_test(rocblas rocblas_copy_test f2003)
    hipfort_add_test(rocblas rocblas_zdrot_test f2003)
    hipfort_add_test(rocblas rocblas_rotm_variants f2003)
    hipfort_add_test(rocblas rocblas_gemv_variants f2003)
    hipfort_add_test(rocblas rocblas_gbmv_test f2003)
    hipfort_add_test(rocblas rocblas_ger_variants f2003)
    hipfort_add_test(rocblas rocblas_tpsv_variants f2003)
    hipfort_add_test(rocblas rocblas_trsv_variants f2003)
    hipfort_add_test(rocblas rocblas_gemm_variants f2003)
    hipfort_add_test(rocblas rocblas_gemm_ex_variants f2003)
    hipfort_add_test(rocblas rocblas_gemm_grouped_test f2003)
    hipfort_add_test(rocblas rocblas_geam_variants f2003)
    hipfort_add_test(rocblas rocblas_geam_ex_test f2003)
    hipfort_add_test(rocblas rocblas_dgmm_test f2003)
    hipfort_add_test(rocblas rocblas_symm_variants f2003)
    hipfort_add_test(rocblas rocblas_hemm_variants f2003)
    hipfort_add_test(rocblas rocblas_syrk_variants f2003)
    hipfort_add_test(rocblas rocblas_herk_variants f2003)
    hipfort_add_test(rocblas rocblas_herk_ex_test f2003)
    hipfort_add_test(rocblas rocblas_trmm_variants f2003)
    hipfort_add_test(rocblas rocblas_trsm_variants f2003)
    hipfort_add_test(rocblas rocblas_axpy_ex_test f2003)
    hipfort_add_test(rocblas rocblas_scal_ex_test f2003)
    hipfort_add_test(rocblas rocblas_set_vector_matrix_test f2003)
    if(NOT HIPFORT_ASSUMED_RANK)
      hipfort_add_test(rocblas set_get_matrix_section f2008)
    endif()
    hipfort_add_test(rocblas rocblas_workspace_test f2003)
    # Untested rocBLAS families (second half): every precision, _64, batched and strided
    # batched form on one small exact problem, plus the _ex, utility and query routines
    hipfort_add_test(rocblas rocblas_swap_variants f2003)
    hipfort_add_test(rocblas rocblas_rot_variants f2003)
    hipfort_add_test(rocblas rocblas_csrot_variants f2003)
    hipfort_add_test(rocblas rocblas_rotg_variants f2003)
    hipfort_add_test(rocblas rocblas_rotmg_variants f2003)
    hipfort_add_test(rocblas rocblas_hemv_variants f2003)
    hipfort_add_test(rocblas rocblas_symv_variants f2003)
    hipfort_add_test(rocblas rocblas_hbmv_variants f2003)
    hipfort_add_test(rocblas rocblas_sbmv_variants f2003)
    hipfort_add_test(rocblas rocblas_hpmv_variants f2003)
    hipfort_add_test(rocblas rocblas_spmv_variants f2003)
    hipfort_add_test(rocblas rocblas_her_variants f2003)
    hipfort_add_test(rocblas rocblas_her2_variants f2003)
    hipfort_add_test(rocblas rocblas_syr_variants f2003)
    hipfort_add_test(rocblas rocblas_syr2_variants f2003)
    hipfort_add_test(rocblas rocblas_hpr_variants f2003)
    hipfort_add_test(rocblas rocblas_hpr2_variants f2003)
    hipfort_add_test(rocblas rocblas_spr_variants f2003)
    hipfort_add_test(rocblas rocblas_spr2_variants f2003)
    hipfort_add_test(rocblas rocblas_trmv_variants f2003)
    hipfort_add_test(rocblas rocblas_tpmv_variants f2003)
    hipfort_add_test(rocblas rocblas_tbmv_variants f2003)
    hipfort_add_test(rocblas rocblas_tbsv_variants f2003)
    hipfort_add_test(rocblas rocblas_trtri_variants f2003)
    hipfort_add_test(rocblas rocblas_gemmt_variants f2003)
    hipfort_add_test(rocblas rocblas_syr2k_variants f2003)
    hipfort_add_test(rocblas rocblas_syrkx_variants f2003)
    hipfort_add_test(rocblas rocblas_her2k_variants f2003)
    hipfort_add_test(rocblas rocblas_herkx_variants f2003)
    hipfort_add_test(rocblas rocblas_mixed_gemv_variants f2003)
    hipfort_add_test(rocblas rocblas_dot_ex_variants f2003)
    hipfort_add_test(rocblas rocblas_nrm2_ex_variants f2003)
    hipfort_add_test(rocblas rocblas_rot_ex_variants f2003)
    hipfort_add_test(rocblas rocblas_trsm_ex_variants f2003)
    hipfort_add_test(rocblas rocblas_syrk_ex_test f2003)
    hipfort_add_test(rocblas rocblas_gemm_strided_batched_ex_test f2003)
    hipfort_add_test(rocblas rocblas_gemm_grouped_batched_ex_test f2003)
    hipfort_add_test(rocblas rocblas_get_vector_matrix_test f2003)
    hipfort_add_test(rocblas rocblas_device_memory_query_test f2003)
    hipfort_add_test(rocblas rocblas_build_info_test f2003)
    hipfort_add_test(rocblas rocblas_device_malloc_test f2003)
  endif()

  if(TARGET hipfort::rocrand)
    hipfort_add_symbol_test(rocrand)
    hipfort_add_test(rocrand mrg32k3a_uniform f2003)
    hipfort_add_test(rocrand mrg32k3a_uniform_double f2003)
    hipfort_add_test(rocrand mrg32k3a_normal f2003)
    hipfort_add_test(rocrand mrg32k3a_normal_double f2003)
    hipfort_add_test(rocrand mtgp32_uniform f2003)
    hipfort_add_test(rocrand mtgp32_uniform_double f2003)
    hipfort_add_test(rocrand mtgp32_normal f2003)
    hipfort_add_test(rocrand mtgp32_normal_double f2003)
    hipfort_add_test(rocrand sobol32_uniform f2003)
    hipfort_add_test(rocrand sobol32_uniform_double f2003)
    hipfort_add_test(rocrand sobol32_normal f2003)
    hipfort_add_test(rocrand sobol32_normal_double f2003)
    hipfort_add_test(rocrand philox_poisson f2003)
    hipfort_add_test(rocrand philox_log_normal f2003)
    hipfort_add_test(rocrand philox_log_normal_double f2003)
    hipfort_add_test(rocrand mrg32k3a_uniform f2008)
    hipfort_add_test(rocrand mrg32k3a_uniform_double f2008)
    hipfort_add_test(rocrand mrg32k3a_normal f2008)
    hipfort_add_test(rocrand mrg32k3a_normal_double f2008)
    hipfort_add_test(rocrand mtgp32_uniform f2008)
    hipfort_add_test(rocrand mtgp32_uniform_double f2008)
    hipfort_add_test(rocrand mtgp32_normal f2008)
    hipfort_add_test(rocrand mtgp32_normal_double f2008)
    hipfort_add_test(rocrand sobol32_uniform f2008)
    hipfort_add_test(rocrand sobol32_uniform_double f2008)
    hipfort_add_test(rocrand sobol32_normal f2008)
    hipfort_add_test(rocrand sobol32_normal_double f2008)
    hipfort_add_test(rocrand philox_poisson f2008)
    hipfort_add_test(rocrand philox_log_normal f2008)
    hipfort_add_test(rocrand philox_log_normal_double f2008)
    hipfort_add_test(rocrand xorwow_uniform f2003)
    hipfort_add_test(rocrand xorwow_normal  f2003)
    hipfort_add_test(rocrand philox_uniform f2003)
    hipfort_add_test(rocrand philox_normal  f2003)
    hipfort_add_test(rocrand xorwow_uniform f2008)
    hipfort_add_test(rocrand xorwow_normal  f2008)
    hipfort_add_test(rocrand philox_uniform f2008)
    hipfort_add_test(rocrand philox_normal  f2008)
    hipfort_add_test(rocrand xorwow_uniform_double f2003)
    hipfort_add_test(rocrand xorwow_normal_double  f2003)
    hipfort_add_test(rocrand philox_uniform_double f2003)
    hipfort_add_test(rocrand philox_normal_double  f2003)
    hipfort_add_test(rocrand xorwow_uniform_double f2008)
    hipfort_add_test(rocrand xorwow_normal_double  f2008)
    hipfort_add_test(rocrand philox_uniform_double f2008)
    hipfort_add_test(rocrand philox_normal_double  f2008)
    hipfort_add_test(rocrand rocrand_version f2003)
    hipfort_add_test(rocrand rocrand_version f2008)
    hipfort_add_test(rocrand rocrand_create_destroy f2003)
    hipfort_add_test(rocrand rocrand_stream f2003)
    hipfort_add_test(rocrand rocrand_generate_variants f2003)
  endif()

  if(TARGET hipfort::hiprand)
    hipfort_add_symbol_test(hiprand)
    hipfort_add_test(hiprand mrg32k3a_uniform f2003)
    hipfort_add_test(hiprand mrg32k3a_uniform_double f2003)
    hipfort_add_test(hiprand mrg32k3a_normal f2003)
    hipfort_add_test(hiprand mrg32k3a_normal_double f2003)
    hipfort_add_test(hiprand mtgp32_uniform f2003)
    hipfort_add_test(hiprand mtgp32_uniform_double f2003)
    hipfort_add_test(hiprand mtgp32_normal f2003)
    hipfort_add_test(hiprand mtgp32_normal_double f2003)
    hipfort_add_test(hiprand sobol32_uniform f2003)
    hipfort_add_test(hiprand sobol32_uniform_double f2003)
    hipfort_add_test(hiprand sobol32_normal f2003)
    hipfort_add_test(hiprand sobol32_normal_double f2003)
    hipfort_add_test(hiprand philox_poisson f2003)
    hipfort_add_test(hiprand philox_log_normal f2003)
    hipfort_add_test(hiprand philox_log_normal_double f2003)
    hipfort_add_test(hiprand mrg32k3a_uniform f2008)
    hipfort_add_test(hiprand mrg32k3a_uniform_double f2008)
    hipfort_add_test(hiprand mrg32k3a_normal f2008)
    hipfort_add_test(hiprand mrg32k3a_normal_double f2008)
    hipfort_add_test(hiprand mtgp32_uniform f2008)
    hipfort_add_test(hiprand mtgp32_uniform_double f2008)
    hipfort_add_test(hiprand mtgp32_normal f2008)
    hipfort_add_test(hiprand mtgp32_normal_double f2008)
    hipfort_add_test(hiprand sobol32_uniform f2008)
    hipfort_add_test(hiprand sobol32_uniform_double f2008)
    hipfort_add_test(hiprand sobol32_normal f2008)
    hipfort_add_test(hiprand sobol32_normal_double f2008)
    hipfort_add_test(hiprand philox_poisson f2008)
    hipfort_add_test(hiprand philox_log_normal f2008)
    hipfort_add_test(hiprand philox_log_normal_double f2008)
    hipfort_add_test(hiprand xorwow_uniform f2003)
    hipfort_add_test(hiprand xorwow_normal  f2003)
    hipfort_add_test(hiprand philox_uniform f2003)
    hipfort_add_test(hiprand philox_normal  f2003)
    hipfort_add_test(hiprand xorwow_uniform f2008)
    hipfort_add_test(hiprand xorwow_normal  f2008)
    hipfort_add_test(hiprand philox_uniform f2008)
    hipfort_add_test(hiprand philox_normal  f2008)
    hipfort_add_test(hiprand xorwow_uniform_double f2003)
    hipfort_add_test(hiprand xorwow_normal_double  f2003)
    hipfort_add_test(hiprand philox_uniform_double f2003)
    hipfort_add_test(hiprand philox_normal_double  f2003)
    hipfort_add_test(hiprand xorwow_uniform_double f2008)
    hipfort_add_test(hiprand xorwow_normal_double  f2008)
    hipfort_add_test(hiprand philox_uniform_double f2008)
    hipfort_add_test(hiprand philox_normal_double  f2008)
    hipfort_add_test(hiprand hiprand_version f2003)
    hipfort_add_test(hiprand hiprand_version f2008)
    hipfort_add_test(hiprand hiprand_create_destroy f2003)
    hipfort_add_test(hiprand hiprand_stream f2003)
    hipfort_add_test(hiprand hiprand_generate_variants f2003)
  endif()

  if(TARGET hipfort::rocfft)
    hipfort_add_symbol_test(rocfft)
    hipfort_add_test(rocfft rocfft f2003)
    hipfort_add_test(rocfft rocfft f2008)
    hipfort_add_test(rocfft rocfft_c2c_1d_z f2003)
    hipfort_add_test(rocfft rocfft_c2c_1d_z f2008)
    hipfort_add_test(rocfft rocfft_c2c_1d_c f2003)
    hipfort_add_test(rocfft rocfft_c2c_1d_c f2008)
    hipfort_add_test(rocfft rocfft_r2c_c2r_1d_d f2003)
    hipfort_add_test(rocfft rocfft_r2c_c2r_1d_d f2008)
    hipfort_add_test(rocfft rocfft_r2c_c2r_1d_s f2003)
    hipfort_add_test(rocfft rocfft_r2c_c2r_1d_s f2008)
    hipfort_add_test(rocfft rocfft_r2c_c2r_1d_inplace_d f2003)
    hipfort_add_test(rocfft rocfft_r2c_c2r_1d_inplace_d f2008)
    hipfort_add_test(rocfft rocfft_c2c_2d_z f2003)
    hipfort_add_test(rocfft rocfft_c2c_2d_z f2008)
    hipfort_add_test(rocfft rocfft_c2c_3d_z f2003)
    hipfort_add_test(rocfft rocfft_c2c_3d_z f2008)
    hipfort_add_test(rocfft rocfft_c2c_1d_batched_z f2003)
    hipfort_add_test(rocfft rocfft_c2c_1d_batched_z f2008)
    hipfort_add_test(rocfft rocfft_c2c_1d_notinplace_z f2003)
    hipfort_add_test(rocfft rocfft_c2c_1d_notinplace_z f2008)
    hipfort_add_test(rocfft rocfft_scale_factor_z f2003)
    hipfort_add_test(rocfft rocfft_scale_factor_z f2008)
    hipfort_add_test(rocfft rocfft_work_buffer_z f2003)
    hipfort_add_test(rocfft rocfft_work_buffer_z f2008)
    hipfort_add_test(rocfft rocfft_stream_z f2003)
    hipfort_add_test(rocfft rocfft_stream_z f2008)
    hipfort_add_test(rocfft rocfft_version f2003)
    hipfort_add_test(rocfft rocfft_version f2008)
    hipfort_add_test(rocfft rocfft_plan_print_z f2003)
    hipfort_add_test(rocfft rocfft_plan_print_z f2008)
    hipfort_add_test(rocfft rocfft_cache_z f2003)
    hipfort_add_test(rocfft rocfft_cache_z f2008)
    hipfort_add_test(rocfft rocfft_callback_z f2003)
    hipfort_add_test(rocfft rocfft_callback_z f2008)
    hipfort_add_test(rocfft rocfft_callback_variants f2003)
    # Single-process multi-GPU field/brick decomposition; skips on < 2 GPUs.
    hipfort_add_test(rocfft rocfft_field_brick_z f2003)
    hipfort_add_test(rocfft rocfft_field_brick_z f2008)
    # Needs two visible GPUs, else exits 77: reported as skipped, not passed.
    foreach(std IN ITEMS f2003 f2008)
      if(TEST hipfort_test_${std}_rocfft_rocfft_field_brick_z)
        set_tests_properties(hipfort_test_${std}_rocfft_rocfft_field_brick_z
          PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
  endif()

  if(TARGET hipfort::rocsolver)
    hipfort_add_symbol_test(rocsolver)
    hipfort_add_test(rocsolver rocsolver_dgeqrf f2003)
    hipfort_add_test(rocsolver rocsolver_dgeqrf f2008)
    hipfort_add_test(rocsolver rocsolver_dsterf f2003)
    hipfort_add_test(rocsolver rocsolver_dsterf f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrf_strided_batched f2003)
    hipfort_add_test(rocsolver rocsolver_dgetrf f2003)
    hipfort_add_test(rocsolver rocsolver_sgeqrf f2003)
    hipfort_add_test(rocsolver rocsolver_cgeqrf f2003)
    hipfort_add_test(rocsolver rocsolver_zgeqrf f2003)
    hipfort_add_test(rocsolver rocsolver_sgetrf f2003)
    hipfort_add_test(rocsolver rocsolver_cgetrf f2003)
    hipfort_add_test(rocsolver rocsolver_zgetrf f2003)
    hipfort_add_test(rocsolver rocsolver_spotrf f2003)
    hipfort_add_test(rocsolver rocsolver_dpotrf f2003)
    hipfort_add_test(rocsolver rocsolver_cpotrf f2003)
    hipfort_add_test(rocsolver rocsolver_zpotrf f2003)
    hipfort_add_test(rocsolver rocsolver_sgetrs f2003)
    hipfort_add_test(rocsolver rocsolver_dgetrs f2003)
    hipfort_add_test(rocsolver rocsolver_cgetrs f2003)
    hipfort_add_test(rocsolver rocsolver_zgetrs f2003)
    hipfort_add_test(rocsolver rocsolver_spotrs f2003)
    hipfort_add_test(rocsolver rocsolver_dpotrs f2003)
    hipfort_add_test(rocsolver rocsolver_cpotrs f2003)
    hipfort_add_test(rocsolver rocsolver_zpotrs f2003)
    hipfort_add_test(rocsolver rocsolver_sgesvd f2003)
    hipfort_add_test(rocsolver rocsolver_dgesvd f2003)
    hipfort_add_test(rocsolver rocsolver_cgesvd f2003)
    hipfort_add_test(rocsolver rocsolver_zgesvd f2003)
    hipfort_add_test(rocsolver rocsolver_ssyevd f2003)
    hipfort_add_test(rocsolver rocsolver_dsyevd f2003)
    hipfort_add_test(rocsolver rocsolver_cheevd f2003)
    hipfort_add_test(rocsolver rocsolver_zheevd f2003)
    hipfort_add_test(rocsolver rocsolver_dgetrf_strided_batched f2008)
    hipfort_add_test(rocsolver rocsolver_sgeqrf f2008)
    hipfort_add_test(rocsolver rocsolver_cgeqrf f2008)
    hipfort_add_test(rocsolver rocsolver_zgeqrf f2008)
    hipfort_add_test(rocsolver rocsolver_sgetrf f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrf f2008)
    hipfort_add_test(rocsolver rocsolver_cgetrf f2008)
    hipfort_add_test(rocsolver rocsolver_zgetrf f2008)
    hipfort_add_test(rocsolver rocsolver_spotrf f2008)
    hipfort_add_test(rocsolver rocsolver_dpotrf f2008)
    hipfort_add_test(rocsolver rocsolver_cpotrf f2008)
    hipfort_add_test(rocsolver rocsolver_zpotrf f2008)
    hipfort_add_test(rocsolver rocsolver_sgetrs f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrs f2008)
    hipfort_add_test(rocsolver rocsolver_cgetrs f2008)
    hipfort_add_test(rocsolver rocsolver_zgetrs f2008)
    hipfort_add_test(rocsolver rocsolver_spotrs f2008)
    hipfort_add_test(rocsolver rocsolver_dpotrs f2008)
    hipfort_add_test(rocsolver rocsolver_cpotrs f2008)
    hipfort_add_test(rocsolver rocsolver_zpotrs f2008)
    hipfort_add_test(rocsolver rocsolver_sgesvd f2008)
    hipfort_add_test(rocsolver rocsolver_dgesvd f2008)
    hipfort_add_test(rocsolver rocsolver_cgesvd f2008)
    hipfort_add_test(rocsolver rocsolver_zgesvd f2008)
    hipfort_add_test(rocsolver rocsolver_ssyevd f2008)
    hipfort_add_test(rocsolver rocsolver_dsyevd f2008)
    hipfort_add_test(rocsolver rocsolver_cheevd f2008)
    hipfort_add_test(rocsolver rocsolver_zheevd f2008)
    hipfort_add_test(rocsolver rocsolver_ssyevdx f2008)
    hipfort_add_test(rocsolver rocsolver_dsyevdx f2008)
    hipfort_add_test(rocsolver rocsolver_cheevdx f2008)
    hipfort_add_test(rocsolver rocsolver_zheevdx f2008)
    hipfort_add_test(rocsolver rocsolver_ssygvd f2008)
    hipfort_add_test(rocsolver rocsolver_dsygvd f2008)
    hipfort_add_test(rocsolver rocsolver_chegvd f2008)
    hipfort_add_test(rocsolver rocsolver_zhegvd f2008)
    hipfort_add_test(rocsolver rocsolver_ssygvdx f2008)
    hipfort_add_test(rocsolver rocsolver_dsygvdx f2008)
    hipfort_add_test(rocsolver rocsolver_chegvdx f2008)
    hipfort_add_test(rocsolver rocsolver_zhegvdx f2008)
    hipfort_add_test(rocsolver rocsolver_ssyevdx f2003)
    hipfort_add_test(rocsolver rocsolver_dsyevdx f2003)
    hipfort_add_test(rocsolver rocsolver_cheevdx f2003)
    hipfort_add_test(rocsolver rocsolver_zheevdx f2003)
    hipfort_add_test(rocsolver rocsolver_ssygvd f2003)
    hipfort_add_test(rocsolver rocsolver_dsygvd f2003)
    hipfort_add_test(rocsolver rocsolver_chegvd f2003)
    hipfort_add_test(rocsolver rocsolver_zhegvd f2003)
    hipfort_add_test(rocsolver rocsolver_ssygvdx f2003)
    hipfort_add_test(rocsolver rocsolver_dsygvdx f2003)
    hipfort_add_test(rocsolver rocsolver_chegvdx f2003)
    hipfort_add_test(rocsolver rocsolver_zhegvdx f2003)
    hipfort_add_test(rocsolver rocsolver_dgesv f2003)
    hipfort_add_test(rocsolver rocsolver_dgesv f2008)
    hipfort_add_test(rocsolver rocsolver_dgetri f2003)
    hipfort_add_test(rocsolver rocsolver_dgetri f2008)
    hipfort_add_test(rocsolver rocsolver_dlatrd f2003)
    hipfort_add_test(rocsolver rocsolver_dlatrd f2008)
    hipfort_add_test(rocsolver rocsolver_dsytrd f2003)
    hipfort_add_test(rocsolver rocsolver_dsytrd f2008)
    hipfort_add_test(rocsolver rocsolver_dlarft f2003)
    hipfort_add_test(rocsolver rocsolver_dlarft f2008)
    hipfort_add_test(rocsolver rocsolver_dtrtri f2003)
    hipfort_add_test(rocsolver rocsolver_dtrtri f2008)
    hipfort_add_test(rocsolver rocsolver_dposv f2003)
    hipfort_add_test(rocsolver rocsolver_dposv f2008)
    hipfort_add_test(rocsolver rocsolver_dsyev f2003)
    hipfort_add_test(rocsolver rocsolver_dsyev f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrf_batched f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrf_npvt f2008)
    hipfort_add_test(rocsolver rocsolver_dgetf2_npvt f2008)
    hipfort_add_test(rocsolver rocsolver_dgetri_npvt f2008)
    hipfort_add_test(rocsolver rocsolver_dsytrf f2003)
    hipfort_add_test(rocsolver rocsolver_dsytrf f2008)
    hipfort_add_test(rocsolver rocsolver_ssytrf f2003)
    hipfort_add_test(rocsolver rocsolver_ssytrf f2008)
    hipfort_add_test(rocsolver rocsolver_csytrf f2003)
    hipfort_add_test(rocsolver rocsolver_csytrf f2008)
    hipfort_add_test(rocsolver rocsolver_zsytrf f2003)
    hipfort_add_test(rocsolver rocsolver_zsytrf f2008)
    hipfort_add_test(rocsolver rocsolver_dsytrs f2003)
    hipfort_add_test(rocsolver rocsolver_dsytrs f2008)
    hipfort_add_test(rocsolver rocsolver_ssytrs f2003)
    hipfort_add_test(rocsolver rocsolver_ssytrs f2008)
    hipfort_add_test(rocsolver rocsolver_csytrs f2003)
    hipfort_add_test(rocsolver rocsolver_csytrs f2008)
    hipfort_add_test(rocsolver rocsolver_zsytrs f2003)
    hipfort_add_test(rocsolver rocsolver_zsytrs f2008)
    hipfort_add_test(rocsolver rocsolver_dsytf2 f2008)
    hipfort_add_test(rocsolver rocsolver_dsteqr f2008)
    hipfort_add_test(rocsolver rocsolver_dstedc f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrf_64 f2008)
    hipfort_add_test(rocsolver rocsolver_dgetf2_64 f2008)
    hipfort_add_test(rocsolver rocsolver_dpotrf_64 f2008)
    hipfort_add_test(rocsolver rocsolver_dpotf2_64 f2008)
    hipfort_add_test(rocsolver rocsolver_dgetf2 f2008)
    hipfort_add_test(rocsolver rocsolver_dpotf2 f2008)
    hipfort_add_test(rocsolver rocsolver_dpotri f2008)
    hipfort_add_test(rocsolver rocsolver_zheev f2008)
    # #411 checklist: gels, syevj/heevj, gesvdj, gebrd, orgqr/ungqr, ormqr/unmqr
    hipfort_add_test(rocsolver rocsolver_sgels f2003)
    hipfort_add_test(rocsolver rocsolver_sgels f2008)
    hipfort_add_test(rocsolver rocsolver_dgels f2003)
    hipfort_add_test(rocsolver rocsolver_dgels f2008)
    hipfort_add_test(rocsolver rocsolver_cgels f2003)
    hipfort_add_test(rocsolver rocsolver_cgels f2008)
    hipfort_add_test(rocsolver rocsolver_zgels f2003)
    hipfort_add_test(rocsolver rocsolver_zgels f2008)
    hipfort_add_test(rocsolver rocsolver_dsyevj f2003)
    hipfort_add_test(rocsolver rocsolver_dsyevj f2008)
    hipfort_add_test(rocsolver rocsolver_ssyevj f2003)
    hipfort_add_test(rocsolver rocsolver_ssyevj f2008)
    hipfort_add_test(rocsolver rocsolver_cheevj f2003)
    hipfort_add_test(rocsolver rocsolver_cheevj f2008)
    hipfort_add_test(rocsolver rocsolver_zheevj f2003)
    hipfort_add_test(rocsolver rocsolver_zheevj f2008)
    hipfort_add_test(rocsolver rocsolver_sgesvdj f2003)
    hipfort_add_test(rocsolver rocsolver_sgesvdj f2008)
    hipfort_add_test(rocsolver rocsolver_dgesvdj f2003)
    hipfort_add_test(rocsolver rocsolver_dgesvdj f2008)
    hipfort_add_test(rocsolver rocsolver_cgesvdj f2003)
    hipfort_add_test(rocsolver rocsolver_cgesvdj f2008)
    hipfort_add_test(rocsolver rocsolver_zgesvdj f2003)
    hipfort_add_test(rocsolver rocsolver_zgesvdj f2008)
    hipfort_add_test(rocsolver rocsolver_sgebrd f2003)
    hipfort_add_test(rocsolver rocsolver_sgebrd f2008)
    hipfort_add_test(rocsolver rocsolver_dgebrd f2003)
    hipfort_add_test(rocsolver rocsolver_dgebrd f2008)
    hipfort_add_test(rocsolver rocsolver_cgebrd f2003)
    hipfort_add_test(rocsolver rocsolver_cgebrd f2008)
    hipfort_add_test(rocsolver rocsolver_zgebrd f2003)
    hipfort_add_test(rocsolver rocsolver_zgebrd f2008)
    hipfort_add_test(rocsolver rocsolver_sorgqr f2003)
    hipfort_add_test(rocsolver rocsolver_sorgqr f2008)
    hipfort_add_test(rocsolver rocsolver_dorgqr f2003)
    hipfort_add_test(rocsolver rocsolver_dorgqr f2008)
    hipfort_add_test(rocsolver rocsolver_cungqr f2003)
    hipfort_add_test(rocsolver rocsolver_cungqr f2008)
    hipfort_add_test(rocsolver rocsolver_zungqr f2003)
    hipfort_add_test(rocsolver rocsolver_zungqr f2008)
    hipfort_add_test(rocsolver rocsolver_sormqr f2003)
    hipfort_add_test(rocsolver rocsolver_sormqr f2008)
    hipfort_add_test(rocsolver rocsolver_dormqr f2003)
    hipfort_add_test(rocsolver rocsolver_dormqr f2008)
    hipfort_add_test(rocsolver rocsolver_cunmqr f2003)
    hipfort_add_test(rocsolver rocsolver_cunmqr f2008)
    hipfort_add_test(rocsolver rocsolver_zunmqr f2003)
    hipfort_add_test(rocsolver rocsolver_zunmqr f2008)
    # Library/handle query routines: the version string and the handle alg mode.
    hipfort_add_test(rocsolver rocsolver_version f2003)
    hipfort_add_test(rocsolver rocsolver_version f2008)
    hipfort_add_test(rocsolver rocsolver_alg_mode f2003)
    hipfort_add_test(rocsolver rocsolver_alg_mode f2008)
    # The values rocSOLVER writes on the GPU, one or one per batch entry, through
    # the array overloads and their _devptr twins; _full_rank and _strided_rank.
    hipfort_add_test(rocsolver rocsolver_dgetrf_info f2008)
    hipfort_add_test(rocsolver rocsolver_dgetrf_strided_batched_info f2008)
    hipfort_add_test(rocsolver rocsolver_dsyevj_sweeps f2008)
    hipfort_add_test(rocsolver rocsolver_dgecon_lange f2008)
    hipfort_add_test(rocsolver rocsolver_zhegvdx_nev f2008)
    # Added in ROCm 10.2
    hipfort_add_test(rocsolver rocsolver_dgehrd f2003)
    hipfort_add_test(rocsolver rocsolver_zgehrd f2003)
    hipfort_add_test(rocsolver rocsolver_dgehrd_batched f2003)
    hipfort_add_test(rocsolver rocsolver_log_toggles f2003)
    hipfort_add_test(rocsolver rocsolver_rfinfo_create_destroy f2003)
    foreach(_t hipfort_test_f2003_rocsolver_rocsolver_rfinfo_create_destroy hipfort_test_f2003_rocsolver_rocsolver_rfinfo_create_destroy_xnack)
      if(TEST ${_t})
        set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
    # Every precision, _64, batched and strided_batched form of the LAPACK
    # families, each in one test per family
    hipfort_add_test(rocsolver rocsolver_getf2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getrf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getf2_npvt_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getrf_npvt_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getrs_variants f2003)
    hipfort_add_test(rocsolver rocsolver_potrs_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sytrs_variants f2003)
    # Before rocSOLVER 3.39 (ROCm 10.3), sytrs gives a wrong solution on its data
    # and the test exits with 77
    foreach(_t hipfort_test_f2003_rocsolver_rocsolver_sytrs_variants hipfort_test_f2003_rocsolver_rocsolver_sytrs_variants_xnack)
      if(TEST ${_t})
        set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
    hipfort_add_test(rocsolver rocsolver_gesv_variants f2003)
    hipfort_add_test(rocsolver rocsolver_posv_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getri_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getri_npvt_variants f2003)
    hipfort_add_test(rocsolver rocsolver_potri_variants f2003)
    hipfort_add_test(rocsolver rocsolver_trtri_variants f2003)
    hipfort_add_test(rocsolver rocsolver_geqrf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_geqr2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_geqlf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_geql2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gelqf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gelq2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gerq2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_potf2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_potrf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_cholqr_test f2003)
    hipfort_add_test(rocsolver rocsolver_syev_variants f2003)
    hipfort_add_test(rocsolver rocsolver_heev_variants f2003)
    hipfort_add_test(rocsolver rocsolver_syevd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_heevd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_syevdx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_heevdx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_syevj_variants f2003)
    hipfort_add_test(rocsolver rocsolver_heevj_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygvd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_hegvd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygvdx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_hegvdx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gesvd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gesvdj_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gebrd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gebd2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gehrd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gehd2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sytrd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gels_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sytf2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sytrf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_lange_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gecon_variants f2003)
    hipfort_add_test(rocsolver rocsolver_larft_variants f2003)
    hipfort_add_test(rocsolver rocsolver_latrd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_stedc_variants f2003)
    hipfort_add_test(rocsolver rocsolver_steqr_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sterf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_bdsqr_test f2003)
    hipfort_add_test(rocsolver rocsolver_bdsvdx_test f2003)
    hipfort_add_test(rocsolver rocsolver_geblttrf_npvt_test f2003)
    hipfort_add_test(rocsolver rocsolver_csrrf_test f2003)
    hipfort_add_test(rocsolver rocsolver_set_rfinfo_mode_test f2003)
    # The refactorization info needs rocSPARSE; without it these exit with 77
    foreach(_s rocsolver_csrrf_test rocsolver_set_rfinfo_mode_test)
      foreach(_t hipfort_test_f2003_rocsolver_${_s} hipfort_test_f2003_rocsolver_${_s}_xnack)
        if(TEST ${_t})
          set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
        endif()
      endforeach()
    endforeach()
    # Precisions and batched forms of the remaining LAPACK and auxiliary families
    hipfort_add_test(rocsolver rocsolver_getrs_npvt_variants f2003)
    hipfort_add_test(rocsolver rocsolver_getri_outofplace_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gerqf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gesdd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_gesvdx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sytd2_hetd2_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygst_hegst_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygv_hegv_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygvj_hegvj_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygvdj_hegvdj_variants f2003)
    hipfort_add_test(rocsolver rocsolver_sygvx_hegvx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_syevx_heevx_variants f2003)
    hipfort_add_test(rocsolver rocsolver_syevdj_heevdj_variants f2003)
    hipfort_add_test(rocsolver rocsolver_stebz_stein_test f2003)
    hipfort_add_test(rocsolver rocsolver_org2r_orm2r_variants f2003)
    hipfort_add_test(rocsolver rocsolver_orgql_ormql_variants f2003)
    hipfort_add_test(rocsolver rocsolver_orglq_ormlq_variants f2003)
    hipfort_add_test(rocsolver rocsolver_orgbr_ormbr_variants f2003)
    hipfort_add_test(rocsolver rocsolver_orgtr_ormtr_variants f2003)
    hipfort_add_test(rocsolver rocsolver_labrd_variants f2003)
    hipfort_add_test(rocsolver rocsolver_lacgv_variants f2003)
    hipfort_add_test(rocsolver rocsolver_larf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_larfb_variants f2003)
    hipfort_add_test(rocsolver rocsolver_larfg_variants f2003)
    hipfort_add_test(rocsolver rocsolver_lasr_variants f2003)
    hipfort_add_test(rocsolver rocsolver_laswp_variants f2003)
    hipfort_add_test(rocsolver rocsolver_lasyf_variants f2003)
    hipfort_add_test(rocsolver rocsolver_lauum_variants f2003)
  endif()

  if(TARGET hipfort::rocsparse)
    hipfort_add_symbol_test(rocsparse)
    hipfort_add_test(rocsparse ddoti f2003)
    hipfort_add_test(rocsparse ddoti_typed f2003)
    hipfort_add_test(rocsparse rocsparse_handle_create f2003)
    hipfort_add_test(rocsparse ddoti f2008)
    hipfort_add_test(rocsparse rocsparse_sgthr f2003)
    hipfort_add_test(rocsparse rocsparse_sgthr f2008)
    hipfort_add_test(rocsparse rocsparse_dgthr f2003)
    hipfort_add_test(rocsparse rocsparse_dgthr f2008)
    hipfort_add_test(rocsparse rocsparse_cgthr f2003)
    hipfort_add_test(rocsparse rocsparse_cgthr f2008)
    hipfort_add_test(rocsparse rocsparse_zgthr f2003)
    hipfort_add_test(rocsparse rocsparse_zgthr f2008)
    hipfort_add_test(rocsparse rocsparse_ssctr f2003)
    hipfort_add_test(rocsparse rocsparse_ssctr f2008)
    hipfort_add_test(rocsparse rocsparse_dsctr f2003)
    hipfort_add_test(rocsparse rocsparse_dsctr f2008)
    hipfort_add_test(rocsparse rocsparse_csctr f2003)
    hipfort_add_test(rocsparse rocsparse_csctr f2008)
    hipfort_add_test(rocsparse rocsparse_zsctr f2003)
    hipfort_add_test(rocsparse rocsparse_zsctr f2008)
    hipfort_add_test(rocsparse rocsparse_coo2csr f2003)
    hipfort_add_test(rocsparse rocsparse_coo2csr f2008)
    hipfort_add_test(rocsparse rocsparse_sgemvi f2003)
    hipfort_add_test(rocsparse rocsparse_sgemvi f2008)
    hipfort_add_test(rocsparse rocsparse_dgemvi f2003)
    hipfort_add_test(rocsparse rocsparse_dgemvi_typed f2003)
    hipfort_add_test(rocsparse rocsparse_dgemvi f2008)
    hipfort_add_test(rocsparse rocsparse_cgemvi f2003)
    hipfort_add_test(rocsparse rocsparse_cgemvi f2008)
    hipfort_add_test(rocsparse rocsparse_zgemvi f2003)
    hipfort_add_test(rocsparse rocsparse_zgemvi f2008)
    hipfort_add_test(rocsparse rocsparse_sbsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_sbsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_dbsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_dbsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_cbsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_cbsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_zbsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_zbsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_sgebsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_sgebsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_dgebsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_dgebsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_cgebsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_cgebsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_zgebsrmv f2003)
    hipfort_add_test(rocsparse rocsparse_zgebsrmv f2008)
    hipfort_add_test(rocsparse rocsparse_scsrilu0 f2003)
    hipfort_add_test(rocsparse rocsparse_scsrilu0 f2008)
    hipfort_add_test(rocsparse rocsparse_scsric0 f2003)
    hipfort_add_test(rocsparse rocsparse_scsric0 f2008)
    hipfort_add_test(rocsparse rocsparse_dcsrilu0 f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrilu0 f2008)
    hipfort_add_test(rocsparse rocsparse_ccsrilu0 f2003)
    hipfort_add_test(rocsparse rocsparse_ccsrilu0 f2008)
    hipfort_add_test(rocsparse rocsparse_zcsrilu0 f2003)
    hipfort_add_test(rocsparse rocsparse_zcsrilu0 f2008)
    hipfort_add_test(rocsparse rocsparse_dcsric0 f2003)
    hipfort_add_test(rocsparse rocsparse_dcsric0 f2008)
    hipfort_add_test(rocsparse rocsparse_ccsric0 f2003)
    hipfort_add_test(rocsparse rocsparse_ccsric0 f2008)
    hipfort_add_test(rocsparse rocsparse_zcsric0 f2003)
    hipfort_add_test(rocsparse rocsparse_zcsric0 f2008)
    hipfort_add_test(rocsparse rocsparse_spildlt0 f2003)
    hipfort_add_test(rocsparse rocsparse_spildlt0 f2008)
    hipfort_add_test(rocsparse rocsparse_csr2coo f2008)
    hipfort_add_test(rocsparse rocsparse_sgtsv f2008)
    hipfort_add_test(rocsparse rocsparse_scsr2csc f2008)
    hipfort_add_test(rocsparse rocsparse_dcsr2csc f2008)
    hipfort_add_test(rocsparse rocsparse_ccsr2csc f2008)
    hipfort_add_test(rocsparse rocsparse_zcsr2csc f2008)
    hipfort_add_test(rocsparse rocsparse_sspmm f2008)
    hipfort_add_test(rocsparse rocsparse_dspmm f2008)
    hipfort_add_test(rocsparse rocsparse_cspmm f2008)
    hipfort_add_test(rocsparse rocsparse_zspmm f2008)
    hipfort_add_test(rocsparse rocsparse_sspmv f2008)
    hipfort_add_test(rocsparse rocsparse_dspmv f2008)
    hipfort_add_test(rocsparse rocsparse_cspmv f2008)
    hipfort_add_test(rocsparse rocsparse_zspmv f2008)
    hipfort_add_test(rocsparse rocsparse_ssddmm f2008)
    hipfort_add_test(rocsparse rocsparse_dsddmm f2008)
    hipfort_add_test(rocsparse rocsparse_csddmm f2008)
    hipfort_add_test(rocsparse rocsparse_zsddmm f2008)
    hipfort_add_test(rocsparse rocsparse_scsrgemm f2008)
    hipfort_add_test(rocsparse rocsparse_dcsrgemm f2008)
    hipfort_add_test(rocsparse rocsparse_ccsrgemm f2008)
    hipfort_add_test(rocsparse rocsparse_zcsrgemm f2008)
    hipfort_add_test(rocsparse rocsparse_scsrgeam f2008)
    hipfort_add_test(rocsparse rocsparse_dcsrgeam f2008)
    hipfort_add_test(rocsparse rocsparse_ccsrgeam f2008)
    hipfort_add_test(rocsparse rocsparse_zcsrgeam f2008)
    hipfort_add_test(rocsparse rocsparse_scsrgeam f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrgeam f2003)
    hipfort_add_test(rocsparse rocsparse_ccsrgeam f2003)
    hipfort_add_test(rocsparse rocsparse_zcsrgeam f2003)
    hipfort_add_test(rocsparse rocsparse_ssptrsv f2008)
    hipfort_add_test(rocsparse rocsparse_dsptrsv f2008)
    hipfort_add_test(rocsparse rocsparse_csptrsv f2008)
    hipfort_add_test(rocsparse rocsparse_zsptrsv f2008)
    hipfort_add_test(rocsparse rocsparse_ssptrsm f2008)
    hipfort_add_test(rocsparse rocsparse_dsptrsm f2008)
    hipfort_add_test(rocsparse rocsparse_csptrsm f2008)
    hipfort_add_test(rocsparse rocsparse_zsptrsm f2008)
    hipfort_add_test(rocsparse zgpsv_interleaved_batch f2003)
    hipfort_add_test(rocsparse zgpsv_interleaved_batch f2008)
    hipfort_add_test(rocsparse rocsparse_csr2coo f2003)
    hipfort_add_test(rocsparse rocsparse_scsr2csc f2003)
    hipfort_add_test(rocsparse rocsparse_dcsr2csc f2003)
    hipfort_add_test(rocsparse rocsparse_ccsr2csc f2003)
    hipfort_add_test(rocsparse rocsparse_zcsr2csc f2003)
    hipfort_add_test(rocsparse rocsparse_sspmm f2003)
    hipfort_add_test(rocsparse rocsparse_dspmm f2003)
    hipfort_add_test(rocsparse rocsparse_cspmm f2003)
    hipfort_add_test(rocsparse rocsparse_zspmm f2003)
    hipfort_add_test(rocsparse rocsparse_ssddmm f2003)
    hipfort_add_test(rocsparse rocsparse_dsddmm f2003)
    hipfort_add_test(rocsparse rocsparse_csddmm f2003)
    hipfort_add_test(rocsparse rocsparse_zsddmm f2003)
    hipfort_add_test(rocsparse rocsparse_sspmv f2003)
    hipfort_add_test(rocsparse rocsparse_dspmv f2003)
    hipfort_add_test(rocsparse rocsparse_cspmv f2003)
    hipfort_add_test(rocsparse rocsparse_zspmv f2003)
    hipfort_add_test(rocsparse rocsparse_scsrgemm f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrgemm f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrgemm_typed f2003)
    hipfort_add_test(rocsparse rocsparse_ccsrgemm f2003)
    hipfort_add_test(rocsparse rocsparse_zcsrgemm f2003)
    hipfort_add_test(rocsparse rocsparse_ssptrsv f2003)
    hipfort_add_test(rocsparse rocsparse_dsptrsv f2003)
    hipfort_add_test(rocsparse rocsparse_csptrsv f2003)
    hipfort_add_test(rocsparse rocsparse_zsptrsv f2003)
    hipfort_add_test(rocsparse rocsparse_ssptrsm f2003)
    hipfort_add_test(rocsparse rocsparse_dsptrsm f2003)
    hipfort_add_test(rocsparse rocsparse_csptrsm f2003)
    hipfort_add_test(rocsparse rocsparse_zsptrsm f2003)

    # Device pointer mode variants, see the hipblas block above. The spmv/spmm/
    # sddmm ones pass the scalars to every stage (buffer_size -> preprocess ->
    # compute), which also proves no stage dereferences them on the host.
    hipfort_add_test(rocsparse rocsparse_cbsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_ccsrgeam_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_ccsrgemm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_cgebsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_cgemvi_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_csddmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_cspmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_cspmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_csptrsm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_csptrsv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dbsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrgeam_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrgemm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dgebsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dgemvi_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dsddmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dspmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dspmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dsptrsm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_dsptrsv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_sbsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_scsrgeam_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_scsrgemm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_sgebsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_sgemvi_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_ssddmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_sspmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_sspmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_ssptrsm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_ssptrsv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zbsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zcsrgeam_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zcsrgemm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zgebsrmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zgemvi_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zsddmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zspmm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zspmv_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zsptrsm_devptr f2003)
    hipfort_add_test(rocsparse rocsparse_zsptrsv_devptr f2003)
    # Library/descriptor query routines: version and git revision, handle
    # pointer mode, and the descriptor getters that return the values the
    # descriptor was built with.
    hipfort_add_test(rocsparse rocsparse_version f2003)
    hipfort_add_test(rocsparse rocsparse_version f2008)
    hipfort_add_test(rocsparse rocsparse_pointer_mode f2003)
    hipfort_add_test(rocsparse rocsparse_pointer_mode f2008)
    hipfort_add_test(rocsparse rocsparse_descr_get f2003)
    hipfort_add_test(rocsparse rocsparse_descr_get f2008)
    # A size query's host size_t output; getters' host outputs
    hipfort_add_test(rocsparse rocsparse_dgebsr2gebsc_buffer_size_host f2008)
    hipfort_add_test(rocsparse rocsparse_spmat_get_size_getter f2008)
    # Nullable arguments: buffer_size of the generic routines and boost_tol/
    # boost_val of csrilu0_numeric_boost as optional arguments of the typed
    # forms, reordering of csrcolor through the _devptr overloads.
    hipfort_add_test(rocsparse rocsparse_dspmv_buffer_size_opt f2003)
    hipfort_add_test(rocsparse rocsparse_ddense_to_sparse_buffer_size_opt f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrilu0_numeric_boost_opt f2003)
    hipfort_add_test(rocsparse rocsparse_dcsrcolor_reordering_devptr f2008)
    # Added in ROCm 10.2
    hipfort_add_test(rocsparse rocsparse_spsort f2003)
    hipfort_add_test(rocsparse rocsparse_dnmat_copy_transpose f2003)
    # Descriptor create/destroy, debug toggles, status names and handle stream
    hipfort_add_test(rocsparse rocsparse_spmat_create_destroy f2003)
    hipfort_add_test(rocsparse rocsparse_algo_descr_create_destroy f2003)
    hipfort_add_test(rocsparse rocsparse_debug_toggles f2003)
    hipfort_add_test(rocsparse rocsparse_status_stream f2003)
    # Other precisions, stages and aux routines of families with no test:
    # level 1, descriptor accessors, check_matrix, conversions, legacy mv/mm
    # and triangular solves, preconditioners, tridiagonal solvers, generic stages.
    hipfort_add_test(rocsparse rocsparse_level1_variants f2003)
    hipfort_add_test(rocsparse rocsparse_generic_level1_test f2003)
    hipfort_add_test(rocsparse rocsparse_aux_test f2003)
    hipfort_add_test(rocsparse rocsparse_spmat_accessors_test f2003)
    hipfort_add_test(rocsparse rocsparse_blocked_accessors_test f2003)
    hipfort_add_test(rocsparse rocsparse_dense_accessors_test f2003)
    hipfort_add_test(rocsparse rocsparse_check_matrix_variants f2003)
    hipfort_add_test(rocsparse rocsparse_check_matrix_block_variants f2003)
    hipfort_add_test(rocsparse rocsparse_dense_conversion_variants f2003)
    hipfort_add_test(rocsparse rocsparse_compress_variants f2003)
    hipfort_add_test(rocsparse rocsparse_prune_variants f2003)
    hipfort_add_test(rocsparse rocsparse_sort_test f2003)
    hipfort_add_test(rocsparse rocsparse_generic_conversion_test f2003)
    hipfort_add_test(rocsparse rocsparse_bsr_conversion_variants f2003)
    hipfort_add_test(rocsparse rocsparse_gebsr_conversion_variants f2003)
    hipfort_add_test(rocsparse rocsparse_ell_hyb_conversion_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrpad_value_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csrmv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_coo_ell_hyb_mv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrxmv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_mm_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csrcolor_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csrsv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csrsm_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrsv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrsm_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csritsv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsric0_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrilu0_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csrilu0_boost_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csric0_csrilu0_aux_test f2003)
    hipfort_add_test(rocsparse rocsparse_csritilu0_variants f2003)
    hipfort_add_test(rocsparse rocsparse_gtsv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_gtsv_batch_variants f2003)
    hipfort_add_test(rocsparse rocsparse_gpsv_variants f2003)
    hipfort_add_test(rocsparse rocsparse_csrgemm_stages_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrgeam_variants f2003)
    hipfort_add_test(rocsparse rocsparse_bsrgemm_variants f2003)
    hipfort_add_test(rocsparse rocsparse_sptrsv_sptrsm_stage_test f2003)
    hipfort_add_test(rocsparse rocsparse_spic0_spilu0_test f2003)
    hipfort_add_test(rocsparse rocsparse_spgeam_test f2003)
    hipfort_add_test(rocsparse rocsparse_spgemm_test f2003)
    hipfort_add_test(rocsparse rocsparse_spitsv_test f2003)
    hipfort_add_test(rocsparse rocsparse_v2_spmv_test f2003)
    hipfort_add_test(rocsparse rocsparse_spmv_set_extra_test f2003)
  endif()

  # HIP runtime API tests: device management, streams, events, memset,
  # asynchronous copies, unified-memory hints and the module/kernel API.
  if(TARGET hipfort::hip)
    hipfort_add_symbol_test(hip)
    hipfort_add_test(hip device_management f2003)
    hipfort_add_test(hip stream f2003)
    hipfort_add_test(hip event f2003)
    hipfort_add_test(hip memset f2003)
    hipfort_add_test(hip memcpy_async f2003)
    hipfort_add_test(hip memcpy2d f2003)
    hipfort_add_test(hip memcpy2d f2008)
    hipfort_add_test(hip malloc_managed f2003)
    hipfort_add_test(hip malloc_managed f2008)
    hipfort_add_test(hip malloc_negative f2008)
    hipfort_add_test(hip size_overflow f2008)
    hipfort_add_test(hip host_malloc f2003)
    hipfort_add_test(hip host_malloc f2008)
    hipfort_add_test(hip malloc_lbounds f2008)
    hipfort_add_test(hip malloc_source_lbounds f2008)
    hipfort_add_test(hip malloc_failure f2008)
    hipfort_add_test(hip host_register f2003)
    # Allocates 4 GiB on the device, and exits 77 (skipped) when it cannot.
    hipfort_add_test(hip malloc_mold_large f2008)
    foreach(_t hipfort_test_f2008_hip_malloc_mold_large hipfort_test_f2008_hip_malloc_mold_large_xnack)
      if(TEST ${_t})
        set_tests_properties(${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
    hipfort_add_test(hip graph f2003)
    hipfort_add_test(hip graph_nodes f2003)
    hipfort_add_test(hip graph_memset_node f2003)
    hipfort_add_test(hip peer_access f2003)
    # Copies between two GPUs; exits 77 (skipped) with fewer than two.
    hipfort_add_test(hip peer_copy f2003)
    if(TEST hipfort_test_f2003_hip_peer_copy)
      set_tests_properties(hipfort_test_f2003_hip_peer_copy PROPERTIES SKIP_RETURN_CODE 77)
    endif()
    hipfort_add_test(hip graph_empty_node f2003)
    hipfort_add_test(hip stream_flags f2003)
    hipfort_add_test(hip stream_callback f2003)
    hipfort_add_test(hip event_timing f2003)
    hipfort_add_test(hip memory_ops f2003)
    hipfort_add_test(hip device_properties f2003)
    hipfort_add_test(hip error_version f2003)
    hipfort_add_test(hip types_default f2003)
    # hipblasCheck on a failing status: it must name the status, then stop. The
    # nvptx build reports CUDA statuses, which the HIP names do not describe, so
    # it prints the code alone, and HIPBLAS_STATUS_INVALID_VALUE there carries
    # cuBLAS's value, 7. PASS_REGULAR_EXPRESSION replaces the exit-status check,
    # so the stop is not a failure here.
    hipfort_add_test(hip check_message f2003)
    if(_hipfort_cuda_backend)
      set(_hipfort_check_regex "HIPBLAS ERROR: code = +7")
    else()
      set(_hipfort_check_regex "HIPBLAS ERROR: HIPBLAS_STATUS_INVALID_VALUE \\(code 3\\)")
    endif()
    set_tests_properties(hipfort_test_f2003_hip_check_message PROPERTIES
      PASS_REGULAR_EXPRESSION "${_hipfort_check_regex}"
      FAIL_REGULAR_EXPRESSION "FAILED!")
    hipfort_add_test(hip pointer_attributes f2003)
    hipfort_add_test(hip mem_advise f2003)
    if(TEST hipfort_test_f2003_hip_mem_advise)
      set_tests_properties(hipfort_test_f2003_hip_mem_advise PROPERTIES SKIP_RETURN_CODE 77)
    endif()
    hipfort_add_test(hip virtual_memory f2003)
    hipfort_add_test(hip cache_config f2003)
    hipfort_add_test(hip mem_pool f2003)
    # Exit 77 (skipped) without memory pools, or without managed memory.
    foreach(_t f2003_hip_mem_pool f2003_hip_malloc_managed f2008_hip_malloc_managed)
      if(TEST hipfort_test_${_t})
        set_tests_properties(hipfort_test_${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()
    hipfort_add_test(hip stream_capture_info f2003)
    # The _spt forms take their base routine's optional arguments
    hipfort_add_test(hip stream_capture_info_spt_opt f2003)
    hipfort_add_test(hip rdma_flush f2003)
    hipfort_add_test(hip pointer_attributes f2008)
    hipfort_add_test(hip mem_advise f2008)
    if(TEST hipfort_test_f2008_hip_mem_advise)
      set_tests_properties(hipfort_test_f2008_hip_mem_advise PROPERTIES SKIP_RETURN_CODE 77)
    endif()
    hipfort_add_test(hip object_create_destroy f2003)
    # Arrays, textures and surfaces exit 77 (skipped) without image support.
    hipfort_add_test(hip array_texture_surface f2003)
    if(TEST hipfort_test_f2003_hip_array_texture_surface)
      set_tests_properties(hipfort_test_f2003_hip_array_texture_surface PROPERTIES SKIP_RETURN_CODE 77)
    endif()
    hipfort_add_test(hip context_stream_ext f2003)
    hipfort_add_test(hip drv_error_strings f2003)
    hipfort_add_test(hip ext_logging f2003)
    hipfort_add_test(hip hip_device_variants f2003)
    hipfort_add_test(hip hip_mem_pool_variants f2003)
    hipfort_add_test(hip hip_memcpy_variants f2003)
    hipfort_add_test(hip hip_memset_variants f2003)
    hipfort_add_test(hip hip_host_memory_variants f2003)
    hipfort_add_test(hip hip_managed_variants f2003)
    hipfort_add_test(hip hip_stream_spt_variants f2003)
    hipfort_add_test(hip hip_stream_event_variants f2003)
    hipfort_add_test(hip hip_stream_value_variants f2003)
    hipfort_add_test(hip hip_stream_capture_deps_variants f2003)
    hipfort_add_test(hip hip_graph_exec_variants f2003)
    hipfort_add_test(hip hip_graph_node_variants f2003)
    hipfort_add_test(hip hip_array_variants f2003)
    hipfort_add_test(hip hip_texture_query_variants f2003)
    hipfort_add_test(hip hip_execution_ctx_variants f2003)
    hipfort_add_test(hip hip_batch_memop_variants f2003)
    hipfort_add_test(hip hip_memcpy_batch_variants f2003)
    hipfort_add_test(hip hip_prefetch_batch_variants f2003)
    hipfort_add_test(hip hip_vmm_query_variants f2003)
    hipfort_add_test(hip hip_entry_point_variants f2003)
    # Exit 77 when the device lacks memory pools, concurrent managed access,
    # stream wait-value or image support: reported as skipped, not passed.
    foreach(_t hip_mem_pool_variants hip_managed_variants hip_stream_value_variants hip_array_variants hip_texture_query_variants
               hip_batch_memop_variants hip_prefetch_batch_variants)
      foreach(_n hipfort_test_f2003_hip_${_t} hipfort_test_f2003_hip_${_t}_xnack)
        if(TEST ${_n})
          set_tests_properties(${_n} PROPERTIES SKIP_RETURN_CODE 77)
        endif()
      endforeach()
    endforeach()

    # The hipModule* entry points need a real GPU kernel, so this test loads a
    # standalone code object built from the existing vecadd source. hipcc builds
    # it for AMD, hence the ROCm-backend guard.
    find_package(hip QUIET PATHS ${ROCM_PATH})
    find_program(HIPFORT_HIPCC hipcc HINTS ${ROCM_PATH}/bin)
    if(HIPFORT_HIPCC AND HIPFORT_OFFLOAD_ARCH AND HIP_PLATFORM STREQUAL "amd"
       AND NOT _hipfort_cuda_backend)
      # The custom command does not see the HIP compile options set at the top
      # of this file, so it repeats the -isystem; --rocm-path takes the device
      # libraries from ROCM_PATH too.
      set(_hipfort_code_object "${CMAKE_CURRENT_BINARY_DIR}/vecadd_kernel.co")
      add_custom_command(
        OUTPUT "${_hipfort_code_object}"
        COMMAND ${HIPFORT_HIPCC} --genco --offload-arch=${HIPFORT_OFFLOAD_ARCH}
                --rocm-path=${ROCM_PATH} -isystem ${ROCM_PATH}/include
                "${CMAKE_CURRENT_SOURCE_DIR}/f2003/vecadd/hip_implementation.cpp"
                -o "${_hipfort_code_object}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/f2003/vecadd/hip_implementation.cpp"
        COMMENT "Building the HIP code object used by the module_kernel tests")
      add_custom_target(hipfort_test_code_object DEPENDS "${_hipfort_code_object}")
      hipfort_add_test(hip module_kernel f2003)
      add_dependencies(hipfort_test_f2003_hip_module_kernel hipfort_test_code_object)
      set_tests_properties(hipfort_test_f2003_hip_module_kernel PROPERTIES
        ENVIRONMENT "HIPFORT_TEST_CODE_OBJECT=${_hipfort_code_object}")
      # The same kernel in a graph kernel node and launched cooperatively
      hipfort_add_test(hip module_kernel_graph f2003)
      add_dependencies(hipfort_test_f2003_hip_module_kernel_graph hipfort_test_code_object)
      set_tests_properties(hipfort_test_f2003_hip_module_kernel_graph PROPERTIES
        ENVIRONMENT "HIPFORT_TEST_CODE_OBJECT=${_hipfort_code_object}")
      # hipLibrary* on the same code object, and the module behind the library
      hipfort_add_test(hip library_module f2003)
      add_dependencies(hipfort_test_f2003_hip_library_module hipfort_test_code_object)
      set_tests_properties(hipfort_test_f2003_hip_library_module PROPERTIES
        ENVIRONMENT "HIPFORT_TEST_CODE_OBJECT=${_hipfort_code_object}")
      # hipModuleLoadData*, hipLibraryLoadData and the kernel, global and
      # managed queries on a code object with a device global and a managed
      # variable. Exits 77 (skipped) without managed memory.
      set(_hipfort_symbol_code_object "${CMAKE_CURRENT_BINARY_DIR}/symbol_kernel.co")
      add_custom_command(
        OUTPUT "${_hipfort_symbol_code_object}"
        COMMAND ${HIPFORT_HIPCC} --genco --offload-arch=${HIPFORT_OFFLOAD_ARCH}
                --rocm-path=${ROCM_PATH} -isystem ${ROCM_PATH}/include
                -DHIPFORT_TEST_MANAGED
                "${CMAKE_CURRENT_SOURCE_DIR}/f2003/hip/symbol_kernel.cpp"
                -o "${_hipfort_symbol_code_object}"
        DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/f2003/hip/symbol_kernel.cpp"
        COMMENT "Building the HIP code object used by hip_library_data_variants")
      add_custom_target(hipfort_test_symbol_code_object DEPENDS "${_hipfort_symbol_code_object}")
      hipfort_add_test(hip hip_library_data_variants f2003)
      add_dependencies(hipfort_test_f2003_hip_hip_library_data_variants hipfort_test_symbol_code_object)
      set_tests_properties(hipfort_test_f2003_hip_hip_library_data_variants PROPERTIES
        ENVIRONMENT "HIPFORT_TEST_SYMBOL_CODE_OBJECT=${_hipfort_symbol_code_object}"
        SKIP_RETURN_CODE 77)
    endif()
  endif()

  # vecadd mixes a Fortran driver with a HIP C++ kernel, so it needs the HIP
  # language enabled rather than the plain hipfort_add_test() helper.
  include(CheckLanguage)
  check_language(HIP)
  if(CMAKE_HIP_COMPILER AND HIPFORT_OFFLOAD_ARCH)
    enable_language(HIP)
    foreach(std IN ITEMS f2003 f2008)
      # The f2008 vecadd test needs the f2008 interfaces, which a C-binding
      # build and the Intel compilers do not have (see
      # HIPFORT_USE_FPOINTER_INTERFACES in lib/CMakeLists.txt).
      if(std STREQUAL "f2008" AND (NOT HIPFORT_USE_FPOINTER_INTERFACES OR
                                   CMAKE_Fortran_COMPILER_ID MATCHES "Intel"))
        continue()
      endif()
      # f2003 tests use .f03, f2008 tests use .f08 to match the target standard.
      if(std STREQUAL "f2008")
        set(ext "f08")
      else()
        set(ext "f03")
      endif()
      set(vecadd_target hipfort_test_${std}_vecadd_main)
      add_executable(${vecadd_target}
        ${std}/vecadd/main.${ext}
        ${std}/vecadd/hip_implementation.cpp)
      set_source_files_properties(${std}/vecadd/main.${ext} PROPERTIES LANGUAGE Fortran)
      set_source_files_properties(${std}/vecadd/hip_implementation.cpp PROPERTIES LANGUAGE HIP)
      target_link_libraries(${vecadd_target} PRIVATE hipfort::hip)
      set_target_properties(${vecadd_target}
        PROPERTIES
          LINKER_LANGUAGE Fortran
          POSITION_INDEPENDENT_CODE ON)
      # the tests call EXIT, which is a GNU extension in gfortran
      target_compile_options(${vecadd_target} PRIVATE $<$<COMPILE_LANG_AND_ID:Fortran,GNU>:-std=gnu>)
      add_test(NAME ${vecadd_target} COMMAND ${vecadd_target})
      if(HIPFORT_XNACK_MATRIX)
        set_tests_properties(${vecadd_target} PROPERTIES ENVIRONMENT "HSA_XNACK=0")
        add_test(NAME ${vecadd_target}_xnack COMMAND ${vecadd_target})
        set_tests_properties(${vecadd_target}_xnack PROPERTIES ENVIRONMENT "HSA_XNACK=1")
      endif()
    endforeach()
  endif()

  # hipOccupancy* and hipLaunchCooperativeKernel take the host stub of a kernel.
  # Like module_kernel, these need the ROCm backend: the kernel is built for AMD.
  if(CMAKE_HIP_COMPILER AND HIPFORT_OFFLOAD_ARCH AND TARGET hipfort::hip
     AND HIP_PLATFORM STREQUAL "amd" AND NOT _hipfort_cuda_backend)
    foreach(kernel_test IN ITEMS occupancy cooperative_launch)
      hipfort_add_test(hip ${kernel_test} f2003)
      # Exits 77 (skipped) on a device without the feature it exercises.
      set_tests_properties(hipfort_test_f2003_hip_${kernel_test} PROPERTIES SKIP_RETURN_CODE 77)
      target_sources(hipfort_test_f2003_hip_${kernel_test}
        PRIVATE f2003/vecadd/hip_implementation.cpp)
      set_source_files_properties(f2003/vecadd/hip_implementation.cpp
        PROPERTIES LANGUAGE HIP)
      set_target_properties(hipfort_test_f2003_hip_${kernel_test}
        PROPERTIES
          LINKER_LANGUAGE Fortran
          POSITION_INDEPENDENT_CODE ON)
    endforeach()
    # Copies to and from a device global, and the launch, attribute and kernel
    # node routines on its kernel; both link the HIP source defining them.
    foreach(kernel_test IN ITEMS hip_symbol_variants hip_launch_variants)
      hipfort_add_test(hip ${kernel_test} f2003)
      target_sources(hipfort_test_f2003_hip_${kernel_test}
        PRIVATE f2003/hip/symbol_kernel.cpp)
      set_source_files_properties(f2003/hip/symbol_kernel.cpp
        PROPERTIES LANGUAGE HIP)
      set_target_properties(hipfort_test_f2003_hip_${kernel_test}
        PROPERTIES
          LINKER_LANGUAGE Fortran
          POSITION_INDEPENDENT_CODE ON)
    endforeach()
  endif()

  if(TARGET hipfort::roctx)
    hipfort_add_symbol_test(roctx)
    hipfort_add_test(roctx roctx_variants f2003)
    include(CheckLanguage)
    check_language(HIP)
    if(CMAKE_HIP_COMPILER AND HIPFORT_OFFLOAD_ARCH)
      enable_language(HIP)
      hipfort_add_test(roctx main f2003)
      target_sources(hipfort_test_f2003_roctx_main PRIVATE f2003/roctx/hip_implementation.cpp)
      set_source_files_properties(f2003/roctx/hip_implementation.cpp
        PROPERTIES
          LANGUAGE HIP
      )
      set_target_properties(hipfort_test_f2003_roctx_main
        PROPERTIES
          LINKER_LANGUAGE Fortran
          POSITION_INDEPENDENT_CODE ON
      )
    endif()
  endif()

  if(TARGET hipfort::rccl)
    hipfort_add_symbol_test(rccl)
    hipfort_add_test(rccl rccl_version f2003)
    hipfort_add_test(rccl rccl_allreduce_single f2003)
    hipfort_add_test(rccl rccl_collectives_single f2003)
    hipfort_add_test(rccl rccl_comm_single f2003)
    hipfort_add_test(rccl rccl_window_single f2003)
    hipfort_add_test(rccl rccl_param f2003)
    hipfort_add_test(rccl rccl_config_default f2003)
    hipfort_add_test(rccl rccl_nonblocking_single f2003)
    # Exits 77 (skipped) when RCCL has no RMA support.
    hipfort_add_test(rccl rccl_signal_single f2003)
    # Needs two GPUs, else exits 77 (skipped).
    hipfort_add_test(rccl rccl_allreduce_multi f2003)
    hipfort_add_test(rccl rccl_allreduce_multi f2008)
    foreach(_t f2003_rccl_rccl_allreduce_multi f2003_rccl_rccl_allreduce_multi_xnack
               f2008_rccl_rccl_allreduce_multi f2008_rccl_rccl_allreduce_multi_xnack
               f2003_rccl_rccl_signal_single f2003_rccl_rccl_signal_single_xnack)
      if(TEST hipfort_test_${_t})
        set_tests_properties(hipfort_test_${_t} PROPERTIES SKIP_RETURN_CODE 77)
      endif()
    endforeach()

    # The programs of the RCCL tutorial, so that the documentation follows the
    # interfaces. split needs two GPUs, else exits 77 (skipped). The MPI ones are
    # built when FindMPI could compile a use of mpi_f08 with this compiler.
    # mpi_allreduce and mpi_ring run on one rank, which one GPU is enough for, and
    # rma on two, one GPU each, else exits 77 (skipped).
    set(_rccl_tutorial "${CMAKE_CURRENT_SOURCE_DIR}/../docs/tutorials/rccl")
    foreach(_t config nonblocking split)
      add_executable(hipfort_test_tutorial_rccl_${_t} "${_rccl_tutorial}/${_t}.f90")
      set_target_properties(hipfort_test_tutorial_rccl_${_t} PROPERTIES LINKER_LANGUAGE Fortran)
      target_link_libraries(hipfort_test_tutorial_rccl_${_t} PRIVATE hipfort::rccl hipfort::hip)
      add_test(NAME hipfort_test_tutorial_rccl_${_t} COMMAND hipfort_test_tutorial_rccl_${_t})
    endforeach()
    set_tests_properties(hipfort_test_tutorial_rccl_split PROPERTIES SKIP_RETURN_CODE 77)
    # mpi_allreduce and mpi_ring use the Fortran 2008 array forms of hipMalloc
    # and hipMemcpy.
    find_package(MPI COMPONENTS Fortran QUIET)
    if(MPI_Fortran_FOUND AND MPI_Fortran_HAVE_F08_MODULE AND HIPFORT_USE_FPOINTER_INTERFACES)
      foreach(_t mpi_allreduce:1 mpi_ring:1 rma:2)
        string(REPLACE ":" ";" _t "${_t}")
        list(GET _t 0 _name)
        list(GET _t 1 _np)
        add_executable(hipfort_test_tutorial_rccl_${_name} "${_rccl_tutorial}/${_name}.f90")
        set_target_properties(hipfort_test_tutorial_rccl_${_name} PROPERTIES LINKER_LANGUAGE Fortran)
        target_link_libraries(hipfort_test_tutorial_rccl_${_name} PRIVATE hipfort::rccl hipfort::hip MPI::MPI_Fortran)
        add_test(NAME hipfort_test_tutorial_rccl_${_name}
                 COMMAND ${MPIEXEC_EXECUTABLE} ${MPIEXEC_NUMPROC_FLAG} ${_np} ${MPIEXEC_PREFLAGS}
                         $<TARGET_FILE:hipfort_test_tutorial_rccl_${_name}> ${MPIEXEC_POSTFLAGS})
      endforeach()
      # Open MPI counts the slots of a node from its cores, which a job that
      # reserves fewer than two cores does not have.
      set_tests_properties(hipfort_test_tutorial_rccl_rma PROPERTIES SKIP_RETURN_CODE 77
                           ENVIRONMENT "OMPI_MCA_rmaps_base_oversubscribe=1")
    else()
      message(STATUS "RCCL tutorial: no MPI with a mpi_f08 module for this compiler, "
                     "or no array forms, skipping the MPI programs")
    endif()
  endif()

  # Regression test for SWDEV-427498: installing hipfort and calling
  # find_package(hipfort) from the install prefix must succeed. This guards the
  # multitoolchain-layout shim (lib/cmake/hipfort forwarding to
  # lib/fortran/<compiler>/cmake/hipfort) and the flat-layout config alike.
  add_test(NAME hipfort_find_package_install
    COMMAND ${CMAKE_COMMAND}
      -DHIPFORT_BUILD_DIR=${CMAKE_BINARY_DIR}
      -DCONSUMER_SRC=${CMAKE_CURRENT_SOURCE_DIR}/find_package
      -DWORK_DIR=${CMAKE_CURRENT_BINARY_DIR}/find_package_work
      -DFORTRAN_COMPILER=${CMAKE_Fortran_COMPILER}
      -DPLATFORM_LIBDIR=${HIPFORT_PLATFORM_LIBDIR}
      "-DROCM_PREFIX=$<$<TARGET_EXISTS:hipfort-hip>:${ROCM_PATH}>"
      "-DWITH_ROCBLAS=$<TARGET_EXISTS:hipfort-rocblas>"
      -P ${CMAKE_CURRENT_SOURCE_DIR}/find_package/run_find_package_test.cmake)

  # test/openmp needs offload (LLVM Flang) and a host LAPACK for the reference.
  # Other toolchains skip the whole block silently; under LLVM Flang, a missing
  # GPU or LAPACK skips with an explicit reason instead of failing.
  if(CMAKE_Fortran_COMPILER_ID MATCHES "LLVMFlang" AND HIPFORT_OFFLOAD_ARCH)
    set(_offload_flags -fopenmp -fopenmp-version=51 -fopenmp-offload-mandatory
                       --offload-arch=${HIPFORT_OFFLOAD_ARCH})

    # Also the GPU-less guard: the probe cannot compile without a GPU present.
    # SRC_EXT F90: the snippet is free form, and the default .F is fixed form.
    include(CheckFortranSourceCompiles)
    set(CMAKE_REQUIRED_FLAGS "-fopenmp --offload-arch=${HIPFORT_OFFLOAD_ARCH}")
    check_fortran_source_compiles("
program p
integer :: i(1)
!$omp target map(tofrom: i)
i(1) = 1
!$omp end target
end program" HIPFORT_HAVE_OMP_OFFLOAD SRC_EXT F90)
    unset(CMAKE_REQUIRED_FLAGS)

    find_package(LAPACK QUIET)   # zhegvd, the reference for rocsolver_zhegvdx

    if(NOT HIPFORT_HAVE_OMP_OFFLOAD)
      message(STATUS "Skipping OpenMP offload tests: ${CMAKE_Fortran_COMPILER} cannot offload to ${HIPFORT_OFFLOAD_ARCH}")
    else()
      # openmp/<library>/test_<name>.f90 builds against hipfort::<library>, so a
      # new file is picked up on the next configure with no edit here.
      file(GLOB _omp_sources CONFIGURE_DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/openmp/*/test_*.f90")
      foreach(_src IN LISTS _omp_sources)
        get_filename_component(_lib "${_src}" DIRECTORY)
        get_filename_component(_lib "${_lib}" NAME)
        get_filename_component(_name "${_src}" NAME_WE)
        string(REGEX REPLACE "^test_" "" _name "${_name}")
        if(NOT TARGET hipfort::${_lib})
          message(STATUS "Skipping OpenMP offload test ${_name}: no hipfort::${_lib}")
          continue()
        endif()
        # hipblas_saxpy_device_addr also calls the array overload of hipblasSaxpy.
        if(_name STREQUAL "hipblas_saxpy_device_addr" AND NOT HIPFORT_USE_FPOINTER_INTERFACES)
          message(STATUS "Skipping OpenMP offload test ${_name}: it needs HIPFORT_USE_FPOINTER_INTERFACES")
          continue()
        endif()
        # Only the zhegvdx pair needs a host LAPACK for its reference result.
        if(_name MATCHES "^rocsolver_zhegvdx" AND NOT LAPACK_FOUND)
          message(WARNING "Skipping OpenMP offload test ${_name}: no host LAPACK for the reference result")
          continue()
        endif()
        # USM is a compile-time flag, so it needs its own binary.
        set(_variants explicit)
        if(HIPFORT_XNACK_MATRIX AND CMAKE_Fortran_COMPILER_ID MATCHES "LLVMFlang")
          list(APPEND _variants usm)
        endif()
        foreach(_variant IN LISTS _variants)
          set(_tgt hipfort_test_openmp_${_name})
          set(_flags ${_offload_flags})
          if(_variant STREQUAL "usm")
            string(APPEND _tgt "_usm")
            list(APPEND _flags -fopenmp-force-usm)
          endif()
          add_executable(${_tgt} "${_src}")
          target_compile_options(${_tgt} PRIVATE ${_flags})
          # ld.lld defaults to -z start-stop-gc, under which -Wl,--gc-sections
          # drops the llvm_offload_entries section: no kernel gets registered
          # and the first target region aborts with "Host ptr ... does not have
          # a matching target pointer".
          target_link_options(${_tgt} PRIVATE ${_flags} -Wl,-z,nostart-stop-gc)
          target_link_libraries(${_tgt} PRIVATE hipfort::${_lib} ${LAPACK_LIBRARIES})
          set_target_properties(${_tgt} PROPERTIES LINKER_LANGUAGE Fortran)
        endforeach()

        # A test_<name>_host.f90 hands host allocations straight to the library,
        # so it has nothing mapped to fall back on and needs XNACK on.
        set(_needs_xnack FALSE)
        if(_name MATCHES "_host$")
          set(_needs_xnack TRUE)
        endif()

        if(NOT _needs_xnack)
          add_test(NAME hipfort_test_openmp_${_name}
            COMMAND hipfort_test_openmp_${_name})
        endif()

        if(HIPFORT_XNACK_MATRIX)
          # Pinned, not inherited: the USM binary faults with XNACK off.
          if(NOT _needs_xnack)
            set_tests_properties(hipfort_test_openmp_${_name}
              PROPERTIES ENVIRONMENT "HSA_XNACK=0")
          endif()

          add_test(NAME hipfort_test_openmp_${_name}_xnack
            COMMAND hipfort_test_openmp_${_name})
          set_tests_properties(hipfort_test_openmp_${_name}_xnack
            PROPERTIES ENVIRONMENT "HSA_XNACK=1")

          if(TARGET hipfort_test_openmp_${_name}_usm)
            add_test(NAME hipfort_test_openmp_${_name}_usm
              COMMAND hipfort_test_openmp_${_name}_usm)
            set_tests_properties(hipfort_test_openmp_${_name}_usm
              PROPERTIES ENVIRONMENT "HSA_XNACK=1")
          endif()
        endif()
      endforeach()
    endif()
  endif()
  # The XNACK matrix registers each test a second time (_xnack, and _usm for the
  # OpenMP offload tests) before the per-test properties above are set: give
  # each twin the properties of its test, and pin HSA_XNACK in both
  # environments, which a later ENVIRONMENT property would otherwise replace.
  if(HIPFORT_XNACK_MATRIX)
    get_property(_tests DIRECTORY PROPERTY TESTS)
    foreach(_t IN LISTS _tests)
      foreach(_suffix IN ITEMS _xnack _usm)
        if(NOT "${_t}${_suffix}" IN_LIST _tests)
          continue()
        endif()
        foreach(_p IN ITEMS SKIP_RETURN_CODE WILL_FAIL PASS_REGULAR_EXPRESSION
                            FAIL_REGULAR_EXPRESSION TIMEOUT WORKING_DIRECTORY)
          get_test_property(${_t} ${_p} _v)
          if(NOT "${_v}" STREQUAL "NOTFOUND")
            set_tests_properties(${_t}${_suffix} PROPERTIES ${_p} "${_v}")
          endif()
        endforeach()
        get_test_property(${_t} ENVIRONMENT _env)
        if("${_env}" STREQUAL "NOTFOUND")
          set(_env "")
        endif()
        list(FILTER _env EXCLUDE REGEX "^HSA_XNACK=")
        set(_on ${_env} "HSA_XNACK=1")
        set(_off ${_env} "HSA_XNACK=0")
        set_tests_properties(${_t}${_suffix} PROPERTIES ENVIRONMENT "${_on}")
        set_tests_properties(${_t} PROPERTIES ENVIRONMENT "${_off}")
      endforeach()
    endforeach()
  endif()
  # Source-only lint. Needs bash, so not on Windows.
  if(NOT CMAKE_HOST_WIN32)
    add_test(NAME hipfort_fortran_line_length
      COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/check_line_length.sh)
    # A *_devptr test that quietly kept its host scalar would still pass and
    # assert nothing, so audit their structure rather than trusting the name.
    add_test(NAME hipfort_devptr_audit
      COMMAND bash ${CMAKE_CURRENT_SOURCE_DIR}/check_devptr_tests.sh)
  endif()
  # Self-check of the coverage report's crediting rules. It needs neither a GPU
  # nor gcov, so it runs in every build with tests.
  find_package(Python3 COMPONENTS Interpreter QUIET)
  if(Python3_Interpreter_FOUND)
    add_test(NAME hipfort_coverage_selftest
      COMMAND "${Python3_EXECUTABLE}"
              "${CMAKE_CURRENT_SOURCE_DIR}/coverage/test_variant_coverage.py")
  endif()
endif()
