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

# ifx/ifort skip .f03/.f08 files; -Tf forces Fortran, which the LANGUAGE property alone does not.
if(CMAKE_Fortran_COMPILER_ID MATCHES "Intel")
  string(REPLACE "<SOURCE>" "-Tf <SOURCE>"
         CMAKE_Fortran_COMPILE_OBJECT "${CMAKE_Fortran_COMPILE_OBJECT}")
endif()

# Keep only the binding wrappers a test calls (the archive has one section per
# procedure), so a test links even when another wrapper names a C symbol the
# installed library does not export. Spelled -Wl, rather than LINKER:, which
# CMake 3.27 passes to LLVMFlang as a bare --gc-sections.
if(NOT APPLE AND NOT WIN32)
  add_link_options(-Wl,--gc-sections)
endif()

# The tests say `use hip`, so a hip.mod from this compiler is needed to compile them.
if(NOT TARGET hip::hip_fortran)
  find_package(hip-fortran QUIET)
endif()
set(_have_hip_binding TRUE)
if(NOT TARGET hip::hip_fortran)
  set(_have_hip_binding FALSE)
  message(STATUS
    "hipSOLVER: no hip::hip_fortran target, skipping the Fortran binding tests "
    "(they `use hip`). Point CMAKE_PREFIX_PATH at a ROCm whose HIP Fortran "
    "bindings were built with ${CMAKE_Fortran_COMPILER}.")
endif()

if(NOT TARGET roc::hipsolver)
  message(STATUS
    "hipSOLVER: no roc::hipsolver target, skipping the Fortran binding tests "
    "(they link libhipsolver). Point CMAKE_PREFIX_PATH at an installed ROCm.")
  return()
endif()

# A .f03 test calls the C interfaces; a .f08 test calls the array overloads and
# registers as <name>_f2008.
function(hipsolver_fortran_add_test name ext)
  set(src "${CMAKE_CURRENT_SOURCE_DIR}/${name}.${ext}")
  if(ext STREQUAL "f08")
    set(name "${name}_f2008")
  endif()
  if(NOT EXISTS "${src}")
    message(FATAL_ERROR "Missing test source: ${src}")
  endif()
  set_source_files_properties("${src}" PROPERTIES LANGUAGE Fortran)
  add_executable(hipsolver_fortran_test_${name} "${src}")
  set_target_properties(hipsolver_fortran_test_${name} PROPERTIES LINKER_LANGUAGE Fortran)
  target_link_libraries(hipsolver_fortran_test_${name} PRIVATE
    hipsolver_fortran hip::hip_fortran roc::hipsolver)
  # The tests call EXIT, a GNU extension in gfortran.
  if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
    target_compile_options(hipsolver_fortran_test_${name} PRIVATE -std=gnu)
  endif()
  add_test(NAME hipsolver_fortran_${name} COMMAND hipsolver_fortran_test_${name})
  # Lets a GPU-less machine skip them with ctest -LE gpu.
  set_tests_properties(hipsolver_fortran_${name} PROPERTIES LABELS "gpu")
endfunction()

