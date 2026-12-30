# ########################################################################
# Copyright (C) 2026 Advanced Micro Devices, Inc. All rights reserved.
#
# SPDX-License-Identifier: MIT
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell cop-
# ies of the Software, and to permit persons to whom the Software is furnished
# to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in all
# copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IM-
# PLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
# FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
# COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
# IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNE-
# CTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
#
# ########################################################################

# The tests are free form whatever their extension: with the Intel compilers,
# which read .f03 and .f08 as fixed form, this adds -free.
set(CMAKE_Fortran_FORMAT FREE)

# Intel's ifx/ifort do not treat .f03/.f08 as Fortran source by default.
if(CMAKE_Fortran_COMPILER_ID MATCHES "Intel")
  string(REPLACE "<SOURCE>" "-Tf <SOURCE>"
         CMAKE_Fortran_COMPILE_OBJECT "${CMAKE_Fortran_COMPILE_OBJECT}")
endif()

# The archive has one section per procedure: keep only the wrappers a test calls.
if(NOT APPLE AND NOT WIN32)
  add_link_options(-Wl,--gc-sections)
endif()

if(NOT TARGET hip::hip_fortran)
  find_package(hip-fortran QUIET)
endif()
if(NOT TARGET hip::hip_fortran)
  message(STATUS
    "hipBLAS: no hip::hip_fortran target, skipping the Fortran binding tests "
    "(they `use hip`). Point CMAKE_PREFIX_PATH at a ROCm whose HIP Fortran "
    "bindings were built with ${CMAKE_Fortran_COMPILER}.")
  return()
endif()

if(NOT TARGET roc::hipblas)
  message(STATUS
    "hipBLAS: no roc::hipblas target, skipping the Fortran binding tests "
    "(they link libhipblas). Point CMAKE_PREFIX_PATH at an installed ROCm.")
  return()
endif()

# hipblas_fortran_add_test(<name> <ext>): a .f03 test calls the C interfaces; a
# .f08 test calls the array overloads and registers as <name>_f2008; a .f90
# source (symbol and assumed-rank tests) registers as <name>.
function(hipblas_fortran_add_test name ext)
  set(src "${CMAKE_CURRENT_SOURCE_DIR}/${name}.${ext}")
  if(ext STREQUAL "f08")
    set(name "${name}_f2008")
  endif()
  set_source_files_properties("${src}" PROPERTIES LANGUAGE Fortran)
  add_executable(hipblas_fortran_test_${name} "${src}")
  set_target_properties(hipblas_fortran_test_${name} PROPERTIES LINKER_LANGUAGE Fortran)
  target_link_libraries(hipblas_fortran_test_${name} PRIVATE
    hipblas_fortran hip::hip_fortran roc::hipblas)
  # The tests call EXIT, a GNU extension in gfortran.
  if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
    target_compile_options(hipblas_fortran_test_${name} PRIVATE -std=gnu)
  endif()
  add_test(NAME hipblas_fortran_${name} COMMAND hipblas_fortran_test_${name})
  set_tests_properties(hipblas_fortran_${name} PROPERTIES LABELS "gpu")
endfunction()

