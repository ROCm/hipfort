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

! Calls every form of hipblasDotcEx (plain, _64, batched, batched_64, strided
! batched, strided batched_64) on single precision complex data (all types
! HIP_C_32F), the results in host memory, and checks conjg(x) . y.

program dotcex_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'dotcex_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_c()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    complex(c_float_complex), target :: h_y(4,batch_count), r_y(4,batch_count), e_y(4,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    complex(c_float_complex), target :: res(batch_count)
    complex(c_float_complex) :: e_res(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDotcEx", &
      "hipblasDotcEx_64", &
      "hipblasDotcBatchedEx", &
      "hipblasDotcBatchedEx_64", &
      "hipblasDotcStridedBatchedEx", &
      "hipblasDotcStridedBatchedEx_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 4
        h_x(i,b) = cmplx(i, 1-b, wp)
      end do
      do i = 1, 4
        h_y(i,b) = cmplx(b, i, wp)
      end do
    end do
    e_x = h_x
    e_y = h_y
    do b = 1, batch_count
      e_res(b) = sum(conjg(h_x(:,b))*h_y(:,b))
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y, int(4*batch_count,c_size_t)*c_sizeof(h_y(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y_b(b), int(4,c_size_t)*c_sizeof(h_y(1,1))))
    end do
    call hipCheck(hipMalloc(d_y_p, int(batch_count,c_size_t)*c_sizeof(d_y_b(1))))
    call hipCheck(hipMemcpy(d_y_p, c_loc(d_y_b), int(batch_count,c_size_t)*c_sizeof(d_y_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(4*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y_b(b), c_loc(h_y(1,b)), int(4,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      res = 0

      select case (f)
      case (1)
        call hipblasCheck(hipblasDotcEx(handle, 4, d_x, HIP_C_32F, 1, d_y, HIP_C_32F, 1, c_loc(res), &
             HIP_C_32F, HIP_C_32F))
      case (2)
        call hipblasCheck(hipblasDotcEx_64(handle, 4_c_int64_t, d_x, HIP_C_32F, 1_c_int64_t, d_y, &
             HIP_C_32F, 1_c_int64_t, c_loc(res), HIP_C_32F, HIP_C_32F))
      case (3)
        call hipblasCheck(hipblasDotcBatchedEx(handle, 4, d_x_p, HIP_C_32F, 1, d_y_p, HIP_C_32F, 1, &
             batch_count, c_loc(res), HIP_C_32F, HIP_C_32F))
      case (4)
        call hipblasCheck(hipblasDotcBatchedEx_64(handle, 4_c_int64_t, d_x_p, HIP_C_32F, 1_c_int64_t, &
             d_y_p, HIP_C_32F, 1_c_int64_t, int(batch_count,c_int64_t), c_loc(res), HIP_C_32F, HIP_C_32F))
      case (5)
        call hipblasCheck(hipblasDotcStridedBatchedEx(handle, 4, d_x, HIP_C_32F, 1, 4_c_int64_t, d_y, &
             HIP_C_32F, 1, 4_c_int64_t, batch_count, c_loc(res), HIP_C_32F, HIP_C_32F))
      case (6)
        call hipblasCheck(hipblasDotcStridedBatchedEx_64(handle, 4_c_int64_t, d_x, HIP_C_32F, &
             1_c_int64_t, 4_c_int64_t, d_y, HIP_C_32F, 1_c_int64_t, 4_c_int64_t, &
             int(batch_count,c_int64_t), c_loc(res), HIP_C_32F, HIP_C_32F))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1

      do b = 1, ncheck
        if (abs(res(b) - e_res(b)) > tol*max(1.0_wp, abs(e_res(b)))) then
          write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res(b), &
                     " instead of", e_res(b)
          call exit(1)
        end if
      end do
    end do

    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
    call hipCheck(hipFree(d_y))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y_b(b)))
    end do
    call hipCheck(hipFree(d_y_p))
  end subroutine run_c

end program dotcex_variants
