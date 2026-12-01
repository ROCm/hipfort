###############################################################################
# Copyright (C) 2026 Advanced Micro Devices, Inc. All rights reserved.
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

# HIPFORT using OpenMP offload with amdflang to AMD GPUs

cmake_minimum_required(VERSION 3.25)

##### Compiler ##############
# This project requires an LLVM Flang based compiler. Default to amdflang so that
# it is picked even on a machine that also has gfortran. This must come before
# project(), which is what detects the compiler: a set() placed after it would be
# ignored, since project() has already written the cache entry.
# Override on the command line if needed:
#   cmake -S . -B build -DCMAKE_Fortran_COMPILER=/path/to/amdflang -DGPU_ARCH=gfx90a
set(CMAKE_Fortran_COMPILER "amdflang" CACHE FILEPATH "Fortran compiler (set full path to amdflang if needed)")

project(hipfort_openmp LANGUAGES Fortran C)

# The check below aborts if the detected compiler ID is not LLVMFlang.
if(NOT CMAKE_Fortran_COMPILER_ID MATCHES "LLVMFlang")
    message(FATAL_ERROR "This project is intended to be used with amdflang or equivalent")
endif()

set(CMAKE_Fortran_FLAGS "-O3 -g -cpp -fno-fast-math")

######## OpenMP offload ##########

# GPU target (amdgcn arch). No default: GPU_ARCH must be set by the user (see the FATAL_ERROR below).
set(GPU_ARCH "None" CACHE STRING "AMD GPU architecture for OpenMP/HIP offload (e.g. gfx906,gfx90a)")

if (GPU_ARCH MATCHES "None")
    message(FATAL_ERROR "Please provide the GPU_ARCH (e.g. gfx906,gfx90a)")
endif()

# Unified shared memory
option(USM "Turn on if your GPU and CPU share physical memory" OFF)

