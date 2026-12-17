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

! Checks the s/d spmv routines, their _64, batched and strided batched forms:
! y := alpha*A*x + beta*y with A symmetric in upper packed storage.
program rocblas_spmv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_spmv_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_dspmv()
  call run_sspmv()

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

  subroutine run_dspmv()
    integer, parameter :: L_AP = 10
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    real(c_double), parameter :: i_AP(10) = [ -4.0_c_double, 0.0_c_double, -4.0_c_double, 4.0_c_double, 0.0_c_double, &
        2.0_c_double, 2.0_c_double, -1.0_c_double, 3.0_c_double, 2.0_c_double ]
    real(c_double), parameter :: i_x(4) = [ -1.0_c_double, -1.0_c_double, 2.0_c_double, 1.0_c_double ]
    real(c_double), parameter :: i_y(4) = [ 1.0_c_double, 3.0_c_double, -2.0_c_double, 1.0_c_double ]
    real(c_double), parameter :: e_y(4) = [ 27.0_c_double, 3.0_c_double, 8.0_c_double, 13.0_c_double ]
    real(c_double), target :: h_AP(L_AP*NB)
    real(c_double), target :: h_x(L_x*NB)
    real(c_double), target :: h_y(L_y*NB)
    real(c_double), target :: alpha
    real(c_double), target :: beta
    type(c_ptr) :: d_AP, p_AP, d_x, p_x, d_y, p_y
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = 2.0_c_double
    beta = -1.0_c_double
    call hipCheck(hipMalloc(d_AP, int(L_AP*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_AP, int(L_AP, c_size_t)*8_c_size_t, p_AP)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*8_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*8_c_size_t, p_y)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_AP(b*L_AP+1:(b+1)*L_AP) = real(fac(b,1), c_double)*i_AP
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,2), c_double)*i_x
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,1)*fac(b,2), c_double)*i_y
      end do
      call hipCheck(hipMemcpy(d_AP, c_loc(h_AP(1)), int(L_AP*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_dspmv"
        nchk = 1
        call rocblasCheck(rocblas_dspmv(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_AP, d_x, 1_c_int, &
            c_loc(beta), d_y, 1_c_int))
      case (2)
        rname = "rocblas_dspmv_64"
        nchk = 1
        call rocblasCheck(rocblas_dspmv_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), d_AP, d_x, &
            1_c_int64_t, c_loc(beta), d_y, 1_c_int64_t))
      case (3)
        rname = "rocblas_dspmv_batched"
        nchk = NB
        call rocblasCheck(rocblas_dspmv_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), p_AP, p_x, &
            1_c_int, c_loc(beta), p_y, 1_c_int, 3_c_int))
      case (4)
        rname = "rocblas_dspmv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_dspmv_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), p_AP, p_x, &
            1_c_int64_t, c_loc(beta), p_y, 1_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_dspmv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_dspmv_strided_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_AP, &
            10_c_int64_t, d_x, 1_c_int, 4_c_int64_t, c_loc(beta), d_y, 1_c_int, 4_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_dspmv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_dspmv_strided_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), &
            d_AP, 10_c_int64_t, d_x, 1_c_int64_t, 4_c_int64_t, c_loc(beta), d_y, 1_c_int64_t, 4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1)), d_y, int(L_y*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_y
          if (abs(h_y(b*L_y+i) - (real(fac(b,1)*fac(b,2), c_double)*e_y(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,1)*fac(b,2), c_double)*e_y(i))))) then
            write(*,*) "FAILED! ", trim(rname), " y: batch ", b, " index ", i, &
                       " got ", h_y(b*L_y+i), " expected ", (real(fac(b,1)*fac(b,2), c_double)*e_y(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_AP))
    call hipCheck(hipFree(p_AP))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_dspmv

  subroutine run_sspmv()
    integer, parameter :: L_AP = 10
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    real(c_float), parameter :: i_AP(10) = [ 4.0_c_float, 3.0_c_float, -2.0_c_float, 2.0_c_float, 3.0_c_float, &
        2.0_c_float, -1.0_c_float, 0.0_c_float, 1.0_c_float, 4.0_c_float ]
    real(c_float), parameter :: i_x(4) = [ 1.0_c_float, 1.0_c_float, -2.0_c_float, 1.0_c_float ]
    real(c_float), parameter :: i_y(4) = [ -2.0_c_float, -3.0_c_float, -2.0_c_float, -3.0_c_float ]
    real(c_float), parameter :: e_y(4) = [ 6.0_c_float, -7.0_c_float, 6.0_c_float, 5.0_c_float ]
    real(c_float), target :: h_AP(L_AP*NB)
    real(c_float), target :: h_x(L_x*NB)
    real(c_float), target :: h_y(L_y*NB)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_AP, p_AP, d_x, p_x, d_y, p_y
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_AP, int(L_AP*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_AP, int(L_AP, c_size_t)*4_c_size_t, p_AP)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*4_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*4_c_size_t, p_y)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_AP(b*L_AP+1:(b+1)*L_AP) = real(fac(b,1), c_float)*i_AP
        h_x(b*L_x+1:(b+1)*L_x) = real(fac(b,2), c_float)*i_x
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,1)*fac(b,2), c_float)*i_y
      end do
      call hipCheck(hipMemcpy(d_AP, c_loc(h_AP(1)), int(L_AP*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_sspmv"
        nchk = 1
        call rocblasCheck(rocblas_sspmv(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_AP, d_x, 1_c_int, &
            c_loc(beta), d_y, 1_c_int))
      case (2)
        rname = "rocblas_sspmv_64"
        nchk = 1
        call rocblasCheck(rocblas_sspmv_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), d_AP, d_x, &
            1_c_int64_t, c_loc(beta), d_y, 1_c_int64_t))
      case (3)
        rname = "rocblas_sspmv_batched"
        nchk = NB
        call rocblasCheck(rocblas_sspmv_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), p_AP, p_x, &
            1_c_int, c_loc(beta), p_y, 1_c_int, 3_c_int))
      case (4)
        rname = "rocblas_sspmv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_sspmv_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), p_AP, p_x, &
            1_c_int64_t, c_loc(beta), p_y, 1_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_sspmv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_sspmv_strided_batched(handle, rocblas_fill_upper, 4_c_int, c_loc(alpha), d_AP, &
            10_c_int64_t, d_x, 1_c_int, 4_c_int64_t, c_loc(beta), d_y, 1_c_int, 4_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_sspmv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_sspmv_strided_batched_64(handle, rocblas_fill_upper, 4_c_int64_t, c_loc(alpha), &
            d_AP, 10_c_int64_t, d_x, 1_c_int64_t, 4_c_int64_t, c_loc(beta), d_y, 1_c_int64_t, 4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1)), d_y, int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_y
          if (abs(h_y(b*L_y+i) - (real(fac(b,1)*fac(b,2), c_float)*e_y(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,1)*fac(b,2), c_float)*e_y(i))))) then
            write(*,*) "FAILED! ", trim(rname), " y: batch ", b, " index ", i, &
                       " got ", h_y(b*L_y+i), " expected ", (real(fac(b,1)*fac(b,2), c_float)*e_y(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_AP))
    call hipCheck(hipFree(p_AP))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_sspmv

end program rocblas_spmv_variants
