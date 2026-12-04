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

! Calls every form of hipblasNrm2Ex (plain, _64, batched, batched_64, strided
! batched, strided batched_64) on single precision data (x, result and
! execution types HIP_R_32F) with x = b*(1, -2, 2, 4), whose norm is 5b, the
! results in host memory.

program nrm2ex_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'nrm2ex_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_float), target :: res(batch_count)
    real(c_float) :: e_res(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasNrm2Ex", &
      "hipblasNrm2Ex_64", &
      "hipblasNrm2BatchedEx", &
      "hipblasNrm2BatchedEx_64", &
      "hipblasNrm2StridedBatchedEx", &
      "hipblasNrm2StridedBatchedEx_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_x(1,b) = b
      h_x(2,b) = -2*b
      h_x(3,b) = 2*b
      h_x(4,b) = 4*b
    end do
    e_x = h_x
    do b = 1, batch_count
      e_res(b) = 5*b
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

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      res = 0

      select case (f)
      case (1)
        call hipblasCheck(hipblasNrm2Ex(handle, 4, d_x, HIP_R_32F, 1, c_loc(res), HIP_R_32F, HIP_R_32F))
      case (2)
        call hipblasCheck(hipblasNrm2Ex_64(handle, 4_c_int64_t, d_x, HIP_R_32F, 1_c_int64_t, c_loc(res), &
             HIP_R_32F, HIP_R_32F))
      case (3)
        call hipblasCheck(hipblasNrm2BatchedEx(handle, 4, d_x_p, HIP_R_32F, 1, batch_count, c_loc(res), &
             HIP_R_32F, HIP_R_32F))
      case (4)
        call hipblasCheck(hipblasNrm2BatchedEx_64(handle, 4_c_int64_t, d_x_p, HIP_R_32F, 1_c_int64_t, &
             int(batch_count,c_int64_t), c_loc(res), HIP_R_32F, HIP_R_32F))
      case (5)
        call hipblasCheck(hipblasNrm2StridedBatchedEx(handle, 4, d_x, HIP_R_32F, 1, 4_c_int64_t, &
             batch_count, c_loc(res), HIP_R_32F, HIP_R_32F))
      case (6)
        call hipblasCheck(hipblasNrm2StridedBatchedEx_64(handle, 4_c_int64_t, d_x, HIP_R_32F, &
             1_c_int64_t, 4_c_int64_t, int(batch_count,c_int64_t), c_loc(res), HIP_R_32F, HIP_R_32F))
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
  end subroutine run_s

end program nrm2ex_variants