set(HIPBLAS_FORTRAN_TESTS
    asum_variants
    axpy_ex_test
    axpy_variants
    caxpy
    caxpy_devptr
    cdotc
    cdotu
    cgeam
    cgeam_devptr
    cgemm
    cgemm_batched
    cgemm_batched_devptr
    cgemm_devptr
    cgemm_strided_batched
    cgemm_strided_batched_devptr
    cgemm_trans
    cgemv
    cgemv_devptr
    cgemv_trans
    copy_variants
    csrot_variants
    csscal_variants
    csymm
    csymm_devptr
    csyrk
    csyrk_devptr
    ctrmm
    ctrmm_devptr
    ctrsm
    ctrsm_devptr
    ctrsv
    dasum
    daxpy
    daxpy_devptr
    ddot
    dgeam
    dgeam_devptr
    dgemm
    dgemm_batched
    dgemm_batched_devptr
    dgemm_devptr
    dgemm_strided_batched
    dgemm_strided_batched_devptr
    dgemm_trans
    dgemv
    dgemv_devptr
    dgemv_trans
    dger
    dger_devptr
    dgmm_variants
    dnrm2
    dot_variants
    dotcex_variants
    dotex_variants
    dscal
    dscal_devptr
    dsymm
    dsymm_devptr
    dsyrk
    dsyrk_devptr
    dtrmm
    dtrmm_devptr
    dtrsm
    dtrsm_devptr
    dtrsv
    dzasum
    dznrm2
    gbmv_variants
    geam_variants
    gels_variants
    gemm_ex_variants
    gemm_grouped_test
    gemm_variants
    gemmex
    gemmex_devptr
    gemv_variants
    geqrf_variants
    ger_variants
    geru_variants
    get_aux_test
    getrf_variants
    getri_variants
    getrs_variants
    hbmv_variants
    hemm_variants
    hemv_variants
    her2_variants
    her2k_variants
    her_variants
    herk_variants
    herkex_test
    herkx_variants
    hipblas_handle_state
    hipblas_pointer_mode
    hipblas_set_test
    hipblas_version
    hpmv_variants
    hpr2_variants
    hpr_variants
    iamax_variants
    iamin_variants
    icamax
    idamax
    isamax
    izamax
    nrm2_variants
    nrm2ex_variants
    rot_variants
    rotex_variants
    rotg_variants
    rotm_variants
    rotmg_variants
    sasum
    saxpy
    saxpy_devptr
    sbmv_variants
    scal_ex_test
    scal_variants
    scasum
    scnrm2
    scopy
    sdot
    sgeam
    sgeam_devptr
    sgemm
    sgemm_batched
    sgemm_batched_devptr
    sgemm_devptr
    sgemm_strided_batched
    sgemm_strided_batched_devptr
    sgemm_trans
    sgemm_typed
    sgemv
    sgemv_devptr
    sgemv_trans
    sger
    sger_devptr
    snrm2
    snrm2_typed
    spmv_variants
    spr2_variants
    spr_variants
    sswap
    ssymm
    ssymm_devptr
    ssyrk
    ssyrk_devptr
    strmm
    strmm_devptr
    strsm
    strsm_devptr
    strsv
    swap_variants
    symm_variants
    symv_variants
    syr2_variants
    syr2k_variants
    syr_variants
    syrk_variants
    syrkex_test
    syrkx_variants
    tbmv_variants
    tbsv_variants
    tpmv_variants
    tpsv_variants
    trmm_variants
    trmv_variants
    trsm_variants
    trsmex_variants
    trsv_variants
    trtri_variants
    zaxpy
    zaxpy_devptr
    zaxpy_typed
    zdotc
    zdotu
    zgeam
    zgeam_devptr
    zgemm
    zgemm_batched
    zgemm_batched_devptr
    zgemm_devptr
    zgemm_strided_batched
    zgemm_strided_batched_devptr
    zgemm_trans
    zgemv
    zgemv_devptr
    zgemv_trans
    zsymm
    zsymm_devptr
    zsyrk
    zsyrk_devptr
    ztrmm
    ztrmm_devptr
    ztrsm
    ztrsm_devptr
    ztrsv)

