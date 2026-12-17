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

! Checks the s/d/c/z tbsv routines, their _64, batched and strided batched forms:
! solves A*x = b with A upper triangular banded (one superdiagonal, diagonal +-1), so the
! integer solution is recovered exactly.
program rocblas_tbsv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_tbsv_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_ctbsv()
  call run_dtbsv()
  call run_stbsv()
  call run_ztbsv()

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

  subroutine run_ctbsv()
    integer, parameter :: L_A = 8
    integer, parameter :: L_x = 4
    complex(c_float_complex), parameter :: i_A(8) = [ (0.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float), &
        (2.0_c_float,0.0_c_float), (-1.0_c_float,0.0_c_float), (2.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float), &
        (-1.0_c_float,-1.0_c_float), (-1.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: i_x(4) = [ (-1.0_c_float,3.0_c_float), (3.0_c_float,-1.0_c_float), &
        (1.0_c_float,-2.0_c_float), (-1.0_c_float,-1.0_c_float) ]
    complex(c_float_complex), parameter :: e_x(4) = [ (1.0_c_float,1.0_c_float), (-1.0_c_float,1.0_c_float), &
        (1.0_c_float,0.0_c_float), (1.0_c_float,1.0_c_float) ]
    complex(c_float_complex), target :: h_A(L_A*NB)
    complex(c_float_complex), target :: h_x(L_x*NB)
    type(c_ptr) :: d_A, p_A, d_x, p_x
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*8_c_size_t, p_x)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_float)*i_A
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,2), c_float)*i_x
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_ctbsv"
        nchk = 1
        call rocblasCheck(rocblas_ctbsv(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, d_x, 1_c_int))
      case (2)
        rname = "rocblas_ctbsv_64"
        nchk = 1
        call rocblasCheck(rocblas_ctbsv_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        rname = "rocblas_ctbsv_batched"
        nchk = NB
        call rocblasCheck(rocblas_ctbsv_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, p_A, 2_c_int, p_x, 1_c_int, 3_c_int))
      case (4)
        rname = "rocblas_ctbsv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_ctbsv_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, p_A, 2_c_int64_t, p_x, 1_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_ctbsv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_ctbsv_strided_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, 8_c_int64_t, d_x, 1_c_int, 4_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_ctbsv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_ctbsv_strided_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, 8_c_int64_t, d_x, 1_c_int64_t, &
            4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1)), d_x, int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_x
          if (abs(h_x(b*L_x+i) - (real(fac(b,2)/fac(b,1), c_float)*e_x(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,2)/fac(b,1), c_float)*e_x(i))))) then
            write(*,*) "FAILED! ", trim(rname), " x: batch ", b, " index ", i, &
                       " got ", h_x(b*L_x+i), " expected ", (real(fac(b,2)/fac(b,1), c_float)*e_x(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_ctbsv

  subroutine run_dtbsv()
    integer, parameter :: L_A = 8
    integer, parameter :: L_x = 4
    real(c_double), parameter :: i_A(8) = [ 0.0_c_double, 1.0_c_double, 2.0_c_double, -1.0_c_double, 1.0_c_double, &
        1.0_c_double, 1.0_c_double, -1.0_c_double ]
    real(c_double), parameter :: i_x(4) = [ 3.0_c_double, -5.0_c_double, -4.0_c_double, 1.0_c_double ]
    real(c_double), parameter :: e_x(4) = [ -1.0_c_double, 2.0_c_double, -3.0_c_double, -1.0_c_double ]
    real(c_double), target :: h_A(L_A*NB)
    real(c_double), target :: h_x(L_x*NB)
    type(c_ptr) :: d_A, p_A, d_x, p_x
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*8_c_size_t, p_x)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_double)*i_A
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,2), c_double)*i_x
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_dtbsv"
        nchk = 1
        call rocblasCheck(rocblas_dtbsv(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, d_x, 1_c_int))
      case (2)
        rname = "rocblas_dtbsv_64"
        nchk = 1
        call rocblasCheck(rocblas_dtbsv_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        rname = "rocblas_dtbsv_batched"
        nchk = NB
        call rocblasCheck(rocblas_dtbsv_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, p_A, 2_c_int, p_x, 1_c_int, 3_c_int))
      case (4)
        rname = "rocblas_dtbsv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_dtbsv_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, p_A, 2_c_int64_t, p_x, 1_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_dtbsv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_dtbsv_strided_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, 8_c_int64_t, d_x, 1_c_int, 4_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_dtbsv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_dtbsv_strided_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, 8_c_int64_t, d_x, 1_c_int64_t, &
            4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1)), d_x, int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_x
          if (abs(h_x(b*L_x+i) - (real(fac(b,2)/fac(b,1), c_double)*e_x(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,2)/fac(b,1), c_double)*e_x(i))))) then
            write(*,*) "FAILED! ", trim(rname), " x: batch ", b, " index ", i, &
                       " got ", h_x(b*L_x+i), " expected ", (real(fac(b,2)/fac(b,1), c_double)*e_x(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_dtbsv

  subroutine run_stbsv()
    integer, parameter :: L_A = 8
    integer, parameter :: L_x = 4
    real(c_float), parameter :: i_A(8) = [ 0.0_c_float, 1.0_c_float, 1.0_c_float, -1.0_c_float, -1.0_c_float, &
        1.0_c_float, 2.0_c_float, -1.0_c_float ]
    real(c_float), parameter :: i_x(4) = [ 4.0_c_float, -5.0_c_float, 8.0_c_float, -3.0_c_float ]
    real(c_float), parameter :: e_x(4) = [ 1.0_c_float, 3.0_c_float, 2.0_c_float, 3.0_c_float ]
    real(c_float), target :: h_A(L_A*NB)
    real(c_float), target :: h_x(L_x*NB)
    type(c_ptr) :: d_A, p_A, d_x, p_x
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*4_c_size_t, p_x)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_float)*i_A
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,2), c_float)*i_x
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_stbsv"
        nchk = 1
        call rocblasCheck(rocblas_stbsv(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, d_x, 1_c_int))
      case (2)
        rname = "rocblas_stbsv_64"
        nchk = 1
        call rocblasCheck(rocblas_stbsv_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        rname = "rocblas_stbsv_batched"
        nchk = NB
        call rocblasCheck(rocblas_stbsv_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, p_A, 2_c_int, p_x, 1_c_int, 3_c_int))
      case (4)
        rname = "rocblas_stbsv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_stbsv_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, p_A, 2_c_int64_t, p_x, 1_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_stbsv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_stbsv_strided_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, 8_c_int64_t, d_x, 1_c_int, 4_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_stbsv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_stbsv_strided_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, 8_c_int64_t, d_x, 1_c_int64_t, &
            4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1)), d_x, int(L_x*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_x
          if (abs(h_x(b*L_x+i) - (real(fac(b,2)/fac(b,1), c_float)*e_x(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,2)/fac(b,1), c_float)*e_x(i))))) then
            write(*,*) "FAILED! ", trim(rname), " x: batch ", b, " index ", i, &
                       " got ", h_x(b*L_x+i), " expected ", (real(fac(b,2)/fac(b,1), c_float)*e_x(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_stbsv

  subroutine run_ztbsv()
    integer, parameter :: L_A = 8
    integer, parameter :: L_x = 4
    complex(c_double_complex), parameter :: i_A(8) = [ (0.0_c_double,0.0_c_double), (1.0_c_double,0.0_c_double), &
        (1.0_c_double,-2.0_c_double), (-1.0_c_double,0.0_c_double), (-2.0_c_double,-2.0_c_double), &
        (1.0_c_double,0.0_c_double), (2.0_c_double,1.0_c_double), (-1.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: i_x(4) = [ (4.0_c_double,-5.0_c_double), (0.0_c_double,2.0_c_double), &
        (-3.0_c_double,-1.0_c_double), (1.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: e_x(4) = [ (2.0_c_double,-1.0_c_double), (2.0_c_double,0.0_c_double), &
        (-1.0_c_double,0.0_c_double), (-1.0_c_double,0.0_c_double) ]
    complex(c_double_complex), target :: h_A(L_A*NB)
    complex(c_double_complex), target :: h_x(L_x*NB)
    type(c_ptr) :: d_A, p_A, d_x, p_x
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*16_c_size_t, p_x)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_double)*i_A
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,2), c_double)*i_x
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_ztbsv"
        nchk = 1
        call rocblasCheck(rocblas_ztbsv(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, d_x, 1_c_int))
      case (2)
        rname = "rocblas_ztbsv_64"
        nchk = 1
        call rocblasCheck(rocblas_ztbsv_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        rname = "rocblas_ztbsv_batched"
        nchk = NB
        call rocblasCheck(rocblas_ztbsv_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, p_A, 2_c_int, p_x, 1_c_int, 3_c_int))
      case (4)
        rname = "rocblas_ztbsv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_ztbsv_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, p_A, 2_c_int64_t, p_x, 1_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_ztbsv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_ztbsv_strided_batched(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int, 1_c_int, d_A, 2_c_int, 8_c_int64_t, d_x, 1_c_int, 4_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_ztbsv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_ztbsv_strided_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            rocblas_diagonal_non_unit, 4_c_int64_t, 1_c_int64_t, d_A, 2_c_int64_t, 8_c_int64_t, d_x, 1_c_int64_t, &
            4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_x(1)), d_x, int(L_x*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_x
          if (abs(h_x(b*L_x+i) - (real(fac(b,2)/fac(b,1), c_double)*e_x(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,2)/fac(b,1), c_double)*e_x(i))))) then
            write(*,*) "FAILED! ", trim(rname), " x: batch ", b, " index ", i, &
                       " got ", h_x(b*L_x+i), " expected ", (real(fac(b,2)/fac(b,1), c_double)*e_x(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_ztbsv

end program rocblas_tbsv_variants
