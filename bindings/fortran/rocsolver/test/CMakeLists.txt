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
    "rocSOLVER: no hip::hip_fortran target, skipping the Fortran binding tests "
    "(they `use hip`). Point CMAKE_PREFIX_PATH at a ROCm whose HIP Fortran "
    "bindings were built with ${CMAKE_Fortran_COMPILER}.")
endif()

if(NOT TARGET roc::rocsolver)
  message(STATUS
    "rocSOLVER: no roc::rocsolver target, skipping the Fortran binding tests "
    "(they link librocsolver). Point CMAKE_PREFIX_PATH at an installed ROCm.")
  return()
endif()

# A .f03 test calls the C interfaces; a .f08 test calls the array overloads and
# registers as <name>_f2008.
function(rocsolver_fortran_add_test name ext)
  set(src "${CMAKE_CURRENT_SOURCE_DIR}/${name}.${ext}")
  if(ext STREQUAL "f08")
    set(name "${name}_f2008")
  endif()
  if(NOT EXISTS "${src}")
    message(FATAL_ERROR "Missing test source: ${src}")
  endif()
  set_source_files_properties("${src}" PROPERTIES LANGUAGE Fortran)
  add_executable(rocsolver_fortran_test_${name} "${src}")
  set_target_properties(rocsolver_fortran_test_${name} PROPERTIES LINKER_LANGUAGE Fortran)
  target_link_libraries(rocsolver_fortran_test_${name} PRIVATE
    rocsolver_fortran hip::hip_fortran roc::rocsolver)
  # The tests call EXIT, a GNU extension in gfortran.
  if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
    target_compile_options(rocsolver_fortran_test_${name} PRIVATE -std=gnu)
  endif()
  add_test(NAME rocsolver_fortran_${name} COMMAND rocsolver_fortran_test_${name})
  # Lets a GPU-less machine skip them with ctest -LE gpu.
  set_tests_properties(rocsolver_fortran_${name} PROPERTIES LABELS "gpu")
endfunction()