set(HIPBLAS_FORTRAN_F2008_TESTS
    caxpy
    cdotc
    cdotu
    cgeam
    cgemm
    cgemm_batched
    cgemm_strided_batched
    cgemm_trans
    cgemv
    cgemv_trans
    csymm
    csyrk
    ctrmm
    ctrsm
    ctrsv
    dasum
    daxpy
    ddot
    dgeam
    dgemm
    dgemm_batched
    dgemm_strided_batched
    dgemm_trans
    dgemv
    dgemv_trans
    dger
    dnrm2
    dscal
    dsymm
    dsyrk
    dtrmm
    dtrsm
    dtrsv
    dzasum
    dznrm2
    gemmex
    hipblas_handle_state
    hipblas_pointer_mode
    hipblas_version
    icamax
    idamax
    isamax
    izamax
    sasum
    saxpy
    scasum
    scnrm2
    scopy
    sdot
    sgeam
    sgemm
    sgemm_batched
    sgemm_strided_batched
    sgemm_trans
    sgemv
    sgemv_trans
    sgeqrf_info_host
    sger
    sgetrf_strided_batched_info
    snrm2
    srot_strided_batched_cs
    sswap
    ssymm
    ssyrk
    stpsv
    strmm
    strsm
    strsv
    zaxpy
    zdotc
    zdotu
    zgeam
    zgemm
    zgemm_batched
    zgemm_strided_batched
    zgemm_trans
    zgemv
    zgemv_trans
    zsymm
    zsyrk
    ztrmm
    ztrsm
    ztrsv)

foreach(_t IN LISTS HIPBLAS_FORTRAN_TESTS)
  hipblas_fortran_add_test(${_t} f03)
endforeach()
# The .f08 tests need the array overloads, which FORTRAN_ARRAY_INTERFACES=none leaves out.
if(NOT FORTRAN_ARRAY_INTERFACES STREQUAL "none")
  foreach(_t IN LISTS HIPBLAS_FORTRAN_F2008_TESTS)
    hipblas_fortran_add_test(${_t} f08)
  endforeach()
  # The rank-2 Set/Get Matrix overloads on submatrices: the assumed-rank tier has
  # no such overload, its Set/Get Matrix forms take lda and ldb.
  if(NOT FORTRAN_ARRAY_INTERFACES STREQUAL "assumed-rank")
    hipblas_fortran_add_test(set_get_matrix_section f08)
  endif()
endif()

# The symbol test references every bound routine (and calls none): it turns a
# routine missing from the installed libhipblas into a link error, so it is off
# unless the ROCm is as recent as the headers the bindings were generated from.
if(NOT DEFINED FORTRAN_SYMBOL_TESTS)
  option(FORTRAN_SYMBOL_TESTS "Build the symbol test that links every bound routine (needs a ROCm as recent as the headers)" OFF)
endif()
if(FORTRAN_SYMBOL_TESTS)
  hipblas_fortran_add_test(test_hipblas f90)
endif()

# Installed tests: the executables go to bin/, and a CTestTestfile.cmake with
# the same tests and properties to bin/hipblas-fortran/, for ctest --test-dir.
include(GNUInstallDirs)
get_property(_hipblas_fortran_tests DIRECTORY PROPERTY TESTS)
if(_hipblas_fortran_tests)
  set(_ctest "${CMAKE_CURRENT_BINARY_DIR}/install-CTestTestfile.cmake")
  file(WRITE "${_ctest}" "")
  foreach(_test IN LISTS _hipblas_fortran_tests)
    string(REPLACE "_fortran_" "_fortran_test_" _target "${_test}")
    install(TARGETS ${_target} RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}" COMPONENT tests)
    file(APPEND "${_ctest}" "add_test(${_test} \"../${_target}\")\n")
    foreach(_prop LABELS SKIP_RETURN_CODE ENVIRONMENT PASS_REGULAR_EXPRESSION FAIL_REGULAR_EXPRESSION)
      get_test_property(${_test} ${_prop} _value)
      if(_value)
        file(APPEND "${_ctest}" "set_tests_properties(${_test} PROPERTIES ${_prop} [=[${_value}]=])\n")
      endif()
    endforeach()
  endforeach()
  install(
    FILES "${_ctest}"
    DESTINATION "${CMAKE_INSTALL_BINDIR}/hipblas-fortran"
    COMPONENT tests
    RENAME CTestTestfile.cmake
  )
endif()
