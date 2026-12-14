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

! Calls rocBLAS scal_ex with single precision alpha, x and execution type in its
! plain, ILP64 (_64), batched (scal_batched_ex), batched_64, strided batched
! (scal_strided_batched_ex) and strided_batched_64 forms on small vectors, one
! per batch entry, and checks x = alpha*x against the host result.

program rocblas_scal_ex_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_scal_ex_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_scal_ex()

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

  subroutine run_scal_ex()
    integer, parameter :: n = 5
    integer, parameter :: sz_x = n
    real(c_float), allocatable, target :: h_x(:,:)
    real(c_float), allocatable :: e_x(:,:)
    type(c_ptr) :: d_x, p_x
    real(c_float), target :: sc_alpha
    real(c_float) :: alpha
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, nbv

    allocate(h_x(sz_x, nb))
    allocate(e_x(sz_x, nb))
    call hipCheck(hipMalloc(d_x, int(sz_x*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_x, int(sz_x, c_size_t)*4_c_size_t, p_x)
    sc_alpha = real(3, c_float)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n
          h_x(i,b) = real(mod(3*i + b, 7) - 3, c_float)
        end do
      end do
      do b = 1, nb
        e_x(:,b) = alpha*h_x(:,b)
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1,1)), int(sz_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_scal_ex"
        nbv = 1
        call rocblasCheck(rocblas_scal_ex(handle, int(n, c_int), c_loc(sc_alpha), &
            int(rocblas_datatype_f32_r, c_int), d_x, int(rocblas_datatype_f32_r, c_int), int(1, c_int), &
            int(rocblas_datatype_f32_r, c_int)))
      case (2)
        rname = "rocblas_scal_ex_64"
        nbv = 1
        call rocblasCheck(rocblas_scal_ex_64(handle, int(n, c_int64_t), c_loc(sc_alpha), &
            int(rocblas_datatype_f32_r, c_int), d_x, int(rocblas_datatype_f32_r, c_int), int(1, c_int64_t), &
            int(rocblas_datatype_f32_r, c_int)))
      case (3)
        rname = "rocblas_scal_batched_ex"
        nbv = nb
        call rocblasCheck(rocblas_scal_batched_ex(handle, int(n, c_int), c_loc(sc_alpha), &
            int(rocblas_datatype_f32_r, c_int), p_x, int(rocblas_datatype_f32_r, c_int), int(1, c_int), &
            int(nb, c_int), int(rocblas_datatype_f32_r, c_int)))
      case (4)
        rname = "rocblas_scal_batched_ex_64"
        nbv = nb
        call rocblasCheck(rocblas_scal_batched_ex_64(handle, int(n, c_int64_t), c_loc(sc_alpha), &
            int(rocblas_datatype_f32_r, c_int), p_x, int(rocblas_datatype_f32_r, c_int), int(1, c_int64_t), &
            int(nb, c_int64_t), int(rocblas_datatype_f32_r, c_int)))
      case (5)
        rname = "rocblas_scal_strided_batched_ex"
        nbv = nb
        call rocblasCheck(rocblas_scal_strided_batched_ex(handle, int(n, c_int), c_loc(sc_alpha), &
            int(rocblas_datatype_f32_r, c_int), d_x, int(rocblas_datatype_f32_r, c_int), int(1, c_int), &
            int(sz_x, c_int64_t), int(nb, c_int), int(rocblas_datatype_f32_r, c_int)))
      case (6)
        rname = "rocblas_scal_strided_batched_ex_64"
        nbv = nb
        call rocblasCheck(rocblas_scal_strided_batched_ex_64(handle, int(n, c_int64_t), c_loc(sc_alpha), &
            int(rocblas_datatype_f32_r, c_int), d_x, int(rocblas_datatype_f32_r, c_int), int(1, c_int64_t), &
            int(sz_x, c_int64_t), int(nb, c_int64_t), int(rocblas_datatype_f32_r, c_int)))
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

    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_x))
    deallocate(h_x)
    deallocate(e_x)
  end subroutine run_scal_ex

end program rocblas_scal_ex_test
