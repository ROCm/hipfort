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

! Calls rocBLAS rotm (modified Givens rotation, srotm and drotm) in its plain,
! ILP64 (_64), batched, batched_64, strided_batched and strided_batched_64
! forms. The batched forms only take param in device memory, so the whole test
! runs in device pointer mode with one param per batch entry. param holds
! flag = -1 and H = (2 -1; 1 3), so the result is x = 2*x - y and y = x + 3*y.

program rocblas_rotm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_rotm_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))

  call run_srotm()
  call run_drotm()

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

  subroutine run_srotm()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_param = 5
    real(c_float), allocatable, target :: h_x(:,:)
    real(c_float), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_y(:,:)
    real(c_float), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_float), allocatable, target :: h_param(:,:)
    type(c_ptr) :: d_param, p_param
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    allocate(h_param(sz_param, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*4_c_size_t, p_y)
    call hipCheck(hipMalloc(d_param, int(sz_param*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_param, int(sz_param, c_size_t)*4_c_size_t, p_param)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(i + b, 4), c_float)
          h_y(i,b) = real(mod(2*i + b, 5), c_float)
        end do
        h_param(1,b) = real(-1, c_float)
        h_param(2,b) = real(2, c_float)
        h_param(3,b) = real(1, c_float)
        h_param(4,b) = real(-1, c_float)
        h_param(5,b) = real(3, c_float)
      end do
      do b = 1, nb
        e_x(:,b) = 2*h_x(:,b) - h_y(:,b)
        e_y(:,b) = h_x(:,b) + 3*h_y(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_param, c_loc(h_param(1,1)), int(sz_param*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_srotm"
        nbv = 1
        call rocblasCheck(rocblas_srotm(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            d_param))
      case (2)
        rname = "rocblas_srotm_64"
        nbv = 1
        call rocblasCheck(rocblas_srotm_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), d_param))
      case (3)
        rname = "rocblas_srotm_batched"
        nbv = nb
        call rocblasCheck(rocblas_srotm_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            p_param, int(nb, c_int)))
      case (4)
        rname = "rocblas_srotm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_srotm_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), p_param, int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_srotm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_srotm_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_param, int(sz_param, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_srotm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_srotm_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), d_param, &
            int(sz_param, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1,1)), d_x, int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_y(1,1)), d_y, int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_x
          err = abs((h_x(i,b)) - e_x(i,b))
          if (err > tol*max(1.0_c_float, abs(e_x(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
      do b = 1, nbv
        do i = 1, sz_y
          err = abs((h_y(i,b)) - e_y(i,b))
          if (err > tol*max(1.0_c_float, abs(e_y(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_param))
    call hipCheck(hipFree(d_param))
    deallocate(h_x)
    deallocate(e_x)
    deallocate(h_y)
    deallocate(e_y)
    deallocate(h_param)
  end subroutine run_srotm

  subroutine run_drotm()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_param = 5
    real(c_double), allocatable, target :: h_x(:,:)
    real(c_double), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_y(:,:)
    real(c_double), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_double), allocatable, target :: h_param(:,:)
    type(c_ptr) :: d_param, p_param
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    allocate(h_param(sz_param, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)
    call hipCheck(hipMalloc(d_param, int(sz_param*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_param, int(sz_param, c_size_t)*8_c_size_t, p_param)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(i + b, 4), c_double)
          h_y(i,b) = real(mod(2*i + b, 5), c_double)
        end do
        h_param(1,b) = real(-1, c_double)
        h_param(2,b) = real(2, c_double)
        h_param(3,b) = real(1, c_double)
        h_param(4,b) = real(-1, c_double)
        h_param(5,b) = real(3, c_double)
      end do
      do b = 1, nb
        e_x(:,b) = 2*h_x(:,b) - h_y(:,b)
        e_y(:,b) = h_x(:,b) + 3*h_y(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_param, c_loc(h_param(1,1)), int(sz_param*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_drotm"
        nbv = 1
        call rocblasCheck(rocblas_drotm(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            d_param))
      case (2)
        rname = "rocblas_drotm_64"
        nbv = 1
        call rocblasCheck(rocblas_drotm_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), d_param))
      case (3)
        rname = "rocblas_drotm_batched"
        nbv = nb
        call rocblasCheck(rocblas_drotm_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            p_param, int(nb, c_int)))
      case (4)
        rname = "rocblas_drotm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_drotm_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), p_param, int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_drotm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_drotm_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), d_param, int(sz_param, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_drotm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_drotm_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), d_param, &
            int(sz_param, c_int64_t), int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1,1)), d_x, int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_y(1,1)), d_y, int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_x
          err = abs((h_x(i,b)) - e_x(i,b))
          if (err > tol*max(1.0_c_double, abs(e_x(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
      do b = 1, nbv
        do i = 1, sz_y
          err = abs((h_y(i,b)) - e_y(i,b))
          if (err > tol*max(1.0_c_double, abs(e_y(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_param))
    call hipCheck(hipFree(d_param))
    deallocate(h_x)
    deallocate(e_x)
    deallocate(h_y)
    deallocate(e_y)
    deallocate(h_param)
  end subroutine run_drotm

end program rocblas_rotm_variants
