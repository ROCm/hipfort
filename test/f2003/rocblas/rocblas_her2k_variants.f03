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

! Checks the c/z her2k routines, their _64, batched and strided batched forms:
! the upper triangle of C := alpha*A*B**H + conj(alpha)*B*A**H + beta*C (beta real).
program rocblas_her2k_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_her2k_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_cher2k()
  call run_zher2k()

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

  subroutine run_cher2k()
    integer, parameter :: L_A = 12
    integer, parameter :: L_B = 12
    integer, parameter :: L_C = 16
    complex(c_float_complex), parameter :: i_A(12) = [ (3.0_c_float,2.0_c_float), (2.0_c_float,2.0_c_float), &
        (2.0_c_float,1.0_c_float), (2.0_c_float,0.0_c_float), (1.0_c_float,2.0_c_float), (-2.0_c_float,2.0_c_float), &
        (-2.0_c_float,-1.0_c_float), (-1.0_c_float,1.0_c_float), (-3.0_c_float,-2.0_c_float), &
        (2.0_c_float,-1.0_c_float), (1.0_c_float,2.0_c_float), (-1.0_c_float,2.0_c_float) ]
    complex(c_float_complex), parameter :: i_B(12) = [ (1.0_c_float,1.0_c_float), (1.0_c_float,-1.0_c_float), &
        (3.0_c_float,1.0_c_float), (-3.0_c_float,1.0_c_float), (-2.0_c_float,0.0_c_float), &
        (1.0_c_float,-2.0_c_float), (2.0_c_float,-2.0_c_float), (-2.0_c_float,-1.0_c_float), &
        (-1.0_c_float,-2.0_c_float), (1.0_c_float,2.0_c_float), (3.0_c_float,1.0_c_float), (1.0_c_float,-1.0_c_float) ]
    complex(c_float_complex), parameter :: i_C(16) = [ (2.0_c_float,0.0_c_float), (0.0_c_float,4.0_c_float), &
        (-3.0_c_float,3.0_c_float), (2.0_c_float,1.0_c_float), (0.0_c_float,-4.0_c_float), (2.0_c_float,0.0_c_float), &
        (2.0_c_float,0.0_c_float), (-3.0_c_float,2.0_c_float), (-3.0_c_float,-3.0_c_float), &
        (2.0_c_float,0.0_c_float), (-4.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float), (2.0_c_float,-1.0_c_float), &
        (-3.0_c_float,-2.0_c_float), (1.0_c_float,0.0_c_float), (2.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: e_C(16) = [ (36.0_c_float,0.0_c_float), (0.0_c_float,4.0_c_float), &
        (-3.0_c_float,3.0_c_float), (2.0_c_float,1.0_c_float), (-15.0_c_float,-1.0_c_float), &
        (-8.0_c_float,0.0_c_float), (2.0_c_float,0.0_c_float), (-3.0_c_float,2.0_c_float), &
        (-4.0_c_float,4.0_c_float), (12.0_c_float,0.0_c_float), (24.0_c_float,0.0_c_float), &
        (1.0_c_float,0.0_c_float), (12.0_c_float,-21.0_c_float), (14.0_c_float,-17.0_c_float), &
        (-4.0_c_float,-9.0_c_float), (-10.0_c_float,0.0_c_float) ]
    complex(c_float_complex), target :: h_A(L_A*NB)
    complex(c_float_complex), target :: h_B(L_B*NB)
    complex(c_float_complex), target :: h_C(L_C*NB)
    complex(c_float_complex), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_A, p_A, d_B, p_B, d_C, p_C
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = (1.0_c_float,1.0_c_float)
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(L_B*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_B, int(L_B, c_size_t)*8_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(L_C*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_C, int(L_C, c_size_t)*8_c_size_t, p_C)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_float)*i_A
        h_B(b*L_B+1:(b+1)*L_B) = real(fac(b,2), c_float)*i_B
        h_C(b*L_C+1:(b+1)*L_C) = real(fac(b,1)*fac(b,2), c_float)*i_C
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1)), int(L_B*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1)), int(L_C*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_cher2k"
        nchk = 1
        call rocblasCheck(rocblas_cher2k(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int, 3_c_int, &
            c_loc(alpha), d_A, 4_c_int, d_B, 4_c_int, c_loc(beta), d_C, 4_c_int))
      case (2)
        rname = "rocblas_cher2k_64"
        nchk = 1
        call rocblasCheck(rocblas_cher2k_64(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int64_t, &
            3_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, d_B, 4_c_int64_t, c_loc(beta), d_C, 4_c_int64_t))
      case (3)
        rname = "rocblas_cher2k_batched"
        nchk = NB
        call rocblasCheck(rocblas_cher2k_batched(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int, &
            3_c_int, c_loc(alpha), p_A, 4_c_int, p_B, 4_c_int, c_loc(beta), p_C, 4_c_int, 3_c_int))
      case (4)
        rname = "rocblas_cher2k_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_cher2k_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int64_t, &
            3_c_int64_t, c_loc(alpha), p_A, 4_c_int64_t, p_B, 4_c_int64_t, c_loc(beta), p_C, 4_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_cher2k_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_cher2k_strided_batched(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int, &
            3_c_int, c_loc(alpha), d_A, 4_c_int, 12_c_int64_t, d_B, 4_c_int, 12_c_int64_t, c_loc(beta), d_C, 4_c_int, &
            16_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_cher2k_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_cher2k_strided_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            4_c_int64_t, 3_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, 12_c_int64_t, d_B, 4_c_int64_t, 12_c_int64_t, &
            c_loc(beta), d_C, 4_c_int64_t, 16_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1)), d_C, int(L_C*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_C
          if (abs(h_C(b*L_C+i) - (real(fac(b,1)*fac(b,2), c_float)*e_C(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,1)*fac(b,2), c_float)*e_C(i))))) then
            write(*,*) "FAILED! ", trim(rname), " C: batch ", b, " index ", i, &
                       " got ", h_C(b*L_C+i), " expected ", (real(fac(b,1)*fac(b,2), c_float)*e_C(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_C))
    call hipCheck(hipFree(p_C))
  end subroutine run_cher2k

  subroutine run_zher2k()
    integer, parameter :: L_A = 12
    integer, parameter :: L_B = 12
    integer, parameter :: L_C = 16
    complex(c_double_complex), parameter :: i_A(12) = [ (1.0_c_double,-1.0_c_double), (2.0_c_double,-1.0_c_double), &
        (2.0_c_double,2.0_c_double), (-2.0_c_double,-2.0_c_double), (-2.0_c_double,-1.0_c_double), &
        (-3.0_c_double,-2.0_c_double), (1.0_c_double,2.0_c_double), (1.0_c_double,0.0_c_double), &
        (-3.0_c_double,-1.0_c_double), (-2.0_c_double,-2.0_c_double), (-1.0_c_double,-1.0_c_double), &
        (2.0_c_double,-1.0_c_double) ]
    complex(c_double_complex), parameter :: i_B(12) = [ (3.0_c_double,2.0_c_double), (-1.0_c_double,-2.0_c_double), &
        (-1.0_c_double,-1.0_c_double), (3.0_c_double,2.0_c_double), (1.0_c_double,-2.0_c_double), &
        (-3.0_c_double,-1.0_c_double), (-1.0_c_double,0.0_c_double), (2.0_c_double,0.0_c_double), &
        (-2.0_c_double,-2.0_c_double), (1.0_c_double,0.0_c_double), (2.0_c_double,2.0_c_double), &
        (-2.0_c_double,2.0_c_double) ]
    complex(c_double_complex), parameter :: i_C(16) = [ (2.0_c_double,0.0_c_double), (-1.0_c_double,-1.0_c_double), &
        (-1.0_c_double,1.0_c_double), (0.0_c_double,0.0_c_double), (-1.0_c_double,1.0_c_double), &
        (2.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (-2.0_c_double,2.0_c_double), &
        (-1.0_c_double,-1.0_c_double), (0.0_c_double,0.0_c_double), (2.0_c_double,0.0_c_double), &
        (4.0_c_double,4.0_c_double), (0.0_c_double,0.0_c_double), (-2.0_c_double,-2.0_c_double), &
        (4.0_c_double,-4.0_c_double), (2.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: e_C(16) = [ (44.0_c_double,0.0_c_double), (-1.0_c_double,-1.0_c_double), &
        (-1.0_c_double,1.0_c_double), (0.0_c_double,0.0_c_double), (31.0_c_double,9.0_c_double), &
        (4.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (-2.0_c_double,2.0_c_double), &
        (-7.0_c_double,-15.0_c_double), (-19.0_c_double,15.0_c_double), (-16.0_c_double,0.0_c_double), &
        (4.0_c_double,4.0_c_double), (-17.0_c_double,7.0_c_double), (10.0_c_double,-6.0_c_double), &
        (9.0_c_double,27.0_c_double), (-22.0_c_double,0.0_c_double) ]
    complex(c_double_complex), target :: h_A(L_A*NB)
    complex(c_double_complex), target :: h_B(L_B*NB)
    complex(c_double_complex), target :: h_C(L_C*NB)
    complex(c_double_complex), target :: alpha
    real(c_double), target :: beta
    type(c_ptr) :: d_A, p_A, d_B, p_B, d_C, p_C
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = (1.0_c_double,1.0_c_double)
    beta = -1.0_c_double
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(L_B*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_B, int(L_B, c_size_t)*16_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(L_C*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_C, int(L_C, c_size_t)*16_c_size_t, p_C)

    do v = 1, 6
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_double)*i_A
        h_B(b*L_B+1:(b+1)*L_B) = real(fac(b,2), c_double)*i_B
        h_C(b*L_C+1:(b+1)*L_C) = real(fac(b,1)*fac(b,2), c_double)*i_C
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1)), int(L_B*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1)), int(L_C*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_zher2k"
        nchk = 1
        call rocblasCheck(rocblas_zher2k(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int, 3_c_int, &
            c_loc(alpha), d_A, 4_c_int, d_B, 4_c_int, c_loc(beta), d_C, 4_c_int))
      case (2)
        rname = "rocblas_zher2k_64"
        nchk = 1
        call rocblasCheck(rocblas_zher2k_64(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int64_t, &
            3_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, d_B, 4_c_int64_t, c_loc(beta), d_C, 4_c_int64_t))
      case (3)
        rname = "rocblas_zher2k_batched"
        nchk = NB
        call rocblasCheck(rocblas_zher2k_batched(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int, &
            3_c_int, c_loc(alpha), p_A, 4_c_int, p_B, 4_c_int, c_loc(beta), p_C, 4_c_int, 3_c_int))
      case (4)
        rname = "rocblas_zher2k_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_zher2k_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int64_t, &
            3_c_int64_t, c_loc(alpha), p_A, 4_c_int64_t, p_B, 4_c_int64_t, c_loc(beta), p_C, 4_c_int64_t, 3_c_int64_t))
      case (5)
        rname = "rocblas_zher2k_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_zher2k_strided_batched(handle, rocblas_fill_upper, rocblas_operation_none, 4_c_int, &
            3_c_int, c_loc(alpha), d_A, 4_c_int, 12_c_int64_t, d_B, 4_c_int, 12_c_int64_t, c_loc(beta), d_C, 4_c_int, &
            16_c_int64_t, 3_c_int))
      case (6)
        rname = "rocblas_zher2k_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_zher2k_strided_batched_64(handle, rocblas_fill_upper, rocblas_operation_none, &
            4_c_int64_t, 3_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, 12_c_int64_t, d_B, 4_c_int64_t, 12_c_int64_t, &
            c_loc(beta), d_C, 4_c_int64_t, 16_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1)), d_C, int(L_C*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_C
          if (abs(h_C(b*L_C+i) - (real(fac(b,1)*fac(b,2), c_double)*e_C(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(fac(b,1)*fac(b,2), c_double)*e_C(i))))) then
            write(*,*) "FAILED! ", trim(rname), " C: batch ", b, " index ", i, &
                       " got ", h_C(b*L_C+i), " expected ", (real(fac(b,1)*fac(b,2), c_double)*e_C(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_C))
    call hipCheck(hipFree(p_C))
  end subroutine run_zher2k

end program rocblas_her2k_variants
