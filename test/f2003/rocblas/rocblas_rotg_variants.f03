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

! Checks the s/d/c/z rotg routines, their _64, batched and strided batched forms in device
! pointer mode: for (a, b) = (3, 4), r = 5, c = 0.6, s = 0.8 and, for real types, z = 1/c.
program rocblas_rotg_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_rotg_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_crotg()
  call run_drotg()
  call run_srotg()
  call run_zrotg()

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

  subroutine run_crotg()
    integer, parameter :: L_a = 1
    integer, parameter :: L_b = 1
    integer, parameter :: L_c = 1
    integer, parameter :: L_s = 1
    complex(c_float_complex), parameter :: i_a(1) = [ (3.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: e_a(1) = [ (5.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: i_b(1) = [ (4.0_c_float,0.0_c_float) ]
    real(c_float), parameter :: i_c(1) = [ 0.0_c_float ]
    real(c_float), parameter :: e_c(1) = [ 0.59999999999999998_c_float ]
    complex(c_float_complex), parameter :: i_s(1) = [ (0.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: e_s(1) = [ (0.80000000000000004_c_float,0.0_c_float) ]
    complex(c_float_complex), target :: h_a(L_a*NB)
    complex(c_float_complex), target :: h_b(L_b*NB)
    real(c_float), target :: h_c(L_c*NB)
    complex(c_float_complex), target :: h_s(L_s*NB)
    type(c_ptr) :: d_a, p_a, d_b, p_b, d_c, p_c, d_s, p_s
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))
    call hipCheck(hipMalloc(d_a, int(L_a*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_a, int(L_a, c_size_t)*8_c_size_t, p_a)
    call hipCheck(hipMalloc(d_b, int(L_b*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_b, int(L_b, c_size_t)*8_c_size_t, p_b)
    call hipCheck(hipMalloc(d_c, int(L_c*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_c, int(L_c, c_size_t)*4_c_size_t, p_c)
    call hipCheck(hipMalloc(d_s, int(L_s*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_s, int(L_s, c_size_t)*8_c_size_t, p_s)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_a(b*L_a+1:(b+1)*L_a) = real(fac(b,3), c_float)*i_a
        h_b(b*L_b+1:(b+1)*L_b) = real(fac(b,3), c_float)*i_b
        h_c(b*L_c+1:(b+1)*L_c) = i_c
        h_s(b*L_s+1:(b+1)*L_s) = i_s
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1)), int(L_a*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_b, c_loc(h_b(1)), int(L_b*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_c, c_loc(h_c(1)), int(L_c*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_s, c_loc(h_s(1)), int(L_s*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_crotg"
        nchk = 1
        call rocblasCheck(rocblas_crotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        rname = "rocblas_crotg_64"
        nchk = 1
        call rocblasCheck(rocblas_crotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        rname = "rocblas_crotg_batched"
        nchk = NB
        call rocblasCheck(rocblas_crotg_batched(handle, p_a, p_b, p_c, p_s, 3_c_int))
      case (4)
        rname = "rocblas_crotg_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_crotg_batched_64(handle, p_a, p_b, p_c, p_s, 3_c_int64_t))
      case (5)
        rname = "rocblas_crotg_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_crotg_strided_batched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, 1_c_int64_t, &
            d_s, 1_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_crotg_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_crotg_strided_batched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
            1_c_int64_t, d_s, 1_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_a(1)), d_a, int(L_a*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_c(1)), d_c, int(L_c*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_s(1)), d_s, int(L_s*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_a
          if (abs(h_a(b*L_a+i) - (real(fac(b,3), c_float)*e_a(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,3), c_float)*e_a(i))))) then
            write(*,*) "FAILED! ", trim(rname), " a: batch ", b, " index ", i, &
                       " got ", h_a(b*L_a+i), " expected ", (real(fac(b,3), c_float)*e_a(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_c
          if (abs(h_c(b*L_c+i) - e_c(i)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_c(i)))) then
            write(*,*) "FAILED! ", trim(rname), " c: batch ", b, " index ", i, &
                       " got ", h_c(b*L_c+i), " expected ", e_c(i)
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_s
          if (abs(h_s(b*L_s+i) - e_s(i)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_s(i)))) then
            write(*,*) "FAILED! ", trim(rname), " s: batch ", b, " index ", i, &
                       " got ", h_s(b*L_s+i), " expected ", e_s(i)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(d_s))
    call hipCheck(hipFree(p_s))
    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))
  end subroutine run_crotg

  subroutine run_drotg()
    integer, parameter :: L_a = 1
    integer, parameter :: L_b = 1
    integer, parameter :: L_c = 1
    integer, parameter :: L_s = 1
    real(c_double), parameter :: i_a(1) = [ 3.0_c_double ]
    real(c_double), parameter :: e_a(1) = [ 5.0_c_double ]
    real(c_double), parameter :: i_b(1) = [ 4.0_c_double ]
    real(c_double), parameter :: e_b(1) = [ 1.6666666666666667_c_double ]
    real(c_double), parameter :: i_c(1) = [ 0.0_c_double ]
    real(c_double), parameter :: e_c(1) = [ 0.59999999999999998_c_double ]
    real(c_double), parameter :: i_s(1) = [ 0.0_c_double ]
    real(c_double), parameter :: e_s(1) = [ 0.80000000000000004_c_double ]
    real(c_double), target :: h_a(L_a*NB)
    real(c_double), target :: h_b(L_b*NB)
    real(c_double), target :: h_c(L_c*NB)
    real(c_double), target :: h_s(L_s*NB)
    type(c_ptr) :: d_a, p_a, d_b, p_b, d_c, p_c, d_s, p_s
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))
    call hipCheck(hipMalloc(d_a, int(L_a*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_a, int(L_a, c_size_t)*8_c_size_t, p_a)
    call hipCheck(hipMalloc(d_b, int(L_b*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_b, int(L_b, c_size_t)*8_c_size_t, p_b)
    call hipCheck(hipMalloc(d_c, int(L_c*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_c, int(L_c, c_size_t)*8_c_size_t, p_c)
    call hipCheck(hipMalloc(d_s, int(L_s*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_s, int(L_s, c_size_t)*8_c_size_t, p_s)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_a(b*L_a+1:(b+1)*L_a) = real(fac(b,3), c_double)*i_a
        h_b(b*L_b+1:(b+1)*L_b) = real(fac(b,3), c_double)*i_b
        h_c(b*L_c+1:(b+1)*L_c) = i_c
        h_s(b*L_s+1:(b+1)*L_s) = i_s
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1)), int(L_a*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_b, c_loc(h_b(1)), int(L_b*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_c, c_loc(h_c(1)), int(L_c*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_s, c_loc(h_s(1)), int(L_s*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_drotg"
        nchk = 1
        call rocblasCheck(rocblas_drotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        rname = "rocblas_drotg_64"
        nchk = 1
        call rocblasCheck(rocblas_drotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        rname = "rocblas_drotg_batched"
        nchk = NB
        call rocblasCheck(rocblas_drotg_batched(handle, p_a, p_b, p_c, p_s, 3_c_int))
      case (4)
        rname = "rocblas_drotg_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_drotg_batched_64(handle, p_a, p_b, p_c, p_s, 3_c_int64_t))
      case (5)
        rname = "rocblas_drotg_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_drotg_strided_batched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, 1_c_int64_t, &
            d_s, 1_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_drotg_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_drotg_strided_batched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
            1_c_int64_t, d_s, 1_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_a(1)), d_a, int(L_a*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_b(1)), d_b, int(L_b*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_c(1)), d_c, int(L_c*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_s(1)), d_s, int(L_s*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_a
          if (abs(h_a(b*L_a+i) - (real(fac(b,3), c_double)*e_a(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,3), c_double)*e_a(i))))) then
            write(*,*) "FAILED! ", trim(rname), " a: batch ", b, " index ", i, &
                       " got ", h_a(b*L_a+i), " expected ", (real(fac(b,3), c_double)*e_a(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_b
          if (abs(h_b(b*L_b+i) - e_b(i)) > &
              1.0e-10_c_double*max(1.0_c_double, abs(e_b(i)))) then
            write(*,*) "FAILED! ", trim(rname), " b: batch ", b, " index ", i, &
                       " got ", h_b(b*L_b+i), " expected ", e_b(i)
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_c
          if (abs(h_c(b*L_c+i) - e_c(i)) > &
              1.0e-10_c_double*max(1.0_c_double, abs(e_c(i)))) then
            write(*,*) "FAILED! ", trim(rname), " c: batch ", b, " index ", i, &
                       " got ", h_c(b*L_c+i), " expected ", e_c(i)
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_s
          if (abs(h_s(b*L_s+i) - e_s(i)) > &
              1.0e-10_c_double*max(1.0_c_double, abs(e_s(i)))) then
            write(*,*) "FAILED! ", trim(rname), " s: batch ", b, " index ", i, &
                       " got ", h_s(b*L_s+i), " expected ", e_s(i)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(d_s))
    call hipCheck(hipFree(p_s))
    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))
  end subroutine run_drotg

  subroutine run_srotg()
    integer, parameter :: L_a = 1
    integer, parameter :: L_b = 1
    integer, parameter :: L_c = 1
    integer, parameter :: L_s = 1
    real(c_float), parameter :: i_a(1) = [ 3.0_c_float ]
    real(c_float), parameter :: e_a(1) = [ 5.0_c_float ]
    real(c_float), parameter :: i_b(1) = [ 4.0_c_float ]
    real(c_float), parameter :: e_b(1) = [ 1.6666666666666667_c_float ]
    real(c_float), parameter :: i_c(1) = [ 0.0_c_float ]
    real(c_float), parameter :: e_c(1) = [ 0.59999999999999998_c_float ]
    real(c_float), parameter :: i_s(1) = [ 0.0_c_float ]
    real(c_float), parameter :: e_s(1) = [ 0.80000000000000004_c_float ]
    real(c_float), target :: h_a(L_a*NB)
    real(c_float), target :: h_b(L_b*NB)
    real(c_float), target :: h_c(L_c*NB)
    real(c_float), target :: h_s(L_s*NB)
    type(c_ptr) :: d_a, p_a, d_b, p_b, d_c, p_c, d_s, p_s
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))
    call hipCheck(hipMalloc(d_a, int(L_a*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_a, int(L_a, c_size_t)*4_c_size_t, p_a)
    call hipCheck(hipMalloc(d_b, int(L_b*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_b, int(L_b, c_size_t)*4_c_size_t, p_b)
    call hipCheck(hipMalloc(d_c, int(L_c*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_c, int(L_c, c_size_t)*4_c_size_t, p_c)
    call hipCheck(hipMalloc(d_s, int(L_s*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_s, int(L_s, c_size_t)*4_c_size_t, p_s)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_a(b*L_a+1:(b+1)*L_a) = real(fac(b,3), c_float)*i_a
        h_b(b*L_b+1:(b+1)*L_b) = real(fac(b,3), c_float)*i_b
        h_c(b*L_c+1:(b+1)*L_c) = i_c
        h_s(b*L_s+1:(b+1)*L_s) = i_s
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1)), int(L_a*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_b, c_loc(h_b(1)), int(L_b*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_c, c_loc(h_c(1)), int(L_c*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_s, c_loc(h_s(1)), int(L_s*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_srotg"
        nchk = 1
        call rocblasCheck(rocblas_srotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        rname = "rocblas_srotg_64"
        nchk = 1
        call rocblasCheck(rocblas_srotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        rname = "rocblas_srotg_batched"
        nchk = NB
        call rocblasCheck(rocblas_srotg_batched(handle, p_a, p_b, p_c, p_s, 3_c_int))
      case (4)
        rname = "rocblas_srotg_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_srotg_batched_64(handle, p_a, p_b, p_c, p_s, 3_c_int64_t))
      case (5)
        rname = "rocblas_srotg_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_srotg_strided_batched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, 1_c_int64_t, &
            d_s, 1_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_srotg_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_srotg_strided_batched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
            1_c_int64_t, d_s, 1_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_a(1)), d_a, int(L_a*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_b(1)), d_b, int(L_b*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_c(1)), d_c, int(L_c*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_s(1)), d_s, int(L_s*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_a
          if (abs(h_a(b*L_a+i) - (real(fac(b,3), c_float)*e_a(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,3), c_float)*e_a(i))))) then
            write(*,*) "FAILED! ", trim(rname), " a: batch ", b, " index ", i, &
                       " got ", h_a(b*L_a+i), " expected ", (real(fac(b,3), c_float)*e_a(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_b
          if (abs(h_b(b*L_b+i) - e_b(i)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_b(i)))) then
            write(*,*) "FAILED! ", trim(rname), " b: batch ", b, " index ", i, &
                       " got ", h_b(b*L_b+i), " expected ", e_b(i)
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_c
          if (abs(h_c(b*L_c+i) - e_c(i)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_c(i)))) then
            write(*,*) "FAILED! ", trim(rname), " c: batch ", b, " index ", i, &
                       " got ", h_c(b*L_c+i), " expected ", e_c(i)
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_s
          if (abs(h_s(b*L_s+i) - e_s(i)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_s(i)))) then
            write(*,*) "FAILED! ", trim(rname), " s: batch ", b, " index ", i, &
                       " got ", h_s(b*L_s+i), " expected ", e_s(i)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(d_s))
    call hipCheck(hipFree(p_s))
    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))
  end subroutine run_srotg

  subroutine run_zrotg()
    integer, parameter :: L_a = 1
    integer, parameter :: L_b = 1
    integer, parameter :: L_c = 1
    integer, parameter :: L_s = 1
    complex(c_double_complex), parameter :: i_a(1) = [ (3.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: e_a(1) = [ (5.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: i_b(1) = [ (4.0_c_double,0.0_c_double) ]
    real(c_double), parameter :: i_c(1) = [ 0.0_c_double ]
    real(c_double), parameter :: e_c(1) = [ 0.59999999999999998_c_double ]
    complex(c_double_complex), parameter :: i_s(1) = [ (0.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: e_s(1) = [ (0.80000000000000004_c_double,0.0_c_double) ]
    complex(c_double_complex), target :: h_a(L_a*NB)
    complex(c_double_complex), target :: h_b(L_b*NB)
    real(c_double), target :: h_c(L_c*NB)
    complex(c_double_complex), target :: h_s(L_s*NB)
    type(c_ptr) :: d_a, p_a, d_b, p_b, d_c, p_c, d_s, p_s
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device))
    call hipCheck(hipMalloc(d_a, int(L_a*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_a, int(L_a, c_size_t)*16_c_size_t, p_a)
    call hipCheck(hipMalloc(d_b, int(L_b*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_b, int(L_b, c_size_t)*16_c_size_t, p_b)
    call hipCheck(hipMalloc(d_c, int(L_c*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_c, int(L_c, c_size_t)*8_c_size_t, p_c)
    call hipCheck(hipMalloc(d_s, int(L_s*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_s, int(L_s, c_size_t)*16_c_size_t, p_s)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_a(b*L_a+1:(b+1)*L_a) = real(fac(b,3), c_double)*i_a
        h_b(b*L_b+1:(b+1)*L_b) = real(fac(b,3), c_double)*i_b
        h_c(b*L_c+1:(b+1)*L_c) = i_c
        h_s(b*L_s+1:(b+1)*L_s) = i_s
      end do
      call hipCheck(hipMemcpy(d_a, c_loc(h_a(1)), int(L_a*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_b, c_loc(h_b(1)), int(L_b*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_c, c_loc(h_c(1)), int(L_c*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_s, c_loc(h_s(1)), int(L_s*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_zrotg"
        nchk = 1
        call rocblasCheck(rocblas_zrotg(handle, d_a, d_b, d_c, d_s))
      case (2)
        rname = "rocblas_zrotg_64"
        nchk = 1
        call rocblasCheck(rocblas_zrotg_64(handle, d_a, d_b, d_c, d_s))
      case (3)
        rname = "rocblas_zrotg_batched"
        nchk = NB
        call rocblasCheck(rocblas_zrotg_batched(handle, p_a, p_b, p_c, p_s, 3_c_int))
      case (4)
        rname = "rocblas_zrotg_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_zrotg_batched_64(handle, p_a, p_b, p_c, p_s, 3_c_int64_t))
      case (5)
        rname = "rocblas_zrotg_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_zrotg_strided_batched(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, 1_c_int64_t, &
            d_s, 1_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_zrotg_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_zrotg_strided_batched_64(handle, d_a, 1_c_int64_t, d_b, 1_c_int64_t, d_c, &
            1_c_int64_t, d_s, 1_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_a(1)), d_a, int(L_a*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_c(1)), d_c, int(L_c*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      call hipCheck(hipMemcpy(c_loc(h_s(1)), d_s, int(L_s*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_a
          if (abs(h_a(b*L_a+i) - (real(fac(b,3), c_double)*e_a(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,3), c_double)*e_a(i))))) then
            write(*,*) "FAILED! ", trim(rname), " a: batch ", b, " index ", i, &
                       " got ", h_a(b*L_a+i), " expected ", (real(fac(b,3), c_double)*e_a(i))
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_c
          if (abs(h_c(b*L_c+i) - e_c(i)) > &
              1.0e-10_c_double*max(1.0_c_double, abs(e_c(i)))) then
            write(*,*) "FAILED! ", trim(rname), " c: batch ", b, " index ", i, &
                       " got ", h_c(b*L_c+i), " expected ", e_c(i)
            call exit(1)
          end if
        end do
      end do
      do b = 0, nchk-1
        do i = 1, L_s
          if (abs(h_s(b*L_s+i) - e_s(i)) > &
              1.0e-10_c_double*max(1.0_c_double, abs(e_s(i)))) then
            write(*,*) "FAILED! ", trim(rname), " s: batch ", b, " index ", i, &
                       " got ", h_s(b*L_s+i), " expected ", e_s(i)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(d_s))
    call hipCheck(hipFree(p_s))
    call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))
  end subroutine run_zrotg

end program rocblas_rotg_variants
