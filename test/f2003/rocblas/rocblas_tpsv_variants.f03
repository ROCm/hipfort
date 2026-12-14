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

! Calls every precision of rocBLAS tpsv (stpsv, dtpsv, ctpsv, ztpsv) in its
! plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms on a 4 x 4 upper triangular matrix in packed storage
! with 2 on the diagonal, one per batch entry. The right-hand side is A*xt for a
! known xt of small integers, so the solve is exact and x must equal xt.

program rocblas_tpsv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_tpsv_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_stpsv()
  call run_dtpsv()
  call run_ctpsv()
  call run_ztpsv()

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

  subroutine run_stpsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_a = n*(n+1)/2
    integer, parameter :: sz_x = n
    real(c_float), allocatable, target :: h_a(:,:)
    type(c_ptr) :: d_a, p_a
    real(c_float), allocatable, target :: h_x(:,:)
    real(c_float), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_float) :: Am(n, n), xt(n)

    allocate(h_a(sz_a, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_a, int(sz_a*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_a, int(sz_a, c_size_t)*4_c_size_t, p_a)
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
          do i = 1, j
            h_a(i + j*(j-1)/2, b) = Am(i,j)
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = real(i - 2 + b, c_float)
        end do
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1,1)), int(sz_a*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_stpsv"
        nbv = 1
        call rocblasCheck(rocblas_stpsv(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_stpsv_64"
        nbv = 1
        call rocblasCheck(rocblas_stpsv_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_stpsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_stpsv_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_a, &
            p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_stpsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_stpsv_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_a, &
            p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_stpsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_stpsv_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_stpsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_stpsv_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_a)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_stpsv

  subroutine run_dtpsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_a = n*(n+1)/2
    integer, parameter :: sz_x = n
    real(c_double), allocatable, target :: h_a(:,:)
    type(c_ptr) :: d_a, p_a
    real(c_double), allocatable, target :: h_x(:,:)
    real(c_double), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_double) :: Am(n, n), xt(n)

    allocate(h_a(sz_a, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_a, int(sz_a*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_a, int(sz_a, c_size_t)*8_c_size_t, p_a)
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
          do i = 1, j
            h_a(i + j*(j-1)/2, b) = Am(i,j)
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = real(i - 2 + b, c_double)
        end do
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1,1)), int(sz_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dtpsv"
        nbv = 1
        call rocblasCheck(rocblas_dtpsv(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_dtpsv_64"
        nbv = 1
        call rocblasCheck(rocblas_dtpsv_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_dtpsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_dtpsv_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_a, &
            p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dtpsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dtpsv_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_a, &
            p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dtpsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dtpsv_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_dtpsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dtpsv_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_a)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_dtpsv

  subroutine run_ctpsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_a = n*(n+1)/2
    integer, parameter :: sz_x = n
    complex(c_float_complex), allocatable, target :: h_a(:,:)
    type(c_ptr) :: d_a, p_a
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    complex(c_float_complex), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_float_complex) :: Am(n, n), xt(n)

    allocate(h_a(sz_a, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_a, int(sz_a*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_a, int(sz_a, c_size_t)*8_c_size_t, p_a)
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
          do i = 1, j
            h_a(i + j*(j-1)/2, b) = Am(i,j)
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = cmplx(i - 2 + b, b - i, c_float)
        end do
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1,1)), int(sz_a*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ctpsv"
        nbv = 1
        call rocblasCheck(rocblas_ctpsv(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_ctpsv_64"
        nbv = 1
        call rocblasCheck(rocblas_ctpsv_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_ctpsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_ctpsv_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_a, &
            p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ctpsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ctpsv_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_a, &
            p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ctpsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ctpsv_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ctpsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ctpsv_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_a)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_ctpsv

  subroutine run_ztpsv()
    integer, parameter :: n = 4
    integer, parameter :: sz_a = n*(n+1)/2
    integer, parameter :: sz_x = n
    complex(c_double_complex), allocatable, target :: h_a(:,:)
    type(c_ptr) :: d_a, p_a
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    complex(c_double_complex), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_double_complex) :: Am(n, n), xt(n)

    allocate(h_a(sz_a, nb))
    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_a, int(sz_a*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_a, int(sz_a, c_size_t)*16_c_size_t, p_a)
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
          do i = 1, j
            h_a(i + j*(j-1)/2, b) = Am(i,j)
          end do
        end do
      end do
      do b = 1, nb
        do i = 1, n
          e_x(i,b) = cmplx(i - 2 + b, b - i, c_double)
        end do
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1,1)), int(sz_a*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ztpsv"
        nbv = 1
        call rocblasCheck(rocblas_ztpsv(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            d_x, int(1, c_int)))
      case (2)
        rname = "rocblas_ztpsv_64"
        nbv = 1
        call rocblasCheck(rocblas_ztpsv_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            d_x, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_ztpsv_batched"
        nbv = nb
        call rocblasCheck(rocblas_ztpsv_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), p_a, &
            p_x, int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ztpsv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ztpsv_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), p_a, &
            p_x, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ztpsv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ztpsv_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int), int(sz_x, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ztpsv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ztpsv_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(rocblas_diagonal_non_unit, c_int), int(n, c_int64_t), d_a, &
            int(sz_a, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_a)
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_ztpsv

end program rocblas_tpsv_variants
