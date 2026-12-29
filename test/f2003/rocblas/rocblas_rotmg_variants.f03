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

! Checks the s/d rotmg routines, their _64, batched and strided batched forms in device
! pointer mode: d1 = d2 = 1, x1 = 2, y1 = 1 gives flag 0, h21 = -0.5, h12 = 0.5,
! d1 = d2 = 0.8 and x1 = 2.5.
program rocblas_rotmg_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_rotmg_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_drotmg()
  call run_srotmg()

  call rocblasCheck(rocblas_destroy_handle(handle))

  write(*,*) "PASSED!"

contains

  ! Exact power-of-two factor of batch entry b (0-based) in sequence k. Entry 0 is 1, so
  ! the non-batched forms keep the unscaled operands, and the batch entries differ, so a
  ! wrong stride or pointer array of a read-only operand is caught.
  pure real(c_double) function fac(b, k)
    integer, intent(in) :: b, k
    real(c_double), parameter :: t(0:2, 4) = reshape([1.0_c_double, -2.0_c_double, 0.5_c_double, &
        1.0_c_double, 0.5_c_double, 4.0_c_double, 1.0_c_double, 2.0_c_double, 0.5_c_double, &
        1.0_c_double, 0.5_c_double, 2.0_c_double], [3, 4])
    fac = t(b, k)
  end function fac

  ! Build a device array of NB device pointers into the NB consecutive entries of
  ! a device buffer, entry_bytes apart, as the batched routines expect
  subroutine make_ptr_array(base, entry_bytes, parr)
    type(c_ptr), intent(in) :: base
    integer(c_size_t), intent(in) :: entry_bytes
    type(c_ptr), intent(out) :: parr
    type(c_ptr), target :: hptr(NB)
    integer(c_intptr_t) :: addr
    integer :: b

    addr = transfer(base, addr)
    do b = 1, NB
      hptr(b) = transfer(addr + int(b-1, c_intptr_t)*int(entry_bytes, c_intptr_t), hptr(b))
    end do
    call hipCheck(hipMalloc(parr, int(NB, c_size_t)*c_sizeof(hptr(1))))
    call hipCheck(hipMemcpy(parr, c_loc(hptr(1)), int(NB, c_size_t)*c_sizeof(hptr(1)), hipMemcpyHostToDevice))
  end subroutine make_ptr_array

  subroutine run_drotmg()
    integer, parameter :: L_d1 = 1
    integer, parameter :: L_d2 = 1
    integer, parameter :: L_x1 = 1
    integer, parameter :: L_y1 = 1
    integer, parameter :: L_param = 5
    real(c_double), parameter :: i_d1(1) = [ 1.0_c_double ]
    real(c_double), parameter :: e_d1(1) = [ 0.80000000000000004_c_double ]
    real(c_double), parameter :: i_d2(1) = [ 1.0_c_double ]
    real(c_double), parameter :: e_d2(1) = [ 0.80000000000000004_c_double ]
    real(c_double), parameter :: i_x1(1) = [ 2.0_c_double ]
    real(c_double), parameter :: e_x1(1) = [ 2.5_c_double ]
    real(c_double), parameter :: i_y1(1) = [ 1.0_c_double ]
    real(c_double), parameter :: i_param(5) = [ 9.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double ]
    real(c_double), parameter :: e_param(5) = [ 0.0_c_double, 0.0_c_double, -0.5_c_double, 0.5_c_double, 0.0_c_double ]
    logical, parameter :: m_param(5) = [ .true., .false., .true., .true., .false. ]
    real(c_double), target :: h_d1(L_d1*NB)
    real(c_double), target :: h_d2(L_d2*NB)
    real(c_double), target :: h_x1(L_x1*NB)
    real(c_double), target :: h_y1(L_y1*NB)
    real(c_double), target :: h_param(L_param*NB)
    type(c_ptr) :: d_d1, p_d1, d_d2, p_d2, d_x1, p_x1, d_y1, p_y1, d_param, p_param
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))
    call hipCheck(hipMalloc(d_d1, int(L_d1*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_d1, int(L_d1, c_size_t)*8_c_size_t, p_d1)
    call hipCheck(hipMalloc(d_d2, int(L_d2*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_d2, int(L_d2, c_size_t)*8_c_size_t, p_d2)
    call hipCheck(hipMalloc(d_x1, int(L_x1*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_x1, int(L_x1, c_size_t)*8_c_size_t, p_x1)
    call hipCheck(hipMalloc(d_y1, int(L_y1*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_y1, int(L_y1, c_size_t)*8_c_size_t, p_y1)
    call hipCheck(hipMalloc(d_param, int(L_param*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_param, int(L_param, c_size_t)*8_c_size_t, p_param)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_d1(b*L_d1+1:(b+1)*L_d1) = real(fac(b,3), c_double)*i_d1
        h_d2(b*L_d2+1:(b+1)*L_d2) = real(fac(b,3), c_double)*i_d2
        h_x1(b*L_x1+1:(b+1)*L_x1) = real(fac(b,4), c_double)*i_x1
        h_y1(b*L_y1+1:(b+1)*L_y1) = real(fac(b,4), c_double)*i_y1
        h_param(b*L_param+1:(b+1)*L_param) = i_param
      end do
      call hipCheck(hipMemcpy(d_d1, c_loc(h_d1(1)), int(L_d1*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_d2, c_loc(h_d2(1)), int(L_d2*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x1, c_loc(h_x1(1)), int(L_x1*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y1, c_loc(h_y1(1)), int(L_y1*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_param, c_loc(h_param(1)), int(L_param*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_drotmg"
        nchk = 1
        call rocblasCheck(rocblas_drotmg(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (2)
        rname = "rocblas_drotmg_64"
        nchk = 1
        call rocblasCheck(rocblas_drotmg_64(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (3)
        rname = "rocblas_drotmg_batched"
        nchk = NB
        call rocblasCheck(rocblas_drotmg_batched(handle, p_d1, p_d2, p_x1, p_y1, p_param, 3_c_int))
      case (4)
        rname = "rocblas_drotmg_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_drotmg_batched_64(handle, p_d1, p_d2, p_x1, p_y1, p_param, 3_c_int64_t))
      case (5)
        rname = "rocblas_drotmg_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_drotmg_strided_batched(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, d_x1, &
            1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_drotmg_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_drotmg_strided_batched_64(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, d_x1, &
            1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_d1(1)), d_d1, int(L_d1*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_d2(1)), d_d2, int(L_d2*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_x1(1)), d_x1, int(L_x1*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_param(1)), d_param, int(L_param*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_d1
          if (abs(h_d1(b*L_d1+i) - (real(fac(b,3), c_double)*e_d1(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,3), c_double)*e_d1(i))))) then
            write(*,*) "FAILED! ", trim(rname), " d1: batch ", b, " index ", i, &
                       " got ", h_d1(b*L_d1+i), " expected ", (real(fac(b,3), c_double)*e_d1(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_d2
          if (abs(h_d2(b*L_d2+i) - (real(fac(b,3), c_double)*e_d2(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,3), c_double)*e_d2(i))))) then
            write(*,*) "FAILED! ", trim(rname), " d2: batch ", b, " index ", i, &
                       " got ", h_d2(b*L_d2+i), " expected ", (real(fac(b,3), c_double)*e_d2(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_x1
          if (abs(h_x1(b*L_x1+i) - (real(fac(b,4), c_double)*e_x1(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,4), c_double)*e_x1(i))))) then
            write(*,*) "FAILED! ", trim(rname), " x1: batch ", b, " index ", i, &
                       " got ", h_x1(b*L_x1+i), " expected ", (real(fac(b,4), c_double)*e_x1(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_param
          if (m_param(i) .and. abs(h_param(b*L_param+i) - e_param(i)) > &
              1.0e-10_c_double*max(1.0_c_double, abs(e_param(i)))) then
            write(*,*) "FAILED! ", trim(rname), " param: batch ", b, " index ", i, &
                       " got ", h_param(b*L_param+i), " expected ", e_param(i)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_d1))
    call hipCheck(hipFree(p_d1))
    call hipCheck(hipFree(d_d2))
    call hipCheck(hipFree(p_d2))
    call hipCheck(hipFree(d_x1))
    call hipCheck(hipFree(p_x1))
    call hipCheck(hipFree(d_y1))
    call hipCheck(hipFree(p_y1))
    call hipCheck(hipFree(d_param))
    call hipCheck(hipFree(p_param))
    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))
  end subroutine run_drotmg

  subroutine run_srotmg()
    integer, parameter :: L_d1 = 1
    integer, parameter :: L_d2 = 1
    integer, parameter :: L_x1 = 1
    integer, parameter :: L_y1 = 1
    integer, parameter :: L_param = 5
    real(c_float), parameter :: i_d1(1) = [ 1.0_c_float ]
    real(c_float), parameter :: e_d1(1) = [ 0.80000000000000004_c_float ]
    real(c_float), parameter :: i_d2(1) = [ 1.0_c_float ]
    real(c_float), parameter :: e_d2(1) = [ 0.80000000000000004_c_float ]
    real(c_float), parameter :: i_x1(1) = [ 2.0_c_float ]
    real(c_float), parameter :: e_x1(1) = [ 2.5_c_float ]
    real(c_float), parameter :: i_y1(1) = [ 1.0_c_float ]
    real(c_float), parameter :: i_param(5) = [ 9.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float ]
    real(c_float), parameter :: e_param(5) = [ 0.0_c_float, 0.0_c_float, -0.5_c_float, 0.5_c_float, 0.0_c_float ]
    logical, parameter :: m_param(5) = [ .true., .false., .true., .true., .false. ]
    real(c_float), target :: h_d1(L_d1*NB)
    real(c_float), target :: h_d2(L_d2*NB)
    real(c_float), target :: h_x1(L_x1*NB)
    real(c_float), target :: h_y1(L_y1*NB)
    real(c_float), target :: h_param(L_param*NB)
    type(c_ptr) :: d_d1, p_d1, d_d2, p_d2, d_x1, p_x1, d_y1, p_y1, d_param, p_param
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))
    call hipCheck(hipMalloc(d_d1, int(L_d1*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_d1, int(L_d1, c_size_t)*4_c_size_t, p_d1)
    call hipCheck(hipMalloc(d_d2, int(L_d2*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_d2, int(L_d2, c_size_t)*4_c_size_t, p_d2)
    call hipCheck(hipMalloc(d_x1, int(L_x1*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_x1, int(L_x1, c_size_t)*4_c_size_t, p_x1)
    call hipCheck(hipMalloc(d_y1, int(L_y1*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_y1, int(L_y1, c_size_t)*4_c_size_t, p_y1)
    call hipCheck(hipMalloc(d_param, int(L_param*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_param, int(L_param, c_size_t)*4_c_size_t, p_param)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_d1(b*L_d1+1:(b+1)*L_d1) = real(fac(b,3), c_float)*i_d1
        h_d2(b*L_d2+1:(b+1)*L_d2) = real(fac(b,3), c_float)*i_d2
        h_x1(b*L_x1+1:(b+1)*L_x1) = real(fac(b,4), c_float)*i_x1
        h_y1(b*L_y1+1:(b+1)*L_y1) = real(fac(b,4), c_float)*i_y1
        h_param(b*L_param+1:(b+1)*L_param) = i_param
      end do
      call hipCheck(hipMemcpy(d_d1, c_loc(h_d1(1)), int(L_d1*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_d2, c_loc(h_d2(1)), int(L_d2*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x1, c_loc(h_x1(1)), int(L_x1*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y1, c_loc(h_y1(1)), int(L_y1*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_param, c_loc(h_param(1)), int(L_param*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_srotmg"
        nchk = 1
        call rocblasCheck(rocblas_srotmg(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (2)
        rname = "rocblas_srotmg_64"
        nchk = 1
        call rocblasCheck(rocblas_srotmg_64(handle, d_d1, d_d2, d_x1, d_y1, d_param))
      case (3)
        rname = "rocblas_srotmg_batched"
        nchk = NB
        call rocblasCheck(rocblas_srotmg_batched(handle, p_d1, p_d2, p_x1, p_y1, p_param, 3_c_int))
      case (4)
        rname = "rocblas_srotmg_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_srotmg_batched_64(handle, p_d1, p_d2, p_x1, p_y1, p_param, 3_c_int64_t))
      case (5)
        rname = "rocblas_srotmg_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_srotmg_strided_batched(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, d_x1, &
            1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_srotmg_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_srotmg_strided_batched_64(handle, d_d1, 1_c_int64_t, d_d2, 1_c_int64_t, d_x1, &
            1_c_int64_t, d_y1, 1_c_int64_t, d_param, 5_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_d1(1)), d_d1, int(L_d1*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_d2(1)), d_d2, int(L_d2*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_x1(1)), d_x1, int(L_x1*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_param(1)), d_param, int(L_param*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_d1
          if (abs(h_d1(b*L_d1+i) - (real(fac(b,3), c_float)*e_d1(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,3), c_float)*e_d1(i))))) then
            write(*,*) "FAILED! ", trim(rname), " d1: batch ", b, " index ", i, &
                       " got ", h_d1(b*L_d1+i), " expected ", (real(fac(b,3), c_float)*e_d1(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_d2
          if (abs(h_d2(b*L_d2+i) - (real(fac(b,3), c_float)*e_d2(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,3), c_float)*e_d2(i))))) then
            write(*,*) "FAILED! ", trim(rname), " d2: batch ", b, " index ", i, &
                       " got ", h_d2(b*L_d2+i), " expected ", (real(fac(b,3), c_float)*e_d2(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_x1
          if (abs(h_x1(b*L_x1+i) - (real(fac(b,4), c_float)*e_x1(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,4), c_float)*e_x1(i))))) then
            write(*,*) "FAILED! ", trim(rname), " x1: batch ", b, " index ", i, &
                       " got ", h_x1(b*L_x1+i), " expected ", (real(fac(b,4), c_float)*e_x1(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_param
          if (m_param(i) .and. abs(h_param(b*L_param+i) - e_param(i)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_param(i)))) then
            write(*,*) "FAILED! ", trim(rname), " param: batch ", b, " index ", i, &
                       " got ", h_param(b*L_param+i), " expected ", e_param(i)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_d1))
    call hipCheck(hipFree(p_d1))
    call hipCheck(hipFree(d_d2))
    call hipCheck(hipFree(p_d2))
    call hipCheck(hipFree(d_x1))
    call hipCheck(hipFree(p_x1))
    call hipCheck(hipFree(d_y1))
    call hipCheck(hipFree(p_y1))
    call hipCheck(hipFree(d_param))
    call hipCheck(hipFree(p_param))
    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))
  end subroutine run_srotmg

end program rocblas_rotmg_variants
