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

! Checks x := alpha*x in single precision (HIP_R_32F alpha, x and execution
! type) through scalEx, scalBatchedEx, scalStridedBatchedEx and their ILP64 _64
! forms, on nb = 3 vectors of n = 5 small integers.
program scal_ex_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'scal_ex_test' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double) :: e_x(ns_x, 0:nb-1), g_x(ns_x, 0:nb-1)
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    real(c_float), target :: s_alpha
    complex(c_double) :: va_alpha
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i - 3 + b, im*(2*b - i), c_double)
      end do
    end do
    va_alpha = cmplx(2, im, c_double)
    s_alpha = real(va_alpha, c_float)
    va_alpha = cmplx(s_alpha, kind=c_double)
    e_x = v_x
    e_x = va_alpha*v_x

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)

    label = "hipblasScalEx"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasScalEx(handle, n, c_loc(s_alpha), HIP_R_32F, d_x, HIP_R_32F, inc, HIP_R_32F))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasScalEx_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasScalEx_64(handle, n_64, c_loc(s_alpha), HIP_R_32F, d_x, HIP_R_32F, inc_64, &
        HIP_R_32F))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x, tol)

    label = "hipblasScalBatchedEx"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasScalBatchedEx(handle, n, c_loc(s_alpha), HIP_R_32F, p_x, HIP_R_32F, inc, nb, &
        HIP_R_32F))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasScalBatchedEx_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasScalBatchedEx_64(handle, n_64, c_loc(s_alpha), HIP_R_32F, p_x, HIP_R_32F, &
        inc_64, nb_64, HIP_R_32F))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasScalStridedBatchedEx"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasScalStridedBatchedEx(handle, n, c_loc(s_alpha), HIP_R_32F, d_x, HIP_R_32F, &
        inc, st_x, nb, HIP_R_32F))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    label = "hipblasScalStridedBatchedEx_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    call hipblasCheck(hipblasScalStridedBatchedEx_64(handle, n_64, c_loc(s_alpha), HIP_R_32F, d_x, &
        HIP_R_32F, inc_64, st_x, nb_64, HIP_R_32F))
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(h_x), d_x, int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    g_x = reshape(cmplx(h_x, kind=c_double), [ns_x, nb])
    call check(label, g_x, e_x, ns_x*nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_s

  ! Compare the first cnt entries of got and expected with a relative tolerance
  subroutine check(label, got, expected, cnt, tol)
    character(len=*), intent(in) :: label
    complex(c_double), intent(in) :: got(*), expected(*)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    integer :: i
    do i = 1, cnt
      if (abs(got(i) - expected(i)) > tol*max(1.0_c_double, abs(expected(i)))) then
        write(*,*) "FAILED! ", trim(label), " entry ", i, " got ", got(i), " expected ", expected(i)
        call exit(1)
      end if
    end do
  end subroutine check

  subroutine fail(label)
    character(len=*), intent(in) :: label
    write(*,*) "FAILED! ", trim(label)
    call exit(1)
  end subroutine fail

  ! Device array of nb device pointers base, base + stride_bytes, base + 2*stride_bytes, ...
  ! so a batched routine sees the same matrices as the strided batched one.
  function make_ptr_array(base, stride_bytes) result(dptr)
    type(c_ptr), intent(in) :: base
    integer(c_int64_t), intent(in) :: stride_bytes
    type(c_ptr) :: dptr
    type(c_ptr), target :: hp(nb)
    integer(c_intptr_t) :: addr
    integer :: b
    addr = transfer(base, addr)
    do b = 1, nb
      hp(b) = transfer(addr + int(b-1, c_intptr_t)*int(stride_bytes, c_intptr_t), base)
    end do
    dptr = c_null_ptr
    call hipCheck(hipMalloc(dptr, int(nb, c_size_t)*c_sizeof(hp(1))))
    call hipCheck(hipMemcpy(dptr, c_loc(hp(1)), int(nb, c_size_t)*c_sizeof(hp(1)), hipMemcpyHostToDevice))
  end function make_ptr_array

end program scal_ex_test