set(HIPSOLVER_FORTRAN_TESTS
    hipsolver_cgeqrf
    hipsolver_cgesvd
    hipsolver_cgesvdj
    hipsolver_cgetrf
    hipsolver_cheevd
    hipsolver_cheevdx
    hipsolver_chegvd
    hipsolver_chegvdx
    hipsolver_cpotrfbatched
    hipsolver_cpotrs
    hipsolver_cungqr
    hipsolver_cunmqr
    hipsolver_deterministic_mode
    hipsolver_dgelsbatched
    hipsolver_dgeqrf
    hipsolver_dgeqrfbatched
    hipsolver_dgesvdj
    hipsolver_dgetrf
    hipsolver_dgetrfbatched
    hipsolver_dn_gebrd_variants
    hipsolver_dn_geqrf_variants
    hipsolver_dn_gesv_gels_variants
    hipsolver_dn_gesvd_variants
    hipsolver_dn_getrf_variants
    hipsolver_dn_info_create_destroy
    hipsolver_dn_potrf_variants
    hipsolver_dn_syevd_variants
    hipsolver_dn_sygvd_variants
    hipsolver_dn_sytrd_variants
    hipsolver_dn_sytrf_variants
    hipsolver_dnx_variants
    hipsolver_dnxtrtri
    hipsolver_dorgqr
    hipsolver_dormqr
    hipsolver_dpotrfbatched
    hipsolver_dpotrs
    hipsolver_dsyevdx
    hipsolver_dsyevj
    hipsolver_dsygvd
    hipsolver_dsygvdx
    hipsolver_gebrd_variants
    hipsolver_geqrf_gels_batched_variants
    hipsolver_gesv_gels_variants
    hipsolver_gesvdj_batched_variants
    hipsolver_getrf_batched_variants
    hipsolver_potri_variants
    hipsolver_potrs_batched_variants
    hipsolver_rf_batch_test
    hipsolver_rf_params
    hipsolver_rf_test
    hipsolver_sgeqrf
    hipsolver_sgesvd
    hipsolver_sgesvdj
    hipsolver_sgetrf
    hipsolver_sorgqr
    hipsolver_sormqr
    hipsolver_sp_handle
    hipsolver_spotrfbatched
    hipsolver_spotrs
    hipsolver_ssyevd
    hipsolver_ssyevdx
    hipsolver_ssyevj
    hipsolver_ssygvd
    hipsolver_ssygvdx
    hipsolver_syevj_heevj_variants
    hipsolver_syevj_info
    hipsolver_sytrd_variants
    hipsolver_sytrf_variants
    hipsolver_zgeqrf
    hipsolver_zgesvd
    hipsolver_zgesvdj
    hipsolver_zgetrf
    hipsolver_zheevd
    hipsolver_zheevdx
    hipsolver_zhegvd
    hipsolver_zhegvdx
    hipsolver_zpotrfbatched
    hipsolver_zpotrs
    hipsolver_zungqr
    hipsolver_zunmqr)

set(HIPSOLVER_FORTRAN_F2008_TESTS
    hipsolver_cgeqrf
    hipsolver_cgesvd
    hipsolver_cgesvdj
    hipsolver_cgetrf
    hipsolver_cheevd
    hipsolver_cheevdx
    hipsolver_chegvd
    hipsolver_chegvdx
    hipsolver_cpotrfbatched
    hipsolver_cpotrs
    hipsolver_cungqr
    hipsolver_cunmqr
    hipsolver_deterministic_mode
    hipsolver_dgeqrf
    hipsolver_dgesvd
    hipsolver_dgesvdj
    hipsolver_dgetrf
    hipsolver_dgetrfbatched_work
    hipsolver_dgetrs
    hipsolver_dnxpotrf_info
    hipsolver_dorgqr
    hipsolver_dormqr
    hipsolver_dpotrf
    hipsolver_dpotrfbatched
    hipsolver_dpotrs
    hipsolver_dsyevd
    hipsolver_dsyevdx
    hipsolver_dsyevj
    hipsolver_dsygvd
    hipsolver_dsygvdx
    hipsolver_rf_params
    hipsolver_sgeqrf
    hipsolver_sgesvd
    hipsolver_sgesvdj
    hipsolver_sgetrf
    hipsolver_sorgqr
    hipsolver_sormqr
    hipsolver_spotrfbatched
    hipsolver_spotrs
    hipsolver_ssyevd
    hipsolver_ssyevdx
    hipsolver_ssyevj
    hipsolver_ssygvd
    hipsolver_ssygvdx
    hipsolver_syevj_info
    hipsolver_zgeqrf
    hipsolver_zgesvd
    hipsolver_zgesvdj
    hipsolver_zgetrf
    hipsolver_zheevd
    hipsolver_zheevdx
    hipsolver_zhegvd
    hipsolver_zhegvdx
    hipsolver_zpotrfbatched
    hipsolver_zpotrs
    hipsolver_zungqr
    hipsolver_zunmqr)

