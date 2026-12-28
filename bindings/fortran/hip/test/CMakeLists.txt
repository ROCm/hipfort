# Copyright (c) Advanced Micro Devices, Inc., or its affiliates.
#
# SPDX-License-Identifier: MIT

# Runtime tests: they build anywhere but need a GPU to pass.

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

include(GNUInstallDirs)

# Installed tests: the executables go to bin/, and a CTestTestfile.cmake with
# the same tests and properties to bin/hip-fortran/, for ctest --test-dir.
# fortran_binding_install_test(<ctest file> <test> <target> [<properties>])
function(fortran_binding_install_test file test target)
    install(
        TARGETS ${target}
        RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}" COMPONENT tests
    )
    file(APPEND "${file}" "add_test(${test} \"../${target}\")\n")
    if(ARGN)
        file(
            APPEND "${file}"
            "set_tests_properties(${test} PROPERTIES ${ARGN})\n"
        )
    endif()
endfunction()

set(_hip_ctest "${CMAKE_CURRENT_BINARY_DIR}/hip-fortran-CTestTestfile.cmake")
file(WRITE "${_hip_ctest}" "")

# The parent found hip; the tests link its runtime.
if(NOT TARGET hip::host)
    message(
        STATUS
        "HIP: no HIP runtime target, skipping the Fortran binding tests "
        "(they link it). Point CMAKE_PREFIX_PATH at an installed ROCm "
        "to build them."
    )
    return()
endif()
set(HIP_FORTRAN_RUNTIME hip::host)

# hip_fortran_add_test(<name> [F2008]): <name>.f03 by default, which uses the
# C-pointer interfaces; with F2008, <name>.f08, which uses the array overloads,
# so its target and test names end in _f2008.
function(hip_fortran_add_test name)
    if("F2008" IN_LIST ARGN)
        set(src "${CMAKE_CURRENT_SOURCE_DIR}/${name}.f08")
        set(id "${name}_f2008")
    else()
        set(src "${CMAKE_CURRENT_SOURCE_DIR}/${name}.f03")
        set(id "${name}")
    endif()
    if(NOT EXISTS "${src}")
        message(FATAL_ERROR "Missing test source: ${src}")
    endif()
    set_source_files_properties("${src}" PROPERTIES LANGUAGE Fortran)
    add_executable(hip_fortran_test_${id} "${src}")
    set_target_properties(
        hip_fortran_test_${id}
        PROPERTIES LINKER_LANGUAGE Fortran
    )
    target_link_libraries(
        hip_fortran_test_${id}
        PRIVATE hip_fortran ${HIP_FORTRAN_RUNTIME}
    )
    # The tests call EXIT, a GNU extension in gfortran.
    target_compile_options(
        hip_fortran_test_${id}
        PRIVATE $<$<COMPILE_LANG_AND_ID:Fortran,GNU>:-std=gnu>
    )
    add_test(NAME hip_fortran_${id} COMMAND hip_fortran_test_${id})
    # A test exits 77 when the device lacks the feature it exercises.
    set_tests_properties(
        hip_fortran_${id}
        PROPERTIES LABELS "gpu" SKIP_RETURN_CODE 77
    )
    fortran_binding_install_test(
        "${_hip_ctest}"
        hip_fortran_${id}
        hip_fortran_test_${id}
        "LABELS gpu SKIP_RETURN_CODE 77"
    )
endfunction()

