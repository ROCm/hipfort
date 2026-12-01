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

! Calls every precision of rocBLAS nrm2 (snrm2, dnrm2, scnrm2, dznrm2) in its
! ILP64 (_64), batched, batched_64, strided_batched and strided_batched_64 forms
! (and the plain form) on a small signed vector, one per batch entry, and checks
! each result against sqrt(sum(|x|**2)) computed on the host.

program rocblas_nrm2_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_nrm2_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_snrm2()
  call run_dnrm2()
  call run_scnrm2()
  call run_dznrm2()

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

  subroutine run_snrm2()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_res = 1
    real(c_float), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_res(:,:)
    real(c_float), allocatable :: e_res(:,:)
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(3*i + b, 7) - 3, c_float)
        end do
        h_res(1,b) = 0
      end do
      do b = 1, nb
        e_res(1,b) = sqrt(sum(abs(h_x(:,b))**2))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_snrm2"
        nbv = 1
        call rocblasCheck(rocblas_snrm2(handle, int(n, c_int), d_x, int(1, c_int), c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_snrm2_64"
        nbv = 1
        call rocblasCheck(rocblas_snrm2_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_snrm2_batched"
        nbv = nb
        call rocblasCheck(rocblas_snrm2_batched(handle, int(n, c_int), p_x, int(1, c_int), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_snrm2_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_snrm2_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), &
            int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_snrm2_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_snrm2_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), int(nb, c_int), c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_snrm2_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_snrm2_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs(h_res(i,b) - e_res(i,b))
          if (err > tol*max(1.0_c_float, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_x)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_snrm2

  subroutine run_dnrm2()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_res = 1
    real(c_double), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_res(:,:)
    real(c_double), allocatable :: e_res(:,:)
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(3*i + b, 7) - 3, c_double)
        end do
        h_res(1,b) = 0
      end do
      do b = 1, nb
        e_res(1,b) = sqrt(sum(abs(h_x(:,b))**2))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dnrm2"
        nbv = 1
        call rocblasCheck(rocblas_dnrm2(handle, int(n, c_int), d_x, int(1, c_int), c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_dnrm2_64"
        nbv = 1
        call rocblasCheck(rocblas_dnrm2_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_dnrm2_batched"
        nbv = nb
        call rocblasCheck(rocblas_dnrm2_batched(handle, int(n, c_int), p_x, int(1, c_int), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_dnrm2_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dnrm2_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), &
            int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_dnrm2_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dnrm2_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), int(nb, c_int), c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_dnrm2_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dnrm2_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs(h_res(i,b) - e_res(i,b))
          if (err > tol*max(1.0_c_double, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_x)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_dnrm2

  subroutine run_scnrm2()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_res = 1
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_res(:,:)
    real(c_float), allocatable :: e_res(:,:)
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*8_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = cmplx(mod(3*i + b, 7) - 3, 2 - mod(i + 2*b, 5), c_float)
        end do
        h_res(1,b) = 0
      end do
      do b = 1, nb
        e_res(1,b) = sqrt(sum(abs(h_x(:,b))**2))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_scnrm2"
        nbv = 1
        call rocblasCheck(rocblas_scnrm2(handle, int(n, c_int), d_x, int(1, c_int), c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_scnrm2_64"
        nbv = 1
        call rocblasCheck(rocblas_scnrm2_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_scnrm2_batched"
        nbv = nb
        call rocblasCheck(rocblas_scnrm2_batched(handle, int(n, c_int), p_x, int(1, c_int), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_scnrm2_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_scnrm2_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), &
            int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_scnrm2_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_scnrm2_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), int(nb, c_int), c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_scnrm2_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_scnrm2_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs(h_res(i,b) - e_res(i,b))
          if (err > tol*max(1.0_c_float, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_x)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_scnrm2

  subroutine run_dznrm2()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_res = 1
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_res(:,:)
    real(c_double), allocatable :: e_res(:,:)
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*16_c_size_t, p_x)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = cmplx(mod(3*i + b, 7) - 3, 2 - mod(i + 2*b, 5), c_double)
        end do
        h_res(1,b) = 0
      end do
      do b = 1, nb
        e_res(1,b) = sqrt(sum(abs(h_x(:,b))**2))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dznrm2"
        nbv = 1
        call rocblasCheck(rocblas_dznrm2(handle, int(n, c_int), d_x, int(1, c_int), c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_dznrm2_64"
        nbv = 1
        call rocblasCheck(rocblas_dznrm2_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_dznrm2_batched"
        nbv = nb
        call rocblasCheck(rocblas_dznrm2_batched(handle, int(n, c_int), p_x, int(1, c_int), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_dznrm2_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dznrm2_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), &
            int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_dznrm2_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dznrm2_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), int(nb, c_int), c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_dznrm2_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dznrm2_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs(h_res(i,b) - e_res(i,b))
          if (err > tol*max(1.0_c_double, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_x)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_dznrm2

end program rocblas_nrm2_variants
