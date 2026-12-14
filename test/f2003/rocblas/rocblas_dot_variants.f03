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

! Calls rocBLAS dot in half, single and double precision (hdot, sdot, ddot) and
! the unconjugated complex dotu (cdotu, zdotu) in their plain, ILP64 (_64),
! batched, batched_64, strided_batched and strided_batched_64 forms on small
! vectors of small integers, one per batch entry, and checks each result
! against sum(x*y) on the host. The half precision data are non-negative
! integers, so the half result is exact.

program rocblas_dot_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_dot_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_hdot()
  call run_sdot()
  call run_ddot()
  call run_cdotu()
  call run_zdotu()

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

  ! IEEE half precision bits of a non-negative real that half represents exactly
  elemental function r2h(r) result(h)
    real(c_float), intent(in) :: r
    integer(c_int16_t) :: h
    integer :: e, m
    if (r == 0.0_c_float) then
      h = 0_c_int16_t
    else
      e = exponent(r) - 1
      m = nint((r/2.0_c_float**e - 1.0_c_float)*1024.0_c_float)
      h = int((e + 15)*1024 + m, c_int16_t)
    end if
  end function r2h

  ! Value of IEEE half precision bits
  elemental function h2r(h) result(r)
    integer(c_int16_t), intent(in) :: h
    real(c_float) :: r
    integer :: bits, e, m
    bits = iand(int(h), 65535)
    e = iand(ishft(bits, -10), 31)
    m = iand(bits, 1023)
    if (e == 0) then
      r = real(m, c_float)*2.0_c_float**(-24)
    else
      r = (1.0_c_float + real(m, c_float)/1024.0_c_float)*2.0_c_float**(e - 15)
    end if
    if (btest(bits, 15)) r = -r
  end function h2r

  subroutine run_hdot()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_res = 1
    integer(c_int16_t), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    integer(c_int16_t), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    integer(c_int16_t), allocatable, target :: h_res(:,:)
    real(c_float), allocatable :: e_res(:,:)
    real(c_float), parameter :: tol = 1.0e-3_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*2_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*2_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(sz_y*nb, c_size_t)*2_c_size_t))
    call make_batch_ptrs(d_y, int(sz_y, c_size_t)*2_c_size_t, p_y)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = r2h(real(mod(i + b, 4), c_float))
          h_y(i,b) = r2h(real(mod(2*i + b, 5), c_float))
        end do
        h_res(1,b) = r2h(real(0, c_float))
      end do
      do b = 1, nb
        e_res(1,b) = sum(h2r(h_x(:,b))*h2r(h_y(:,b)))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_hdot"
        nbv = 1
        call rocblasCheck(rocblas_hdot(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_hdot_64"
        nbv = 1
        call rocblasCheck(rocblas_hdot_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_hdot_batched"
        nbv = nb
        call rocblasCheck(rocblas_hdot_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int), c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_hdot_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_hdot_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_hdot_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_hdot_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_hdot_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_hdot_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t), &
            c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs(h2r(h_res(i,b)) - e_res(i,b))
          if (err > tol*max(1.0_c_float, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_hdot

  subroutine run_sdot()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_res = 1
    real(c_float), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_float), allocatable, target :: h_res(:,:)
    real(c_float), allocatable :: e_res(:,:)
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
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
        h_res(1,b) = real(0, c_float)
      end do
      do b = 1, nb
        e_res(1,b) = sum((h_x(:,b))*(h_y(:,b)))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_sdot"
        nbv = 1
        call rocblasCheck(rocblas_sdot(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_sdot_64"
        nbv = 1
        call rocblasCheck(rocblas_sdot_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_sdot_batched"
        nbv = nb
        call rocblasCheck(rocblas_sdot_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int), c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_sdot_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sdot_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_sdot_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_sdot_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_sdot_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sdot_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t), &
            c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs((h_res(i,b)) - e_res(i,b))
          if (err > tol*max(1.0_c_float, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_sdot

  subroutine run_ddot()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_res = 1
    real(c_double), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_double), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    real(c_double), allocatable, target :: h_res(:,:)
    real(c_double), allocatable :: e_res(:,:)
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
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
        h_res(1,b) = real(0, c_double)
      end do
      do b = 1, nb
        e_res(1,b) = sum((h_x(:,b))*(h_y(:,b)))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ddot"
        nbv = 1
        call rocblasCheck(rocblas_ddot(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_ddot_64"
        nbv = 1
        call rocblasCheck(rocblas_ddot_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_ddot_batched"
        nbv = nb
        call rocblasCheck(rocblas_ddot_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int), c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_ddot_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ddot_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_ddot_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ddot_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_ddot_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ddot_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t), &
            c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs((h_res(i,b)) - e_res(i,b))
          if (err > tol*max(1.0_c_double, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_ddot

  subroutine run_cdotu()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_res = 1
    complex(c_float_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_float_complex), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_float_complex), allocatable, target :: h_res(:,:)
    complex(c_float_complex), allocatable :: e_res(:,:)
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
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
        h_res(1,b) = cmplx(0, 0, c_float)
      end do
      do b = 1, nb
        e_res(1,b) = sum((h_x(:,b))*(h_y(:,b)))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_cdotu"
        nbv = 1
        call rocblasCheck(rocblas_cdotu(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_cdotu_64"
        nbv = 1
        call rocblasCheck(rocblas_cdotu_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_cdotu_batched"
        nbv = nb
        call rocblasCheck(rocblas_cdotu_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int), c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_cdotu_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cdotu_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_cdotu_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_cdotu_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_cdotu_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cdotu_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t), &
            c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs((h_res(i,b)) - e_res(i,b))
          if (err > tol*max(1.0_c_float, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_cdotu

  subroutine run_zdotu()
    integer, parameter :: n = 6
    integer, parameter :: sz_x = n
    integer, parameter :: sz_y = n
    integer, parameter :: sz_res = 1
    complex(c_double_complex), allocatable, target :: h_x(:,:)
    type(c_ptr) :: d_x, p_x
    complex(c_double_complex), allocatable, target :: h_y(:,:)
    type(c_ptr) :: d_y, p_y
    complex(c_double_complex), allocatable, target :: h_res(:,:)
    complex(c_double_complex), allocatable :: e_res(:,:)
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(h_y(sz_y, nb))
    allocate(h_res(sz_res, nb))
    allocate(e_res(sz_res, nb))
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
        h_res(1,b) = cmplx(0, 0, c_double)
      end do
      do b = 1, nb
        e_res(1,b) = sum((h_x(:,b))*(h_y(:,b)))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1,1)), int(sz_y*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zdotu"
        nbv = 1
        call rocblasCheck(rocblas_zdotu(handle, int(n, c_int), d_x, int(1, c_int), d_y, int(1, c_int), &
            c_loc(h_res(1,1))))
      case (2)
        rname = "rocblas_zdotu_64"
        nbv = 1
        call rocblasCheck(rocblas_zdotu_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), d_y, &
            int(1, c_int64_t), c_loc(h_res(1,1))))
      case (3)
        rname = "rocblas_zdotu_batched"
        nbv = nb
        call rocblasCheck(rocblas_zdotu_batched(handle, int(n, c_int), p_x, int(1, c_int), p_y, int(1, c_int), &
            int(nb, c_int), c_loc(h_res(1,1))))
      case (4)
        rname = "rocblas_zdotu_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zdotu_batched_64(handle, int(n, c_int64_t), p_x, int(1, c_int64_t), p_y, &
            int(1, c_int64_t), int(nb, c_int64_t), c_loc(h_res(1,1))))
      case (5)
        rname = "rocblas_zdotu_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zdotu_strided_batched(handle, int(n, c_int), d_x, int(1, c_int), &
            int(sz_x, c_int64_t), d_y, int(1, c_int), int(sz_y, c_int64_t), int(nb, c_int), &
            c_loc(h_res(1,1))))
      case (6)
        rname = "rocblas_zdotu_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zdotu_strided_batched_64(handle, int(n, c_int64_t), d_x, int(1, c_int64_t), &
            int(sz_x, c_int64_t), d_y, int(1, c_int64_t), int(sz_y, c_int64_t), int(nb, c_int64_t), &
            c_loc(h_res(1,1))))
      end select
      call hipCheck(hipDeviceSynchronize())

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_res
          err = abs((h_res(i,b)) - e_res(i,b))
          if (err > tol*max(1.0_c_double, abs(e_res(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_y))
    deallocate(h_x)
    deallocate(h_y)
    deallocate(h_res)
    deallocate(e_res)
  end subroutine run_zdotu

end program rocblas_dot_variants
