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

! Calls every precision of rocBLAS trsv (strsv, dtrsv, ctrsv, ztrsv) in its
! plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms with uplo = lower and trans = transpose (conjugate
! transpose for c and z), one per batch entry. A holds the (conjugate) transpose
! of a 4 x 4 upper triangular Am with 2 on the diagonal, so op(A) = Am, and an
! unreferenced strictly upper part filled with 7. The right-hand side is Am*xt for
! a known xt of small integers, so the solve is exact and x must equal xt.

program rocblas_trsv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_trsv_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_strsv()
  call run_dtrsv()
  call run_ctrsv()
  call run_ztrsv()

  call rocblasCheck(rocblas_destroy_handle(handle))

  write(*,*) "PASSED!"

contains

  ! Device array of nb device pointers into one buffer, entry b at byte offset (b-1)*stride_bytes
  subroutine make_batch_ptrs(base, stride_bytes, dptrs)
    type(c_ptr), intent(in) :: base
    integer(c_size_t), intent(in) :: stride_bytes
    type(c_ptr), intent(out) :: dptrs
    type(c_ptr), target :: hptrs(nb)
    integer :: b
    do b = 1, nb
      hptrs(b) = transfer(transfer(base, 0_c_intptr_t) + int(b-1, c_intptr_t)*int(stride_bytes, c_intptr_t), base)
    end do
    call hipCheck(hipMalloc(dptrs, int(nb, c_size_t)*c_sizeof(hptrs(1))))
    call hipCheck(hipMemcpy(dptrs, c_loc(hptrs(1)), int(nb, c_size_t)*c_sizeof(hptrs(1)), hipMemcpyHostToDevice))
  end subroutine make_batch_ptrs

  subroutine fail(rname, b, i, err)
    character(len=*), intent(in) :: rname
    integer, intent(in) :: b, i
    real(c_double), intent(in) :: err
    write(*,*) "FAILED! ", trim(rname), ": batch ", b, " element ", i, " error ", err
    call exit(1)
  end subroutine fail

  subroutine run_strsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_A = n*n
    integer, parameter :: sz_x = n
    real(c_float), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_float), allocatable, target :: h_x(:,:)
    real(c_float), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_float) :: Am(n, n), xt(n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = real(0, c_float)
        do j = 1, n
          do i = 1, j
            if (i == j) then
              Am(i,j) = real(2, c_float)
            else
              Am(i,j) = real(mod(i + j + b, 3) - 1, c_float)
            end if
          end do
        end do
        do i = 1, n
          xt(i) = real(i - 2 + b, c_float)
        end do
        h_x(:,b) = matmul(Am, xt)
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              h_A((i-1)*n + j, b) = Am(i,j)
            else
              h_A((i-1)*n + j, b) = real(7, c_float)
            end if
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = real(i - 2 + b, c_float)
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_strsv"
        nbv = 1
        call rocblasCheck(rocblas_strsv(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_strsv_64"
        nbv = 1
        call rocblasCheck(rocblas_strsv_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_strsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_strsv_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_A, &
            int(n, c_int), p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_strsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_strsv_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_A, &
            int(n, c_int64_t), p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_strsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_strsv_strided_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_strsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_strsv_strided_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1,1)), d_x, int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_x
          err = abs((h_x(i,b)) - e_x(i,b))
          if (err > tol*max(1.0_c_float, abs(e_x(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_strsv

  subroutine run_dtrsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_A = n*n
    integer, parameter :: sz_x = n
    real(c_double), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_double), allocatable, target :: h_x(:,:)
    real(c_double), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_double) :: Am(n, n), xt(n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = real(0, c_double)
        do j = 1, n
          do i = 1, j
            if (i == j) then
              Am(i,j) = real(2, c_double)
            else
              Am(i,j) = real(mod(i + j + b, 3) - 1, c_double)
            end if
          end do
        end do
        do i = 1, n
          xt(i) = real(i - 2 + b, c_double)
        end do
        h_x(:,b) = matmul(Am, xt)
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              h_A((i-1)*n + j, b) = Am(i,j)
            else
              h_A((i-1)*n + j, b) = real(7, c_double)
            end if
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = real(i - 2 + b, c_double)
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dtrsv"
        nbv = 1
        call rocblasCheck(rocblas_dtrsv(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_dtrsv_64"
        nbv = 1
        call rocblasCheck(rocblas_dtrsv_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_dtrsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_dtrsv_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_A, &
            int(n, c_int), p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dtrsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dtrsv_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_A, &
            int(n, c_int64_t), p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dtrsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dtrsv_strided_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_dtrsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dtrsv_strided_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1,1)), d_x, int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_x
          err = abs((h_x(i,b)) - e_x(i,b))
          if (err > tol*max(1.0_c_double, abs(e_x(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_dtrsv

  subroutine run_ctrsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_A = n*n
    integer, parameter :: sz_x = n
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    complex(c_float_complex), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_float_complex) :: Am(n, n), xt(n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = cmplx(0, 0, c_float)
        do j = 1, n
          do i = 1, j
            if (i == j) then
              Am(i,j) = cmplx(2, 0, c_float)
            else
              Am(i,j) = cmplx(mod(i + j + b, 3) - 1, mod(i*j, 3) - 1, c_float)
            end if
          end do
        end do
        do i = 1, n
          xt(i) = cmplx(i - 2 + b, b - i, c_float)
        end do
        h_x(:,b) = matmul(Am, xt)
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              h_A((i-1)*n + j, b) = conjg(Am(i,j))
            else
              h_A((i-1)*n + j, b) = cmplx(7, 7, c_float)
            end if
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = cmplx(i - 2 + b, b - i, c_float)
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ctrsv"
        nbv = 1
        call rocblasCheck(rocblas_ctrsv(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_ctrsv_64"
        nbv = 1
        call rocblasCheck(rocblas_ctrsv_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_ctrsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_ctrsv_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_A, &
            int(n, c_int), p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ctrsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ctrsv_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_A, &
            int(n, c_int64_t), p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ctrsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ctrsv_strided_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ctrsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ctrsv_strided_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1,1)), d_x, int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_x
          err = abs((h_x(i,b)) - e_x(i,b))
          if (err > tol*max(1.0_c_float, abs(e_x(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_ctrsv

  subroutine run_ztrsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_A = n*n
    integer, parameter :: sz_x = n
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    complex(c_double_complex), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_double_complex) :: Am(n, n), xt(n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*16_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = cmplx(0, 0, c_double)
        do j = 1, n
          do i = 1, j
            if (i == j) then
              Am(i,j) = cmplx(2, 0, c_double)
            else
              Am(i,j) = cmplx(mod(i + j + b, 3) - 1, mod(i*j, 3) - 1, c_double)
            end if
          end do
        end do
        do i = 1, n
          xt(i) = cmplx(i - 2 + b, b - i, c_double)
        end do
        h_x(:,b) = matmul(Am, xt)
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              h_A((i-1)*n + j, b) = conjg(Am(i,j))
            else
              h_A((i-1)*n + j, b) = cmplx(7, 7, c_double)
            end if
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = cmplx(i - 2 + b, b - i, c_double)
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ztrsv"
        nbv = 1
        call rocblasCheck(rocblas_ztrsv(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_ztrsv_64"
        nbv = 1
        call rocblasCheck(rocblas_ztrsv_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_ztrsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_ztrsv_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_A, &
            int(n, c_int), p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ztrsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ztrsv_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_A, &
            int(n, c_int64_t), p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ztrsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ztrsv_strided_batched(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ztrsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ztrsv_strided_batched_64(handle, int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1,1)), d_x, int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_x
          err = abs((h_x(i,b)) - e_x(i,b))
          if (err > tol*max(1.0_c_double, abs(e_x(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_ztrsv

end program rocblas_trsv_variants
