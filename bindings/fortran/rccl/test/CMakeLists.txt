# Copyright (c) Advanced Micro Devices, Inc., or its affiliates.
#
# SPDX-License-Identifier: MIT

set(CMAKE_Fortran_FORMAT FREE)
if(CMAKE_Fortran_COMPILER_ID MATCHES "Intel")
    string(
        REPLACE
        "<SOURCE>"
        "-Tf <SOURCE>"
        CMAKE_Fortran_COMPILE_OBJECT
        "${CMAKE_Fortran_COMPILE_OBJECT}"
    )
endif()
if(NOT APPLE AND NOT WIN32)
    add_link_options(-Wl,--gc-sections)
endif()

if(NOT TARGET roc::rccl)
    message(
        STATUS
        "RCCL: rccl was not found, skipping the Fortran binding tests (they "
        "link it). Point CMAKE_PREFIX_PATH at an installed ROCm to build them."
    )
    return()
endif()

# All but the version test `use hip`.
if(NOT TARGET hip::hip_fortran)
    find_package(hip-fortran QUIET)
endif()

include(GNUInstallDirs)
set(_ctest "${CMAKE_CURRENT_BINARY_DIR}/rccl-fortran-CTestTestfile.cmake")
file(WRITE "${_ctest}" "")

# rccl_fortran_add_test(<name> <source> [hip] [skip]): hip links the HIP
# binding, skip marks a test that exits 77 (skipped) when it cannot run: with
# fewer than two GPUs, or an RCCL without RMA support.
function(rccl_fortran_add_test name src)
    if("hip" IN_LIST ARGN AND NOT TARGET hip::hip_fortran)
        return()
    endif()
    set_source_files_properties(${src} PROPERTIES LANGUAGE Fortran)
    add_executable(rccl_fortran_test_${name} ${src})
    set_target_properties(
        rccl_fortran_test_${name}
        PROPERTIES
            LINKER_LANGUAGE Fortran
            Fortran_MODULE_DIRECTORY
                "${CMAKE_CURRENT_BINARY_DIR}/${name}.mod.dir"
    )
    target_link_libraries(rccl_fortran_test_${name} PRIVATE rccl_fortran)
    if("hip" IN_LIST ARGN)
        target_link_libraries(
            rccl_fortran_test_${name}
            PRIVATE hip::hip_fortran
        )
    endif()
    add_test(NAME rccl_fortran_${name} COMMAND rccl_fortran_test_${name})
    set_tests_properties(rccl_fortran_${name} PROPERTIES LABELS "gpu")
    file(
        APPEND "${_ctest}"
        "add_test(rccl_fortran_${name} \"../rccl_fortran_test_${name}\")\n"
    )
    if("skip" IN_LIST ARGN)
        set_tests_properties(
            rccl_fortran_${name}
            PROPERTIES SKIP_RETURN_CODE 77
        )
        file(
            APPEND "${_ctest}"
            "set_tests_properties(rccl_fortran_${name} PROPERTIES SKIP_RETURN_CODE 77)\n"
        )
    endif()
    install(
        TARGETS rccl_fortran_test_${name}
        RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}" COMPONENT tests
    )
endfunction()

rccl_fortran_add_test(version rccl_version.f03)
rccl_fortran_add_test(allreduce_single rccl_allreduce_single.f03 hip)
rccl_fortran_add_test(collectives_single rccl_collectives_single.f03 hip)
rccl_fortran_add_test(comm_single rccl_comm_single.f03 hip)
rccl_fortran_add_test(config_default rccl_config_default.f03 hip)
rccl_fortran_add_test(param rccl_param.f03 hip)
rccl_fortran_add_test(window_single rccl_window_single.f03 hip)
rccl_fortran_add_test(nonblocking_single rccl_nonblocking_single.f03 hip)
# Exits 77 (skipped) when RCCL has no RMA support.
rccl_fortran_add_test(signal_single rccl_signal_single.f03 hip skip)
# Needs two GPUs, else exits 77 (skipped).
rccl_fortran_add_test(allreduce_multi rccl_allreduce_multi.f03 hip skip)
if(NOT FORTRAN_ARRAY_INTERFACES STREQUAL "none")
    rccl_fortran_add_test(allreduce_multi_f08 rccl_allreduce_multi.f08 hip skip)
