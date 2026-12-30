# Copyright (c) Advanced Micro Devices, Inc., or its affiliates.
#
# SPDX-License-Identifier: MIT

# The ROCTx binding tests: roctx needs no GPU; roctx_variants and main also
# use the HIP binding and need a GPU.

# The tests are free form whatever their extension: with the Intel compilers,
# which read .f03 and .f08 as fixed form, this adds -free.
set(CMAKE_Fortran_FORMAT FREE)

# The Intel compilers skip .f03 and .f08 sources unless -Tf precedes them.
if(CMAKE_Fortran_COMPILER_ID MATCHES "Intel")
    string(
        REPLACE
        "<SOURCE>"
        "-Tf <SOURCE>"
        CMAKE_Fortran_COMPILE_OBJECT
        "${CMAKE_Fortran_COMPILE_OBJECT}"
    )
endif()

# Keep only the binding wrappers a test calls (the archive has one section per
# procedure), so a test links even when another wrapper names a C symbol the
# installed library does not export. Spelled -Wl, rather than LINKER:, which
# CMake 3.27 passes to LLVMFlang as a bare --gc-sections.
if(NOT APPLE AND NOT WIN32)
    add_link_options(-Wl,--gc-sections)
endif()

# The parent found rocprofiler-sdk-roctx; the test links it.
if(NOT TARGET rocprofiler-sdk-roctx::rocprofiler-sdk-roctx)
    message(
        STATUS
        "ROCTx: rocprofiler-sdk-roctx was not found, skipping the Fortran binding "
        "test (it links it). Point CMAKE_PREFIX_PATH at an installed ROCm to "
        "build it."
    )
    return()
endif()

include(GNUInstallDirs)

# Installed tests: the executables go to bin/, and a CTestTestfile.cmake with
# the same tests and properties to bin/roctx-fortran/, for ctest --test-dir.
set(_ctest "${CMAKE_CURRENT_BINARY_DIR}/roctx-fortran-CTestTestfile.cmake")
file(WRITE "${_ctest}" "")

# roctx_variants and main `use hip`.
if(NOT TARGET hip::hip_fortran)
    find_package(hip-fortran QUIET)
endif()

# roctx_fortran_add_test(<name> <source> [hip]): hip links the HIP binding and
# marks a test that needs a GPU; without the HIP binding it is not built.
function(roctx_fortran_add_test name src)
    if("hip" IN_LIST ARGN AND NOT TARGET hip::hip_fortran)
        message(
            STATUS
            "ROCTx: the HIP Fortran binding was not found, skipping the "
            "${name} Fortran binding test (it uses it)"
        )
        return()
    endif()
    set_source_files_properties(${src} PROPERTIES LANGUAGE Fortran)
    add_executable(roctx_fortran_test_${name} ${src})
    set_target_properties(
        roctx_fortran_test_${name}
        PROPERTIES LINKER_LANGUAGE Fortran
    )
    target_link_libraries(roctx_fortran_test_${name} PRIVATE roctx_fortran)
    # The tests call EXIT, a GNU extension in gfortran.
    target_compile_options(
        roctx_fortran_test_${name}
        PRIVATE $<$<COMPILE_LANG_AND_ID:Fortran,GNU>:-std=gnu>
    )
    add_test(NAME roctx_fortran_${name} COMMAND roctx_fortran_test_${name})
    file(
        APPEND "${_ctest}"
        "add_test(roctx_fortran_${name} \"../roctx_fortran_test_${name}\")\n"
    )
    if("hip" IN_LIST ARGN)
        target_link_libraries(
            roctx_fortran_test_${name}
            PRIVATE hip::hip_fortran
        )
        set_tests_properties(roctx_fortran_${name} PROPERTIES LABELS "gpu")
        file(
            APPEND "${_ctest}"
            "set_tests_properties(roctx_fortran_${name} PROPERTIES LABELS gpu)\n"
        )
    endif()
    install(
        TARGETS roctx_fortran_test_${name}
        RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}" COMPONENT tests
    )
