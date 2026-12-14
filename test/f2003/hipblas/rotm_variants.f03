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

! Calls every precision and form of hipblasXrotm (s, d; plain, _64, batched,
! batched_64, strided batched, strided batched_64) in device pointer mode
! (param in device memory) with flag = -1, so the full 2 x 2 matrix H is
! applied: x := h11*x + h12*y, y := h21*x + h22*y. Checks x and y on the host.

program rotm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rotm_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()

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
    real(c_float), target :: h_param(5,batch_count), r_param(5,batch_count), e_param(5,batch_count)
    type(c_ptr) :: d_param = c_null_ptr
    type(c_ptr) :: d_param_p = c_null_ptr
    type(c_ptr), target :: d_param_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSrotm", &
      "hipblasSrotm_64", &
      "hipblasSrotmBatched", &
      "hipblasSrotmBatched_64", &
      "hipblasSrotmStridedBatched", &
      "hipblasSrotmStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i+b, wp)
      end do
      do i = 1, 3
        h_y(i,b) = real(2*i-b, wp)
      end do
      ! flag = -1: the full matrix H = [h11 h12; h21 h22] is applied
      h_param(1,b) = -1
      h_param(2,b) = 1+b
      h_param(3,b) = 2
      h_param(4,b) = -1
      h_param(5,b) = 3
    end do
    e_x = h_x
    k_x = .true.
    e_y = h_y
    k_y = .true.
    e_param = h_param
    do b = 1, batch_count
      e_x(:,b) = h_param(2,b)*h_x(:,b) + h_param(4,b)*h_y(:,b)
      e_y(:,b) = h_param(3,b)*h_x(:,b) + h_param(5,b)*h_y(:,b)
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
    call hipCheck(hipMalloc(d_param, int(5*batch_count,c_size_t)*c_sizeof(h_param(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_param_b(b), int(5,c_size_t)*c_sizeof(h_param(1,1))))
    end do
    call hipCheck(hipMalloc(d_param_p, int(batch_count,c_size_t)*c_sizeof(d_param_b(1))))
    call hipCheck(hipMemcpy(d_param_p, c_loc(d_param_b), int(batch_count,c_size_t)*c_sizeof(d_param_b(1)), &
                            hipMemcpyHostToDevice))

    ! Every scalar lives in device memory
    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))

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
      call hipCheck(hipMemcpy(d_param, c_loc(h_param), int(5*batch_count,c_size_t)*c_sizeof(h_param(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_param_b(b), c_loc(h_param(1,b)), int(5,c_size_t)*c_sizeof(h_param(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasSrotm(handle, 3, d_x, 1, d_y, 1, d_param))
      case (2)
        call hipblasCheck(hipblasSrotm_64(handle, 3_c_int64_t, d_x, 1_c_int64_t, d_y, 1_c_int64_t, &
             d_param))
      case (3)
        call hipblasCheck(hipblasSrotmBatched(handle, 3, d_x_p, 1, d_y_p, 1, d_param_p, batch_count))
      case (4)
        call hipblasCheck(hipblasSrotmBatched_64(handle, 3_c_int64_t, d_x_p, 1_c_int64_t, d_y_p, &
             1_c_int64_t, d_param_p, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasSrotmStridedBatched(handle, 3, d_x, 1, 3_c_int64_t, d_y, 1, &
             3_c_int64_t, d_param, 5_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasSrotmStridedBatched_64(handle, 3_c_int64_t, d_x, 1_c_int64_t, &
             3_c_int64_t, d_y, 1_c_int64_t, 3_c_int64_t, d_param, 5_c_int64_t, int(batch_count,c_int64_t)))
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

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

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
    call hipCheck(hipFree(d_param))
    do b = 1, batch_count
      call hipCheck(hipFree(d_param_b(b)))
    end do
    call hipCheck(hipFree(d_param_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_x(3,batch_count), r_x(3,batch_count), e_x(3,batch_count)
    logical :: k_x(3,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_double), target :: h_y(3,batch_count), r_y(3,batch_count), e_y(3,batch_count)
    logical :: k_y(3,batch_count)
    type(c_ptr) :: d_y = c_null_ptr
    type(c_ptr) :: d_y_p = c_null_ptr
    type(c_ptr), target :: d_y_b(batch_count)
    real(c_double), target :: h_param(5,batch_count), r_param(5,batch_count), e_param(5,batch_count)
    type(c_ptr) :: d_param = c_null_ptr
    type(c_ptr) :: d_param_p = c_null_ptr
    type(c_ptr), target :: d_param_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDrotm", &
      "hipblasDrotm_64", &
      "hipblasDrotmBatched", &
      "hipblasDrotmBatched_64", &
      "hipblasDrotmStridedBatched", &
      "hipblasDrotmStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 3
        h_x(i,b) = real(i+b, wp)
      end do
      do i = 1, 3
        h_y(i,b) = real(2*i-b, wp)
      end do
      ! flag = -1: the full matrix H = [h11 h12; h21 h22] is applied
      h_param(1,b) = -1
      h_param(2,b) = 1+b
      h_param(3,b) = 2
      h_param(4,b) = -1
      h_param(5,b) = 3
    end do
    e_x = h_x
    k_x = .true.
    e_y = h_y
    k_y = .true.
    e_param = h_param
    do b = 1, batch_count
      e_x(:,b) = h_param(2,b)*h_x(:,b) + h_param(4,b)*h_y(:,b)
      e_y(:,b) = h_param(3,b)*h_x(:,b) + h_param(5,b)*h_y(:,b)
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
    call hipCheck(hipMalloc(d_param, int(5*batch_count,c_size_t)*c_sizeof(h_param(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_param_b(b), int(5,c_size_t)*c_sizeof(h_param(1,1))))
    end do
    call hipCheck(hipMalloc(d_param_p, int(batch_count,c_size_t)*c_sizeof(d_param_b(1))))
    call hipCheck(hipMemcpy(d_param_p, c_loc(d_param_b), int(batch_count,c_size_t)*c_sizeof(d_param_b(1)), &
                            hipMemcpyHostToDevice))

    ! Every scalar lives in device memory
    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))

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
      call hipCheck(hipMemcpy(d_param, c_loc(h_param), int(5*batch_count,c_size_t)*c_sizeof(h_param(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_param_b(b), c_loc(h_param(1,b)), int(5,c_size_t)*c_sizeof(h_param(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDrotm(handle, 3, d_x, 1, d_y, 1, d_param))
      case (2)
        call hipblasCheck(hipblasDrotm_64(handle, 3_c_int64_t, d_x, 1_c_int64_t, d_y, 1_c_int64_t, &
             d_param))
      case (3)
        call hipblasCheck(hipblasDrotmBatched(handle, 3, d_x_p, 1, d_y_p, 1, d_param_p, batch_count))
      case (4)
        call hipblasCheck(hipblasDrotmBatched_64(handle, 3_c_int64_t, d_x_p, 1_c_int64_t, d_y_p, &
             1_c_int64_t, d_param_p, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDrotmStridedBatched(handle, 3, d_x, 1, 3_c_int64_t, d_y, 1, &
             3_c_int64_t, d_param, 5_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDrotmStridedBatched_64(handle, 3_c_int64_t, d_x, 1_c_int64_t, &
             3_c_int64_t, d_y, 1_c_int64_t, 3_c_int64_t, d_param, 5_c_int64_t, int(batch_count,c_int64_t)))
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

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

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
    call hipCheck(hipFree(d_param))
    do b = 1, batch_count
      call hipCheck(hipFree(d_param_b(b)))
    end do
    call hipCheck(hipFree(d_param_p))
  end subroutine run_d

end program rotm_variants
