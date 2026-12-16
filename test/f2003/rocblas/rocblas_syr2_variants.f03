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

! Checks the s/d/c/z syr2 routines, their _64, batched and strided batched forms:
! A := A + alpha*(x*y**T + y*x**T) (upper triangle); the strictly lower triangle must be left untouched.
program rocblas_syr2_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_syr2_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_csyr2()
  call run_dsyr2()
  call run_ssyr2()
  call run_zsyr2()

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

  subroutine run_csyr2()
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer, parameter :: L_A = 16
    complex(c_float_complex), parameter :: i_x(4) = [ (1.0_c_float,1.0_c_float), (-1.0_c_float,-1.0_c_float), &
        (2.0_c_float,0.0_c_float), (1.0_c_float,2.0_c_float) ]
    complex(c_float_complex), parameter :: i_y(4) = [ (1.0_c_float,2.0_c_float), (-2.0_c_float,1.0_c_float), &
        (-3.0_c_float,-2.0_c_float), (1.0_c_float,2.0_c_float) ]
    complex(c_float_complex), parameter :: i_A(16) = [ (2.0_c_float,-2.0_c_float), (0.0_c_float,0.0_c_float), &
        (4.0_c_float,3.0_c_float), (-4.0_c_float,-2.0_c_float), (0.0_c_float,0.0_c_float), &
        (2.0_c_float,-2.0_c_float), (3.0_c_float,0.0_c_float), (-1.0_c_float,0.0_c_float), (4.0_c_float,3.0_c_float), &
        (3.0_c_float,0.0_c_float), (4.0_c_float,2.0_c_float), (-3.0_c_float,0.0_c_float), &
        (-4.0_c_float,-2.0_c_float), (-1.0_c_float,0.0_c_float), (-3.0_c_float,0.0_c_float), &
        (2.0_c_float,-2.0_c_float) ]
    complex(c_float_complex), parameter :: e_A(16) = [ (-6.0_c_float,2.0_c_float), (0.0_c_float,0.0_c_float), &
        (4.0_c_float,3.0_c_float), (-4.0_c_float,-2.0_c_float), (2.0_c_float,-6.0_c_float), &
        (6.0_c_float,6.0_c_float), (3.0_c_float,0.0_c_float), (-1.0_c_float,0.0_c_float), (6.0_c_float,3.0_c_float), &
        (-7.0_c_float,4.0_c_float), (0.0_c_float,-18.0_c_float), (-3.0_c_float,0.0_c_float), &
        (-15.0_c_float,1.0_c_float), (2.0_c_float,-9.0_c_float), (4.0_c_float,-1.0_c_float), &
        (-12.0_c_float,0.0_c_float) ]
    complex(c_float_complex), target :: h_x(L_x*NB)
    complex(c_float_complex), target :: h_y(L_y*NB)
    complex(c_float_complex), target :: h_A(L_A*NB)
    complex(c_float_complex), target :: alpha
    type(c_ptr) :: d_x, p_x, d_y, p_y, d_A, p_A
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = (1.0_c_float,1.0_c_float)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*8_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,1), c_float)*i_x
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,2), c_float)*i_y
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1)*fac(b,2), c_float)*i_A
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_csyr2"
        nchk = 1
        call rocblasCheck(rocblas_csyr2(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, 1_c_int, d_y, &
            1_c_int, d_A, 4_c_int))
      case (2)
        rname = "rocblas_csyr2_64"
        nchk = 1
        call rocblasCheck(rocblas_csyr2_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), d_x, 1_c_int64_t, &
            d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        rname = "rocblas_csyr2_batched"
        nchk = NB
        call rocblasCheck(rocblas_csyr2_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), p_x, 1_c_int, p_y, &
            1_c_int, p_A, 4_c_int, 3_c_int))
      case (4)
        rname = "rocblas_csyr2_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_csyr2_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), p_x, &
            1_c_int64_t, p_y, 1_c_int64_t, p_A, 4_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_csyr2_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_csyr2_strided_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, &
            1_c_int, 4_c_int64_t, d_y, 1_c_int, 4_c_int64_t, d_A, 4_c_int, 16_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_csyr2_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_csyr2_strided_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), &
            d_x, 1_c_int64_t, 4_c_int64_t, d_y, 1_c_int64_t, 4_c_int64_t, d_A, 4_c_int64_t, 16_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1)), d_A, int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_A
          if (abs(h_A(b*L_A+i) - (real(fac(b,1)*fac(b,2), c_float)*e_A(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,1)*fac(b,2), c_float)*e_A(i))))) then
            write(*,*) "FAILED! ", trim(rname), " A: batch ", b, " index ", i, &
                       " got ", h_A(b*L_A+i), " expected ", (real(fac(b,1)*fac(b,2), c_float)*e_A(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
  end subroutine run_csyr2

  subroutine run_dsyr2()
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer, parameter :: L_A = 16
    real(c_double), parameter :: i_x(4) = [ -2.0_c_double, 2.0_c_double, 1.0_c_double, -1.0_c_double ]
    real(c_double), parameter :: i_y(4) = [ 2.0_c_double, 1.0_c_double, -1.0_c_double, 1.0_c_double ]
    real(c_double), parameter :: i_A(16) = [ 4.0_c_double, 3.0_c_double, 3.0_c_double, -1.0_c_double, 3.0_c_double, &
        2.0_c_double, -1.0_c_double, -1.0_c_double, 3.0_c_double, -1.0_c_double, -4.0_c_double, 1.0_c_double, &
        -1.0_c_double, -1.0_c_double, 1.0_c_double, 2.0_c_double ]
    real(c_double), parameter :: e_A(16) = [ -12.0_c_double, 3.0_c_double, 3.0_c_double, -1.0_c_double, 7.0_c_double, &
        10.0_c_double, -1.0_c_double, -1.0_c_double, 11.0_c_double, -3.0_c_double, -8.0_c_double, 1.0_c_double, &
        -9.0_c_double, 1.0_c_double, 5.0_c_double, -2.0_c_double ]
    real(c_double), target :: h_x(L_x*NB)
    real(c_double), target :: h_y(L_y*NB)
    real(c_double), target :: h_A(L_A*NB)
    real(c_double), target :: alpha
    type(c_ptr) :: d_x, p_x, d_y, p_y, d_A, p_A
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = 2.0_c_double
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*8_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,1), c_double)*i_x
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,2), c_double)*i_y
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1)*fac(b,2), c_double)*i_A
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_dsyr2"
        nchk = 1
        call rocblasCheck(rocblas_dsyr2(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, 1_c_int, d_y, &
            1_c_int, d_A, 4_c_int))
      case (2)
        rname = "rocblas_dsyr2_64"
        nchk = 1
        call rocblasCheck(rocblas_dsyr2_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), d_x, 1_c_int64_t, &
            d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        rname = "rocblas_dsyr2_batched"
        nchk = NB
        call rocblasCheck(rocblas_dsyr2_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), p_x, 1_c_int, p_y, &
            1_c_int, p_A, 4_c_int, 3_c_int))
      case (4)
        rname = "rocblas_dsyr2_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_dsyr2_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), p_x, &
            1_c_int64_t, p_y, 1_c_int64_t, p_A, 4_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_dsyr2_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_dsyr2_strided_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, &
            1_c_int, 4_c_int64_t, d_y, 1_c_int, 4_c_int64_t, d_A, 4_c_int, 16_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_dsyr2_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_dsyr2_strided_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), &
            d_x, 1_c_int64_t, 4_c_int64_t, d_y, 1_c_int64_t, 4_c_int64_t, d_A, 4_c_int64_t, 16_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1)), d_A, int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_A
          if (abs(h_A(b*L_A+i) - (real(fac(b,1)*fac(b,2), c_double)*e_A(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,1)*fac(b,2), c_double)*e_A(i))))) then
            write(*,*) "FAILED! ", trim(rname), " A: batch ", b, " index ", i, &
                       " got ", h_A(b*L_A+i), " expected ", (real(fac(b,1)*fac(b,2), c_double)*e_A(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
  end subroutine run_dsyr2

  subroutine run_ssyr2()
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer, parameter :: L_A = 16
    real(c_float), parameter :: i_x(4) = [ -3.0_c_float, 1.0_c_float, -2.0_c_float, 1.0_c_float ]
    real(c_float), parameter :: i_y(4) = [ -3.0_c_float, 1.0_c_float, 1.0_c_float, 1.0_c_float ]
    real(c_float), parameter :: i_A(16) = [ -2.0_c_float, -1.0_c_float, 0.0_c_float, 2.0_c_float, -1.0_c_float, &
        -2.0_c_float, 2.0_c_float, 0.0_c_float, 0.0_c_float, 2.0_c_float, -4.0_c_float, -1.0_c_float, 2.0_c_float, &
        0.0_c_float, -1.0_c_float, 4.0_c_float ]
    real(c_float), parameter :: e_A(16) = [ 34.0_c_float, -1.0_c_float, 0.0_c_float, 2.0_c_float, -13.0_c_float, &
        2.0_c_float, 2.0_c_float, 0.0_c_float, 6.0_c_float, 0.0_c_float, -12.0_c_float, -1.0_c_float, -10.0_c_float, &
        4.0_c_float, -3.0_c_float, 8.0_c_float ]
    real(c_float), target :: h_x(L_x*NB)
    real(c_float), target :: h_y(L_y*NB)
    real(c_float), target :: h_A(L_A*NB)
    real(c_float), target :: alpha
    type(c_ptr) :: d_x, p_x, d_y, p_y, d_A, p_A
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*4_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*4_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*4_c_size_t, p_A)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,1), c_float)*i_x
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,2), c_float)*i_y
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1)*fac(b,2), c_float)*i_A
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_ssyr2"
        nchk = 1
        call rocblasCheck(rocblas_ssyr2(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, 1_c_int, d_y, &
            1_c_int, d_A, 4_c_int))
      case (2)
        rname = "rocblas_ssyr2_64"
        nchk = 1
        call rocblasCheck(rocblas_ssyr2_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), d_x, 1_c_int64_t, &
            d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        rname = "rocblas_ssyr2_batched"
        nchk = NB
        call rocblasCheck(rocblas_ssyr2_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), p_x, 1_c_int, p_y, &
            1_c_int, p_A, 4_c_int, 3_c_int))
      case (4)
        rname = "rocblas_ssyr2_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_ssyr2_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), p_x, &
            1_c_int64_t, p_y, 1_c_int64_t, p_A, 4_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_ssyr2_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_ssyr2_strided_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, &
            1_c_int, 4_c_int64_t, d_y, 1_c_int, 4_c_int64_t, d_A, 4_c_int, 16_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_ssyr2_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_ssyr2_strided_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), &
            d_x, 1_c_int64_t, 4_c_int64_t, d_y, 1_c_int64_t, 4_c_int64_t, d_A, 4_c_int64_t, 16_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1)), d_A, int(L_A*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_A
          if (abs(h_A(b*L_A+i) - (real(fac(b,1)*fac(b,2), c_float)*e_A(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,1)*fac(b,2), c_float)*e_A(i))))) then
            write(*,*) "FAILED! ", trim(rname), " A: batch ", b, " index ", i, &
                       " got ", h_A(b*L_A+i), " expected ", (real(fac(b,1)*fac(b,2), c_float)*e_A(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
  end subroutine run_ssyr2

  subroutine run_zsyr2()
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer, parameter :: L_A = 16
    complex(c_double_complex), parameter :: i_x(4) = [ (-1.0_c_double,1.0_c_double), (3.0_c_double,-2.0_c_double), &
        (1.0_c_double,-1.0_c_double), (3.0_c_double,2.0_c_double) ]
    complex(c_double_complex), parameter :: i_y(4) = [ (2.0_c_double,-2.0_c_double), (3.0_c_double,1.0_c_double), &
        (2.0_c_double,-1.0_c_double), (3.0_c_double,1.0_c_double) ]
    complex(c_double_complex), parameter :: i_A(16) = [ (4.0_c_double,0.0_c_double), (2.0_c_double,-3.0_c_double), &
        (4.0_c_double,0.0_c_double), (3.0_c_double,1.0_c_double), (2.0_c_double,-3.0_c_double), &
        (2.0_c_double,-2.0_c_double), (-2.0_c_double,0.0_c_double), (3.0_c_double,-1.0_c_double), &
        (4.0_c_double,0.0_c_double), (-2.0_c_double,0.0_c_double), (2.0_c_double,4.0_c_double), &
        (-1.0_c_double,-2.0_c_double), (3.0_c_double,1.0_c_double), (3.0_c_double,-1.0_c_double), &
        (-1.0_c_double,-2.0_c_double), (2.0_c_double,-4.0_c_double) ]
    complex(c_double_complex), parameter :: e_A(16) = [ (-4.0_c_double,8.0_c_double), (2.0_c_double,-3.0_c_double), &
        (4.0_c_double,0.0_c_double), (3.0_c_double,1.0_c_double), (8.0_c_double,-13.0_c_double), &
        (30.0_c_double,14.0_c_double), (-2.0_c_double,0.0_c_double), (3.0_c_double,-1.0_c_double), &
        (4.0_c_double,-2.0_c_double), (15.0_c_double,-1.0_c_double), (10.0_c_double,0.0_c_double), &
        (-1.0_c_double,-2.0_c_double), (9.0_c_double,7.0_c_double), (15.0_c_double,23.0_c_double), &
        (12.0_c_double,9.0_c_double), (-2.0_c_double,28.0_c_double) ]
    complex(c_double_complex), target :: h_x(L_x*NB)
    complex(c_double_complex), target :: h_y(L_y*NB)
    complex(c_double_complex), target :: h_A(L_A*NB)
    complex(c_double_complex), target :: alpha
    type(c_ptr) :: d_x, p_x, d_y, p_y, d_A, p_A
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = (1.0_c_double,1.0_c_double)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*16_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*16_c_size_t, p_y)
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*16_c_size_t, p_A)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,1), c_double)*i_x
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,2), c_double)*i_y
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1)*fac(b,2), c_double)*i_A
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_zsyr2"
        nchk = 1
        call rocblasCheck(rocblas_zsyr2(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, 1_c_int, d_y, &
            1_c_int, d_A, 4_c_int))
      case (2)
        rname = "rocblas_zsyr2_64"
        nchk = 1
        call rocblasCheck(rocblas_zsyr2_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), d_x, 1_c_int64_t, &
            d_y, 1_c_int64_t, d_A, 4_c_int64_t))
      case (3)
        rname = "rocblas_zsyr2_batched"
        nchk = NB
        call rocblasCheck(rocblas_zsyr2_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), p_x, 1_c_int, p_y, &
            1_c_int, p_A, 4_c_int, 3_c_int))
      case (4)
        rname = "rocblas_zsyr2_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_zsyr2_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), p_x, &
            1_c_int64_t, p_y, 1_c_int64_t, p_A, 4_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_zsyr2_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_zsyr2_strided_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_x, &
            1_c_int, 4_c_int64_t, d_y, 1_c_int, 4_c_int64_t, d_A, 4_c_int, 16_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_zsyr2_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_zsyr2_strided_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), &
            d_x, 1_c_int64_t, 4_c_int64_t, d_y, 1_c_int64_t, 4_c_int64_t, d_A, 4_c_int64_t, 16_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_A(1)), d_A, int(L_A*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_A
          if (abs(h_A(b*L_A+i) - (real(fac(b,1)*fac(b,2), c_double)*e_A(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,1)*fac(b,2), c_double)*e_A(i))))) then
            write(*,*) "FAILED! ", trim(rname), " A: batch ", b, " index ", i, &
                       " got ", h_A(b*L_A+i), " expected ", (real(fac(b,1)*fac(b,2), c_double)*e_A(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
  end subroutine run_zsyr2

end program rocblas_syr2_variants
