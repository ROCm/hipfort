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

! hipRAND generators and output types that no other test exercises.
!
! A Philox generator, seeded and set up with hiprandGenerateSeeds, fills 65536
! values with hiprandGenerate (32-bit), hiprandGenerateChar,
! hiprandGenerateShort and hiprandGenerateUniformHalf: each sample mean, scaled
! to [0,1], must be 1/2 within 0.01. hiprandSetGeneratorOffset(0) and
! hiprandSetGeneratorOrdering(HIPRAND_ORDERING_PSEUDO_DEFAULT) reset the state,
! so the next hiprandGenerate must repeat the first one exactly.
! hiprandGenerateNormalHalf (mean 0, stddev 1) must give mean 0 and stddev 1
! within 0.02, hiprandGenerateLogNormalHalf (0, 1) positive values of mean
! exp(1/2) within 0.05. Half values are decoded on the host.
! A Sobol64 generator fills 64-bit values with hiprandGenerateLongLong (scaled
! mean 1/2 within 0.01). hiprandGetDirectionVectors32/64 must return the Joe-Kuo
! tables, whose first dimension is 2^31, 2^30, ..., 1 (2^63, ..., 1 for 64
! bits), and hiprandGetScrambleConstants32/64 non-null tables.
! The half and char/short generators are hipRAND extensions with no cuRAND
! counterpart, so the test only builds on the ROCm backend.
program hiprand_generate_variants

    use iso_c_binding
    use hipfort
    use hipfort_check
    use hipfort_hiprand
    use hipfort_hiprand_enums

    implicit none

    integer(c_size_t), parameter :: N = 65536
    integer(c_int16_t), parameter :: HALF_ZERO = 0, HALF_ONE = 15360 ! 0x3C00
    real(c_double), parameter :: TWO32 = 4294967296.0d0
    real(c_double), parameter :: TWO64 = 18446744073709551616.0d0

    type(c_ptr) :: gen = c_null_ptr
    type(c_ptr) :: d = c_null_ptr
    type(c_ptr) :: table = c_null_ptr
    integer(c_int8_t), allocatable, target :: hc(:)
    integer(c_int16_t), allocatable, target :: hs(:)
    integer(c_int32_t), allocatable, target :: hu(:), hu2(:)
    integer(c_int64_t), allocatable, target :: hl(:)
    real(c_double), allocatable :: v(:)
    integer(c_int), pointer :: dv32(:) => null()
    integer(c_int64_t), pointer :: dv64(:) => null()
    integer(c_int), pointer :: sc32(:) => null()
    integer(c_int64_t), pointer :: sc64(:) => null()
    integer :: i, k
    real(c_double) :: mean, std

    write(*,"(a)",advance="no") "-- Running test 'hiprand_generate_variants' (Fortran 2003 interfaces) - "

    allocate(hc(N), hs(N), hu(N), hu2(N), hl(N), v(N))
    call hipCheck(hipMalloc(d, N * 8))

    call hiprandCheck(hiprandCreateGenerator(gen, HIPRAND_RNG_PSEUDO_PHILOX4_32_10))
    call hiprandCheck(hiprandSetPseudoRandomGeneratorSeed(gen, 12345_c_int64_t))
    call hiprandCheck(hiprandGenerateSeeds(gen))

    ! 32-bit unsigned integers.
    call hiprandCheck(hiprandGenerate(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hu(1)), d, N * 4, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(hu(i), c_double)
        if (v(i) < 0.0d0) v(i) = v(i) + TWO32
    end do
    call check_mean(sum(v) / (N * TWO32), 0.5d0, 0.01d0, "hiprandGenerate")

    ! Resetting the offset, then the ordering, restarts the same sequence.
    call hiprandCheck(hiprandSetGeneratorOffset(gen, 0_c_int64_t))
    call hiprandCheck(hiprandGenerate(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hu2(1)), d, N * 4, hipMemcpyDeviceToHost))
    if (any(hu2 /= hu)) then
        write(*,*) "FAILED! hiprandSetGeneratorOffset(0) did not restart the sequence"
        call exit(1)
    end if
    call hiprandCheck(hiprandSetGeneratorOrdering(gen, HIPRAND_ORDERING_PSEUDO_DEFAULT))
    call hiprandCheck(hiprandGenerate(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hu2(1)), d, N * 4, hipMemcpyDeviceToHost))
    if (any(hu2 /= hu)) then
        write(*,*) "FAILED! hiprandSetGeneratorOrdering did not restart the sequence"
        call exit(1)
    end if

    ! 8-bit unsigned integers.
    call hiprandCheck(hiprandGenerateChar(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hc(1)), d, N, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(iand(int(hc(i)), 255), c_double)
    end do
    call check_mean(sum(v) / (N * 256.0d0), 0.5d0, 0.01d0, "hiprandGenerateChar")

    ! 16-bit unsigned integers.
    call hiprandCheck(hiprandGenerateShort(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(iand(int(hs(i)), 65535), c_double)
    end do
    call check_mean(sum(v) / (N * 65536.0d0), 0.5d0, 0.01d0, "hiprandGenerateShort")

    ! Uniform halves in (0,1].
    call hiprandCheck(hiprandGenerateUniformHalf(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = half_to_double(hs(i))
    end do
    if (any(v < 0.0d0) .or. any(v > 1.0d0)) then
        write(*,*) "FAILED! hiprandGenerateUniformHalf: value outside [0,1]: ", minval(v), maxval(v)
        call exit(1)
    end if
    call check_mean(sum(v) / N, 0.5d0, 0.01d0, "hiprandGenerateUniformHalf")

    ! Normal halves, mean 0 and standard deviation 1.
    call hiprandCheck(hiprandGenerateNormalHalf(gen, d, N, HALF_ZERO, HALF_ONE))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = half_to_double(hs(i))
    end do
    mean = sum(v) / N
    std = sqrt(sum((v - mean)**2) / N)
    call check_mean(mean, 0.0d0, 0.02d0, "hiprandGenerateNormalHalf")
    call check_mean(std, 1.0d0, 0.02d0, "hiprandGenerateNormalHalf (stddev)")

    ! Log-normal halves of parameters 0 and 1: positive, mean exp(1/2).
    call hiprandCheck(hiprandGenerateLogNormalHalf(gen, d, N, HALF_ZERO, HALF_ONE))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = half_to_double(hs(i))
    end do
    if (any(v < 0.0d0)) then
        write(*,*) "FAILED! hiprandGenerateLogNormalHalf: negative value ", minval(v)
        call exit(1)
    end if
    call check_mean(sum(v) / N, exp(0.5d0), 0.05d0, "hiprandGenerateLogNormalHalf")

    call hiprandCheck(hiprandDestroyGenerator(gen))

    ! 64-bit unsigned integers from a 64-bit quasi-random generator.
    call hiprandCheck(hiprandCreateGenerator(gen, HIPRAND_RNG_QUASI_SOBOL64))
    call hiprandCheck(hiprandGenerateLongLong(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hl(1)), d, N * 8, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(hl(i), c_double)
        if (v(i) < 0.0d0) v(i) = v(i) + TWO64
    end do
    call check_mean(sum(v) / (N * TWO64), 0.5d0, 0.01d0, "hiprandGenerateLongLong")
    call hiprandCheck(hiprandDestroyGenerator(gen))

    ! Host tables of the Sobol generators.
    call hiprandCheck(hiprandGetDirectionVectors32(table, HIPRAND_DIRECTION_VECTORS_32_JOEKUO6))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! hiprandGetDirectionVectors32 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, dv32, [32])
    do k = 1, 32
        if (dv32(k) /= ibset(0_c_int, 32 - k)) then
            write(*,*) "FAILED! hiprandGetDirectionVectors32: wrong entry ", k
            call exit(1)
        end if
    end do

    table = c_null_ptr
    call hiprandCheck(hiprandGetDirectionVectors64(table, HIPRAND_DIRECTION_VECTORS_64_JOEKUO6))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! hiprandGetDirectionVectors64 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, dv64, [64])
    do k = 1, 64
        if (dv64(k) /= ibset(0_c_int64_t, 64 - k)) then
            write(*,*) "FAILED! hiprandGetDirectionVectors64: wrong entry ", k
            call exit(1)
        end if
    end do

    table = c_null_ptr
    call hiprandCheck(hiprandGetScrambleConstants32(table))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! hiprandGetScrambleConstants32 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, sc32, [16])
    if (all(sc32 == 0)) then
        write(*,*) "FAILED! hiprandGetScrambleConstants32: the table starts with zeros"
        call exit(1)
    end if

    table = c_null_ptr
    call hiprandCheck(hiprandGetScrambleConstants64(table))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! hiprandGetScrambleConstants64 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, sc64, [16])
    if (all(sc64 == 0)) then
        write(*,*) "FAILED! hiprandGetScrambleConstants64: the table starts with zeros"
        call exit(1)
    end if

    call hipCheck(hipFree(d))
    deallocate(hc, hs, hu, hu2, hl, v)

    write(*,*) "PASSED!"

contains

    subroutine check_mean(got, expected, tol, label)
        real(c_double), intent(in) :: got, expected, tol
        character(len=*), intent(in) :: label
        if (abs(got - expected) > tol) then
            write(*,*) "FAILED! ", label, ": got ", got, " expected ", expected
            call exit(1)
        end if
    end subroutine

    ! IEEE binary16 bits to a double.
    function half_to_double(h) result(r)
        integer(c_int16_t), intent(in) :: h
        real(c_double) :: r
        integer :: bits, e, m
        bits = iand(int(h), 65535)
        e = iand(ishft(bits, -10), 31)
        m = iand(bits, 1023)
        if (e == 0) then
            r = m * 2.0d0**(-24)
        else if (e == 31) then
            r = huge(1.0d0)
        else
            r = (1.0d0 + m / 1024.0d0) * 2.0d0**(e - 15)
        end if
        if (btest(bits, 15)) r = -r
    end function

end program hiprand_generate_variants
