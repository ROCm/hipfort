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

! Calls rocBLAS ger (sger, dger), geru (cgeru, zgeru) and gerc (cgerc, zgerc) in
! their plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms on a 4 x 3 matrix, one per batch entry, and checks
! A = alpha*x*y**T + A (ger, geru) and A = alpha*x*y**H + A (gerc) against the
! host result.

program rocblas_ger_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_ger_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_sger()
  call run_dger()
  call run_cgeru()
  call run_zgeru()
  call run_cgerc()
  call run_zgerc()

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

  subroutine run_sger()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_x = m
    integer, parameter :: sz_y = n
    integer, parameter :: sz_A = m*n
    real(c_float), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_float), allocatable, target :: h_A(:,:)
    real(c_float), allocatable :: e_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_float), target :: sc_alpha
    real(c_float) :: alpha
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_A(sz_A, nb))
    allocate(e_A(sz_A, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*4_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*4_c_size_t, p_A)
    sc_alpha = real(2, c_float)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = real(mod(i + 2*j + b, 5) - 2, c_float)
          end do
        end do
        do i = 1, m
          h_x(i,b) = real(mod(i + b, 3) - 1, c_float)
        end do
        do j = 1, n
          h_y(j,b) = real(mod(3*j + b, 4) - 1, c_float)
        end do
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_A((j-1)*m + i, b) = h_A((j-1)*m + i, b) + alpha*h_x(i,b)*(h_y(j,b))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_sger"
        nbv = 1
        call rocblasCheck(rocblas_sger(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_x, &
            int(1, c_int), d_y, int(1, c_int), d_A, int(m, c_int)))
      case (2)
        rname = "rocblas_sger_64"
        nbv = 1
        call rocblasCheck(rocblas_sger_64(handle, int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_x, &
            int(1, c_int64_t), d_y, int(1, c_int64_t), d_A, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_sger_batched"
        nbv = nb
        call rocblasCheck(rocblas_sger_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_x, &
            int(1, c_int), p_y, int(1, c_int), p_A, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_sger_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sger_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), p_x, int(1, c_int64_t), p_y, int(1, c_int64_t), p_A, int(m, c_int64_t), &
            int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_sger_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_sger_strided_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), &
            d_x, int(1, c_int), int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_sger_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sger_strided_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), d_y, int(1, c_int64_t), &
            int(sz_y, c_int64_t), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1,1)), d_A, int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_A
          err = abs((h_A(i,b)) - e_A(i,b))
          if (err > tol*max(1.0_c_float, abs(e_A(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_A)
    deallocate(e_A)
  end subroutine run_sger

  subroutine run_dger()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_x = m
    integer, parameter :: sz_y = n
    integer, parameter :: sz_A = m*n
    real(c_double), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_double), allocatable, target :: h_A(:,:)
    real(c_double), allocatable :: e_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_double), target :: sc_alpha
    real(c_double) :: alpha
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_A(sz_A, nb))
    allocate(e_A(sz_A, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    sc_alpha = real(2, c_double)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = real(mod(i + 2*j + b, 5) - 2, c_double)
          end do
        end do
        do i = 1, m
          h_x(i,b) = real(mod(i + b, 3) - 1, c_double)
        end do
        do j = 1, n
          h_y(j,b) = real(mod(3*j + b, 4) - 1, c_double)
        end do
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_A((j-1)*m + i, b) = h_A((j-1)*m + i, b) + alpha*h_x(i,b)*(h_y(j,b))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dger"
        nbv = 1
        call rocblasCheck(rocblas_dger(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_x, &
            int(1, c_int), d_y, int(1, c_int), d_A, int(m, c_int)))
      case (2)
        rname = "rocblas_dger_64"
        nbv = 1
        call rocblasCheck(rocblas_dger_64(handle, int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_x, &
            int(1, c_int64_t), d_y, int(1, c_int64_t), d_A, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_dger_batched"
        nbv = nb
        call rocblasCheck(rocblas_dger_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_x, &
            int(1, c_int), p_y, int(1, c_int), p_A, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dger_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dger_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), p_x, int(1, c_int64_t), p_y, int(1, c_int64_t), p_A, int(m, c_int64_t), &
            int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dger_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dger_strided_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), &
            d_x, int(1, c_int), int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_dger_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dger_strided_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), d_y, int(1, c_int64_t), &
            int(sz_y, c_int64_t), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1,1)), d_A, int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_A
          err = abs((h_A(i,b)) - e_A(i,b))
          if (err > tol*max(1.0_c_double, abs(e_A(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_A)
    deallocate(e_A)
  end subroutine run_dger

  subroutine run_cgeru()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_x = m
    integer, parameter :: sz_y = n
    integer, parameter :: sz_A = m*n
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_float_complex), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    complex(c_float_complex), allocatable :: e_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_float_complex), target :: sc_alpha
    complex(c_float_complex) :: alpha
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_A(sz_A, nb))
    allocate(e_A(sz_A, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    sc_alpha = cmplx(2, 1, c_float)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + 2*j + b, 5) - 2, mod(i*j + b, 3) - 1, c_float)
          end do
        end do
        do i = 1, m
          h_x(i,b) = cmplx(mod(i + b, 3) - 1, mod(2*i + b, 3), c_float)
        end do
        do j = 1, n
          h_y(j,b) = cmplx(mod(3*j + b, 4) - 1, 1 - mod(j, 2), c_float)
        end do
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_A((j-1)*m + i, b) = h_A((j-1)*m + i, b) + alpha*h_x(i,b)*h_y(j,b)
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_cgeru"
        nbv = 1
        call rocblasCheck(rocblas_cgeru(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_x, &
            int(1, c_int), d_y, int(1, c_int), d_A, int(m, c_int)))
      case (2)
        rname = "rocblas_cgeru_64"
        nbv = 1
        call rocblasCheck(rocblas_cgeru_64(handle, int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_x, &
            int(1, c_int64_t), d_y, int(1, c_int64_t), d_A, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_cgeru_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgeru_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_x, &
            int(1, c_int), p_y, int(1, c_int), p_A, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_cgeru_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgeru_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), p_x, int(1, c_int64_t), p_y, int(1, c_int64_t), p_A, int(m, c_int64_t), &
            int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_cgeru_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgeru_strided_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), &
            d_x, int(1, c_int), int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_cgeru_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgeru_strided_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), d_y, int(1, c_int64_t), &
            int(sz_y, c_int64_t), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1,1)), d_A, int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_A
          err = abs((h_A(i,b)) - e_A(i,b))
          if (err > tol*max(1.0_c_float, abs(e_A(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_A)
    deallocate(e_A)
  end subroutine run_cgeru

  subroutine run_zgeru()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_x = m
    integer, parameter :: sz_y = n
    integer, parameter :: sz_A = m*n
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_double_complex), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    complex(c_double_complex), allocatable :: e_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_double_complex), target :: sc_alpha
    complex(c_double_complex) :: alpha
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_A(sz_A, nb))
    allocate(e_A(sz_A, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*16_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*16_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    sc_alpha = cmplx(2, 1, c_double)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + 2*j + b, 5) - 2, mod(i*j + b, 3) - 1, c_double)
          end do
        end do
        do i = 1, m
          h_x(i,b) = cmplx(mod(i + b, 3) - 1, mod(2*i + b, 3), c_double)
        end do
        do j = 1, n
          h_y(j,b) = cmplx(mod(3*j + b, 4) - 1, 1 - mod(j, 2), c_double)
        end do
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_A((j-1)*m + i, b) = h_A((j-1)*m + i, b) + alpha*h_x(i,b)*h_y(j,b)
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zgeru"
        nbv = 1
        call rocblasCheck(rocblas_zgeru(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_x, &
            int(1, c_int), d_y, int(1, c_int), d_A, int(m, c_int)))
      case (2)
        rname = "rocblas_zgeru_64"
        nbv = 1
        call rocblasCheck(rocblas_zgeru_64(handle, int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_x, &
            int(1, c_int64_t), d_y, int(1, c_int64_t), d_A, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_zgeru_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgeru_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_x, &
            int(1, c_int), p_y, int(1, c_int), p_A, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_zgeru_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgeru_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), p_x, int(1, c_int64_t), p_y, int(1, c_int64_t), p_A, int(m, c_int64_t), &
            int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_zgeru_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgeru_strided_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), &
            d_x, int(1, c_int), int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_zgeru_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgeru_strided_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), d_y, int(1, c_int64_t), &
            int(sz_y, c_int64_t), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1,1)), d_A, int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_A
          err = abs((h_A(i,b)) - e_A(i,b))
          if (err > tol*max(1.0_c_double, abs(e_A(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_A)
    deallocate(e_A)
  end subroutine run_zgeru

  subroutine run_cgerc()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_x = m
    integer, parameter :: sz_y = n
    integer, parameter :: sz_A = m*n
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_float_complex), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    complex(c_float_complex), allocatable :: e_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_float_complex), target :: sc_alpha
    complex(c_float_complex) :: alpha
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_A(sz_A, nb))
    allocate(e_A(sz_A, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    sc_alpha = cmplx(2, 1, c_float)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + 2*j + b, 5) - 2, mod(i*j + b, 3) - 1, c_float)
          end do
        end do
        do i = 1, m
          h_x(i,b) = cmplx(mod(i + b, 3) - 1, mod(2*i + b, 3), c_float)
        end do
        do j = 1, n
          h_y(j,b) = cmplx(mod(3*j + b, 4) - 1, 1 - mod(j, 2), c_float)
        end do
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_A((j-1)*m + i, b) = h_A((j-1)*m + i, b) + alpha*h_x(i,b)*conjg(h_y(j,b))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_cgerc"
        nbv = 1
        call rocblasCheck(rocblas_cgerc(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_x, &
            int(1, c_int), d_y, int(1, c_int), d_A, int(m, c_int)))
      case (2)
        rname = "rocblas_cgerc_64"
        nbv = 1
        call rocblasCheck(rocblas_cgerc_64(handle, int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_x, &
            int(1, c_int64_t), d_y, int(1, c_int64_t), d_A, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_cgerc_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgerc_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_x, &
            int(1, c_int), p_y, int(1, c_int), p_A, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_cgerc_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgerc_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), p_x, int(1, c_int64_t), p_y, int(1, c_int64_t), p_A, int(m, c_int64_t), &
            int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_cgerc_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgerc_strided_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), &
            d_x, int(1, c_int), int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_cgerc_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgerc_strided_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), d_y, int(1, c_int64_t), &
            int(sz_y, c_int64_t), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1,1)), d_A, int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_A
          err = abs((h_A(i,b)) - e_A(i,b))
          if (err > tol*max(1.0_c_float, abs(e_A(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_A)
    deallocate(e_A)
  end subroutine run_cgerc

  subroutine run_zgerc()
    integer, parameter :: m = 4, n = 3
    integer, parameter :: sz_x = m
    integer, parameter :: sz_y = n
    integer, parameter :: sz_A = m*n
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_double_complex), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    complex(c_double_complex), allocatable :: e_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_double_complex), target :: sc_alpha
    complex(c_double_complex) :: alpha
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_A(sz_A, nb))
    allocate(e_A(sz_A, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*16_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*16_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    sc_alpha = cmplx(2, 1, c_double)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + 2*j + b, 5) - 2, mod(i*j + b, 3) - 1, c_double)
          end do
        end do
        do i = 1, m
          h_x(i,b) = cmplx(mod(i + b, 3) - 1, mod(2*i + b, 3), c_double)
        end do
        do j = 1, n
          h_y(j,b) = cmplx(mod(3*j + b, 4) - 1, 1 - mod(j, 2), c_double)
        end do
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_A((j-1)*m + i, b) = h_A((j-1)*m + i, b) + alpha*h_x(i,b)*conjg(h_y(j,b))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zgerc"
        nbv = 1
        call rocblasCheck(rocblas_zgerc(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_x, &
            int(1, c_int), d_y, int(1, c_int), d_A, int(m, c_int)))
      case (2)
        rname = "rocblas_zgerc_64"
        nbv = 1
        call rocblasCheck(rocblas_zgerc_64(handle, int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_x, &
            int(1, c_int64_t), d_y, int(1, c_int64_t), d_A, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_zgerc_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgerc_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_x, &
            int(1, c_int), p_y, int(1, c_int), p_A, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_zgerc_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgerc_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), p_x, int(1, c_int64_t), p_y, int(1, c_int64_t), p_A, int(m, c_int64_t), &
            int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_zgerc_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgerc_strided_batched(handle, int(m, c_int), int(n, c_int), c_loc(sc_alpha), &
            d_x, int(1, c_int), int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_zgerc_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgerc_strided_batched_64(handle, int(m, c_int64_t), int(n, c_int64_t), &
            c_loc(sc_alpha), d_x, int(1, c_int64_t), int(sz_x, c_int64_t), d_y, int(1, c_int64_t), &
            int(sz_y, c_int64_t), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1,1)), d_A, int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_A
          err = abs((h_A(i,b)) - e_A(i,b))
          if (err > tol*max(1.0_c_double, abs(e_A(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_A)
    deallocate(e_A)
  end subroutine run_zgerc

end program rocblas_ger_variants
