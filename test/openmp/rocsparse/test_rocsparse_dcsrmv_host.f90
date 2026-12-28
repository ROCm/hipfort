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

! Host-buffer CSR SpMV: row pointers, column indices, values, x and y are plain
! Fortran allocatables with no OpenMP mapping. rocSPARSE receives host addresses.
! Requires unified shared memory (HSA_XNACK=1) on MI300A.
!
! No csrmv analysis, so rocSPARSE uses its row-split kernel: the analysis for the
! adaptive kernel copies the row pointers with hipMemcpyDeviceToHost, which HIP
! rejects for memory it did not allocate or register.
program test_rocsparse_dcsrmv_host

        use iso_fortran_env,  only: i32=>int32, r64=>real64
        use iso_c_binding
        use hipfort
        use hipfort_rocsparse

        implicit none

        ! 4x4 sparse matrix in CSR (0-based):
        !   A = [[2,0,0,1], [0,3,1,0], [0,0,4,2], [1,0,0,5]]
        !   x = [1,2,3,4]  =>  y = A*x = [6, 9, 20, 21]
        integer(i32), parameter :: m_dim = 4, n_dim = 4, nnz = 8

        integer(i32), allocatable, target :: csr_row_ptr(:), csr_col_ind(:)
        real(r64),    allocatable, target :: csr_val(:), x(:), y(:)

        real(r64)    :: alpha = 1.0_r64, beta = 0.0_r64
        real(r64)    :: expected(4)
        type(c_ptr)  :: handle = c_null_ptr, descr = c_null_ptr
        integer(i32) :: cerr, i
        character(len=8) :: xnack

        call get_environment_variable("HSA_XNACK", xnack)
        write(*,*) "HSA_XNACK = ", trim(xnack)

        allocate(csr_row_ptr(m_dim+1), csr_col_ind(nnz), csr_val(nnz), x(n_dim), y(m_dim))

        csr_row_ptr = [0, 2, 4, 6, 8]
        csr_col_ind = [0, 3, 1, 2, 2, 3, 0, 3]
        csr_val     = [2.0_r64, 1.0_r64, 3.0_r64, 1.0_r64, 4.0_r64, 2.0_r64, 1.0_r64, 5.0_r64]
        x           = [1.0_r64, 2.0_r64, 3.0_r64, 4.0_r64]
        y           = 0.0_r64

        expected    = [6.0_r64, 9.0_r64, 20.0_r64, 21.0_r64]

        cerr = rocsparse_create_handle(handle)
        if (cerr /= rocsparse_status_success) error stop "rocsparse_create_handle failed"

        cerr = rocsparse_create_mat_descr(descr)
        if (cerr /= rocsparse_status_success) error stop "rocsparse_create_mat_descr failed"

        ! y = alpha*A*x + beta*y. All buffers are host allocatables.
        cerr = rocsparse_dcsrmv(handle, rocsparse_operation_none, &
                m_dim, n_dim, nnz, alpha, descr, &
                c_loc(csr_val(1)), c_loc(csr_row_ptr(1)), c_loc(csr_col_ind(1)), c_null_ptr, &
                c_loc(x(1)), beta, c_loc(y(1)))
        if (cerr /= rocsparse_status_success) then
                write(*,*) "rocsparse_dcsrmv on host buffers returned status ", cerr
                error stop "FAILED"
        end if

        cerr = hipDeviceSynchronize()
        if (cerr /= 0) error stop "hipDeviceSynchronize failed"

        write(*,*) "y =", y

        do i = 1, m_dim
                if (abs(y(i) - expected(i)) > 1.0e-12_r64) then
                        write(*,*) "y(", i, ") =", y(i), " expected", expected(i)
                        error stop "FAILED"
                end if
        end do

        cerr = rocsparse_destroy_mat_descr(descr)
        if (cerr /= rocsparse_status_success) error stop "rocsparse_destroy_mat_descr failed"

        cerr = rocsparse_destroy_handle(handle)
        if (cerr /= rocsparse_status_success) error stop "rocsparse_destroy_handle failed"

        deallocate(csr_row_ptr, csr_col_ind, csr_val, x, y)

        write(*,*) "PASSED!"

end program test_rocsparse_dcsrmv_host
