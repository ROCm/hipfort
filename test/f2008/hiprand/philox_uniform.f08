!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! Copyright (C) 2020-2026 Advanced Micro Devices, Inc. All rights reserved.
!
! SPDX-License-Identifier: MIT
!
! Permission is hereby granted, free of charge, to any person obtaining a copy
! of this software and associated documentation files (the "Software"), to deal
! in the Software without restriction, including without limitation the rights
! to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
! copies of the Software, and to permit persons to whom the Software is
! furnished to do so, subject to the following conditions:
!
! The above copyright notice and this permission notice shall be included in
! all copies or substantial portions of the Software.
!
! THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
! IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
! FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
! AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
! LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
! OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
! THE SOFTWARE.
!
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

program hiprand_philox_uniform_test

    use iso_c_binding
    use hipfort
    use hipfort_check
    use hipfort_hiprand
    use hipfort_hiprand_enums

    implicit none

    integer(c_size_t), parameter :: N = 65536
    integer(c_int64_t), parameter :: seed = 12345_c_int64_t
    real(c_float), parameter :: expected_mean = 0.5, delta = 0.01
    real(c_float), parameter :: expected_std = 0.28867513 ! 1/sqrt(12)

    type(c_ptr) :: gen = c_null_ptr

    real(c_float), allocatable, target, dimension(:) :: hx

    real(c_float), allocatable, target, dimension(:) :: hy

    type(c_ptr) :: gen2 = c_null_ptr
    real(c_float), pointer, dimension(:) :: dx
    real(c_float) :: sample_mean, sample_std

    write(*,"(a)",advance="no") "-- Running test 'PHILOX_UNIFORM' (Fortran 2008 interfaces) - "

    ! Create generator and set a fixed seed for reproducibility
    call hiprandCheck(hiprandCreateGenerator(gen, HIPRAND_RNG_PSEUDO_PHILOX4_32_10))
    call hiprandCheck(hiprandSetPseudoRandomGeneratorSeed(gen, seed))

    ! Allocate host- and device-side memory
    allocate(hx(N))
    call hipCheck(hipMalloc(dx, mold=hx))

    ! Generate uniformly distributed floats on the device.
    ! output_data is type(c_ptr), so pass the address of the first device element.
    call hiprandCheck(hiprandGenerateUniform(gen, c_loc(dx(1)), N))
    call hipCheck(hipDeviceSynchronize())

    ! Transfer data back to host memory
    call hipCheck(hipMemcpy(hx, dx, hipMemcpyDeviceToHost))

    ! Verification: output in (0,1], with mean 1/2 and stddev 1/sqrt(12)
    if (any(hx <= 0) .or. any(hx > 1)) then
        write(*,*) "FAILED! value outside (0,1]: ", minval(hx), maxval(hx)
        call exit(1)
    end if
    sample_mean = sum(hx) / real(N)
    if (abs(sample_mean - expected_mean) > delta) then
        write(*,*) "FAILED! mean out of tolerance: ", sample_mean
        call exit(1)
    end if
    sample_std = sqrt(sum((hx - expected_mean)**2) / real(N))
    if (abs(sample_std - expected_std) > delta) then
        write(*,*) "FAILED! stddev out of tolerance: ", sample_std
        call exit(1)
    end if

    ! The seed must drive the output: a new generator given the same seed
    ! reproduces the values, one given another seed does not.
    allocate(hy(N))
    call hiprandCheck(hiprandCreateGenerator(gen2, HIPRAND_RNG_PSEUDO_PHILOX4_32_10))
    call hiprandCheck(hiprandSetPseudoRandomGeneratorSeed(gen2, seed))
    call hiprandCheck(hiprandGenerateUniform(gen2, c_loc(dx(1)), N))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(hy, dx, hipMemcpyDeviceToHost))
    call hiprandCheck(hiprandDestroyGenerator(gen2))
    if (any(hy /= hx)) then
        write(*,*) "FAILED! the same seed did not reproduce the values"
        call exit(1)
    end if
    call hiprandCheck(hiprandCreateGenerator(gen2, HIPRAND_RNG_PSEUDO_PHILOX4_32_10))
    call hiprandCheck(hiprandSetPseudoRandomGeneratorSeed(gen2, seed + 1))
    call hiprandCheck(hiprandGenerateUniform(gen2, c_loc(dx(1)), N))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(hy, dx, hipMemcpyDeviceToHost))
    call hiprandCheck(hiprandDestroyGenerator(gen2))
    if (count(hy == hx) > N / 100) then
        write(*,*) "FAILED! another seed gave the same values"
        call exit(1)
    end if
    deallocate(hy)

    ! Cleanup
    call hipCheck(hipFree(dx))
    deallocate(hx)
    call hiprandCheck(hiprandDestroyGenerator(gen))

    write(*,*) "PASSED!"

end program hiprand_philox_uniform_test