endfunction()

roctx_fortran_add_test(roctx roctx.f03)
roctx_fortran_add_test(roctx_variants roctx_variants.f03 hip)

# main launches an empty kernel of hip_implementation.hip.cpp inside a range,
# so it needs a HIP compiler and a GPU architecture: an explicit
# CMAKE_HIP_ARCHITECTURES, GPU_TARGETS or AMDGPU_TARGETS, and otherwise the
# first GPU that rocm_agent_enumerator reports. With neither, as on a login
# node, it is skipped: built for the compiler's default architecture, it would
# fail on the GPU it later runs on.
if(TARGET hip::hip_fortran)
    set(_archs "")
    foreach(_v CMAKE_HIP_ARCHITECTURES GPU_TARGETS AMDGPU_TARGETS)
        if(NOT _archs AND ${_v})
            set(_archs "${${_v}}")
        endif()
    endforeach()
    if(NOT _archs)
        find_program(
            ROCTX_FORTRAN_AGENT_ENUM
            rocm_agent_enumerator
            HINTS "${ROCM_PATH}/bin" /opt/rocm/bin
        )
        if(ROCTX_FORTRAN_AGENT_ENUM)
            execute_process(
                COMMAND ${ROCTX_FORTRAN_AGENT_ENUM}
                OUTPUT_VARIABLE _agents
                OUTPUT_STRIP_TRAILING_WHITESPACE
                ERROR_QUIET
            )
            string(REPLACE "\n" ";" _agents "${_agents}")
            list(REMOVE_ITEM _agents "gfx000")
            if(_agents)
                list(GET _agents 0 _archs)
            endif()
        endif()
    endif()
    # Keep the bare gfxNNN, so the kernel runs in both XNACK modes.
    list(TRANSFORM _archs REPLACE ":.*$" "")
    list(REMOVE_DUPLICATES _archs)
    if(_archs AND NOT CMAKE_HIP_ARCHITECTURES)
        set(CMAKE_HIP_ARCHITECTURES "${_archs}")
    endif()
    if(_archs AND NOT CMAKE_HIP_COMPILER_LOADED)
        include(CheckLanguage)
        check_language(HIP)
        if(CMAKE_HIP_COMPILER)
            enable_language(HIP)
        endif()
    endif()

    if(NOT _archs)
        message(
            STATUS
            "ROCTx: no GPU architecture known, skipping the main Fortran binding "
            "test (it builds a GPU kernel). Set CMAKE_HIP_ARCHITECTURES or "
            "GPU_TARGETS to build it."
        )
    elseif(NOT CMAKE_HIP_COMPILER_LOADED)
        message(
            STATUS
            "ROCTx: no HIP compiler, skipping the main Fortran binding test (it "
            "embeds a GPU kernel)"
        )
    else()
        roctx_fortran_add_test(main main.f03 hip)
        target_sources(
            roctx_fortran_test_main
            PRIVATE hip_implementation.hip.cpp
        )
        set_source_files_properties(
            hip_implementation.hip.cpp
            PROPERTIES LANGUAGE HIP
        )
        set_target_properties(
            roctx_fortran_test_main
            PROPERTIES LINKER_LANGUAGE Fortran POSITION_INDEPENDENT_CODE ON
        )
    endif()
endif()

# The symbol test references every bound routine, through its generic name,
# behind a branch never taken: it only proves that each interface compiles and
# each C symbol links, so it needs a ROCTx as recent as the headers.
option(
    FORTRAN_SYMBOL_TESTS
    "Build the symbol test that links every bound routine (needs a ROCm as recent as the headers)"
    OFF
)
if(FORTRAN_SYMBOL_TESTS)
    roctx_fortran_add_test(symbols test_roctx.f90)
endif()

install(
    FILES "${_ctest}"
    DESTINATION "${CMAKE_INSTALL_BINDIR}/roctx-fortran"
    COMPONENT tests
    RENAME CTestTestfile.cmake
)
