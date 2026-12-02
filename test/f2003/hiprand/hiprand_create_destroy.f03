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

! Creation and destruction of a hipRAND host generator and a Poisson
! distribution.
!
! hiprandCreateGeneratorHost must return a non-null XORWOW generator,
! destroyed with hiprandDestroyGenerator. hiprandCreatePoissonDistribution
! (lambda 10) must return a non-null histogram, destroyed with
! hiprandDestroyDistribution. Objects are destroyed in reverse order.
program hiprand_create_destroy

    use iso_c_binding
    use hipfort_check
    use hipfort_hiprand
    use hipfort_hiprand_enums

    implicit none

    type(c_ptr) :: gen_host = c_null_ptr
    type(c_ptr) :: poisson = c_null_ptr

    write(*,"(a)",advance="no") "-- Running test 'hiprand_create_destroy' (Fortran 2003 interfaces) - "

    call hiprandCheck(hiprandCreateGeneratorHost(gen_host, HIPRAND_RNG_PSEUDO_XORWOW))
    if (.not. c_associated(gen_host)) then
       write(*,*) "FAILED! hiprandCreateGeneratorHost left the generator null"
       STOP 1
    end if

    call hiprandCheck(hiprandCreatePoissonDistribution(10.0_c_double, poisson))
    if (.not. c_associated(poisson)) then
       write(*,*) "FAILED! hiprandCreatePoissonDistribution left the distribution null"
       STOP 1
    end if

    call hiprandCheck(hiprandDestroyDistribution(poisson))
    call hiprandCheck(hiprandDestroyGenerator(gen_host))

    write(*,*) "PASSED!"

end program hiprand_create_destroy
