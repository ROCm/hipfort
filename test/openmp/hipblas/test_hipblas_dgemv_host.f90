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

! Calls hipBLAS dgemv on plain host allocatables with no OpenMP mapping.
! Under unified shared memory this must work. Without it the call fails.
program test_hipblas_dgemv_host

        use iso_fortran_env,       only: i32=>int32, r64=>real64
        use iso_c_binding
        use hipfort
        use hipfort_hipblas_enums
        use hipfort_hipblas

        implicit none

        ! 4x4 problem: A(i,j)=i+j, x(j)=j, alpha=2, beta=0
        ! y(i) = 2 * sum_{j=1}^{4} (i+j)*j = 20*i + 60
        integer(i32), parameter :: n = 4
        real(r64) :: alpha = 2.0_r64, beta = 0.0_r64

        real(r64), allocatable, target :: A(:,:), x(:), y(:)
        type(c_ptr)  :: handle = c_null_ptr
        integer(kind(HIPBLAS_STATUS_SUCCESS)) :: herr
        integer(i32) :: cerr, i, j
        real(r64)    :: expected
        character(len=8) :: xnack

        call get_environment_variable("HSA_XNACK", xnack)
        write(*,*) "HSA_XNACK = ", trim(xnack)

        allocate(A(n,n), x(n), y(n))
        do j = 1, n
                x(j) = real(j, r64)
                do i = 1, n
                        A(i,j) = real(i + j, r64)
                end do
        end do
        y = 0.0_r64

        herr = hipblasCreate(handle)
        if (herr /= HIPBLAS_STATUS_SUCCESS) error stop "hipblasCreate failed"

        ! Host pointers straight into hipBLAS: no target data, no device copy.
        herr = hipblasDgemv(handle, HIPBLAS_OP_N, n, n, alpha, &
                            c_loc(A(1,1)), n, c_loc(x(1)), 1, beta, c_loc(y(1)), 1)
        if (herr /= HIPBLAS_STATUS_SUCCESS) then
                write(*,*) "hipblasDgemv on host buffers returned status ", herr
                write(*,*) "the GPU cannot reach pageable host memory in this configuration"
                error stop "FAILED"
        end if

        cerr = hipDeviceSynchronize()
        if (cerr /= 0) error stop "hipDeviceSynchronize failed"

        write(*,*) "y = ", y

        do i = 1, n
                expected = 20.0_r64 * real(i, r64) + 60.0_r64
                if (abs(y(i) - expected) > 1.0e-12_r64 * abs(expected)) then
                        write(*,*) "y(", i, ") = ", y(i), " expected ", expected
                        error stop "FAILED"
                end if
        end do

        herr = hipblasDestroy(handle)
        if (herr /= HIPBLAS_STATUS_SUCCESS) error stop "hipblasDestroy failed"
        deallocate(A, x, y)

        write(*,*) "PASSED!"

end program test_hipblas_dgemv_host