set(HIP_FORTRAN_TESTS
    array_texture_surface
    cache_config
    context_stream_ext
    device_management
    device_properties
    drv_error_strings
    error_version
    event
    event_timing
    ext_logging
    graph
    graph_empty_node
    graph_memset_node
    graph_nodes
    hip_array_variants
    hip_batch_memop_variants
    hip_device_variants
    hip_entry_point_variants
    hip_execution_ctx_variants
    hip_graph_exec_variants
    hip_graph_node_variants
    hip_host_memory_variants
    hip_managed_variants
    hip_mem_pool_variants
    hip_memcpy_batch_variants
    hip_memcpy_variants
    hip_memset_variants
    hip_prefetch_batch_variants
    hip_stream_capture_deps_variants
    hip_stream_event_variants
    hip_stream_spt_variants
    hip_stream_value_variants
    hip_texture_query_variants
    hip_vmm_query_variants
    host_malloc
    host_register
    malloc_managed
    mem_advise
    mem_pool
    memcpy2d
    memcpy_async
    memory_ops
    memset
    object_create_destroy
    peer_access
    peer_copy
    pointer_attributes
    rdma_flush
    stream
    stream_callback
    stream_capture_info
    stream_capture_info_spt_opt
    stream_flags
    types_default
    virtual_memory
)

foreach(_t IN LISTS HIP_FORTRAN_TESTS)
    hip_fortran_add_test(${_t})
endforeach()

# The array overloads exist in both the assumed-shape and assumed-rank tiers.
if(NOT FORTRAN_ARRAY_INTERFACES STREQUAL "none")
    foreach(
        _t
        IN
        ITEMS
            host_malloc
            malloc_failure
            malloc_lbounds
            malloc_managed
            malloc_mold_large
            malloc_negative
            malloc_source_lbounds
            mem_advise
            memcpy2d
            pointer_attributes
            size_overflow
    )
        hip_fortran_add_test(${_t} F2008)
    endforeach()
endif()

# hipCheck on a failing status must name the status, then stop. The pass
# expression replaces the exit-status check, so the stop is not a failure here.
hip_fortran_add_test(check_message)
set_tests_properties(
    hip_fortran_check_message
    PROPERTIES
        PASS_REGULAR_EXPRESSION "HIP ERROR: hipErrorInvalidValue \\(code 1\\)"
        FAIL_REGULAR_EXPRESSION "FAILED!"
)
file(
    APPEND "${_hip_ctest}"
    [=[set_tests_properties(hip_fortran_check_message PROPERTIES PASS_REGULAR_EXPRESSION "HIP ERROR: hipErrorInvalidValue \\(code 1\\)" FAIL_REGULAR_EXPRESSION "FAILED!")
]=]
)

# The GPU architecture of the tests that build GPU code: occupancy,
# cooperative_launch, and the code object of module_kernel and library_module.
# An explicit CMAKE_HIP_ARCHITECTURES, GPU_TARGETS or AMDGPU_TARGETS wins, and
# otherwise the first GPU that rocm_agent_enumerator reports. With neither, as
# on a login node, these tests are skipped: built for the compiler's default
# architecture, they would fail on the GPU they later run on.
set(_archs "")
foreach(_v CMAKE_HIP_ARCHITECTURES GPU_TARGETS AMDGPU_TARGETS)
    if(NOT _archs AND ${_v})
        set(_archs "${${_v}}")
    endif()
endforeach()
if(NOT _archs)
    # Bare gfxNNN: the :xnack suffix of -name pins the code object to one mode.
    find_program(
        HIP_FORTRAN_AGENT_ENUM
        rocm_agent_enumerator
        HINTS "${ROCM_PATH}/bin" /opt/rocm/bin
    )
    if(HIP_FORTRAN_AGENT_ENUM)
        execute_process(
            COMMAND ${HIP_FORTRAN_AGENT_ENUM}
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

# Keep the bare gfxNNN: a target ID such as gfx942:sramecc+:xnack-, which
# GPU_TARGETS can carry from the GPU detection, pins the code object to the
# XNACK mode of the node it was configured on, and the tests run in both.
list(TRANSFORM _archs REPLACE ":.*$" "")
list(REMOVE_DUPLICATES _archs)
if(_archs)
    message(
        STATUS
        "HIP: the Fortran binding tests build GPU code for ${_archs}"
    )
endif()
if(_archs AND NOT CMAKE_HIP_ARCHITECTURES)
    set(CMAKE_HIP_ARCHITECTURES "${_archs}")
endif()

# occupancy and cooperative_launch take a kernel's host stub, so the kernel is
# compiled into the test executable.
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
        "HIP: no GPU architecture known, skipping the Fortran binding tests that "
        "build GPU code. Set CMAKE_HIP_ARCHITECTURES or GPU_TARGETS to build them."
    )
