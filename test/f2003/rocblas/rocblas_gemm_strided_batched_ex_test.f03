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

! Checks rocblas_gemm_strided_batched_ex and its _64 form (all f32_r):
! D := alpha*A*B + beta*C in every batch entry, C left as input.
program rocblas_gemm_strided_batched_ex_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_gemm_strided_batched_ex_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_gemm_ex()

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

  subroutine run_gemm_ex()
    integer, parameter :: L_A = 12
    integer, parameter :: L_B = 9
    integer, parameter :: L_C = 12
    integer, parameter :: L_D = 12
    real(c_float), parameter :: i_A(12) = [ 1.0_c_float, 2.0_c_float, 2.0_c_float, 1.0_c_float, 2.0_c_float, &
        -2.0_c_float, 2.0_c_float, 3.0_c_float, -2.0_c_float, 1.0_c_float, -2.0_c_float, 3.0_c_float ]
    real(c_float), parameter :: i_B(9) = [ -3.0_c_float, -1.0_c_float, -1.0_c_float, 2.0_c_float, 3.0_c_float, &
        -2.0_c_float, 2.0_c_float, -1.0_c_float, -1.0_c_float ]
    real(c_float), parameter :: i_C(12) = [ 1.0_c_float, 2.0_c_float, 3.0_c_float, 1.0_c_float, -1.0_c_float, &
        -2.0_c_float, 3.0_c_float, 1.0_c_float, -2.0_c_float, -2.0_c_float, 1.0_c_float, 1.0_c_float ]
    real(c_float), parameter :: i_D(12) = [ 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, &
        0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float, 0.0_c_float ]
    real(c_float), parameter :: e_D(12) = [ -7.0_c_float, -12.0_c_float, -15.0_c_float, -19.0_c_float, 25.0_c_float, &
        -6.0_c_float, 25.0_c_float, 9.0_c_float, 6.0_c_float, 12.0_c_float, 7.0_c_float, -9.0_c_float ]
    real(c_float), target :: h_A(L_A*NB)
    real(c_float), target :: h_B(L_B*NB)
    real(c_float), target :: h_C(L_C*NB)
    real(c_float), target :: h_D(L_D*NB)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_A, p_A, d_B, p_B, d_C, p_C, d_D, p_D
    integer :: v, b, i, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(L_B*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_B, int(L_B, c_size_t)*4_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(L_C*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_C, int(L_C, c_size_t)*4_c_size_t, p_C)
    call hipCheck(hipMalloc(d_D, int(L_D*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_D, int(L_D, c_size_t)*4_c_size_t, p_D)

    do v = 1, 2
      ! Reset every operand of every batch entry to its initial value times the factor of the entry
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = real(fac(b,1), c_float)*i_A
        h_B(b*L_B+1:(b+1)*L_B) = real(fac(b,2), c_float)*i_B
        h_C(b*L_C+1:(b+1)*L_C) = real(fac(b,1)*fac(b,2), c_float)*i_C
        h_D(b*L_D+1:(b+1)*L_D) = i_D
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1)), int(L_B*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1)), int(L_C*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_D, c_loc(h_D(1)), int(L_D*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_gemm_strided_batched_ex"
        nchk = NB
        call rocblasCheck(rocblas_gemm_strided_batched_ex(handle, rocblas_operation_none, rocblas_operation_none, &
            4_c_int, 3_c_int, 3_c_int, c_loc(alpha), d_A, rocblas_datatype_f32_r, 4_c_int, 12_c_int64_t, d_B, &
            rocblas_datatype_f32_r, 3_c_int, 9_c_int64_t, c_loc(beta), d_C, rocblas_datatype_f32_r, 4_c_int, &
            12_c_int64_t, d_D, rocblas_datatype_f32_r, 4_c_int, 12_c_int64_t, 3_c_int, rocblas_datatype_f32_r, &
            rocblas_gemm_algo_standard, 0_c_int32_t, 0_c_int32_t))
      case (2)
        rname = "rocblas_gemm_strided_batched_ex_64"
        nchk = NB
        call rocblasCheck(rocblas_gemm_strided_batched_ex_64(handle, rocblas_operation_none, rocblas_operation_none, &
            4_c_int64_t, 3_c_int64_t, 3_c_int64_t, c_loc(alpha), d_A, rocblas_datatype_f32_r, 4_c_int64_t, &
            12_c_int64_t, d_B, rocblas_datatype_f32_r, 3_c_int64_t, 9_c_int64_t, c_loc(beta), d_C, &
            rocblas_datatype_f32_r, 4_c_int64_t, 12_c_int64_t, d_D, rocblas_datatype_f32_r, 4_c_int64_t, &
            12_c_int64_t, 3_c_int64_t, rocblas_datatype_f32_r, rocblas_gemm_algo_standard, 0_c_int32_t, 0_c_int32_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_D(1)), d_D, int(L_D*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_D
          if (abs(h_D(b*L_D+i) - (real(fac(b,1)*fac(b,2), c_float)*e_D(i))) > &
              1.0e-4_c_float*max(1.0_c_float, abs((real(fac(b,1)*fac(b,2), c_float)*e_D(i))))) then
            write(*,*) "FAILED! ", trim(rname), " D: batch ", b, " index ", i, &
                       " got ", h_D(b*L_D+i), " expected ", (real(fac(b,1)*fac(b,2), c_float)*e_D(i))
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
    call hipCheck(hipFree(d_D))
    call hipCheck(hipFree(p_D))
  end subroutine run_gemm_ex

end program rocblas_gemm_strided_batched_ex_test
