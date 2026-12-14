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

! Calls every precision of rocBLAS gemv (sgemv, dgemv, cgemv, zgemv) in its
! plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms on a 4 x 3 matrix of small integers, one per batch
! entry, and checks y = alpha*A*x + beta*y against the host result.

program rocblas_gemv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_gemv_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_sgemv()
  call run_dgemv()
  call run_cgemv()
  call run_zgemv()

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

  subroutine run_sgemv()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_A = m*n
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = m
    real(c_float), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_float), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_y(:,:)
    real(c_float), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_float), target :: sc_alpha
    real(c_float) :: alpha
    real(c_float), target :: sc_beta
    real(c_float) :: beta
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_float) :: Am(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*4_c_size_t, p_y)
    sc_alpha = real(2, c_float)
    alpha = (sc_alpha)
    sc_beta = real(1, c_float)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = real(mod(i + 2*j + b, 5) - 2, c_float)
          end do
        end do
        do i = 1, n
          h_x(i,b) = real(mod(i + b, 3) - 1, c_float)
        end do
        do i = 1, m
          h_y(i,b) = real(mod(3*i + b, 4) - 1, c_float)
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [m, n])
        e_y(:,b) = alpha*matmul(Am, h_x(:,b)) + beta*h_y(:,b)
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_sgemv"
        nbv = 1
        call rocblasCheck(rocblas_sgemv(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_x, int(1, c_int), c_loc(sc_beta), d_y, &
            int(1, c_int)))
      case (2)
        rname = "rocblas_sgemv_64"
        nbv = 1
        call rocblasCheck(rocblas_sgemv_64(handle, int(rocblas_operation_none, c_int), int(m, c_int64_t), &
            int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(sc_beta), d_y, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_sgemv_batched"
        nbv = nb
        call rocblasCheck(rocblas_sgemv_batched(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), p_A, int(m, c_int), p_x, int(1, c_int), c_loc(sc_beta), p_y, &
            int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_sgemv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sgemv_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, int(m, c_int64_t), p_x, &
            int(1, c_int64_t), c_loc(sc_beta), p_y, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_sgemv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_sgemv_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), int(sz_A, c_int64_t), d_x, &
            int(1, c_int), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, int(1, c_int), int(sz_y, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_sgemv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sgemv_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), &
            int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, &
            int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1,1)), d_y, int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_y
          err = abs((h_y(i,b)) - e_y(i,b))
          if (err > tol*max(1.0_c_float, abs(e_y(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_sgemv

  subroutine run_dgemv()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_A = m*n
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = m
    real(c_double), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_double), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_y(:,:)
    real(c_double), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_double), target :: sc_alpha
    real(c_double) :: alpha
    real(c_double), target :: sc_beta
    real(c_double) :: beta
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_double) :: Am(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)
    sc_alpha = real(2, c_double)
    alpha = (sc_alpha)
    sc_beta = real(1, c_double)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = real(mod(i + 2*j + b, 5) - 2, c_double)
          end do
        end do
        do i = 1, n
          h_x(i,b) = real(mod(i + b, 3) - 1, c_double)
        end do
        do i = 1, m
          h_y(i,b) = real(mod(3*i + b, 4) - 1, c_double)
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [m, n])
        e_y(:,b) = alpha*matmul(Am, h_x(:,b)) + beta*h_y(:,b)
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dgemv"
        nbv = 1
        call rocblasCheck(rocblas_dgemv(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_x, int(1, c_int), c_loc(sc_beta), d_y, &
            int(1, c_int)))
      case (2)
        rname = "rocblas_dgemv_64"
        nbv = 1
        call rocblasCheck(rocblas_dgemv_64(handle, int(rocblas_operation_none, c_int), int(m, c_int64_t), &
            int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(sc_beta), d_y, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_dgemv_batched"
        nbv = nb
        call rocblasCheck(rocblas_dgemv_batched(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), p_A, int(m, c_int), p_x, int(1, c_int), c_loc(sc_beta), p_y, &
            int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dgemv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dgemv_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, int(m, c_int64_t), p_x, &
            int(1, c_int64_t), c_loc(sc_beta), p_y, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dgemv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dgemv_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), int(sz_A, c_int64_t), d_x, &
            int(1, c_int), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, int(1, c_int), int(sz_y, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_dgemv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dgemv_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), &
            int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, &
            int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1,1)), d_y, int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_y
          err = abs((h_y(i,b)) - e_y(i,b))
          if (err > tol*max(1.0_c_double, abs(e_y(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_dgemv

  subroutine run_cgemv()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_A = m*n
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = m
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_float_complex), allocatable, target :: h_y(:,:)
    complex(c_float_complex), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_float_complex), target :: sc_alpha
    complex(c_float_complex) :: alpha
    complex(c_float_complex), target :: sc_beta
    complex(c_float_complex) :: beta
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_float_complex) :: Am(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)
    sc_alpha = cmplx(2, 1, c_float)
    alpha = (sc_alpha)
    sc_beta = cmplx(1, -1, c_float)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + 2*j + b, 5) - 2, mod(i*j + b, 3) - 1, c_float)
          end do
        end do
        do i = 1, n
          h_x(i,b) = cmplx(mod(i + b, 3) - 1, mod(2*i + b, 3), c_float)
        end do
        do i = 1, m
          h_y(i,b) = cmplx(mod(3*i + b, 4) - 1, 1 - mod(i, 2), c_float)
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [m, n])
        e_y(:,b) = alpha*matmul(Am, h_x(:,b)) + beta*h_y(:,b)
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_cgemv"
        nbv = 1
        call rocblasCheck(rocblas_cgemv(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_x, int(1, c_int), c_loc(sc_beta), d_y, &
            int(1, c_int)))
      case (2)
        rname = "rocblas_cgemv_64"
        nbv = 1
        call rocblasCheck(rocblas_cgemv_64(handle, int(rocblas_operation_none, c_int), int(m, c_int64_t), &
            int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(sc_beta), d_y, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_cgemv_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgemv_batched(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), p_A, int(m, c_int), p_x, int(1, c_int), c_loc(sc_beta), p_y, &
            int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_cgemv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgemv_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, int(m, c_int64_t), p_x, &
            int(1, c_int64_t), c_loc(sc_beta), p_y, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_cgemv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgemv_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), int(sz_A, c_int64_t), d_x, &
            int(1, c_int), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, int(1, c_int), int(sz_y, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_cgemv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgemv_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), &
            int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, &
            int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1,1)), d_y, int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_y
          err = abs((h_y(i,b)) - e_y(i,b))
          if (err > tol*max(1.0_c_float, abs(e_y(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_cgemv

  subroutine run_zgemv()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_A = m*n
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = m
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_double_complex), allocatable, target :: h_y(:,:)
    complex(c_double_complex), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_double_complex), target :: sc_alpha
    complex(c_double_complex) :: alpha
    complex(c_double_complex), target :: sc_beta
    complex(c_double_complex) :: beta
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_double_complex) :: Am(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*16_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*16_c_size_t, p_y)
    sc_alpha = cmplx(2, 1, c_double)
    alpha = (sc_alpha)
    sc_beta = cmplx(1, -1, c_double)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + 2*j + b, 5) - 2, mod(i*j + b, 3) - 1, c_double)
          end do
        end do
        do i = 1, n
          h_x(i,b) = cmplx(mod(i + b, 3) - 1, mod(2*i + b, 3), c_double)
        end do
        do i = 1, m
          h_y(i,b) = cmplx(mod(3*i + b, 4) - 1, 1 - mod(i, 2), c_double)
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [m, n])
        e_y(:,b) = alpha*matmul(Am, h_x(:,b)) + beta*h_y(:,b)
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zgemv"
        nbv = 1
        call rocblasCheck(rocblas_zgemv(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_x, int(1, c_int), c_loc(sc_beta), d_y, &
            int(1, c_int)))
      case (2)
        rname = "rocblas_zgemv_64"
        nbv = 1
        call rocblasCheck(rocblas_zgemv_64(handle, int(rocblas_operation_none, c_int), int(m, c_int64_t), &
            int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(sc_beta), d_y, int(1, c_int64_t)))
      case (3)
        rname = "rocblas_zgemv_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgemv_batched(handle, int(rocblas_operation_none, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), p_A, int(m, c_int), p_x, int(1, c_int), c_loc(sc_beta), p_y, &
            int(1, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_zgemv_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgemv_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, int(m, c_int64_t), p_x, &
            int(1, c_int64_t), c_loc(sc_beta), p_y, int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_zgemv_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgemv_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), int(sz_A, c_int64_t), d_x, &
            int(1, c_int), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, int(1, c_int), int(sz_y, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_zgemv_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgemv_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, int(m, c_int64_t), &
            int(sz_A, c_int64_t), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), c_loc(sc_beta), d_y, &
            int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1,1)), d_y, int(sz_y*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_y
          err = abs((h_y(i,b)) - e_y(i,b))
          if (err > tol*max(1.0_c_double, abs(e_y(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_A)
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_zgemv

end program rocblas_gemv_variants
