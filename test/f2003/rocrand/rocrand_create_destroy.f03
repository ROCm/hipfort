!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! Copyright (C) 2026 Advanced Micro Devices, Inc. All rights reserved.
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

! Creation and destruction of rocRAND host generators and discrete
! distributions.
!
! rocrand_create_generator_host and rocrand_create_generator_host_blocking
! must each return a non-null Philox generator, destroyed with
! rocrand_destroy_generator. rocrand_create_poisson_distribution (lambda 10)
! and rocrand_create_discrete_distribution (4 values from offset 1) must each
! return a non-null histogram, destroyed with
! rocrand_destroy_discrete_distribution. Objects are destroyed in reverse order.
program rocrand_create_destroy

    use iso_c_binding
    use hipfort_check
    use hipfort_rocrand
    use hipfort_rocrand_enums

    implicit none

    type(c_ptr) :: gen_host = c_null_ptr
    type(c_ptr) :: gen_blocking = c_null_ptr
    type(c_ptr) :: poisson = c_null_ptr
    type(c_ptr) :: discrete = c_null_ptr
    real(c_double), target :: probabilities(4) = [0.1_c_double, 0.2_c_double, 0.3_c_double, 0.4_c_double]

    write(*,"(a)",advance="no") "-- Running test 'rocrand_create_destroy' (Fortran 2003 interfaces) - "

    call rocrandCheck(rocrand_create_generator_host(gen_host, ROCRAND_RNG_PSEUDO_PHILOX4_32_10))
    if (.not. c_associated(gen_host)) then
       write(*,*) "FAILED! rocrand_create_generator_host left the generator null"
       STOP 1
    end if

    call rocrandCheck(rocrand_create_generator_host_blocking(gen_blocking, ROCRAND_RNG_PSEUDO_PHILOX4_32_10))
    if (.not. c_associated(gen_blocking)) then
       write(*,*) "FAILED! rocrand_create_generator_host_blocking left the generator null"
       STOP 1
    end if

    call rocrandCheck(rocrand_create_poisson_distribution(10.0_c_double, poisson))
    if (.not. c_associated(poisson)) then
       write(*,*) "FAILED! rocrand_create_poisson_distribution left the distribution null"
       STOP 1
    end if

    ! The probabilities are read from host memory.
    call rocrandCheck(rocrand_create_discrete_distribution(c_loc(probabilities(1)), 4, 1, discrete))
    if (.not. c_associated(discrete)) then
       write(*,*) "FAILED! rocrand_create_discrete_distribution left the distribution null"
       STOP 1
    end if

    call rocrandCheck(rocrand_destroy_discrete_distribution(discrete))
    call rocrandCheck(rocrand_destroy_discrete_distribution(poisson))
    call rocrandCheck(rocrand_destroy_generator(gen_blocking))
    call rocrandCheck(rocrand_destroy_generator(gen_host))

    write(*,*) "PASSED!"

end program rocrand_create_destroy
