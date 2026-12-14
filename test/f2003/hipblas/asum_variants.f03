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

! Checks the s/d/sc/dz asum routines, their ILP64 _64 forms and the batched and
! strided batched forms on nb = 3 vectors of n = 5 small integers: each result
! must be the sum of |Re| + |Im| of its vector. The batched forms get an array of
! device pointers into the same buffer the strided forms use.
program asum_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer(c_int), parameter :: nb = 3
  integer(c_int64_t), parameter :: nb_64 = nb
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'asum_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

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
    real(c_float), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    real(c_float), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i - 3 + b, im*(2*b - i), c_double)
      end do
    end do
    do b = 0, nb-1
      e_res(b) = sum(abs(real(v_x(:,b))) + abs(aimag(v_x(:,b))))
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*4_c_size_t))
    p_x = make_ptr_array(d_x, st_x*4_c_int64_t)

    label = "hipblasSasum_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSasum_64(handle, n_64, d_x, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasSasumBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSasumBatched(handle, n, p_x, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasSasumBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSasumBatched_64(handle, n_64, p_x, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasSasumStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSasumStridedBatched(handle, n, d_x, inc, st_x, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasSasumStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasSasumStridedBatched_64(handle, n_64, d_x, inc_64, st_x, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 0.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    real(c_double), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    real(c_double), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i - 3 + b, im*(2*b - i), c_double)
      end do
    end do
    do b = 0, nb-1
      e_res(b) = sum(abs(real(v_x(:,b))) + abs(aimag(v_x(:,b))))
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)

    label = "hipblasDasum_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDasum_64(handle, n_64, d_x, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasDasumBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDasumBatched(handle, n, p_x, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDasumBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDasumBatched_64(handle, n_64, p_x, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDasumStridedBatched"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDasumStridedBatched(handle, n, d_x, inc, st_x, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDasumStridedBatched_64"
    h_x = real(reshape(v_x, [ns_x*nb]), c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDasumStridedBatched_64(handle, n_64, d_x, inc_64, st_x, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-4_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_float_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    real(c_float), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i - 3 + b, im*(2*b - i), c_double)
      end do
    end do
    do b = 0, nb-1
      e_res(b) = sum(abs(real(v_x(:,b))) + abs(aimag(v_x(:,b))))
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*8_c_size_t))
    p_x = make_ptr_array(d_x, st_x*8_c_int64_t)

    label = "hipblasScasum_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasScasum_64(handle, n_64, d_x, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasScasumBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasScasumBatched(handle, n, p_x, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasScasumBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasScasumBatched_64(handle, n_64, p_x, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasScasumStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasScasumStridedBatched(handle, n, d_x, inc, st_x, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasScasumStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_float)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_float)
    call hipblasCheck(hipblasScasumStridedBatched_64(handle, n_64, d_x, inc_64, st_x, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 5
    integer(c_int), parameter :: inc = 1
    integer(c_int64_t), parameter :: n_64 = n, inc_64 = inc
    integer, parameter :: ns_x = 8
    integer(c_int64_t), parameter :: st_x = ns_x
    real(c_double), parameter :: im = 1.0_c_double
    real(c_double), parameter :: tol = 1.0e-10_c_double
    complex(c_double) :: v_x(ns_x, 0:nb-1)
    complex(c_double_complex), target :: h_x(ns_x*nb)
    type(c_ptr) :: d_x = c_null_ptr, p_x = c_null_ptr
    real(c_double), target :: res(nb)
    complex(c_double) :: e_res(0:nb-1), g_res(0:nb-1)
    character(len=48) :: label
    integer :: i, j, l, r, b

    v_x = (0.0_c_double, 0.0_c_double)
    do b = 0, nb-1
      do i = 1, n
        v_x(i,b) = cmplx(i - 3 + b, im*(2*b - i), c_double)
      end do
    end do
    do b = 0, nb-1
      e_res(b) = sum(abs(real(v_x(:,b))) + abs(aimag(v_x(:,b))))
    end do

    call hipCheck(hipMalloc(d_x, int(ns_x*nb, c_size_t)*16_c_size_t))
    p_x = make_ptr_array(d_x, st_x*16_c_int64_t)

    label = "hipblasDzasum_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDzasum_64(handle, n_64, d_x, inc_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, 1, tol)

    label = "hipblasDzasumBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDzasumBatched(handle, n, p_x, inc, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDzasumBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDzasumBatched_64(handle, n_64, p_x, inc_64, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDzasumStridedBatched"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDzasumStridedBatched(handle, n, d_x, inc, st_x, nb, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    label = "hipblasDzasumStridedBatched_64"
    h_x = cmplx(reshape(v_x, [ns_x*nb]), kind=c_double)
    call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(ns_x*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
    res = real(cmplx(-7.0_c_double, 0.0_c_double, c_double), c_double)
    call hipblasCheck(hipblasDzasumStridedBatched_64(handle, n_64, d_x, inc_64, st_x, nb_64, c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    g_res = cmplx(res, kind=c_double)
    call check(label, g_res, e_res, nb, tol)

    call hipCheck(hipFree(d_x))
    call hipCheck(hipFree(p_x))
  end subroutine run_z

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

end program asum_variants
