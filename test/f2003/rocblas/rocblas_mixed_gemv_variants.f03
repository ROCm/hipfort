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

! Checks the mixed precision gemv routines hshgemv, hssgemv (half input), tstgemv, tssgemv
! (bfloat16 input), batched and strided batched, 32 and 64-bit: y := alpha*A*x + beta*y
! with alpha = 2, beta = -1 and small integer data, exact in half and bfloat16. Every batch
! entry is scaled by its own power-of-two factors, and the expected y of each entry is
! computed on the host. The 16-bit values are handled as their bit patterns in
! integer(c_int16_t) arrays.
program rocblas_mixed_gemv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_mixed_gemv_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_hshgemv()
  call run_hssgemv()
  call run_tssgemv()
  call run_tstgemv()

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

  ! 16-bit bit pattern as integer(c_int16_t) (two's complement of the unsigned value)
  elemental function to_i16(bits) result(h)
    integer, intent(in) :: bits
    integer(c_int16_t) :: h
    if (bits > 32767) then
      h = int(bits - 65536, c_int16_t)
    else
      h = int(bits, c_int16_t)
    end if
  end function to_i16

  ! IEEE half precision bits of a real that half represents exactly
  elemental function r2h(r) result(h)
    real(c_float), intent(in) :: r
    integer(c_int16_t) :: h
    integer :: e, m, bits
    if (r == 0.0_c_float) then
      bits = 0
    else
      e = exponent(abs(r)) - 1
      m = nint((abs(r)/2.0_c_float**e - 1.0_c_float)*1024.0_c_float)
      bits = (e + 15)*1024 + m
      if (r < 0.0_c_float) bits = bits + 32768
    end if
    h = to_i16(bits)
  end function r2h

  ! Value of IEEE half precision bits
  elemental function h2r(h) result(r)
    integer(c_int16_t), intent(in) :: h
    real(c_float) :: r
    integer :: bits, e, m
    bits = iand(int(h), 65535)
    e = iand(ishft(bits, -10), 31)
    m = iand(bits, 1023)
    if (e == 0) then
      r = real(m, c_float)*2.0_c_float**(-24)
    else
      r = (1.0_c_float + real(m, c_float)/1024.0_c_float)*2.0_c_float**(e - 15)
    end if
    if (btest(bits, 15)) r = -r
  end function h2r

  ! bfloat16 bits of a real that bfloat16 represents exactly (the high half of the float)
  elemental function r2bf(r) result(h)
    real(c_float), intent(in) :: r
    integer(c_int16_t) :: h
    h = to_i16(int(ishft(transfer(r, 0_c_int32_t), -16)))
  end function r2bf

  ! Value of bfloat16 bits
  elemental function bf2r(h) result(r)
    integer(c_int16_t), intent(in) :: h
    real(c_float) :: r
    r = transfer(ishft(iand(int(h, c_int32_t), 65535_c_int32_t), 16), 0.0_c_float)
  end function bf2r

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

  subroutine run_hshgemv()
    integer, parameter :: L_A = 16
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer(c_int16_t), parameter :: i_A(16) = [ 16384_c_int16_t, 0_c_int16_t, 0_c_int16_t, 0_c_int16_t, &
        15360_c_int16_t, 16384_c_int16_t, 15360_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 15360_c_int16_t, &
        0_c_int16_t, 16384_c_int16_t, 15360_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 15360_c_int16_t ]
    integer(c_int16_t), parameter :: i_x(4) = [ 16384_c_int16_t, 15360_c_int16_t, 15360_c_int16_t, 16384_c_int16_t ]
    integer(c_int16_t), parameter :: i_y(4) = [ 16896_c_int16_t, 16384_c_int16_t, 16896_c_int16_t, 16384_c_int16_t ]
    integer(c_int16_t), target :: h_A(L_A*NB)
    integer(c_int16_t), target :: h_x(L_x*NB)
    integer(c_int16_t), target :: h_y(L_y*NB)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_A, p_A, d_x, p_x, d_y, p_y
    real(c_float) :: e_y(L_y, 0:NB-1)
    integer :: v, b, i, j, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*2_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*2_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*2_c_size_t, p_y)

    do v = 1, 4
      ! Reset every operand of every batch entry to its initial value times the factor of
      ! the entry, and compute the expected y of the entry on the host
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = r2h(real(fac(b,1), c_float)*h2r(i_A))
        h_x(b*L_x+1:(b+1)*L_x) = r2h(real(fac(b,2), c_float)*h2r(i_x))
        h_y(b*L_y+1:(b+1)*L_y) = r2h(real(fac(b,1)*fac(b,2), c_float)*h2r(i_y))
        do i = 1, L_y
          e_y(i,b) = beta*h2r(h_y(b*L_y+i))
          do j = 1, L_x
            e_y(i,b) = e_y(i,b) + alpha*h2r(h_A(b*L_A+(j-1)*L_y+i))*h2r(h_x(b*L_x+j))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_hshgemv_batched"
        nchk = NB
        call rocblasCheck(rocblas_hshgemv_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, c_loc(alpha), &
            p_A, 4_c_int, p_x, 1_c_int, c_loc(beta), p_y, 1_c_int, 3_c_int))
      case (2)
        rname = "rocblas_hshgemv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_hshgemv_batched_64(handle, rocblas_operation_none, 4_c_int64_t, 4_c_int64_t, &
            c_loc(alpha), p_A, 4_c_int64_t, p_x, 1_c_int64_t, c_loc(beta), p_y, 1_c_int64_t, 3_c_int64_t))
      case (3)
        rname = "rocblas_hshgemv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_hshgemv_strided_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, &
            c_loc(alpha), d_A, 4_c_int, 16_c_int64_t, d_x, 1_c_int, 4_c_int64_t, c_loc(beta), d_y, 1_c_int, &
            4_c_int64_t, 3_c_int))
      case (4)
        rname = "rocblas_hshgemv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_hshgemv_strided_batched_64(handle, rocblas_operation_none, 4_c_int64_t, &
            4_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, 16_c_int64_t, d_x, 1_c_int64_t, 4_c_int64_t, c_loc(beta), &
            d_y, 1_c_int64_t, 4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1)), d_y, int(L_y*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_y
          if (h2r(h_y(b*L_y+i)) /= e_y(i,b)) then
            write(*,*) "FAILED! ", trim(rname), " y: batch ", b, " index ", i, &
                       " got ", h2r(h_y(b*L_y+i)), " expected ", e_y(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_hshgemv

  subroutine run_hssgemv()
    integer, parameter :: L_A = 16
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer(c_int16_t), parameter :: i_A(16) = [ 0_c_int16_t, 15360_c_int16_t, 15360_c_int16_t, 16384_c_int16_t, &
        15360_c_int16_t, 0_c_int16_t, 0_c_int16_t, 15360_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 0_c_int16_t, &
        16384_c_int16_t, 0_c_int16_t, 15360_c_int16_t, 0_c_int16_t, 0_c_int16_t ]
    integer(c_int16_t), parameter :: i_x(4) = [ 16384_c_int16_t, 16384_c_int16_t, 16384_c_int16_t, 15360_c_int16_t ]
    real(c_float), parameter :: i_y(4) = [ 2.0_c_float, 1.0_c_float, 3.0_c_float, 2.0_c_float ]
    integer(c_int16_t), target :: h_A(L_A*NB)
    integer(c_int16_t), target :: h_x(L_x*NB)
    real(c_float), target :: h_y(L_y*NB)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_A, p_A, d_x, p_x, d_y, p_y
    real(c_float) :: e_y(L_y, 0:NB-1)
    integer :: v, b, i, j, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*2_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*2_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*4_c_size_t, p_y)

    do v = 1, 4
      ! Reset every operand of every batch entry to its initial value times the factor of
      ! the entry, and compute the expected y of the entry on the host
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = r2h(real(fac(b,1), c_float)*h2r(i_A))
        h_x(b*L_x+1:(b+1)*L_x) = r2h(real(fac(b,2), c_float)*h2r(i_x))
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,1)*fac(b,2), c_float)*i_y
        do i = 1, L_y
          e_y(i,b) = beta*h_y(b*L_y+i)
          do j = 1, L_x
            e_y(i,b) = e_y(i,b) + alpha*h2r(h_A(b*L_A+(j-1)*L_y+i))*h2r(h_x(b*L_x+j))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_hssgemv_batched"
        nchk = NB
        call rocblasCheck(rocblas_hssgemv_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, c_loc(alpha), &
            p_A, 4_c_int, p_x, 1_c_int, c_loc(beta), p_y, 1_c_int, 3_c_int))
      case (2)
        rname = "rocblas_hssgemv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_hssgemv_batched_64(handle, rocblas_operation_none, 4_c_int64_t, 4_c_int64_t, &
            c_loc(alpha), p_A, 4_c_int64_t, p_x, 1_c_int64_t, c_loc(beta), p_y, 1_c_int64_t, 3_c_int64_t))
      case (3)
        rname = "rocblas_hssgemv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_hssgemv_strided_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, &
            c_loc(alpha), d_A, 4_c_int, 16_c_int64_t, d_x, 1_c_int, 4_c_int64_t, c_loc(beta), d_y, 1_c_int, &
            4_c_int64_t, 3_c_int))
      case (4)
        rname = "rocblas_hssgemv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_hssgemv_strided_batched_64(handle, rocblas_operation_none, 4_c_int64_t, &
            4_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, 16_c_int64_t, d_x, 1_c_int64_t, 4_c_int64_t, c_loc(beta), &
            d_y, 1_c_int64_t, 4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1)), d_y, int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_y
          if (abs(h_y(b*L_y+i) - e_y(i,b)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_y(i,b)))) then
            write(*,*) "FAILED! ", trim(rname), " y: batch ", b, " index ", i, &
                       " got ", h_y(b*L_y+i), " expected ", e_y(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_hssgemv

  subroutine run_tssgemv()
    integer, parameter :: L_A = 16
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer(c_int16_t), parameter :: i_A(16) = [ 16256_c_int16_t, 16384_c_int16_t, 16256_c_int16_t, 16256_c_int16_t, &
        16384_c_int16_t, 16256_c_int16_t, 16384_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 0_c_int16_t, &
        16256_c_int16_t, 0_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 16384_c_int16_t, 16384_c_int16_t ]
    integer(c_int16_t), parameter :: i_x(4) = [ 16384_c_int16_t, 16256_c_int16_t, 16384_c_int16_t, 16256_c_int16_t ]
    real(c_float), parameter :: i_y(4) = [ 2.0_c_float, 0.0_c_float, 3.0_c_float, 2.0_c_float ]
    integer(c_int16_t), target :: h_A(L_A*NB)
    integer(c_int16_t), target :: h_x(L_x*NB)
    real(c_float), target :: h_y(L_y*NB)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_A, p_A, d_x, p_x, d_y, p_y
    real(c_float) :: e_y(L_y, 0:NB-1)
    integer :: v, b, i, j, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*2_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*2_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*4_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*4_c_size_t, p_y)

    do v = 1, 4
      ! Reset every operand of every batch entry to its initial value times the factor of
      ! the entry, and compute the expected y of the entry on the host
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = r2bf(real(fac(b,1), c_float)*bf2r(i_A))
        h_x(b*L_x+1:(b+1)*L_x) = r2bf(real(fac(b,2), c_float)*bf2r(i_x))
        h_y(b*L_y+1:(b+1)*L_y) = real(fac(b,1)*fac(b,2), c_float)*i_y
        do i = 1, L_y
          e_y(i,b) = beta*h_y(b*L_y+i)
          do j = 1, L_x
            e_y(i,b) = e_y(i,b) + alpha*bf2r(h_A(b*L_A+(j-1)*L_y+i))*bf2r(h_x(b*L_x+j))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_tssgemv_batched"
        nchk = NB
        call rocblasCheck(rocblas_tssgemv_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, c_loc(alpha), &
            p_A, 4_c_int, p_x, 1_c_int, c_loc(beta), p_y, 1_c_int, 3_c_int))
      case (2)
        rname = "rocblas_tssgemv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_tssgemv_batched_64(handle, rocblas_operation_none, 4_c_int64_t, 4_c_int64_t, &
            c_loc(alpha), p_A, 4_c_int64_t, p_x, 1_c_int64_t, c_loc(beta), p_y, 1_c_int64_t, 3_c_int64_t))
      case (3)
        rname = "rocblas_tssgemv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_tssgemv_strided_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, &
            c_loc(alpha), d_A, 4_c_int, 16_c_int64_t, d_x, 1_c_int, 4_c_int64_t, c_loc(beta), d_y, 1_c_int, &
            4_c_int64_t, 3_c_int))
      case (4)
        rname = "rocblas_tssgemv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_tssgemv_strided_batched_64(handle, rocblas_operation_none, 4_c_int64_t, &
            4_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, 16_c_int64_t, d_x, 1_c_int64_t, 4_c_int64_t, c_loc(beta), &
            d_y, 1_c_int64_t, 4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1)), d_y, int(L_y*NB, c_size_t)*4_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_y
          if (abs(h_y(b*L_y+i) - e_y(i,b)) > &
              1.0e-4_c_float*max(1.0_c_float, abs(e_y(i,b)))) then
            write(*,*) "FAILED! ", trim(rname), " y: batch ", b, " index ", i, &
                       " got ", h_y(b*L_y+i), " expected ", e_y(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_tssgemv

  subroutine run_tstgemv()
    integer, parameter :: L_A = 16
    integer, parameter :: L_x = 4
    integer, parameter :: L_y = 4
    integer(c_int16_t), parameter :: i_A(16) = [ 16384_c_int16_t, 16256_c_int16_t, 16384_c_int16_t, 0_c_int16_t, &
        16384_c_int16_t, 0_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 0_c_int16_t, 16384_c_int16_t, 0_c_int16_t, &
        16256_c_int16_t, 16384_c_int16_t, 16384_c_int16_t, 16384_c_int16_t, 16384_c_int16_t ]
    integer(c_int16_t), parameter :: i_x(4) = [ 16384_c_int16_t, 16384_c_int16_t, 16256_c_int16_t, 16384_c_int16_t ]
    integer(c_int16_t), parameter :: i_y(4) = [ 16448_c_int16_t, 0_c_int16_t, 16256_c_int16_t, 16256_c_int16_t ]
    integer(c_int16_t), target :: h_A(L_A*NB)
    integer(c_int16_t), target :: h_x(L_x*NB)
    integer(c_int16_t), target :: h_y(L_y*NB)
    real(c_float), target :: alpha
    real(c_float), target :: beta
    type(c_ptr) :: d_A, p_A, d_x, p_x, d_y, p_y
    real(c_float) :: e_y(L_y, 0:NB-1)
    integer :: v, b, i, j, nchk
    character(len=64) :: rname

    alpha = 2.0_c_float
    beta = -1.0_c_float
    call hipCheck(hipMalloc(d_A, int(L_A*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_A, int(L_A, c_size_t)*2_c_size_t, p_A)
    call hipCheck(hipMalloc(d_x, int(L_x*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_x, int(L_x, c_size_t)*2_c_size_t, p_x)
    call hipCheck(hipMalloc(d_y, int(L_y*NB, c_size_t)*2_c_size_t))
    call make_ptr_array(d_y, int(L_y, c_size_t)*2_c_size_t, p_y)

    do v = 1, 4
      ! Reset every operand of every batch entry to its initial value times the factor of
      ! the entry, and compute the expected y of the entry on the host
      do b = 0, NB-1
        h_A(b*L_A+1:(b+1)*L_A) = r2bf(real(fac(b,1), c_float)*bf2r(i_A))
        h_x(b*L_x+1:(b+1)*L_x) = r2bf(real(fac(b,2), c_float)*bf2r(i_x))
        h_y(b*L_y+1:(b+1)*L_y) = r2bf(real(fac(b,1)*fac(b,2), c_float)*bf2r(i_y))
        do i = 1, L_y
          e_y(i,b) = beta*bf2r(h_y(b*L_y+i))
          do j = 1, L_x
            e_y(i,b) = e_y(i,b) + alpha*bf2r(h_A(b*L_A+(j-1)*L_y+i))*bf2r(h_x(b*L_x+j))
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1)), int(L_A*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_x, c_loc(h_x(1)), int(L_x*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_y, c_loc(h_y(1)), int(L_y*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyHostToDevice))
      select case (v)
      case (1)
        rname = "rocblas_tstgemv_batched"
        nchk = NB
        call rocblasCheck(rocblas_tstgemv_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, c_loc(alpha), &
            p_A, 4_c_int, p_x, 1_c_int, c_loc(beta), p_y, 1_c_int, 3_c_int))
      case (2)
        rname = "rocblas_tstgemv_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_tstgemv_batched_64(handle, rocblas_operation_none, 4_c_int64_t, 4_c_int64_t, &
            c_loc(alpha), p_A, 4_c_int64_t, p_x, 1_c_int64_t, c_loc(beta), p_y, 1_c_int64_t, 3_c_int64_t))
      case (3)
        rname = "rocblas_tstgemv_strided_batched"
        nchk = NB
        call rocblasCheck(rocblas_tstgemv_strided_batched(handle, rocblas_operation_none, 4_c_int, 4_c_int, &
            c_loc(alpha), d_A, 4_c_int, 16_c_int64_t, d_x, 1_c_int, 4_c_int64_t, c_loc(beta), d_y, 1_c_int, &
            4_c_int64_t, 3_c_int))
      case (4)
        rname = "rocblas_tstgemv_strided_batched_64"
        nchk = NB
        call rocblasCheck(rocblas_tstgemv_strided_batched_64(handle, rocblas_operation_none, 4_c_int64_t, &
            4_c_int64_t, c_loc(alpha), d_A, 4_c_int64_t, 16_c_int64_t, d_x, 1_c_int64_t, 4_c_int64_t, c_loc(beta), &
            d_y, 1_c_int64_t, 4_c_int64_t, 3_c_int64_t))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_y(1)), d_y, int(L_y*NB, c_size_t)*2_c_size_t, &
                              hipMemcpyDeviceToHost))
      do b = 0, nchk-1
        do i = 1, L_y
          if (bf2r(h_y(b*L_y+i)) /= e_y(i,b)) then
            write(*,*) "FAILED! ", trim(rname), " y: batch ", b, " index ", i, &
                       " got ", bf2r(h_y(b*L_y+i)), " expected ", e_y(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
    call hipCheck(hipFree(d_y))
    call hipCheck(hipFree(p_y))
  end subroutine run_tstgemv

end program rocblas_mixed_gemv_variants
