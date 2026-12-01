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

! hiprandSetStream on an XORWOW device generator.
!
! A new HIP stream is set on the generator, then the default stream (null) is
! set back. Both calls must succeed. hipRAND has no hiprandGetStream, so the
! stream is not read back. The generator is destroyed before the stream.
program hiprand_stream

    use iso_c_binding
    use hipfort
    use hipfort_check
    use hipfort_hiprand
    use hipfort_hiprand_enums

    implicit none

    type(c_ptr) :: gen = c_null_ptr
    type(c_ptr) :: stream = c_null_ptr

    write(*,"(a)",advance="no") "-- Running test 'hiprand_stream' (Fortran 2003 interfaces) - "

    call hiprandCheck(hiprandCreateGenerator(gen, HIPRAND_RNG_PSEUDO_XORWOW))
    call hipCheck(hipStreamCreate(stream))

    call hiprandCheck(hiprandSetStream(gen, stream))
    call hiprandCheck(hiprandSetStream(gen, c_null_ptr))

    call hiprandCheck(hiprandDestroyGenerator(gen))
    call hipCheck(hipStreamDestroy(stream))

    write(*,*) "PASSED!"

end program hiprand_stream