endif()

# The programs of the RCCL tutorial of hipFORT. split needs two GPUs, else exits
# 77 (skipped). The MPI ones use the array forms of hipMalloc and hipMemcpy, and
# are built when FindMPI can compile a use of mpi_f08 with this compiler:
# mpi_allreduce and mpi_ring run on one rank, and rma on two, one GPU each, else
# exits 77 (skipped).
rccl_fortran_add_test(tutorial_config tutorial_config.f90 hip)
rccl_fortran_add_test(tutorial_nonblocking tutorial_nonblocking.f90 hip)
rccl_fortran_add_test(tutorial_split tutorial_split.f90 hip skip)
find_package(MPI COMPONENTS Fortran QUIET)
if(
    MPI_Fortran_FOUND
    AND MPI_Fortran_HAVE_F08_MODULE
    AND TARGET hip::hip_fortran
    AND NOT FORTRAN_ARRAY_INTERFACES STREQUAL "none"
)
    foreach(_t mpi_allreduce:1 mpi_ring:1 rma:2)
        string(REPLACE ":" ";" _t "${_t}")
        list(GET _t 0 _name)
        list(GET _t 1 _np)
        set(_exe rccl_fortran_test_tutorial_${_name})
        add_executable(${_exe} tutorial_${_name}.f90)
        set_target_properties(
            ${_exe}
            PROPERTIES
                LINKER_LANGUAGE Fortran
                Fortran_MODULE_DIRECTORY
                    "${CMAKE_CURRENT_BINARY_DIR}/tutorial_${_name}.mod.dir"
        )
        target_link_libraries(
            ${_exe}
            PRIVATE rccl_fortran hip::hip_fortran MPI::MPI_Fortran
        )
        set(_cmd
            ${MPIEXEC_EXECUTABLE}
            ${MPIEXEC_NUMPROC_FLAG}
            ${_np}
            ${MPIEXEC_PREFLAGS}
        )
        add_test(
            NAME rccl_fortran_tutorial_${_name}
            COMMAND ${_cmd} $<TARGET_FILE:${_exe}> ${MPIEXEC_POSTFLAGS}
        )
        # Open MPI counts the slots of a node from its cores, which a job that
        # reserves fewer than two cores does not have.
        set_tests_properties(
            rccl_fortran_tutorial_${_name}
            PROPERTIES
                LABELS "gpu"
                SKIP_RETURN_CODE 77
                ENVIRONMENT "OMPI_MCA_rmaps_base_oversubscribe=1"
        )
        list(JOIN _cmd "\" \"" _qcmd)
        file(
            APPEND "${_ctest}"
            "add_test(rccl_fortran_tutorial_${_name} \"${_qcmd}\" \"../${_exe}\" ${MPIEXEC_POSTFLAGS})\n"
            "set_tests_properties(rccl_fortran_tutorial_${_name} PROPERTIES SKIP_RETURN_CODE 77 "
            "ENVIRONMENT \"OMPI_MCA_rmaps_base_oversubscribe=1\")\n"
        )
        install(
            TARGETS ${_exe}
            RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}" COMPONENT tests
        )
    endforeach()
else()
    message(
        STATUS
        "RCCL tutorial: no MPI with a mpi_f08 module for this compiler, or no array forms, skipping the MPI programs"
    )
endif()

# The symbol test references every bound routine, through its generic name,
# behind a branch never taken: it only proves that each interface compiles and
# each C symbol links, so it needs an RCCL as recent as the headers.
option(
    FORTRAN_SYMBOL_TESTS
    "Build the symbol test that links every bound routine (needs a ROCm as recent as the headers)"
    OFF
)
if(FORTRAN_SYMBOL_TESTS)
    rccl_fortran_add_test(symbols test_rccl.f90)
endif()

install(
    FILES "${_ctest}"
    DESTINATION "${CMAKE_INSTALL_BINDIR}/rccl-fortran"
    COMPONENT tests
    RENAME CTestTestfile.cmake
)
