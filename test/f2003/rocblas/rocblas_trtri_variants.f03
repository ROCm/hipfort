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

! Checks the s/d/c/z trtri routines and their batched and strided batched forms: the
! inverse of an upper triangular integer matrix with unit diagonal (stored, non-unit mode)
! is an integer matrix; its upper triangle is compared.
program rocblas_trtri_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_trtri_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_ctrtri()
  call run_dtrtri()
  call run_strtri()
  call run_ztrtri()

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

  subroutine run_ctrtri()
    integer, parameter :: L_A = 16
    integer, parameter :: L_invA = 16
    complex(c_float_complex), parameter :: i_A(16) = [ (1.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (-1.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (1.0_c_float,-1.0_c_float), (1.0_c_float,0.0_c_float), &
        (1.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (-1.0_c_float,2.0_c_float), (1.0_c_float,0.0_c_float), &
        (-2.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: i_invA(16) = [ (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float) ]
    complex(c_float_complex), parameter :: e_invA(16) = [ (1.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float), &
        (0.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (-2.0_c_float,1.0_c_float), (-1.0_c_float,0.0_c_float), &
        (1.0_c_float,0.0_c_float), (0.0_c_float,0.0_c_float), (-4.0_c_float,0.0_c_float), (-3.0_c_float,0.0_c_float), &
        (2.0_c_float,0.0_c_float), (1.0_c_float,0.0_c_float) ]
    logical, parameter :: m_invA(16) = [ .true., .false., .false., .false., .true., .true., .false., .false., .true., &
        .true., .true., .false., .true., .true., .true., .true. ]
    complex(c_float_complex), target :: h_A(L_A*NB)
    complex(c_float_complex), target :: h_invA(L_invA*NB)
    type(c_ptr) :: d_A, p_A, d_invA, p_invA
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_invA, int(L_invA*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_invA, int(L_invA, c_size_t)*8_c_size_t, p_invA)

    do v = 1, 3
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_float)*i_A
        h_invA(b*L_invA+1:(b+1)*L_invA) = i_invA
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_invA, c_loc(h_invA(1)), int(L_invA*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_ctrtri"
        nchk = 1
        call rocblasCheck(rocblas_ctrtri(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, d_A, &
            4_c_int, d_invA, 4_c_int))
      case (2)
        rname = "rocblas_ctrtri_batched"
        nchk = NB
        call rocblasCheck(rocblas_ctrtri_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, p_A, &
            4_c_int, p_invA, 4_c_int, 3_c_int))
      case (3)
        rname = "rocblas_ctrtri_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_ctrtri_strided_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, &
            4_c_int, d_A, 4_c_int, 16_c_int64_t, d_invA, 4_c_int, 16_c_int64_t, 3_c_int))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_invA(1)), d_invA, int(L_invA*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_invA
          if (m_invA(i) .and. abs(h_invA(b*L_invA+i) - (real(1/fac(b,1), c_float)*e_invA(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(1/fac(b,1), c_float)*e_invA(i))))) then
            write(*,*) "FAILED! ", trim(rname), " invA: batch ", b, " index ", i, &
                       " got ", h_invA(b*L_invA+i), " expected ", (real(1/fac(b,1), c_float)*e_invA(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_invA))
    call hipCheck(hipFree(p_invA))
  end subroutine run_ctrtri

  subroutine run_dtrtri()
    integer, parameter :: L_A = 16
    integer, parameter :: L_invA = 16
    real(c_double), parameter :: i_A(16) = [ 1.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, &
        1.0_c_double, 0.0_c_double, 0.0_c_double, -1.0_c_double, -2.0_c_double, 1.0_c_double, 0.0_c_double, &
        1.0_c_double, 2.0_c_double, 1.0_c_double, 1.0_c_double ]
    real(c_double), parameter :: i_invA(16) = [ 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, &
        0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, &
        0.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double ]
    real(c_double), parameter :: e_invA(16) = [ 1.0_c_double, 0.0_c_double, 0.0_c_double, 0.0_c_double, &
        -1.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, -1.0_c_double, 2.0_c_double, 1.0_c_double, &
        0.0_c_double, 2.0_c_double, -4.0_c_double, -1.0_c_double, 1.0_c_double ]
    logical, parameter :: m_invA(16) = [ .true., .false., .false., .false., .true., .true., .false., .false., .true., &
        .true., .true., .false., .true., .true., .true., .true. ]
    real(c_double), target :: h_A(L_A*NB)
    real(c_double), target :: h_invA(L_invA*NB)
    type(c_ptr) :: d_A, p_A, d_invA, p_invA
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_invA, int(L_invA*NB, c_size_t)*8_c_size_t))
    call make_ptr_array(d_invA, int(L_invA, c_size_t)*8_c_size_t, p_invA)

    do v = 1, 3
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_double)*i_A
        h_invA(b*L_invA+1:(b+1)*L_invA) = i_invA
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_invA, c_loc(h_invA(1)), int(L_invA*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_dtrtri"
        nchk = 1
        call rocblasCheck(rocblas_dtrtri(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, d_A, &
            4_c_int, d_invA, 4_c_int))
      case (2)
        rname = "rocblas_dtrtri_batched"
        nchk = NB
        call rocblasCheck(rocblas_dtrtri_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, p_A, &
            4_c_int, p_invA, 4_c_int, 3_c_int))
      case (3)
        rname = "rocblas_dtrtri_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_dtrtri_strided_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, &
            4_c_int, d_A, 4_c_int, 16_c_int64_t, d_invA, 4_c_int, 16_c_int64_t, 3_c_int))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_invA(1)), d_invA, int(L_invA*NB, c_size_t)*8_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_invA
          if (m_invA(i) .and. abs(h_invA(b*L_invA+i) - (real(1/fac(b,1), c_double)*e_invA(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(1/fac(b,1), c_double)*e_invA(i))))) then
            write(*,*) "FAILED! ", trim(rname), " invA: batch ", b, " index ", i, &
                       " got ", h_invA(b*L_invA+i), " expected ", (real(1/fac(b,1), c_double)*e_invA(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_invA))
    call hipCheck(hipFree(p_invA))
  end subroutine run_dtrtri

  subroutine run_strtri()
    integer, parameter :: L_A = 16
    integer, parameter :: L_invA = 16
    real(c_float), parameter :: i_A(16) = [ 1.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 1.0_c_float, &
        1.0_c_float, 0.0_c_float, 0.0_c_float, -1.0_c_float, 1.0_c_float, 1.0_c_float, 0.0_c_float, 1.0_c_float, &
        1.0_c_float, 2.0_c_float, 1.0_c_float ]
    real(c_float), parameter :: i_invA(16) = [ 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, &
        0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, &
        0.0_c_float, 0.0_c_float, 0.0_c_float ]
    real(c_float), parameter :: e_invA(16) = [ 1.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, -1.0_c_float, &
        1.0_c_float, 0.0_c_float, 0.0_c_float, 2.0_c_float, -1.0_c_float, 1.0_c_float, 0.0_c_float, -4.0_c_float, &
        1.0_c_float, -2.0_c_float, 1.0_c_float ]
    logical, parameter :: m_invA(16) = [ .true., .false., .false., .false., .true., .true., .false., .false., .true., &
        .true., .true., .false., .true., .true., .true., .true. ]
    real(c_float), target :: h_A(L_A*NB)
    real(c_float), target :: h_invA(L_invA*NB)
    type(c_ptr) :: d_A, p_A, d_invA, p_invA
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_invA, int(L_invA*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_invA, int(L_invA, c_size_t)*4_c_size_t, p_invA)

    do v = 1, 3
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_float)*i_A
        h_invA(b*L_invA+1:(b+1)*L_invA) = i_invA
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_invA, c_loc(h_invA(1)), int(L_invA*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_strtri"
        nchk = 1
        call rocblasCheck(rocblas_strtri(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, d_A, &
            4_c_int, d_invA, 4_c_int))
      case (2)
        rname = "rocblas_strtri_batched"
        nchk = NB
        call rocblasCheck(rocblas_strtri_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, p_A, &
            4_c_int, p_invA, 4_c_int, 3_c_int))
      case (3)
        rname = "rocblas_strtri_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_strtri_strided_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, &
            4_c_int, d_A, 4_c_int, 16_c_int64_t, d_invA, 4_c_int, 16_c_int64_t, 3_c_int))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_invA(1)), d_invA, int(L_invA*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_invA
          if (m_invA(i) .and. abs(h_invA(b*L_invA+i) - (real(1/fac(b,1), c_float)*e_invA(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(1/fac(b,1), c_float)*e_invA(i))))) then
            write(*,*) "FAILED! ", trim(rname), " invA: batch ", b, " index ", i, &
                       " got ", h_invA(b*L_invA+i), " expected ", (real(1/fac(b,1), c_float)*e_invA(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_invA))
    call hipCheck(hipFree(p_invA))
  end subroutine run_strtri

  subroutine run_ztrtri()
    integer, parameter :: L_A = 16
    integer, parameter :: L_invA = 16
    complex(c_double_complex), parameter :: i_A(16) = [ (1.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (1.0_c_double,2.0_c_double), &
        (1.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (2.0_c_double,-1.0_c_double), (-1.0_c_double,1.0_c_double), (1.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (-2.0_c_double,-1.0_c_double), (2.0_c_double,0.0_c_double), &
        (-1.0_c_double,2.0_c_double), (1.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: i_invA(16) = [ (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double) ]
    complex(c_double_complex), parameter :: e_invA(16) = [ (1.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (-1.0_c_double,-2.0_c_double), &
        (1.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), (0.0_c_double,0.0_c_double), &
        (-5.0_c_double,0.0_c_double), (1.0_c_double,-1.0_c_double), (1.0_c_double,0.0_c_double), &
        (0.0_c_double,0.0_c_double), (-1.0_c_double,15.0_c_double), (-3.0_c_double,-3.0_c_double), &
        (1.0_c_double,-2.0_c_double), (1.0_c_double,0.0_c_double) ]
    logical, parameter :: m_invA(16) = [ .true., .false., .false., .false., .true., .true., .false., .false., .true., &
        .true., .true., .false., .true., .true., .true., .true. ]
    complex(c_double_complex), target :: h_A(L_A*NB)
    complex(c_double_complex), target :: h_invA(L_invA*NB)
    type(c_ptr) :: d_A, p_A, d_invA, p_invA
    integer :: v, b, i, nchk
    character(len=64) :: rname

    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_invA, int(L_invA*NB, c_size_t)*16_c_size_t))
    call make_ptr_array(d_invA, int(L_invA, c_size_t)*16_c_size_t, p_invA)

    do v = 1, 3
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_double)*i_A
        h_invA(b*L_invA+1:(b+1)*L_invA) = i_invA
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_invA, c_loc(h_invA(1)), int(L_invA*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_ztrtri"
        nchk = 1
        call rocblasCheck(rocblas_ztrtri(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, d_A, &
            4_c_int, d_invA, 4_c_int))
      case (2)
        rname = "rocblas_ztrtri_batched"
        nchk = NB
        call rocblasCheck(rocblas_ztrtri_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, 4_c_int, p_A, &
            4_c_int, p_invA, 4_c_int, 3_c_int))
      case (3)
        rname = "rocblas_ztrtri_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_ztrtri_strided_batched(handle, rocblas_fill_upper, rocblas_diagonal_non_unit, &
            4_c_int, d_A, 4_c_int, 16_c_int64_t, d_invA, 4_c_int, 16_c_int64_t, 3_c_int))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_invA(1)), d_invA, int(L_invA*NB, c_size_t)*16_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_invA
          if (m_invA(i) .and. abs(h_invA(b*L_invA+i) - (real(1/fac(b,1), c_double)*e_invA(i))) > &
              1.0e-10_c_double*max(1.0_c_double, abs((real(1/fac(b,1), c_double)*e_invA(i))))) then
            write(*,*) "FAILED! ", trim(rname), " invA: batch ", b, " index ", i, &
                       " got ", h_invA(b*L_invA+i), " expected ", (real(1/fac(b,1), c_double)*e_invA(i))
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_invA))
    call hipCheck(hipFree(p_invA))
  end subroutine run_ztrtri

end program rocblas_trtri_variants
