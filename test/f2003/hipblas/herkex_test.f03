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

! Calls hipblasHerkEx with single complex A and C and a double complex compute
! type (HIP_C_32F, HIP_C_32F, HIP_C_64F, the combination rocBLAS herk_ex
! supports; alpha and beta are then double precision reals): C := alpha*A*A**H
! + beta*C, n = 3, k = 2, upper triangle, trans = none. C starts with a real
! diagonal. Checks that the upper triangle of C holds the result and that the
! strictly lower triangle is unchanged.

program herkex_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: n = 3, k = 2
  real(c_float), parameter :: tol = 1.0e-4_c_float
  type(c_ptr) :: handle = c_null_ptr
  type(c_ptr) :: d_A = c_null_ptr, d_C = c_null_ptr
  complex(c_float_complex), target :: h_A(n*k), h_C(n*n)
  complex(c_float_complex) :: e_C(n*n), Am(n,k), Cm(n,n), Fm(n,n)
  real(c_double), target :: alpha, beta
  integer :: i, j

  write(*,"(a)",advance="no") "-- Running test 'herkex_test' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  alpha = 2.0_c_double
  beta = 3.0_c_double
  do i = 1, n*k
    h_A(i) = cmplx(mod(i, 5) - 2, mod(2*i, 3) - 1, c_float)
  end do
  do j = 1, n
    do i = 1, n
      if (i == j) then
        h_C((j-1)*n + i) = cmplx(mod(i, 4) - 1, 0, c_float)
      else
        h_C((j-1)*n + i) = cmplx(mod(i + 2*j, 4) - 1, mod(i + j, 3) - 1, c_float)
      end if
    end do
  end do

  ! Expected result on the host
  Am = reshape(h_A, [n, k])
  Cm = reshape(h_C, [n, n])
  Fm = real(alpha, c_float)*matmul(Am, conjg(transpose(Am))) + real(beta, c_float)*Cm
  do j = 1, n
    do i = 1, n
      if (i <= j) then
        e_C((j-1)*n + i) = Fm(i,j)
      else
        e_C((j-1)*n + i) = Cm(i,j)
      end if
    end do
  end do

  call hipCheck(hipMalloc(d_A, int(n*k, c_size_t)*8_c_size_t))
  call hipCheck(hipMalloc(d_C, int(n*n, c_size_t)*8_c_size_t))
  call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(n*k, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(n*n, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

  call hipblasCheck(hipblasHerkEx(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, n, k, c_loc(alpha), &
       d_A, HIP_C_32F, n, c_loc(beta), d_C, HIP_C_32F, n, HIP_C_64F))
  call hipCheck(hipDeviceSynchronize())

  call hipCheck(hipMemcpy(c_loc(h_C), d_C, int(n*n, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))
  do i = 1, n*n
    if (abs(h_C(i) - e_C(i)) > tol*max(1.0_c_float, abs(e_C(i)))) then
      write(*,*) "FAILED! hipblasHerkEx: C(", i, ") is ", h_C(i), " instead of ", e_C(i)
      call exit(1)
    end if
  end do

  call hipCheck(hipFree(d_A))
  call hipCheck(hipFree(d_C))
  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

end program herkex_test