elseif(CMAKE_HIP_COMPILER_LOADED)
    set_source_files_properties(
        vecadd_kernel.hip.cpp
        symbol_kernel.hip.cpp
        PROPERTIES LANGUAGE HIP
    )
    foreach(_kt IN ITEMS occupancy cooperative_launch)
        hip_fortran_add_test(${_kt})
        target_sources(hip_fortran_test_${_kt} PRIVATE vecadd_kernel.hip.cpp)
        set_target_properties(
            hip_fortran_test_${_kt}
            PROPERTIES LINKER_LANGUAGE Fortran POSITION_INDEPENDENT_CODE ON
        )
    endforeach()
    # Copies to and from a device global, and the launch, attribute and kernel
    # node routines on its kernel: both link the HIP source defining them.
    foreach(_kt IN ITEMS hip_symbol_variants hip_launch_variants)
        hip_fortran_add_test(${_kt})
        target_sources(hip_fortran_test_${_kt} PRIVATE symbol_kernel.hip.cpp)
        set_target_properties(
            hip_fortran_test_${_kt}
            PROPERTIES LINKER_LANGUAGE Fortran POSITION_INDEPENDENT_CODE ON
        )
    endforeach()
else()
    message(
        STATUS
        "HIP: no HIP compiler, skipping the Fortran binding tests that embed a "
        "GPU kernel (occupancy, cooperative_launch, hip_symbol_variants, "
        "hip_launch_variants)"
    )
endif()

# module_kernel, module_kernel_graph and library_module load the same kernel as
# a code object at runtime, and hip_library_data_variants a code object of
# symbol_kernel.hip.cpp. --offload-device-only makes the object a bundle
# hipModuleLoad takes.
if(_archs AND NOT CMAKE_HIP_COMPILER_LOADED)
    message(
        STATUS
        "HIP: no HIP compiler, skipping the module_kernel, module_kernel_graph, "
        "library_module and hip_library_data_variants Fortran binding tests "
        "(they load a code object of a GPU kernel)"
    )
