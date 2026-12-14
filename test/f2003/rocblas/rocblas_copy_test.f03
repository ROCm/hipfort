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

! Calls every precision of rocBLAS copy (scopy, dcopy, ccopy, zcopy) in its
! plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms on small vectors, one per batch entry, and checks
! that y holds x afterwards.

program rocblas_copy_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_copy_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_scopy()
  call run_dcopy()
  call run_ccopy()
  call run_zcopy()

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

  subroutine run_scopy()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    real(c_float), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_y(:,:)
    real(c_float), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*4_c_size_t, p_y)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(i + b, 4), c_float)
          h_y(i,b) = real(mod(2*i + b, 5), c_float)
        end do
      end do
      do b = 1, nb
        e_y(:,b) = h_x(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_scopy"
        nbv = 1
        call rocblasCheck(rocblas_scopy(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int)))
      case (2)
        rname = "rocblas_scopy_64"
        nbv = 1
        call rocblasCheck(rocblas_scopy_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t)))
      case (3)
        rname = "rocblas_scopy_batched"
        nbv = nb
        call rocblasCheck(rocblas_scopy_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int)))
      case (4)
        rname = "rocblas_scopy_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_scopy_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_scopy_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_scopy_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_scopy_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_scopy_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_scopy

  subroutine run_dcopy()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    real(c_double), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_y(:,:)
    real(c_double), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(i + b, 4), c_double)
          h_y(i,b) = real(mod(2*i + b, 5), c_double)
        end do
      end do
      do b = 1, nb
        e_y(:,b) = h_x(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dcopy"
        nbv = 1
        call rocblasCheck(rocblas_dcopy(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int)))
      case (2)
        rname = "rocblas_dcopy_64"
        nbv = 1
        call rocblasCheck(rocblas_dcopy_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t)))
      case (3)
        rname = "rocblas_dcopy_batched"
        nbv = nb
        call rocblasCheck(rocblas_dcopy_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int)))
      case (4)
        rname = "rocblas_dcopy_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dcopy_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dcopy_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dcopy_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_dcopy_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dcopy_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_dcopy

  subroutine run_ccopy()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_float_complex), allocatable, target :: h_y(:,:)
    complex(c_float_complex), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*8_c_size_t, p_y)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = cmplx(mod(i + b, 4), mod(i, 3) - 1, c_float)
          h_y(i,b) = cmplx(mod(2*i + b, 5), 1 - mod(i + b, 3), c_float)
        end do
      end do
      do b = 1, nb
        e_y(:,b) = h_x(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ccopy"
        nbv = 1
        call rocblasCheck(rocblas_ccopy(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int)))
      case (2)
        rname = "rocblas_ccopy_64"
        nbv = 1
        call rocblasCheck(rocblas_ccopy_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t)))
      case (3)
        rname = "rocblas_ccopy_batched"
        nbv = nb
        call rocblasCheck(rocblas_ccopy_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int)))
      case (4)
        rname = "rocblas_ccopy_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ccopy_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ccopy_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ccopy_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ccopy_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ccopy_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_ccopy

  subroutine run_zcopy()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_double_complex), allocatable, target :: h_y(:,:)
    complex(c_double_complex), allocatable :: e_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(e_y(sz_y, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*16_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*16_c_size_t, p_y)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = cmplx(mod(i + b, 4), mod(i, 3) - 1, c_double)
          h_y(i,b) = cmplx(mod(2*i + b, 5), 1 - mod(i + b, 3), c_double)
        end do
      end do
      do b = 1, nb
        e_y(:,b) = h_x(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zcopy"
        nbv = 1
        call rocblasCheck(rocblas_zcopy(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int)))
      case (2)
        rname = "rocblas_zcopy_64"
        nbv = 1
        call rocblasCheck(rocblas_zcopy_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t)))
      case (3)
        rname = "rocblas_zcopy_batched"
        nbv = nb
        call rocblasCheck(rocblas_zcopy_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int)))
      case (4)
        rname = "rocblas_zcopy_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zcopy_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_zcopy_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zcopy_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_zcopy_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zcopy_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t)))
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

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(e_y)
  end subroutine run_zcopy

end program rocblas_copy_test
