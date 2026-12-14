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

! rocRAND generators and output types that no other test exercises.
!
! A Philox generator, seeded and set up with rocrand_initialize_generator,
! fills 65536 values with rocrand_generate (32-bit), rocrand_generate_char,
! rocrand_generate_short and rocrand_generate_uniform_half: each sample mean,
! scaled to [0,1], must be 1/2 within 0.01. rocrand_set_offset(0) and
! rocrand_set_ordering(ROCRAND_ORDERING_PSEUDO_DEFAULT) reset the state, so the
! next rocrand_generate must repeat the first one exactly.
! rocrand_generate_normal_half (mean 0, stddev 1) must give mean 0 and stddev 1
! within 0.02, rocrand_generate_log_normal_half (0, 1) positive values of mean
! exp(1/2) within 0.05. Half values are decoded on the host.
! A Sobol64 generator fills 64-bit values with rocrand_generate_long_long
! (scaled mean 1/2 within 0.01). An LFSR113 generator seeded twice with the
! same rocrand_set_seed_uint4 must give the same uniform values twice.
! rocrand_get_direction_vectors32/64 must return the Joe-Kuo tables, whose first
! dimension is 2^31, 2^30, ..., 1 (2^63, ..., 1 for 64 bits), and
! rocrand_get_scramble_constants32/64 non-null tables.
program rocrand_generate_variants

    use iso_c_binding
    use hipfort
    use hipfort_check
    use hipfort_rocrand
    use hipfort_rocrand_enums
    use hipfort_rocrand_types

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
    real(c_float), allocatable, target :: hf(:), hf2(:)
    real(c_double), allocatable :: v(:)
    integer(c_int), pointer :: dv32(:) => null()
    integer(c_int64_t), pointer :: dv64(:) => null()
    integer(c_int), pointer :: sc32(:) => null()
    integer(c_int64_t), pointer :: sc64(:) => null()
    type(uint4) :: seed4
    integer :: i, k
    real(c_double) :: mean, std

    write(*,"(a)",advance="no") "-- Running test 'rocrand_generate_variants' (Fortran 2003 interfaces) - "

    allocate(hc(N), hs(N), hu(N), hu2(N), hl(N), hf(N), hf2(N), v(N))
    call hipCheck(hipMalloc(d, N * 8))

    call rocrandCheck(rocrand_create_generator(gen, ROCRAND_RNG_PSEUDO_PHILOX4_32_10))
    call rocrandCheck(rocrand_set_seed(gen, 12345_c_int64_t))
    call rocrandCheck(rocrand_initialize_generator(gen))

    ! 32-bit unsigned integers.
    call rocrandCheck(rocrand_generate(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hu(1)), d, N * 4, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(hu(i), c_double)
        if (v(i) < 0.0d0) v(i) = v(i) + TWO32
    end do
    call check_mean(sum(v) / (N * TWO32), 0.5d0, 0.01d0, "rocrand_generate")

    ! Resetting the offset, then the ordering, restarts the same sequence.
    call rocrandCheck(rocrand_set_offset(gen, 0_c_int64_t))
    call rocrandCheck(rocrand_generate(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hu2(1)), d, N * 4, hipMemcpyDeviceToHost))
    if (any(hu2 /= hu)) then
        write(*,*) "FAILED! rocrand_set_offset(0) did not restart the sequence"
        call exit(1)
    end if
    call rocrandCheck(rocrand_set_ordering(gen, ROCRAND_ORDERING_PSEUDO_DEFAULT))
    call rocrandCheck(rocrand_generate(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hu2(1)), d, N * 4, hipMemcpyDeviceToHost))
    if (any(hu2 /= hu)) then
        write(*,*) "FAILED! rocrand_set_ordering did not restart the sequence"
        call exit(1)
    end if

    ! 8-bit unsigned integers.
    call rocrandCheck(rocrand_generate_char(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hc(1)), d, N, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(iand(int(hc(i)), 255), c_double)
    end do
    call check_mean(sum(v) / (N * 256.0d0), 0.5d0, 0.01d0, "rocrand_generate_char")

    ! 16-bit unsigned integers.
    call rocrandCheck(rocrand_generate_short(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(iand(int(hs(i)), 65535), c_double)
    end do
    call check_mean(sum(v) / (N * 65536.0d0), 0.5d0, 0.01d0, "rocrand_generate_short")

    ! Uniform halves in (0,1].
    call rocrandCheck(rocrand_generate_uniform_half(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = half_to_double(hs(i))
    end do
    if (any(v < 0.0d0) .or. any(v > 1.0d0)) then
        write(*,*) "FAILED! rocrand_generate_uniform_half: value outside [0,1]: ", minval(v), maxval(v)
        call exit(1)
    end if
    call check_mean(sum(v) / N, 0.5d0, 0.01d0, "rocrand_generate_uniform_half")

    ! Normal halves, mean 0 and standard deviation 1.
    call rocrandCheck(rocrand_generate_normal_half(gen, d, N, HALF_ZERO, HALF_ONE))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = half_to_double(hs(i))
    end do
    mean = sum(v) / N
    std = sqrt(sum((v - mean)**2) / N)
    call check_mean(mean, 0.0d0, 0.02d0, "rocrand_generate_normal_half")
    call check_mean(std, 1.0d0, 0.02d0, "rocrand_generate_normal_half (stddev)")

    ! Log-normal halves of parameters 0 and 1: positive, mean exp(1/2).
    call rocrandCheck(rocrand_generate_log_normal_half(gen, d, N, HALF_ZERO, HALF_ONE))
    call hipCheck(hipMemcpy(c_loc(hs(1)), d, N * 2, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = half_to_double(hs(i))
    end do
    if (any(v < 0.0d0)) then
        write(*,*) "FAILED! rocrand_generate_log_normal_half: negative value ", minval(v)
        call exit(1)
    end if
    call check_mean(sum(v) / N, exp(0.5d0), 0.05d0, "rocrand_generate_log_normal_half")

    call rocrandCheck(rocrand_destroy_generator(gen))

    ! 64-bit unsigned integers from a 64-bit quasi-random generator.
    call rocrandCheck(rocrand_create_generator(gen, ROCRAND_RNG_QUASI_SOBOL64))
    call rocrandCheck(rocrand_generate_long_long(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hl(1)), d, N * 8, hipMemcpyDeviceToHost))
    do i = 1, int(N)
        v(i) = real(hl(i), c_double)
        if (v(i) < 0.0d0) v(i) = v(i) + TWO64
    end do
    call check_mean(sum(v) / (N * TWO64), 0.5d0, 0.01d0, "rocrand_generate_long_long")
    call rocrandCheck(rocrand_destroy_generator(gen))

    ! LFSR113 takes four 32-bit seeds; the same seeds give the same values.
    seed4 = uint4(12345, 23456, 34567, 45678)
    call rocrandCheck(rocrand_create_generator(gen, ROCRAND_RNG_PSEUDO_LFSR113))
    call rocrandCheck(rocrand_set_seed_uint4(gen, seed4))
    call rocrandCheck(rocrand_generate_uniform(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hf(1)), d, N * 4, hipMemcpyDeviceToHost))
    if (any(hf <= 0.0) .or. any(hf > 1.0)) then
        write(*,*) "FAILED! LFSR113: value outside (0,1]: ", minval(hf), maxval(hf)
        call exit(1)
    end if
    call check_mean(real(sum(real(hf, c_double)) / N, c_double), 0.5d0, 0.01d0, "rocrand_set_seed_uint4")
    call rocrandCheck(rocrand_set_seed_uint4(gen, seed4))
    call rocrandCheck(rocrand_generate_uniform(gen, d, N))
    call hipCheck(hipMemcpy(c_loc(hf2(1)), d, N * 4, hipMemcpyDeviceToHost))
    if (any(hf2 /= hf)) then
        write(*,*) "FAILED! rocrand_set_seed_uint4 with the same seeds gave other values"
        call exit(1)
    end if
    call rocrandCheck(rocrand_destroy_generator(gen))

    ! Host tables of the Sobol generators.
    call rocrandCheck(rocrand_get_direction_vectors32(table, ROCRAND_DIRECTION_VECTORS_32_JOEKUO6))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! rocrand_get_direction_vectors32 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, dv32, [32])
    do k = 1, 32
        if (dv32(k) /= ibset(0_c_int, 32 - k)) then
            write(*,*) "FAILED! rocrand_get_direction_vectors32: wrong entry ", k
            call exit(1)
        end if
    end do

    table = c_null_ptr
    call rocrandCheck(rocrand_get_direction_vectors64(table, ROCRAND_DIRECTION_VECTORS_64_JOEKUO6))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! rocrand_get_direction_vectors64 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, dv64, [64])
    do k = 1, 64
        if (dv64(k) /= ibset(0_c_int64_t, 64 - k)) then
            write(*,*) "FAILED! rocrand_get_direction_vectors64: wrong entry ", k
            call exit(1)
        end if
    end do

    table = c_null_ptr
    call rocrandCheck(rocrand_get_scramble_constants32(table))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! rocrand_get_scramble_constants32 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, sc32, [16])
    if (all(sc32 == 0)) then
        write(*,*) "FAILED! rocrand_get_scramble_constants32: the table starts with zeros"
        call exit(1)
    end if

    table = c_null_ptr
    call rocrandCheck(rocrand_get_scramble_constants64(table))
    if (.not. c_associated(table)) then
        write(*,*) "FAILED! rocrand_get_scramble_constants64 returned a null table"
        call exit(1)
    end if
    call c_f_pointer(table, sc64, [16])
    if (all(sc64 == 0)) then
        write(*,*) "FAILED! rocrand_get_scramble_constants64: the table starts with zeros"
        call exit(1)
    end if

    call hipCheck(hipFree(d))
    deallocate(hc, hs, hu, hu2, hl, hf, hf2, v)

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

end program rocrand_generate_variants