elseif(_archs)
    add_library(hip_fortran_test_kernel_object OBJECT vecadd_kernel.hip.cpp)
    target_compile_options(
        hip_fortran_test_kernel_object
        PRIVATE --offload-device-only
    )

    set(_code_object "${CMAKE_CURRENT_BINARY_DIR}/vecadd_kernel.co")
    add_custom_command(
        OUTPUT "${_code_object}"
        COMMAND
            ${CMAKE_COMMAND} -E copy
            "$<TARGET_OBJECTS:hip_fortran_test_kernel_object>" "${_code_object}"
        DEPENDS "$<TARGET_OBJECTS:hip_fortran_test_kernel_object>"
        COMMENT "Building the HIP code object used by the module_kernel test"
    )
    add_custom_target(hip_fortran_test_code_object DEPENDS "${_code_object}")
    # The object file alone gives no target-level dependency, so a parallel build
    # could run the copy before the object library is built.
    add_dependencies(
        hip_fortran_test_code_object
        hip_fortran_test_kernel_object
    )
    install(
        FILES "${_code_object}"
        DESTINATION "${CMAKE_INSTALL_BINDIR}/hip-fortran"
        COMPONENT tests
    )

    # module_kernel_graph runs the same kernel in a graph kernel node and
    # launches it cooperatively; library_module goes through hipLibrary* and
    # the module behind the library.
    foreach(_kt IN ITEMS module_kernel module_kernel_graph library_module)
        hip_fortran_add_test(${_kt})
        add_dependencies(hip_fortran_test_${_kt} hip_fortran_test_code_object)
        set_tests_properties(
            hip_fortran_${_kt}
            PROPERTIES
                ENVIRONMENT "HIP_FORTRAN_TEST_CODE_OBJECT=${_code_object}"
        )
        file(
            APPEND "${_hip_ctest}"
            "set_tests_properties(hip_fortran_${_kt} PROPERTIES ENVIRONMENT HIP_FORTRAN_TEST_CODE_OBJECT=vecadd_kernel.co)\n"
        )
    endforeach()

    # hipModuleLoadData*, hipLibraryLoadData and the kernel, global and managed
    # queries load a second code object, with a device global and a managed
    # variable (HIPFORT_TEST_MANAGED). The test exits 77 without managed memory.
    add_library(hip_fortran_test_symbol_object OBJECT symbol_kernel.hip.cpp)
    target_compile_definitions(
        hip_fortran_test_symbol_object
        PRIVATE HIPFORT_TEST_MANAGED
    )
    target_compile_options(
        hip_fortran_test_symbol_object
        PRIVATE --offload-device-only
    )

    set(_symbol_code_object "${CMAKE_CURRENT_BINARY_DIR}/symbol_kernel.co")
    add_custom_command(
        OUTPUT "${_symbol_code_object}"
        COMMAND
            ${CMAKE_COMMAND} -E copy
            "$<TARGET_OBJECTS:hip_fortran_test_symbol_object>"
            "${_symbol_code_object}"
        DEPENDS "$<TARGET_OBJECTS:hip_fortran_test_symbol_object>"
        COMMENT
            "Building the HIP code object used by the hip_library_data_variants test"
    )
    add_custom_target(
        hip_fortran_test_symbol_code_object
        DEPENDS "${_symbol_code_object}"
    )
    add_dependencies(
        hip_fortran_test_symbol_code_object
        hip_fortran_test_symbol_object
    )
    install(
        FILES "${_symbol_code_object}"
        DESTINATION "${CMAKE_INSTALL_BINDIR}/hip-fortran"
        COMPONENT tests
    )

    hip_fortran_add_test(hip_library_data_variants)
    add_dependencies(
        hip_fortran_test_hip_library_data_variants
        hip_fortran_test_symbol_code_object
    )
    set_tests_properties(
        hip_fortran_hip_library_data_variants
        PROPERTIES
            ENVIRONMENT
                "HIP_FORTRAN_TEST_SYMBOL_CODE_OBJECT=${_symbol_code_object}"
    )
    file(
        APPEND "${_hip_ctest}"
        "set_tests_properties(hip_fortran_hip_library_data_variants PROPERTIES ENVIRONMENT HIP_FORTRAN_TEST_SYMBOL_CODE_OBJECT=symbol_kernel.co)\n"
    )
endif()

# The symbol test references every bound routine, through its generic name,
# behind a branch never taken: it only proves that each interface compiles and
# each C symbol links, so it needs a HIP runtime as recent as the headers.
option(
    FORTRAN_SYMBOL_TESTS
    "Build the symbol test that links every bound routine (needs a ROCm as recent as the headers)"
    OFF
)
if(FORTRAN_SYMBOL_TESTS)
    add_executable(hip_fortran_test_symbols test_hip.f90)
    set_target_properties(
        hip_fortran_test_symbols
        PROPERTIES LINKER_LANGUAGE Fortran
    )
    target_link_libraries(
        hip_fortran_test_symbols
        PRIVATE hip_fortran ${HIP_FORTRAN_RUNTIME}
    )
    add_test(NAME hip_fortran_symbols COMMAND hip_fortran_test_symbols)
    fortran_binding_install_test(
        "${_hip_ctest}"
        hip_fortran_symbols
        hip_fortran_test_symbols
    )
endif()

install(
    FILES "${_hip_ctest}"
    DESTINATION "${CMAKE_INSTALL_BINDIR}/hip-fortran"
    COMPONENT tests
    RENAME CTestTestfile.cmake
)
