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

! Calls every form of hipblasRotEx (plain, _64, batched, batched_64, strided
! batched, strided batched_64) on single precision data (all types HIP_R_32F)
! with host c and s: x := c*x + s*y, y := c*y - s*x. Checks x and y.

program rotex_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rotex_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_x(3,batch_count), r_x(3,batch_count), e_x(3,batch_count)
    logical :: k_x(3,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_float), target :: h_y(3,batch_count), r_y(3,batch_count), e_y(3,batch_count)
    logical :: k_y(3,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    real(c_float), target :: c
    real(c_float), target :: s
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasRotEx", &
      "hipblasRotEx_64", &
      "hipblasRotBatchedEx", &
      "hipblasRotBatchedEx_64", &
      "hipblasRotStridedBatchedEx", &
      "hipblasRotStridedBatchedEx_64"]
    c = 2.0_wp
    s = 3.0_wp

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i+b, wp)
      end do
      do i = 1, 3
        h_y(i,b) = real(b-i, wp)
      end do
    end do
    e_x = h_x
    k_x = .true.
    e_y = h_y
    k_y = .true.
    do b = 1, batch_count
      e_x(:,b) = c*h_x(:,b) + s*h_y(:,b)
      e_y(:,b) = c*h_y(:,b) - s*h_x(:,b)
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(3,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y, int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y_b(b), int(3,c_size_t)*c_sizeof(h_y(1,1))))
    end do
    call hipCheck(hipMalloc(d_y_p, int(batch_count,c_size_t)*c_sizeof(d_y_b(1))))
    call hipCheck(hipMemcpy(d_y_p, c_loc(d_y_b), int(batch_count,c_size_t)*c_sizeof(d_y_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(3,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y, c_loc(h_y), int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y_b(b), c_loc(h_y(1,b)), int(3,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasRotEx(handle, 3, d_x, HIP_R_32F, 1, d_y, HIP_R_32F, 1, c_loc(c), &
             c_loc(s), HIP_R_32F, HIP_R_32F))
      case (2)
        call hipblasCheck(hipblasRotEx_64(handle, 3_c_int64_t, d_x, HIP_R_32F, 1_c_int64_t, d_y, &
             HIP_R_32F, 1_c_int64_t, c_loc(c), c_loc(s), HIP_R_32F, HIP_R_32F))
      case (3)
        call hipblasCheck(hipblasRotBatchedEx(handle, 3, d_x_p, HIP_R_32F, 1, d_y_p, HIP_R_32F, 1, &
             c_loc(c), c_loc(s), HIP_R_32F, batch_count, HIP_R_32F))
      case (4)
        call hipblasCheck(hipblasRotBatchedEx_64(handle, 3_c_int64_t, d_x_p, HIP_R_32F, 1_c_int64_t, &
             d_y_p, HIP_R_32F, 1_c_int64_t, c_loc(c), c_loc(s), HIP_R_32F, int(batch_count,c_int64_t), &
             HIP_R_32F))
      case (5)
        call hipblasCheck(hipblasRotStridedBatchedEx(handle, 3, d_x, HIP_R_32F, 1, 3_c_int64_t, d_y, &
             HIP_R_32F, 1, 3_c_int64_t, c_loc(c), c_loc(s), HIP_R_32F, batch_count, HIP_R_32F))
      case (6)
        call hipblasCheck(hipblasRotStridedBatchedEx_64(handle, 3_c_int64_t, d_x, HIP_R_32F, &
             1_c_int64_t, 3_c_int64_t, d_y, HIP_R_32F, 1_c_int64_t, 3_c_int64_t, c_loc(c), c_loc(s), &
             HIP_R_32F, int(batch_count,c_int64_t), HIP_R_32F))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x(1,b)), d_x_b(b), int(3,c_size_t)*c_sizeof(h_x(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x), d_x, int(3*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_y(1,b)), d_y_b(b), int(3,c_size_t)*c_sizeof(h_y(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_y), d_y, int(3*batch_count,c_size_t)*c_sizeof(h_y(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 3
          if (k_x(i,b) .and. abs(r_x(i,b) - e_x(i,b)) > tol*max(1.0_wp, abs(e_x(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x(", i, ") of batch entry", b, &
                       " is", r_x(i,b), " instead of", e_x(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 3
          if (k_y(i,b) .and. abs(r_y(i,b) - e_y(i,b)) > tol*max(1.0_wp, abs(e_y(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": y(", i, ") of batch entry", b, &
                       " is", r_y(i,b), " instead of", e_y(i,b)
            call exit(1)
          end if
        end do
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
  end subroutine run_s

end program rotex_variants