# The .f08 tests need the array overloads, which FORTRAN_ARRAY_INTERFACES=none leaves out.
if(_have_hip_binding)
  foreach(_t IN LISTS HIPSOLVER_FORTRAN_TESTS)
    hipsolver_fortran_add_test(${_t} f03)
  endforeach()
  if(NOT FORTRAN_ARRAY_INTERFACES STREQUAL "none")
    foreach(_t IN LISTS HIPSOLVER_FORTRAN_F2008_TESTS)
      hipsolver_fortran_add_test(${_t} f08)
    endforeach()
  endif()

  # The sparse solvers take a hipSPARSE matrix descriptor (`use hipsparse`), so
  # they need the hipSPARSE Fortran binding built with this compiler.
  if(NOT TARGET roc::hipsparse_fortran)
    find_package(hipsparse-fortran QUIET)
  endif()
  if(TARGET roc::hipsparse_fortran)
    foreach(_t hipsolver_sp_csrlsv_test hipsolver_sp_csrlsvqr_sc_test)
      hipsolver_fortran_add_test(${_t} f03)
      target_link_libraries(hipsolver_fortran_test_${_t} PRIVATE roc::hipsparse_fortran)
    endforeach()
  else()
    message(STATUS
      "hipSOLVER: no roc::hipsparse_fortran target, skipping the sparse solver "
      "tests (they `use hipsparse`).")
  endif()

  # Exit with 77, reported as skipped, when hipsolverSpCreate reports no sparse support.
  foreach(_t hipsolver_sp_handle hipsolver_sp_csrlsv_test hipsolver_sp_csrlsvqr_sc_test)
    if(TEST hipsolver_fortran_${_t})
      set_tests_properties(hipsolver_fortran_${_t} PROPERTIES SKIP_RETURN_CODE 77)
    endif()
  endforeach()
endif()

# A program that names every bound routine, never calls one, and prints PASSED:
# it proves each interface compiles and each C symbol links, so it fails against
# a hipSOLVER older than the headers the binding was generated from.
option(FORTRAN_SYMBOL_TESTS
       "Build the symbol test that links every bound routine (needs a ROCm as recent as the headers)" OFF)
if(FORTRAN_SYMBOL_TESTS)
  set(_src "${CMAKE_CURRENT_SOURCE_DIR}/test_hipsolver.f90")
  add_executable(hipsolver_fortran_test_symbols "${_src}")
  set_target_properties(hipsolver_fortran_test_symbols PROPERTIES LINKER_LANGUAGE Fortran)
  target_link_libraries(hipsolver_fortran_test_symbols PRIVATE hipsolver_fortran roc::hipsolver)
  add_test(NAME hipsolver_fortran_symbols COMMAND hipsolver_fortran_test_symbols)
  set_tests_properties(hipsolver_fortran_symbols PROPERTIES PASS_REGULAR_EXPRESSION "PASSED")
endif()

# Installed tests: the executables go to bin/, and a CTestTestfile.cmake with
# the same tests and properties to bin/hipsolver-fortran/, for ctest --test-dir.
include(GNUInstallDirs)
get_property(_hipsolver_fortran_tests DIRECTORY PROPERTY TESTS)
if(_hipsolver_fortran_tests)
  set(_ctest "${CMAKE_CURRENT_BINARY_DIR}/install-CTestTestfile.cmake")
  file(WRITE "${_ctest}" "")
  foreach(_test IN LISTS _hipsolver_fortran_tests)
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
    DESTINATION "${CMAKE_INSTALL_BINDIR}/hipsolver-fortran"
    COMPONENT tests
    RENAME CTestTestfile.cmake
  )
endif()