set(ROCSOLVER_FORTRAN_TESTS
    rocsolver_alg_mode
    rocsolver_bdsqr_test
    rocsolver_bdsvdx_test
    rocsolver_cgebrd
    rocsolver_cgels
    rocsolver_cgeqrf
    rocsolver_cgesvd
    rocsolver_cgesvdj
    rocsolver_cgetrf
    rocsolver_cgetrs
    rocsolver_cheevd
    rocsolver_cheevdx
    rocsolver_cheevj
    rocsolver_chegvd
    rocsolver_chegvdx
    rocsolver_cholqr_test
    rocsolver_cpotrf
    rocsolver_cpotrs
    rocsolver_csrrf_test
    rocsolver_csytrf
    rocsolver_csytrs
    rocsolver_cungqr
    rocsolver_cunmqr
    rocsolver_dgebrd
    rocsolver_dgehrd
    rocsolver_dgehrd_batched
    rocsolver_dgels
    rocsolver_dgeqrf
    rocsolver_dgesv
    rocsolver_dgesvd
    rocsolver_dgesvdj
    rocsolver_dgetrf
    rocsolver_dgetrf_strided_batched
    rocsolver_dgetri
    rocsolver_dgetrs
    rocsolver_dlarft
    rocsolver_dlatrd
    rocsolver_dorgqr
    rocsolver_dormqr
    rocsolver_dposv
    rocsolver_dpotrf
    rocsolver_dpotrs
    rocsolver_dsterf
    rocsolver_dsyev
    rocsolver_dsyevd
    rocsolver_dsyevdx
    rocsolver_dsyevj
    rocsolver_dsygvd
    rocsolver_dsygvdx
    rocsolver_dsytrd
    rocsolver_dsytrf
    rocsolver_dsytrs
    rocsolver_dtrtri
    rocsolver_gebd2_variants
    rocsolver_geblttrf_npvt_test
    rocsolver_gebrd_variants
    rocsolver_gecon_variants
    rocsolver_gehd2_variants
    rocsolver_gehrd_variants
    rocsolver_gelq2_variants
    rocsolver_gelqf_variants
    rocsolver_gels_variants
    rocsolver_geql2_variants
    rocsolver_geqlf_variants
    rocsolver_geqr2_variants
    rocsolver_geqrf_variants
    rocsolver_gerq2_variants
    rocsolver_gerqf_variants
    rocsolver_gesdd_variants
    rocsolver_gesv_variants
    rocsolver_gesvd_variants
    rocsolver_gesvdj_variants
    rocsolver_gesvdx_variants
    rocsolver_getf2_npvt_variants
    rocsolver_getf2_variants
    rocsolver_getrf_npvt_variants
    rocsolver_getrf_variants
    rocsolver_getri_npvt_variants
    rocsolver_getri_outofplace_variants
    rocsolver_getri_variants
    rocsolver_getrs_npvt_variants
    rocsolver_getrs_variants
    rocsolver_heev_variants
    rocsolver_heevd_variants
    rocsolver_heevdx_variants
    rocsolver_heevj_variants
    rocsolver_hegvd_variants
    rocsolver_hegvdx_variants
    rocsolver_labrd_variants
    rocsolver_lacgv_variants
    rocsolver_lange_variants
    rocsolver_larf_variants
    rocsolver_larfb_variants
    rocsolver_larfg_variants
    rocsolver_larft_variants
    rocsolver_lasr_variants
    rocsolver_laswp_variants
    rocsolver_lasyf_variants
    rocsolver_latrd_variants
    rocsolver_lauum_variants
    rocsolver_log_toggles
    rocsolver_org2r_orm2r_variants
    rocsolver_orgbr_ormbr_variants
    rocsolver_orglq_ormlq_variants
    rocsolver_orgql_ormql_variants
    rocsolver_orgtr_ormtr_variants
    rocsolver_posv_variants
    rocsolver_potf2_variants
    rocsolver_potrf_variants
    rocsolver_potri_variants
    rocsolver_potrs_variants
    rocsolver_rfinfo_create_destroy
    rocsolver_set_rfinfo_mode_test
    rocsolver_sgebrd
    rocsolver_sgels
    rocsolver_sgeqrf
    rocsolver_sgesvd
    rocsolver_sgesvdj
    rocsolver_sgetrf
    rocsolver_sgetrs
    rocsolver_sorgqr
    rocsolver_sormqr
    rocsolver_spotrf
    rocsolver_spotrs
    rocsolver_ssyevd
    rocsolver_ssyevdx
    rocsolver_ssyevj
    rocsolver_ssygvd
    rocsolver_ssygvdx
    rocsolver_ssytrf
    rocsolver_ssytrs
    rocsolver_stebz_stein_test
    rocsolver_stedc_variants
    rocsolver_steqr_variants
    rocsolver_sterf_variants
    rocsolver_syev_variants
    rocsolver_syevd_variants
    rocsolver_syevdj_heevdj_variants
    rocsolver_syevdx_variants
    rocsolver_syevj_variants
    rocsolver_syevx_heevx_variants
    rocsolver_sygst_hegst_variants
    rocsolver_sygv_hegv_variants
    rocsolver_sygvd_variants
    rocsolver_sygvdj_hegvdj_variants
    rocsolver_sygvdx_variants
    rocsolver_sygvj_hegvj_variants
    rocsolver_sygvx_hegvx_variants
    rocsolver_sytd2_hetd2_variants
    rocsolver_sytf2_variants
    rocsolver_sytrd_variants
    rocsolver_sytrf_variants
    rocsolver_sytrs_variants
    rocsolver_trtri_variants
    rocsolver_version
    rocsolver_zgebrd
    rocsolver_zgehrd
    rocsolver_zgels
    rocsolver_zgeqrf
    rocsolver_zgesvd
    rocsolver_zgesvdj
    rocsolver_zgetrf
    rocsolver_zgetrs
    rocsolver_zheevd
    rocsolver_zheevdx
    rocsolver_zheevj
    rocsolver_zhegvd
    rocsolver_zhegvdx
    rocsolver_zpotrf
    rocsolver_zpotrs
    rocsolver_zsytrf
    rocsolver_zsytrs
    rocsolver_zungqr
    rocsolver_zunmqr)