# Find OpenMP
find_package(OpenMP REQUIRED)
# Create a Fortran source file for testing OpenMP offload capabilities
file(WRITE ${CMAKE_BINARY_DIR}/config_tests/test_omp_offload.f90 "
program main

    use iso_fortran_env,         only: i32 => int32, r64 => real64
    use iso_c_binding
    use omp_lib

    implicit none

    integer(i32), parameter   :: n = 4000_i32
    complex(r64), parameter   :: zzero = cmplx(0.0, 0.0, kind=r64)
    complex(r64), parameter   :: zone  = cmplx(1.0, 0.0, kind=r64)

    complex(r64), pointer, contiguous :: A(:,:)
    type(c_ptr) :: A_cptr

    complex(r64), allocatable :: B(:,:)
    complex(r64), allocatable :: C(:,:)
    integer(i32)              :: i, j
    real(r64)                :: start, finish

    call cpu_time(start)

    ! Imagine B is given by an external routine in the CPU
    allocate(B(0:n-1,0:n-1), source=cmplx(42.0, 42.0, kind=r64))
    !$omp target enter data map(to: B)

    allocate(C(0:n-1,0:n-1))
    !$omp target enter data map(alloc: C)

    A_cptr = omp_target_alloc(2 * c_sizeof(1.0_c_double) * n * n, omp_get_default_device())
    call c_f_pointer(A_cptr, A, int([n,n],kind=c_size_t))
    A(0:n-1,0:n-1) => A(:,:)

    !$omp target has_device_addr(A)
    !$omp teams distribute parallel do simd private(i, j) collapse(2)
    do i = 0, n-1
        do j = 0, n-1
            A(j,i) = fillA(i,j) + 1.0
            C(j,i) = A(j,i) + B(j,i)
        end do
    end do
    !$omp end teams distribute parallel do simd
    !$omp end target

    nullify(A)
    call omp_target_free(A_cptr, omp_get_default_device())
    !$omp target update from(C)
    !$omp target exit data map(delete: C)
    !$omp target exit data map(delete: B)

    call cpu_time(finish)

    print '(\"Time = \", f16.3, \" seconds.\")', finish - start

contains

    pure complex(r64) function fillA(i,j)

        integer(i32), intent(in) :: i, j
        !$omp declare target(fillA)

        fillA = cmplx(0, 0, r64)

    end function fillA

end program main")

# Create a log file for the config test
set(OMPOFFLOAD_CONFIG_TEST_LOG "${CMAKE_BINARY_DIR}/config_tests/ompoffload_test_log.txt")
file(WRITE "${OMPOFFLOAD_CONFIG_TEST_LOG}" "Compilation Log:\n")
set(OMPOFFLOAD_CONFIG_TEST_LOG_STR "")

# Try to compile the Fortran test program during configuration. It is only
# compiled, never run: running it would need a GPU at configure time.
execute_process(
        COMMAND ${CMAKE_Fortran_COMPILER} ${OpenMP_Fortran_FLAGS} -o test_omp_offload test_omp_offload.f90
        WORKING_DIRECTORY ${CMAKE_BINARY_DIR}/config_tests
        RESULT_VARIABLE OMPOFFLOAD_TEST_COMPILE_RESULT
        OUTPUT_VARIABLE OMPOFFLOAD_CONFIG_TEST_LOG_STR
        ERROR_VARIABLE  OMPOFFLOAD_CONFIG_TEST_LOG_STR
)

# Append the compilation log to the log file
file(APPEND "${OMPOFFLOAD_CONFIG_TEST_LOG}" "${OMPOFFLOAD_CONFIG_TEST_LOG_STR}\n")

# Check the compilation result and display a status message
if (OMPOFFLOAD_TEST_COMPILE_RESULT EQUAL 0)
    message(STATUS "OMP OFFLOAD: Supported")
else()
    message(STATUS "OMP OFFLOAD: Unsupported")
endif()

if (USM)
    set(USM_FLAGS "-fopenmp-force-usm")
    add_compile_definitions(_USM_)
endif()

set(CMAKE_Fortran_FLAGS "${CMAKE_Fortran_FLAGS} ${OpenMP_Fortran_FLAGS} -fopenmp-version=51 --offload-arch=${GPU_ARCH} -fopenmp-offload-mandatory ${USM_FLAGS}")

################# ROCm libraries ########################
# Find rocFFT
find_package(rocfft REQUIRED)
set(rocfftlib ${ROCFFT_LIBRARIES})
message(STATUS "rocFFT found : ${rocfftlib}")

# Find rocBLAS
find_package(rocblas REQUIRED)
set(rocblaslib ${ROCBLAS_LIBRARIES})
message(STATUS "rocblas found : ${rocblaslib}")

# Find rocSOLVER
find_package(rocsolver REQUIRED)
set(rocsolverlib ${ROCSOLVER_LIBRARIES})
message(STATUS "rocSOLVER found: ${rocsolverlib}")

# Find rocRAND
find_package(rocrand REQUIRED)
message(STATUS "rocRAND found")

# Find rocSPARSE
find_package(rocsparse REQUIRED)
message(STATUS "rocSPARSE found")

# Find hipBLAS
find_package(hipblas REQUIRED)
message(STATUS "hipBLAS found")

# The HIP runtime and the hip* libraries used by the host-buffer tests
find_package(hip REQUIRED)
find_package(hipfft REQUIRED)
find_package(hiprand REQUIRED)
find_package(hipsolver REQUIRED)
find_package(hipsparse REQUIRED)

message(STATUS "ROCM include directory: ${ROCFFT_INCLUDE_DIRS}")
file(READ ${ROCFFT_INCLUDE_DIRS}/rocm-core/rocm_version.h FILE_CONTENT)

# Use regular expressions to extract version numbers
string(REGEX MATCH "#define ROCM_VERSION_MAJOR[ \t]+([0-9]+)" _major_match "${FILE_CONTENT}")
string(REGEX MATCH "#define ROCM_VERSION_MINOR[ \t]+([0-9]+)" _minor_match "${FILE_CONTENT}")
string(REGEX MATCH "#define ROCM_VERSION_PATCH[ \t]+([0-9]+)" _patch_match "${FILE_CONTENT}")

# If not found, default to 0
if(_major_match)
    string(REGEX REPLACE "#define ROCM_VERSION_MAJOR[ \t]+([0-9]+)" "\\1" ROCM_VERSION_MAJOR "${_major_match}")
else()
    set(ROCM_VERSION_MAJOR 0)
endif()

if(_minor_match)
    string(REGEX REPLACE "#define ROCM_VERSION_MINOR[ \t]+([0-9]+)" "\\1" ROCM_VERSION_MINOR "${_minor_match}")
else()
    set(ROCM_VERSION_MINOR 0)
endif()

if(_patch_match)
    string(REGEX REPLACE "#define ROCM_VERSION_PATCH[ \t]+([0-9]+)" "\\1" ROCM_VERSION_PATCH "${_patch_match}")
else()
    set(ROCM_VERSION_PATCH 0)
endif()

if ((ROCM_VERSION_MAJOR EQUAL 0) AND (ROCM_VERSION_MINOR EQUAL 0) AND (ROCM_VERSION_PATCH EQUAL 0))
    message(FATAL_ERROR "ROCm version not found")
else()
    message(STATUS "ROCM version : ${ROCM_VERSION_MAJOR}.${ROCM_VERSION_MINOR}.${ROCM_VERSION_PATCH}")
endif()

set(ROCM_VERSION_NUM ${ROCM_VERSION_MAJOR}.${ROCM_VERSION_MINOR}${ROCM_VERSION_PATCH})

##### BLAS/LAPACK #####
find_library(BLIS_LIBRARY NAMES blis-mt blis)
find_library(FLAME_LIBRARY NAMES flame)
if(NOT FLAME_LIBRARY OR NOT BLIS_LIBRARY)
    find_package(BLAS REQUIRED)
    find_package(LAPACK REQUIRED)
    list(APPEND BLAS_LIBRARIES ${LAPACK_LIBRARIES})
else()
    set(BLAS_LIBRARIES "${BLIS_LIBRARY}")
    list(APPEND BLAS_LIBRARIES ${FLAME_LIBRARY})
endif()
message(STATUS "Linear algebra libraries found : ${BLAS_LIBRARIES}")

##### HIPFORT source ######
file(GLOB_RECURSE hipfort_src
    "${CMAKE_SOURCE_DIR}/../../lib/hipfort/*.F90"
    "${CMAKE_SOURCE_DIR}/../../lib/hipfort/*.f90")

# The Flang runtime is flang_rt.hostdevice or flang_rt.runtime, depending on the
# toolchain. Use whichever it has.
include(CheckFortranSourceCompiles)
set(FLANG_RT "flang_rt.hostdevice")
find_library(FLANG_RT_HOSTDEVICE NAMES flang_rt.hostdevice
             HINTS ${ROCM_PATH}/lib/llvm/lib PATH_SUFFIXES clang/*/lib/x86_64-unknown-linux-gnu)
if(NOT FLANG_RT_HOSTDEVICE)
    set(FLANG_RT "flang_rt.runtime")
endif()

##### Programs ############

add_executable(test_rocblas_dgemv_host ${CMAKE_SOURCE_DIR}/rocblas/test_rocblas_dgemv_host.f90 ${hipfort_src})
target_link_libraries(test_rocblas_dgemv_host PUBLIC roc::rocblas ${FLANG_RT})
set_property(TARGET test_rocblas_dgemv_host PROPERTY LINKER_LANGUAGE Fortran)

add_executable(test_rocsolver_zhegvdx ${CMAKE_SOURCE_DIR}/rocsolver/test_rocsolver_zhegvdx.f90 ${hipfort_src})
add_executable(test_rocsolver_zhegvdx_host ${CMAKE_SOURCE_DIR}/rocsolver/test_rocsolver_zhegvdx_host.f90 ${hipfort_src})
target_link_libraries(test_rocsolver_zhegvdx_host PUBLIC roc::rocsolver ${BLAS_LIBRARIES} ${FLANG_RT})
set_property(TARGET test_rocsolver_zhegvdx_host PROPERTY LINKER_LANGUAGE Fortran)
target_link_libraries(test_rocsolver_zhegvdx PUBLIC roc::rocsolver ${BLAS_LIBRARIES} ${FLANG_RT})
set_property(TARGET test_rocsolver_zhegvdx PROPERTY LINKER_LANGUAGE Fortran)

find_package(hipblas REQUIRED)
# Compile the hipfort_hipblas array overloads as the main build does. They
# reference every routine of their library, so exclude the other libraries.
set(hipfort_hipblas_src ${hipfort_src})
list(FILTER hipfort_hipblas_src EXCLUDE REGEX
     "/hipfort_(hipfftw?|hipfftxt|hiprand|hipsolver|hipsparse|roc(blas|fft|rand|solver|sparse|tx))\\.F90$")
add_executable(test_hipblas_saxpy_device_addr ${CMAKE_SOURCE_DIR}/hipblas/test_hipblas_saxpy_device_addr.f90 ${hipfort_hipblas_src})
target_compile_definitions(test_hipblas_saxpy_device_addr PRIVATE USE_ASSUMED_SHAPE)
target_link_libraries(test_hipblas_saxpy_device_addr PUBLIC roc::hipblas)
set_property(TARGET test_hipblas_saxpy_device_addr PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hipblas_saxpy_device_addr COMMAND test_hipblas_saxpy_device_addr)

#### Test ####
enable_testing()
add_test(NAME test_rocsolver_zhegvdx COMMAND test_rocsolver_zhegvdx)
add_test(NAME test_rocsolver_zhegvdx_host COMMAND test_rocsolver_zhegvdx_host)
add_test(NAME test_rocblas_dgemv_host COMMAND test_rocblas_dgemv_host)






add_executable(test_rocfft_c2c_1d_z_host ${CMAKE_SOURCE_DIR}/rocfft/test_rocfft_c2c_1d_z_host.f90 ${hipfort_src})
target_link_libraries(test_rocfft_c2c_1d_z_host PUBLIC roc::rocfft hip::host ${FLANG_RT})
set_property(TARGET test_rocfft_c2c_1d_z_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_rocfft_c2c_1d_z_host COMMAND test_rocfft_c2c_1d_z_host)

add_executable(test_rocrand_philox_uniform_host ${CMAKE_SOURCE_DIR}/rocrand/test_rocrand_philox_uniform_host.f90 ${hipfort_src})
target_link_libraries(test_rocrand_philox_uniform_host PUBLIC roc::rocrand ${FLANG_RT})
set_property(TARGET test_rocrand_philox_uniform_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_rocrand_philox_uniform_host COMMAND test_rocrand_philox_uniform_host)

add_executable(test_hiprand_philox_uniform_host ${CMAKE_SOURCE_DIR}/hiprand/test_hiprand_philox_uniform_host.f90 ${hipfort_src})
target_link_libraries(test_hiprand_philox_uniform_host PUBLIC hip::hiprand hip::host ${FLANG_RT})
set_property(TARGET test_hiprand_philox_uniform_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hiprand_philox_uniform_host COMMAND test_hiprand_philox_uniform_host)

add_executable(test_hipblas_dgemv_host ${CMAKE_SOURCE_DIR}/hipblas/test_hipblas_dgemv_host.f90 ${hipfort_src})
target_link_libraries(test_hipblas_dgemv_host PUBLIC roc::hipblas hip::host ${FLANG_RT})
set_property(TARGET test_hipblas_dgemv_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hipblas_dgemv_host COMMAND test_hipblas_dgemv_host)

add_executable(test_rocsparse_dcsrmv_host ${CMAKE_SOURCE_DIR}/rocsparse/test_rocsparse_dcsrmv_host.f90 ${hipfort_src})
target_link_libraries(test_rocsparse_dcsrmv_host PUBLIC roc::rocsparse hip::host ${FLANG_RT})
set_property(TARGET test_rocsparse_dcsrmv_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_rocsparse_dcsrmv_host COMMAND test_rocsparse_dcsrmv_host)

add_executable(test_hipfft_c2c_1d_z_host ${CMAKE_SOURCE_DIR}/hipfft/test_hipfft_c2c_1d_z_host.f90 ${hipfort_src})
target_link_libraries(test_hipfft_c2c_1d_z_host PUBLIC hip::hipfft hip::host ${FLANG_RT})
set_property(TARGET test_hipfft_c2c_1d_z_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hipfft_c2c_1d_z_host COMMAND test_hipfft_c2c_1d_z_host)

add_executable(test_hipsolver_dsyevd_host ${CMAKE_SOURCE_DIR}/hipsolver/test_hipsolver_dsyevd_host.f90 ${hipfort_src})
target_link_libraries(test_hipsolver_dsyevd_host PUBLIC roc::hipsolver hip::host ${FLANG_RT})
set_property(TARGET test_hipsolver_dsyevd_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hipsolver_dsyevd_host COMMAND test_hipsolver_dsyevd_host)

add_executable(test_hipsparse_dcsrmv_host ${CMAKE_SOURCE_DIR}/hipsparse/test_hipsparse_dcsrmv_host.f90 ${hipfort_src})
target_link_libraries(test_hipsparse_dcsrmv_host PUBLIC roc::hipsparse hip::host ${FLANG_RT})
set_property(TARGET test_hipsparse_dcsrmv_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hipsparse_dcsrmv_host COMMAND test_hipsparse_dcsrmv_host)

add_executable(test_hip_memcpy_host ${CMAKE_SOURCE_DIR}/hip/test_hip_memcpy_host.f90 ${hipfort_src})
target_link_libraries(test_hip_memcpy_host PUBLIC hip::host ${FLANG_RT})
set_property(TARGET test_hip_memcpy_host PROPERTY LINKER_LANGUAGE Fortran)
add_test(NAME test_hip_memcpy_host COMMAND test_hip_memcpy_host)
