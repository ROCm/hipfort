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

! Calls every precision and form of hipblasXrotmg (s, d; plain, _64, batched,
! batched_64, strided batched, strided batched_64) in device pointer mode on
! d1 = 2, d2 = 1, (x1, y1) = (2b, b), a case of the modified Givens
! construction with flag = 0 and no rescaling, and checks d1, d2, x1, y1 and
! the param entries defined for that flag (param primed with a sentinel).

program rotmg_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rotmg_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: h_d1(1,batch_count), r_d1(1,batch_count), e_d1(1,batch_count)
    logical :: k_d1(1,batch_count)
    type(c_ptr) :: d_d1 = c_null_ptr
    type(c_ptr) :: d_d1_p = c_null_ptr
    type(c_ptr), target :: d_d1_b(batch_count)
    real(c_float), target :: h_d2(1,batch_count), r_d2(1,batch_count), e_d2(1,batch_count)
    logical :: k_d2(1,batch_count)
    type(c_ptr) :: d_d2 = c_null_ptr
    type(c_ptr) :: d_d2_p = c_null_ptr
    type(c_ptr), target :: d_d2_b(batch_count)
    real(c_float), target :: h_x1(1,batch_count), r_x1(1,batch_count), e_x1(1,batch_count)
    logical :: k_x1(1,batch_count)
    type(c_ptr) :: d_x1 = c_null_ptr
    type(c_ptr) :: d_x1_p = c_null_ptr
    type(c_ptr), target :: d_x1_b(batch_count)
    real(c_float), target :: h_y1(1,batch_count), r_y1(1,batch_count), e_y1(1,batch_count)
    logical :: k_y1(1,batch_count)
    type(c_ptr) :: d_y1 = c_null_ptr
    type(c_ptr) :: d_y1_p = c_null_ptr
    type(c_ptr), target :: d_y1_b(batch_count)
    real(c_float), target :: h_param(5,batch_count), r_param(5,batch_count), e_param(5,batch_count)
    logical :: k_param(5,batch_count)
    type(c_ptr) :: d_param = c_null_ptr
    type(c_ptr) :: d_param_p = c_null_ptr
    type(c_ptr), target :: d_param_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSrotmg", &
      "hipblasSrotmg_64", &
      "hipblasSrotmgBatched", &
      "hipblasSrotmgBatched_64", &
      "hipblasSrotmgStridedBatched", &
      "hipblasSrotmgStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_d1(1,b) = 2
      h_d2(1,b) = 1
      h_x1(1,b) = 2*b
      h_y1(1,b) = b
      ! Sentinel: every param entry checked below must be written by rotmg
      h_param(:,b) = -7
    end do
    e_d1 = h_d1
    k_d1 = .true.
    e_d2 = h_d2
    k_d2 = .true.
    e_x1 = h_x1
    k_x1 = .true.
    e_y1 = h_y1
    k_y1 = .true.
    e_param = h_param
    k_param = .true.
    do b = 1, batch_count
      ! d1 = 2, d2 = 1, (x1, y1) = (2b, b): p1 = d1*x1 = 4b, p2 = d2*y1 = b,
      ! q1 = p1*x1 = 8b^2 > q2 = p2*y1 = b^2, so flag = 0 with
      ! h21 = -y1/x1 = -0.5, h12 = p2/p1 = 0.25, u = 1 - h12*h21 = 1.125,
      ! d1 = 2/u = 16/9, d2 = 1/u = 8/9, x1 = x1*u = 2.25b (no rescaling);
      ! y1 is not modified
      e_d1(1,b) = 16.0_wp/9.0_wp
      e_d2(1,b) = 8.0_wp/9.0_wp
      e_x1(1,b) = 2.25_wp*b
      e_param(1,b) = 0
      e_param(3,b) = -0.5_wp
      e_param(4,b) = 0.25_wp
      ! h11 and h22 are implicit (1) when flag = 0 and are not stored
      k_param(2,b) = .false.
      k_param(5,b) = .false.
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_d1, int(1*batch_count,c_size_t)*c_sizeof(h_d1(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_d1_b(b), int(1,c_size_t)*c_sizeof(h_d1(1,1))))
    end do
    call hipCheck(hipMalloc(d_d1_p, int(batch_count,c_size_t)*c_sizeof(d_d1_b(1))))
    call hipCheck(hipMemcpy(d_d1_p, c_loc(d_d1_b), int(batch_count,c_size_t)*c_sizeof(d_d1_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_d2, int(1*batch_count,c_size_t)*c_sizeof(h_d2(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_d2_b(b), int(1,c_size_t)*c_sizeof(h_d2(1,1))))
    end do
    call hipCheck(hipMalloc(d_d2_p, int(batch_count,c_size_t)*c_sizeof(d_d2_b(1))))
    call hipCheck(hipMemcpy(d_d2_p, c_loc(d_d2_b), int(batch_count,c_size_t)*c_sizeof(d_d2_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_x1, int(1*batch_count,c_size_t)*c_sizeof(h_x1(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x1_b(b), int(1,c_size_t)*c_sizeof(h_x1(1,1))))
    end do
    call hipCheck(hipMalloc(d_x1_p, int(batch_count,c_size_t)*c_sizeof(d_x1_b(1))))
    call hipCheck(hipMemcpy(d_x1_p, c_loc(d_x1_b), int(batch_count,c_size_t)*c_sizeof(d_x1_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y1, int(1*batch_count,c_size_t)*c_sizeof(h_y1(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y1_b(b), int(1,c_size_t)*c_sizeof(h_y1(1,1))))
    end do
    call hipCheck(hipMalloc(d_y1_p, int(batch_count,c_size_t)*c_sizeof(d_y1_b(1))))
    call hipCheck(hipMemcpy(d_y1_p, c_loc(d_y1_b), int(batch_count,c_size_t)*c_sizeof(d_y1_b(1)), &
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
      call hipCheck(hipMemcpy(d_d1, c_loc(h_d1), int(1*batch_count,c_size_t)*c_sizeof(h_d1(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_d1_b(b), c_loc(h_d1(1,b)), int(1,c_size_t)*c_sizeof(h_d1(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_d2, c_loc(h_d2), int(1*batch_count,c_size_t)*c_sizeof(h_d2(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_d2_b(b), c_loc(h_d2(1,b)), int(1,c_size_t)*c_sizeof(h_d2(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_x1, c_loc(h_x1), int(1*batch_count,c_size_t)*c_sizeof(h_x1(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x1_b(b), c_loc(h_x1(1,b)), int(1,c_size_t)*c_sizeof(h_x1(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y1, c_loc(h_y1), int(1*batch_count,c_size_t)*c_sizeof(h_y1(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y1_b(b), c_loc(h_y1(1,b)), int(1,c_size_t)*c_sizeof(h_y1(1,1)), &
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
        call hipblasCheck(hipblasSrotmg(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (2)
        call hipblasCheck(hipblasSrotmg_64(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (3)
        call hipblasCheck(hipblasSrotmgBatched(handle, d_d1_p, d_d2_p, d_x1_p, d_y1_p, d_param_p, &
             batch_count))
      case (4)
        call hipblasCheck(hipblasSrotmgBatched_64(handle, d_d1_p, d_d2_p, d_x1_p, d_y1_p, d_param_p, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasSrotmgStridedBatched(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, &
             d_x1, 1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasSrotmgStridedBatched_64(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, &
             d_x1, 1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_d1(1,b)), d_d1_b(b), int(1,c_size_t)*c_sizeof(h_d1(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_d1), d_d1, int(1*batch_count,c_size_t)*c_sizeof(h_d1(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_d2(1,b)), d_d2_b(b), int(1,c_size_t)*c_sizeof(h_d2(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_d2), d_d2, int(1*batch_count,c_size_t)*c_sizeof(h_d2(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x1(1,b)), d_x1_b(b), int(1,c_size_t)*c_sizeof(h_x1(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x1), d_x1, int(1*batch_count,c_size_t)*c_sizeof(h_x1(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_y1(1,b)), d_y1_b(b), int(1,c_size_t)*c_sizeof(h_y1(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_y1), d_y1, int(1*batch_count,c_size_t)*c_sizeof(h_y1(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_param(1,b)), d_param_b(b), int(5,c_size_t)*c_sizeof(h_param(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_param), d_param, int(5*batch_count,c_size_t)*c_sizeof(h_param(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 1
          if (k_d1(i,b) .and. abs(r_d1(i,b) - e_d1(i,b)) > tol*max(1.0_wp, abs(e_d1(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": d1(", i, ") of batch entry", b, &
                       " is", r_d1(i,b), " instead of", e_d1(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_d2(i,b) .and. abs(r_d2(i,b) - e_d2(i,b)) > tol*max(1.0_wp, abs(e_d2(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": d2(", i, ") of batch entry", b, &
                       " is", r_d2(i,b), " instead of", e_d2(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_x1(i,b) .and. abs(r_x1(i,b) - e_x1(i,b)) > tol*max(1.0_wp, abs(e_x1(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x1(", i, ") of batch entry", b, &
                       " is", r_x1(i,b), " instead of", e_x1(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_y1(i,b) .and. abs(r_y1(i,b) - e_y1(i,b)) > tol*max(1.0_wp, abs(e_y1(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": y1(", i, ") of batch entry", b, &
                       " is", r_y1(i,b), " instead of", e_y1(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 5
          if (k_param(i,b) .and. abs(r_param(i,b) - e_param(i,b)) > tol*max(1.0_wp, abs(e_param(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": param(", i, ") of batch entry", b, &
                       " is", r_param(i,b), " instead of", e_param(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

    call hipCheck(hipFree(d_d1))
    do b = 1, batch_count
      call hipCheck(hipFree(d_d1_b(b)))
    end do
    call hipCheck(hipFree(d_d1_p))
    call hipCheck(hipFree(d_d2))
    do b = 1, batch_count
      call hipCheck(hipFree(d_d2_b(b)))
    end do
    call hipCheck(hipFree(d_d2_p))
    call hipCheck(hipFree(d_x1))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x1_b(b)))
    end do
    call hipCheck(hipFree(d_x1_p))
    call hipCheck(hipFree(d_y1))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y1_b(b)))
    end do
    call hipCheck(hipFree(d_y1_p))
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
    real(c_double), target :: h_d1(1,batch_count), r_d1(1,batch_count), e_d1(1,batch_count)
    logical :: k_d1(1,batch_count)
    type(c_ptr) :: d_d1 = c_null_ptr
    type(c_ptr) :: d_d1_p = c_null_ptr
    type(c_ptr), target :: d_d1_b(batch_count)
    real(c_double), target :: h_d2(1,batch_count), r_d2(1,batch_count), e_d2(1,batch_count)
    logical :: k_d2(1,batch_count)
    type(c_ptr) :: d_d2 = c_null_ptr
    type(c_ptr) :: d_d2_p = c_null_ptr
    type(c_ptr), target :: d_d2_b(batch_count)
    real(c_double), target :: h_x1(1,batch_count), r_x1(1,batch_count), e_x1(1,batch_count)
    logical :: k_x1(1,batch_count)
    type(c_ptr) :: d_x1 = c_null_ptr
    type(c_ptr) :: d_x1_p = c_null_ptr
    type(c_ptr), target :: d_x1_b(batch_count)
    real(c_double), target :: h_y1(1,batch_count), r_y1(1,batch_count), e_y1(1,batch_count)
    logical :: k_y1(1,batch_count)
    type(c_ptr) :: d_y1 = c_null_ptr
    type(c_ptr) :: d_y1_p = c_null_ptr
    type(c_ptr), target :: d_y1_b(batch_count)
    real(c_double), target :: h_param(5,batch_count), r_param(5,batch_count), e_param(5,batch_count)
    logical :: k_param(5,batch_count)
    type(c_ptr) :: d_param = c_null_ptr
    type(c_ptr) :: d_param_p = c_null_ptr
    type(c_ptr), target :: d_param_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDrotmg", &
      "hipblasDrotmg_64", &
      "hipblasDrotmgBatched", &
      "hipblasDrotmgBatched_64", &
      "hipblasDrotmgStridedBatched", &
      "hipblasDrotmgStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_d1(1,b) = 2
      h_d2(1,b) = 1
      h_x1(1,b) = 2*b
      h_y1(1,b) = b
      ! Sentinel: every param entry checked below must be written by rotmg
      h_param(:,b) = -7
    end do
    e_d1 = h_d1
    k_d1 = .true.
    e_d2 = h_d2
    k_d2 = .true.
    e_x1 = h_x1
    k_x1 = .true.
    e_y1 = h_y1
    k_y1 = .true.
    e_param = h_param
    k_param = .true.
    do b = 1, batch_count
      ! d1 = 2, d2 = 1, (x1, y1) = (2b, b): p1 = d1*x1 = 4b, p2 = d2*y1 = b,
      ! q1 = p1*x1 = 8b^2 > q2 = p2*y1 = b^2, so flag = 0 with
      ! h21 = -y1/x1 = -0.5, h12 = p2/p1 = 0.25, u = 1 - h12*h21 = 1.125,
      ! d1 = 2/u = 16/9, d2 = 1/u = 8/9, x1 = x1*u = 2.25b (no rescaling);
      ! y1 is not modified
      e_d1(1,b) = 16.0_wp/9.0_wp
      e_d2(1,b) = 8.0_wp/9.0_wp
      e_x1(1,b) = 2.25_wp*b
      e_param(1,b) = 0
      e_param(3,b) = -0.5_wp
      e_param(4,b) = 0.25_wp
      ! h11 and h22 are implicit (1) when flag = 0 and are not stored
      k_param(2,b) = .false.
      k_param(5,b) = .false.
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_d1, int(1*batch_count,c_size_t)*c_sizeof(h_d1(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_d1_b(b), int(1,c_size_t)*c_sizeof(h_d1(1,1))))
    end do
    call hipCheck(hipMalloc(d_d1_p, int(batch_count,c_size_t)*c_sizeof(d_d1_b(1))))
    call hipCheck(hipMemcpy(d_d1_p, c_loc(d_d1_b), int(batch_count,c_size_t)*c_sizeof(d_d1_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_d2, int(1*batch_count,c_size_t)*c_sizeof(h_d2(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_d2_b(b), int(1,c_size_t)*c_sizeof(h_d2(1,1))))
    end do
    call hipCheck(hipMalloc(d_d2_p, int(batch_count,c_size_t)*c_sizeof(d_d2_b(1))))
    call hipCheck(hipMemcpy(d_d2_p, c_loc(d_d2_b), int(batch_count,c_size_t)*c_sizeof(d_d2_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_x1, int(1*batch_count,c_size_t)*c_sizeof(h_x1(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x1_b(b), int(1,c_size_t)*c_sizeof(h_x1(1,1))))
    end do
    call hipCheck(hipMalloc(d_x1_p, int(batch_count,c_size_t)*c_sizeof(d_x1_b(1))))
    call hipCheck(hipMemcpy(d_x1_p, c_loc(d_x1_b), int(batch_count,c_size_t)*c_sizeof(d_x1_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_y1, int(1*batch_count,c_size_t)*c_sizeof(h_y1(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_y1_b(b), int(1,c_size_t)*c_sizeof(h_y1(1,1))))
    end do
    call hipCheck(hipMalloc(d_y1_p, int(batch_count,c_size_t)*c_sizeof(d_y1_b(1))))
    call hipCheck(hipMemcpy(d_y1_p, c_loc(d_y1_b), int(batch_count,c_size_t)*c_sizeof(d_y1_b(1)), &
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
      call hipCheck(hipMemcpy(d_d1, c_loc(h_d1), int(1*batch_count,c_size_t)*c_sizeof(h_d1(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_d1_b(b), c_loc(h_d1(1,b)), int(1,c_size_t)*c_sizeof(h_d1(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_d2, c_loc(h_d2), int(1*batch_count,c_size_t)*c_sizeof(h_d2(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_d2_b(b), c_loc(h_d2(1,b)), int(1,c_size_t)*c_sizeof(h_d2(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_x1, c_loc(h_x1), int(1*batch_count,c_size_t)*c_sizeof(h_x1(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x1_b(b), c_loc(h_x1(1,b)), int(1,c_size_t)*c_sizeof(h_x1(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_y1, c_loc(h_y1), int(1*batch_count,c_size_t)*c_sizeof(h_y1(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_y1_b(b), c_loc(h_y1(1,b)), int(1,c_size_t)*c_sizeof(h_y1(1,1)), &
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
        call hipblasCheck(hipblasDrotmg(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (2)
        call hipblasCheck(hipblasDrotmg_64(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (3)
        call hipblasCheck(hipblasDrotmgBatched(handle, d_d1_p, d_d2_p, d_x1_p, d_y1_p, d_param_p, &
             batch_count))
      case (4)
        call hipblasCheck(hipblasDrotmgBatched_64(handle, d_d1_p, d_d2_p, d_x1_p, d_y1_p, d_param_p, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDrotmgStridedBatched(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, &
             d_x1, 1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDrotmgStridedBatched_64(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, &
             d_x1, 1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_d1(1,b)), d_d1_b(b), int(1,c_size_t)*c_sizeof(h_d1(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_d1), d_d1, int(1*batch_count,c_size_t)*c_sizeof(h_d1(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_d2(1,b)), d_d2_b(b), int(1,c_size_t)*c_sizeof(h_d2(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_d2), d_d2, int(1*batch_count,c_size_t)*c_sizeof(h_d2(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x1(1,b)), d_x1_b(b), int(1,c_size_t)*c_sizeof(h_x1(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x1), d_x1, int(1*batch_count,c_size_t)*c_sizeof(h_x1(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_y1(1,b)), d_y1_b(b), int(1,c_size_t)*c_sizeof(h_y1(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_y1), d_y1, int(1*batch_count,c_size_t)*c_sizeof(h_y1(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_param(1,b)), d_param_b(b), int(5,c_size_t)*c_sizeof(h_param(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_param), d_param, int(5*batch_count,c_size_t)*c_sizeof(h_param(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 1
          if (k_d1(i,b) .and. abs(r_d1(i,b) - e_d1(i,b)) > tol*max(1.0_wp, abs(e_d1(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": d1(", i, ") of batch entry", b, &
                       " is", r_d1(i,b), " instead of", e_d1(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_d2(i,b) .and. abs(r_d2(i,b) - e_d2(i,b)) > tol*max(1.0_wp, abs(e_d2(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": d2(", i, ") of batch entry", b, &
                       " is", r_d2(i,b), " instead of", e_d2(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_x1(i,b) .and. abs(r_x1(i,b) - e_x1(i,b)) > tol*max(1.0_wp, abs(e_x1(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x1(", i, ") of batch entry", b, &
                       " is", r_x1(i,b), " instead of", e_x1(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_y1(i,b) .and. abs(r_y1(i,b) - e_y1(i,b)) > tol*max(1.0_wp, abs(e_y1(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": y1(", i, ") of batch entry", b, &
                       " is", r_y1(i,b), " instead of", e_y1(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 5
          if (k_param(i,b) .and. abs(r_param(i,b) - e_param(i,b)) > tol*max(1.0_wp, abs(e_param(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": param(", i, ") of batch entry", b, &
                       " is", r_param(i,b), " instead of", e_param(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

    call hipCheck(hipFree(d_d1))
    do b = 1, batch_count
      call hipCheck(hipFree(d_d1_b(b)))
    end do
    call hipCheck(hipFree(d_d1_p))
    call hipCheck(hipFree(d_d2))
    do b = 1, batch_count
      call hipCheck(hipFree(d_d2_b(b)))
    end do
    call hipCheck(hipFree(d_d2_p))
    call hipCheck(hipFree(d_x1))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x1_b(b)))
    end do
    call hipCheck(hipFree(d_x1_p))
    call hipCheck(hipFree(d_y1))
    do b = 1, batch_count
      call hipCheck(hipFree(d_y1_b(b)))
    end do
    call hipCheck(hipFree(d_y1_p))
    call hipCheck(hipFree(d_param))
    do b = 1, batch_count
      call hipCheck(hipFree(d_param_b(b)))
    end do
    call hipCheck(hipFree(d_param_p))
  end subroutine run_d

end program rotmg_variants