set(ROCSOLVER_FORTRAN_F2008_TESTS
    rocsolver_alg_mode
    rocsolver_cgebrd
    rocsolver_cgels
    rocsolver_cgeqrf
    rocsolver_cgesvd
    rocsolver_cgesvdj
    rocsolver_cgetrf
    rocsolver_cgetrs
    rocsolver_cheevd
    rocsolver_cheevdx
    rocsolver_cheevj
    rocsolver_chegvd
    rocsolver_chegvdx
    rocsolver_cpotrf
    rocsolver_cpotrs
    rocsolver_csytrf
    rocsolver_csytrs
    rocsolver_cungqr
    rocsolver_cunmqr
    rocsolver_dgebrd
    rocsolver_dgecon_lange
    rocsolver_dgels
    rocsolver_dgeqrf
    rocsolver_dgesv
    rocsolver_dgesvd
    rocsolver_dgesvdj
    rocsolver_dgetf2
    rocsolver_dgetf2_64
    rocsolver_dgetf2_npvt
    rocsolver_dgetrf
    rocsolver_dgetrf_64
    rocsolver_dgetrf_batched
    rocsolver_dgetrf_info
    rocsolver_dgetrf_npvt
    rocsolver_dgetrf_strided_batched
    rocsolver_dgetrf_strided_batched_info
    rocsolver_dgetri
    rocsolver_dgetri_npvt
    rocsolver_dgetrs
    rocsolver_dlarft
    rocsolver_dlatrd
    rocsolver_dorgqr
    rocsolver_dormqr
    rocsolver_dposv
    rocsolver_dpotf2
    rocsolver_dpotf2_64
    rocsolver_dpotrf
    rocsolver_dpotrf_64
    rocsolver_dpotri
    rocsolver_dpotrs
    rocsolver_dstedc
    rocsolver_dsteqr
    rocsolver_dsterf
    rocsolver_dsyev
    rocsolver_dsyevd
    rocsolver_dsyevdx
    rocsolver_dsyevj
    rocsolver_dsyevj_sweeps
    rocsolver_dsygvd
    rocsolver_dsygvdx
    rocsolver_dsytf2
    rocsolver_dsytrd
    rocsolver_dsytrf
    rocsolver_dsytrs
    rocsolver_dtrtri
    rocsolver_sgebrd
    rocsolver_sgels
    rocsolver_sgeqrf
    rocsolver_sgesvd
    rocsolver_sgesvdj
    rocsolver_sgetrf
    rocsolver_sgetrs
    rocsolver_sorgqr
    rocsolver_sormqr
    rocsolver_spotrf
    rocsolver_spotrs
    rocsolver_ssyevd
    rocsolver_ssyevdx
    rocsolver_ssyevj
    rocsolver_ssygvd
    rocsolver_ssygvdx
    rocsolver_ssytrf
    rocsolver_ssytrs
    rocsolver_version
    rocsolver_zgebrd
    rocsolver_zgels
    rocsolver_zgeqrf
    rocsolver_zgesvd
    rocsolver_zgesvdj
    rocsolver_zgetrf
    rocsolver_zgetrs
    rocsolver_zheev
    rocsolver_zheevd
    rocsolver_zheevdx
    rocsolver_zheevj
    rocsolver_zhegvd
    rocsolver_zhegvdx
    rocsolver_zhegvdx_nev
    rocsolver_zpotrf
    rocsolver_zpotrs
    rocsolver_zsytrf
    rocsolver_zsytrs
    rocsolver_zungqr
    rocsolver_zunmqr)

# The .f08 tests need the array overloads, which FORTRAN_ARRAY_INTERFACES=none leaves out.
if(_have_hip_binding)
  foreach(_t IN LISTS ROCSOLVER_FORTRAN_TESTS)
    rocsolver_fortran_add_test(${_t} f03)
  endforeach()
  if(NOT FORTRAN_ARRAY_INTERFACES STREQUAL "none")
    foreach(_t IN LISTS ROCSOLVER_FORTRAN_F2008_TESTS)
      rocsolver_fortran_add_test(${_t} f08)
    endforeach()
  endif()
  # Exit with 77, reported as skipped: the refactorization tests when rocSOLVER
  # has no rocSPARSE, and sytrs_variants before rocSOLVER 3.39 (ROCm 10.3),
  # whose sytrs gives a wrong solution on its data (the test reads the version
  # of the rocSOLVER it runs against, so no configure-time check is needed).
  foreach(_t rocsolver_rfinfo_create_destroy rocsolver_csrrf_test
             rocsolver_set_rfinfo_mode_test rocsolver_sytrs_variants)
    set_tests_properties(rocsolver_fortran_${_t} PROPERTIES SKIP_RETURN_CODE 77)
  endforeach()
endif()

# A program that names every bound routine, never calls one, and prints PASSED:
# it proves each interface compiles and each C symbol links, so it fails against
# a rocSOLVER older than the headers the binding was generated from.
option(FORTRAN_SYMBOL_TESTS
       "Build the symbol test that links every bound routine (needs a ROCm as recent as the headers)" OFF)
if(FORTRAN_SYMBOL_TESTS)
  set(_src "${CMAKE_CURRENT_SOURCE_DIR}/test_rocsolver.f90")
  add_executable(rocsolver_fortran_test_symbols "${_src}")
  set_target_properties(rocsolver_fortran_test_symbols PROPERTIES LINKER_LANGUAGE Fortran)
  target_link_libraries(rocsolver_fortran_test_symbols PRIVATE rocsolver_fortran roc::rocsolver)
  add_test(NAME rocsolver_fortran_symbols COMMAND rocsolver_fortran_test_symbols)
  set_tests_properties(rocsolver_fortran_symbols PROPERTIES PASS_REGULAR_EXPRESSION "PASSED")
endif()

# Installed tests: the executables go to bin/, and a CTestTestfile.cmake with
# the same tests and properties to bin/rocsolver-fortran/, for ctest --test-dir.
include(GNUInstallDirs)
get_property(_rocsolver_fortran_tests DIRECTORY PROPERTY TESTS)
if(_rocsolver_fortran_tests)
  set(_ctest "${CMAKE_CURRENT_BINARY_DIR}/install-CTestTestfile.cmake")
  file(WRITE "${_ctest}" "")
  foreach(_test IN LISTS _rocsolver_fortran_tests)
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
    DESTINATION "${CMAKE_INSTALL_BINDIR}/rocsolver-fortran"
    COMPONENT tests
    RENAME CTestTestfile.cmake
  )
endif()
