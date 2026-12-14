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

! Calls every precision and form of hipblasXrotg (s, d, c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64) in device pointer mode (a,
! b, c and s in device memory) on (a, b) = (3b, 4b) for batch entry b, and
! checks r = 5b, c = 0.6, s = 0.8 and, for the real precisions, z = 1/c.

program rotg_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rotg_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_a(1,batch_count), r_a(1,batch_count), e_a(1,batch_count)
    logical :: k_a(1,batch_count)
    type(c_ptr) :: d_a = c_null_ptr
    type(c_ptr) :: d_a_p = c_null_ptr
    type(c_ptr), target :: d_a_b(batch_count)
    real(c_float), target :: h_b(1,batch_count), r_b(1,batch_count), e_b(1,batch_count)
    logical :: k_b(1,batch_count)
    type(c_ptr) :: d_b = c_null_ptr
    type(c_ptr) :: d_b_p = c_null_ptr
    type(c_ptr), target :: d_b_b(batch_count)
    real(c_float), target :: h_c(1,batch_count), r_c(1,batch_count), e_c(1,batch_count)
    logical :: k_c(1,batch_count)
    type(c_ptr) :: d_c = c_null_ptr
    type(c_ptr) :: d_c_p = c_null_ptr
    type(c_ptr), target :: d_c_b(batch_count)
    real(c_float), target :: h_s(1,batch_count), r_s(1,batch_count), e_s(1,batch_count)
    logical :: k_s(1,batch_count)
    type(c_ptr) :: d_s = c_null_ptr
    type(c_ptr) :: d_s_p = c_null_ptr
    type(c_ptr), target :: d_s_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSrotg", &
      "hipblasSrotg_64", &
      "hipblasSrotgBatched", &
      "hipblasSrotgBatched_64", &
      "hipblasSrotgStridedBatched", &
      "hipblasSrotgStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_a(1,b) = real(3*b, wp)
      h_b(1,b) = real(4*b, wp)
      h_c(1,b) = 0
      h_s(1,b) = real(0, wp)
    end do
    e_a = h_a
    k_a = .true.
    e_b = h_b
    k_b = .true.
    e_c = h_c
    k_c = .true.
    e_s = h_s
    k_s = .true.
    do b = 1, batch_count
      ! (a, b) = (3b, 4b): r = 5b, c = 0.6, s = 0.8
      e_a(1,b) = real(5*b, wp)
      e_c(1,b) = 0.6_wp
      e_s(1,b) = real(4, wp)/5.0_wp
      ! real rotg overwrites b with z = 1/c since |a| < |b|
      e_b(1,b) = 1/0.6_wp
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1))))
    end do
    call hipCheck(hipMalloc(d_a_p, int(batch_count,c_size_t)*c_sizeof(d_a_b(1))))
    call hipCheck(hipMemcpy(d_a_p, c_loc(d_a_b), int(batch_count,c_size_t)*c_sizeof(d_a_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1))))
    end do
    call hipCheck(hipMalloc(d_b_p, int(batch_count,c_size_t)*c_sizeof(d_b_b(1))))
    call hipCheck(hipMemcpy(d_b_p, c_loc(d_b_b), int(batch_count,c_size_t)*c_sizeof(d_b_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1))))
    end do
    call hipCheck(hipMalloc(d_c_p, int(batch_count,c_size_t)*c_sizeof(d_c_b(1))))
    call hipCheck(hipMemcpy(d_c_p, c_loc(d_c_b), int(batch_count,c_size_t)*c_sizeof(d_c_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1))))
    end do
    call hipCheck(hipMalloc(d_s_p, int(batch_count,c_size_t)*c_sizeof(d_s_b(1))))
    call hipCheck(hipMemcpy(d_s_p, c_loc(d_s_b), int(batch_count,c_size_t)*c_sizeof(d_s_b(1)), &
                            hipMemcpyHostToDevice))

    ! Every scalar lives in device memory
    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_a_b(b), c_loc(h_a(1,b)), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_b, c_loc(h_b), int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_b_b(b), c_loc(h_b(1,b)), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_c_b(b), c_loc(h_c(1,b)), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_s, c_loc(h_s), int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_s_b(b), c_loc(h_s(1,b)), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasSrotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        call hipblasCheck(hipblasSrotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        call hipblasCheck(hipblasSrotgBatched(handle, d_a_p, d_b_p, d_c_p, d_s_p, batch_count))
      case (4)
        call hipblasCheck(hipblasSrotgBatched_64(handle, d_a_p, d_b_p, d_c_p, d_s_p, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasSrotgStridedBatched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasSrotgStridedBatched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_a(1,b)), d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_a), d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_b(1,b)), d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_b), d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_c(1,b)), d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_c), d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_s(1,b)), d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_s), d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 1
          if (k_a(i,b) .and. abs(r_a(i,b) - e_a(i,b)) > tol*max(1.0_wp, abs(e_a(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": a(", i, ") of batch entry", b, &
                       " is", r_a(i,b), " instead of", e_a(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_b(i,b) .and. abs(r_b(i,b) - e_b(i,b)) > tol*max(1.0_wp, abs(e_b(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": b(", i, ") of batch entry", b, &
                       " is", r_b(i,b), " instead of", e_b(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_c(i,b) .and. abs(r_c(i,b) - e_c(i,b)) > tol*max(1.0_wp, abs(e_c(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": c(", i, ") of batch entry", b, &
                       " is", r_c(i,b), " instead of", e_c(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_s(i,b) .and. abs(r_s(i,b) - e_s(i,b)) > tol*max(1.0_wp, abs(e_s(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": s(", i, ") of batch entry", b, &
                       " is", r_s(i,b), " instead of", e_s(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

    call hipCheck(hipFree(d_a))
    do b = 1, batch_count
      call hipCheck(hipFree(d_a_b(b)))
    end do
    call hipCheck(hipFree(d_a_p))
    call hipCheck(hipFree(d_b))
    do b = 1, batch_count
      call hipCheck(hipFree(d_b_b(b)))
    end do
    call hipCheck(hipFree(d_b_p))
    call hipCheck(hipFree(d_c))
    do b = 1, batch_count
      call hipCheck(hipFree(d_c_b(b)))
    end do
    call hipCheck(hipFree(d_c_p))
    call hipCheck(hipFree(d_s))
    do b = 1, batch_count
      call hipCheck(hipFree(d_s_b(b)))
    end do
    call hipCheck(hipFree(d_s_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_a(1,batch_count), r_a(1,batch_count), e_a(1,batch_count)
    logical :: k_a(1,batch_count)
    type(c_ptr) :: d_a = c_null_ptr
    type(c_ptr) :: d_a_p = c_null_ptr
    type(c_ptr), target :: d_a_b(batch_count)
    real(c_double), target :: h_b(1,batch_count), r_b(1,batch_count), e_b(1,batch_count)
    logical :: k_b(1,batch_count)
    type(c_ptr) :: d_b = c_null_ptr
    type(c_ptr) :: d_b_p = c_null_ptr
    type(c_ptr), target :: d_b_b(batch_count)
    real(c_double), target :: h_c(1,batch_count), r_c(1,batch_count), e_c(1,batch_count)
    logical :: k_c(1,batch_count)
    type(c_ptr) :: d_c = c_null_ptr
    type(c_ptr) :: d_c_p = c_null_ptr
    type(c_ptr), target :: d_c_b(batch_count)
    real(c_double), target :: h_s(1,batch_count), r_s(1,batch_count), e_s(1,batch_count)
    logical :: k_s(1,batch_count)
    type(c_ptr) :: d_s = c_null_ptr
    type(c_ptr) :: d_s_p = c_null_ptr
    type(c_ptr), target :: d_s_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDrotg", &
      "hipblasDrotg_64", &
      "hipblasDrotgBatched", &
      "hipblasDrotgBatched_64", &
      "hipblasDrotgStridedBatched", &
      "hipblasDrotgStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_a(1,b) = real(3*b, wp)
      h_b(1,b) = real(4*b, wp)
      h_c(1,b) = 0
      h_s(1,b) = real(0, wp)
    end do
    e_a = h_a
    k_a = .true.
    e_b = h_b
    k_b = .true.
    e_c = h_c
    k_c = .true.
    e_s = h_s
    k_s = .true.
    do b = 1, batch_count
      ! (a, b) = (3b, 4b): r = 5b, c = 0.6, s = 0.8
      e_a(1,b) = real(5*b, wp)
      e_c(1,b) = 0.6_wp
      e_s(1,b) = real(4, wp)/5.0_wp
      ! real rotg overwrites b with z = 1/c since |a| < |b|
      e_b(1,b) = 1/0.6_wp
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1))))
    end do
    call hipCheck(hipMalloc(d_a_p, int(batch_count,c_size_t)*c_sizeof(d_a_b(1))))
    call hipCheck(hipMemcpy(d_a_p, c_loc(d_a_b), int(batch_count,c_size_t)*c_sizeof(d_a_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1))))
    end do
    call hipCheck(hipMalloc(d_b_p, int(batch_count,c_size_t)*c_sizeof(d_b_b(1))))
    call hipCheck(hipMemcpy(d_b_p, c_loc(d_b_b), int(batch_count,c_size_t)*c_sizeof(d_b_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1))))
    end do
    call hipCheck(hipMalloc(d_c_p, int(batch_count,c_size_t)*c_sizeof(d_c_b(1))))
    call hipCheck(hipMemcpy(d_c_p, c_loc(d_c_b), int(batch_count,c_size_t)*c_sizeof(d_c_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1))))
    end do
    call hipCheck(hipMalloc(d_s_p, int(batch_count,c_size_t)*c_sizeof(d_s_b(1))))
    call hipCheck(hipMemcpy(d_s_p, c_loc(d_s_b), int(batch_count,c_size_t)*c_sizeof(d_s_b(1)), &
                            hipMemcpyHostToDevice))

    ! Every scalar lives in device memory
    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_a_b(b), c_loc(h_a(1,b)), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_b, c_loc(h_b), int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_b_b(b), c_loc(h_b(1,b)), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_c_b(b), c_loc(h_c(1,b)), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_s, c_loc(h_s), int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_s_b(b), c_loc(h_s(1,b)), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDrotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        call hipblasCheck(hipblasDrotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        call hipblasCheck(hipblasDrotgBatched(handle, d_a_p, d_b_p, d_c_p, d_s_p, batch_count))
      case (4)
        call hipblasCheck(hipblasDrotgBatched_64(handle, d_a_p, d_b_p, d_c_p, d_s_p, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDrotgStridedBatched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDrotgStridedBatched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_a(1,b)), d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_a), d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_b(1,b)), d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_b), d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_c(1,b)), d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_c), d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_s(1,b)), d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_s), d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 1
          if (k_a(i,b) .and. abs(r_a(i,b) - e_a(i,b)) > tol*max(1.0_wp, abs(e_a(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": a(", i, ") of batch entry", b, &
                       " is", r_a(i,b), " instead of", e_a(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_b(i,b) .and. abs(r_b(i,b) - e_b(i,b)) > tol*max(1.0_wp, abs(e_b(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": b(", i, ") of batch entry", b, &
                       " is", r_b(i,b), " instead of", e_b(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_c(i,b) .and. abs(r_c(i,b) - e_c(i,b)) > tol*max(1.0_wp, abs(e_c(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": c(", i, ") of batch entry", b, &
                       " is", r_c(i,b), " instead of", e_c(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_s(i,b) .and. abs(r_s(i,b) - e_s(i,b)) > tol*max(1.0_wp, abs(e_s(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": s(", i, ") of batch entry", b, &
                       " is", r_s(i,b), " instead of", e_s(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

    call hipCheck(hipFree(d_a))
    do b = 1, batch_count
      call hipCheck(hipFree(d_a_b(b)))
    end do
    call hipCheck(hipFree(d_a_p))
    call hipCheck(hipFree(d_b))
    do b = 1, batch_count
      call hipCheck(hipFree(d_b_b(b)))
    end do
    call hipCheck(hipFree(d_b_p))
    call hipCheck(hipFree(d_c))
    do b = 1, batch_count
      call hipCheck(hipFree(d_c_b(b)))
    end do
    call hipCheck(hipFree(d_c_p))
    call hipCheck(hipFree(d_s))
    do b = 1, batch_count
      call hipCheck(hipFree(d_s_b(b)))
    end do
    call hipCheck(hipFree(d_s_p))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_a(1,batch_count), r_a(1,batch_count), e_a(1,batch_count)
    logical :: k_a(1,batch_count)
    type(c_ptr) :: d_a = c_null_ptr
    type(c_ptr) :: d_a_p = c_null_ptr
    type(c_ptr), target :: d_a_b(batch_count)
    complex(c_float_complex), target :: h_b(1,batch_count), r_b(1,batch_count), e_b(1,batch_count)
    logical :: k_b(1,batch_count)
    type(c_ptr) :: d_b = c_null_ptr
    type(c_ptr) :: d_b_p = c_null_ptr
    type(c_ptr), target :: d_b_b(batch_count)
    real(c_float), target :: h_c(1,batch_count), r_c(1,batch_count), e_c(1,batch_count)
    logical :: k_c(1,batch_count)
    type(c_ptr) :: d_c = c_null_ptr
    type(c_ptr) :: d_c_p = c_null_ptr
    type(c_ptr), target :: d_c_b(batch_count)
    complex(c_float_complex), target :: h_s(1,batch_count), r_s(1,batch_count), e_s(1,batch_count)
    logical :: k_s(1,batch_count)
    type(c_ptr) :: d_s = c_null_ptr
    type(c_ptr) :: d_s_p = c_null_ptr
    type(c_ptr), target :: d_s_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCrotg", &
      "hipblasCrotg_64", &
      "hipblasCrotgBatched", &
      "hipblasCrotgBatched_64", &
      "hipblasCrotgStridedBatched", &
      "hipblasCrotgStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_a(1,b) = cmplx(3*b, 0, wp)
      h_b(1,b) = cmplx(4*b, 0, wp)
      h_c(1,b) = 0
      h_s(1,b) = cmplx(0, 0, wp)
    end do
    e_a = h_a
    k_a = .true.
    e_b = h_b
    k_b = .true.
    e_c = h_c
    k_c = .true.
    e_s = h_s
    k_s = .true.
    do b = 1, batch_count
      ! (a, b) = (3b, 4b): r = 5b, c = 0.6, s = 0.8
      e_a(1,b) = cmplx(5*b, 0, wp)
      e_c(1,b) = 0.6_wp
      e_s(1,b) = cmplx(4, 0, wp)/5.0_wp
      ! complex rotg leaves b alone or not depending on the library: not checked
      k_b(1,b) = .false.
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1))))
    end do
    call hipCheck(hipMalloc(d_a_p, int(batch_count,c_size_t)*c_sizeof(d_a_b(1))))
    call hipCheck(hipMemcpy(d_a_p, c_loc(d_a_b), int(batch_count,c_size_t)*c_sizeof(d_a_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1))))
    end do
    call hipCheck(hipMalloc(d_b_p, int(batch_count,c_size_t)*c_sizeof(d_b_b(1))))
    call hipCheck(hipMemcpy(d_b_p, c_loc(d_b_b), int(batch_count,c_size_t)*c_sizeof(d_b_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1))))
    end do
    call hipCheck(hipMalloc(d_c_p, int(batch_count,c_size_t)*c_sizeof(d_c_b(1))))
    call hipCheck(hipMemcpy(d_c_p, c_loc(d_c_b), int(batch_count,c_size_t)*c_sizeof(d_c_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1))))
    end do
    call hipCheck(hipMalloc(d_s_p, int(batch_count,c_size_t)*c_sizeof(d_s_b(1))))
    call hipCheck(hipMemcpy(d_s_p, c_loc(d_s_b), int(batch_count,c_size_t)*c_sizeof(d_s_b(1)), &
                            hipMemcpyHostToDevice))

    ! Every scalar lives in device memory
    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_a_b(b), c_loc(h_a(1,b)), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_b, c_loc(h_b), int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_b_b(b), c_loc(h_b(1,b)), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_c_b(b), c_loc(h_c(1,b)), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_s, c_loc(h_s), int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_s_b(b), c_loc(h_s(1,b)), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCrotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        call hipblasCheck(hipblasCrotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        call hipblasCheck(hipblasCrotgBatched(handle, d_a_p, d_b_p, d_c_p, d_s_p, batch_count))
      case (4)
        call hipblasCheck(hipblasCrotgBatched_64(handle, d_a_p, d_b_p, d_c_p, d_s_p, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasCrotgStridedBatched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasCrotgStridedBatched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_a(1,b)), d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_a), d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_b(1,b)), d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_b), d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_c(1,b)), d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_c), d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_s(1,b)), d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_s), d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 1
          if (k_a(i,b) .and. abs(r_a(i,b) - e_a(i,b)) > tol*max(1.0_wp, abs(e_a(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": a(", i, ") of batch entry", b, &
                       " is", r_a(i,b), " instead of", e_a(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_b(i,b) .and. abs(r_b(i,b) - e_b(i,b)) > tol*max(1.0_wp, abs(e_b(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": b(", i, ") of batch entry", b, &
                       " is", r_b(i,b), " instead of", e_b(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_c(i,b) .and. abs(r_c(i,b) - e_c(i,b)) > tol*max(1.0_wp, abs(e_c(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": c(", i, ") of batch entry", b, &
                       " is", r_c(i,b), " instead of", e_c(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_s(i,b) .and. abs(r_s(i,b) - e_s(i,b)) > tol*max(1.0_wp, abs(e_s(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": s(", i, ") of batch entry", b, &
                       " is", r_s(i,b), " instead of", e_s(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

    call hipCheck(hipFree(d_a))
    do b = 1, batch_count
      call hipCheck(hipFree(d_a_b(b)))
    end do
    call hipCheck(hipFree(d_a_p))
    call hipCheck(hipFree(d_b))
    do b = 1, batch_count
      call hipCheck(hipFree(d_b_b(b)))
    end do
    call hipCheck(hipFree(d_b_p))
    call hipCheck(hipFree(d_c))
    do b = 1, batch_count
      call hipCheck(hipFree(d_c_b(b)))
    end do
    call hipCheck(hipFree(d_c_p))
    call hipCheck(hipFree(d_s))
    do b = 1, batch_count
      call hipCheck(hipFree(d_s_b(b)))
    end do
    call hipCheck(hipFree(d_s_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_a(1,batch_count), r_a(1,batch_count), e_a(1,batch_count)
    logical :: k_a(1,batch_count)
    type(c_ptr) :: d_a = c_null_ptr
    type(c_ptr) :: d_a_p = c_null_ptr
    type(c_ptr), target :: d_a_b(batch_count)
    complex(c_double_complex), target :: h_b(1,batch_count), r_b(1,batch_count), e_b(1,batch_count)
    logical :: k_b(1,batch_count)
    type(c_ptr) :: d_b = c_null_ptr
    type(c_ptr) :: d_b_p = c_null_ptr
    type(c_ptr), target :: d_b_b(batch_count)
    real(c_double), target :: h_c(1,batch_count), r_c(1,batch_count), e_c(1,batch_count)
    logical :: k_c(1,batch_count)
    type(c_ptr) :: d_c = c_null_ptr
    type(c_ptr) :: d_c_p = c_null_ptr
    type(c_ptr), target :: d_c_b(batch_count)
    complex(c_double_complex), target :: h_s(1,batch_count), r_s(1,batch_count), e_s(1,batch_count)
    logical :: k_s(1,batch_count)
    type(c_ptr) :: d_s = c_null_ptr
    type(c_ptr) :: d_s_p = c_null_ptr
    type(c_ptr), target :: d_s_b(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZrotg", &
      "hipblasZrotg_64", &
      "hipblasZrotgBatched", &
      "hipblasZrotgBatched_64", &
      "hipblasZrotgStridedBatched", &
      "hipblasZrotgStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      h_a(1,b) = cmplx(3*b, 0, wp)
      h_b(1,b) = cmplx(4*b, 0, wp)
      h_c(1,b) = 0
      h_s(1,b) = cmplx(0, 0, wp)
    end do
    e_a = h_a
    k_a = .true.
    e_b = h_b
    k_b = .true.
    e_c = h_c
    k_c = .true.
    e_s = h_s
    k_s = .true.
    do b = 1, batch_count
      ! (a, b) = (3b, 4b): r = 5b, c = 0.6, s = 0.8
      e_a(1,b) = cmplx(5*b, 0, wp)
      e_c(1,b) = 0.6_wp
      e_s(1,b) = cmplx(4, 0, wp)/5.0_wp
      ! complex rotg leaves b alone or not depending on the library: not checked
      k_b(1,b) = .false.
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1))))
    end do
    call hipCheck(hipMalloc(d_a_p, int(batch_count,c_size_t)*c_sizeof(d_a_b(1))))
    call hipCheck(hipMemcpy(d_a_p, c_loc(d_a_b), int(batch_count,c_size_t)*c_sizeof(d_a_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1))))
    end do
    call hipCheck(hipMalloc(d_b_p, int(batch_count,c_size_t)*c_sizeof(d_b_b(1))))
    call hipCheck(hipMemcpy(d_b_p, c_loc(d_b_b), int(batch_count,c_size_t)*c_sizeof(d_b_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1))))
    end do
    call hipCheck(hipMalloc(d_c_p, int(batch_count,c_size_t)*c_sizeof(d_c_b(1))))
    call hipCheck(hipMemcpy(d_c_p, c_loc(d_c_b), int(batch_count,c_size_t)*c_sizeof(d_c_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1))))
    end do
    call hipCheck(hipMalloc(d_s_p, int(batch_count,c_size_t)*c_sizeof(d_s_b(1))))
    call hipCheck(hipMemcpy(d_s_p, c_loc(d_s_b), int(batch_count,c_size_t)*c_sizeof(d_s_b(1)), &
                            hipMemcpyHostToDevice))

    ! Every scalar lives in device memory
    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_a, c_loc(h_a), int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_a_b(b), c_loc(h_a(1,b)), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_b, c_loc(h_b), int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_b_b(b), c_loc(h_b(1,b)), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_c, c_loc(h_c), int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_c_b(b), c_loc(h_c(1,b)), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_s, c_loc(h_s), int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_s_b(b), c_loc(h_s(1,b)), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZrotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        call hipblasCheck(hipblasZrotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        call hipblasCheck(hipblasZrotgBatched(handle, d_a_p, d_b_p, d_c_p, d_s_p, batch_count))
      case (4)
        call hipblasCheck(hipblasZrotgBatched_64(handle, d_a_p, d_b_p, d_c_p, d_s_p, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasZrotgStridedBatched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasZrotgStridedBatched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
             1_c_int64_t, d_s, 1_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_a(1,b)), d_a_b(b), int(1,c_size_t)*c_sizeof(h_a(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_a), d_a, int(1*batch_count,c_size_t)*c_sizeof(h_a(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_b(1,b)), d_b_b(b), int(1,c_size_t)*c_sizeof(h_b(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_b), d_b, int(1*batch_count,c_size_t)*c_sizeof(h_b(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_c(1,b)), d_c_b(b), int(1,c_size_t)*c_sizeof(h_c(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_c), d_c, int(1*batch_count,c_size_t)*c_sizeof(h_c(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_s(1,b)), d_s_b(b), int(1,c_size_t)*c_sizeof(h_s(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_s), d_s, int(1*batch_count,c_size_t)*c_sizeof(h_s(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 1
          if (k_a(i,b) .and. abs(r_a(i,b) - e_a(i,b)) > tol*max(1.0_wp, abs(e_a(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": a(", i, ") of batch entry", b, &
                       " is", r_a(i,b), " instead of", e_a(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_b(i,b) .and. abs(r_b(i,b) - e_b(i,b)) > tol*max(1.0_wp, abs(e_b(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": b(", i, ") of batch entry", b, &
                       " is", r_b(i,b), " instead of", e_b(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_c(i,b) .and. abs(r_c(i,b) - e_c(i,b)) > tol*max(1.0_wp, abs(e_c(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": c(", i, ") of batch entry", b, &
                       " is", r_c(i,b), " instead of", e_c(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_s(i,b) .and. abs(r_s(i,b) - e_s(i,b)) > tol*max(1.0_wp, abs(e_s(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": s(", i, ") of batch entry", b, &
                       " is", r_s(i,b), " instead of", e_s(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_HOST))

    call hipCheck(hipFree(d_a))
    do b = 1, batch_count
      call hipCheck(hipFree(d_a_b(b)))
    end do
    call hipCheck(hipFree(d_a_p))
    call hipCheck(hipFree(d_b))
    do b = 1, batch_count
      call hipCheck(hipFree(d_b_b(b)))
    end do
    call hipCheck(hipFree(d_b_p))
    call hipCheck(hipFree(d_c))
    do b = 1, batch_count
      call hipCheck(hipFree(d_c_b(b)))
    end do
    call hipCheck(hipFree(d_c_p))
    call hipCheck(hipFree(d_s))
    do b = 1, batch_count
      call hipCheck(hipFree(d_s_b(b)))
    end do
    call hipCheck(hipFree(d_s_p))
  end subroutine run_z

end program rotg_variants
