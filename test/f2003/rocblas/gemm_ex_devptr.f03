!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! Copyright (C) 2020-2026 Advanced Micro Devices, Inc. All rights reserved.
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

program rocblas_gemm_ex_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  ! D := alpha*op(A)*op(B) + beta*C through the extended-precision entry point, with
  ! alpha = 2, beta = -3. All buffers are f32_r and the compute type is f32_r. A and B
  ! are not the identity and m, n, k all differ, so an A/B or dimension swap is caught.
  ! Every matrix is padded (ld > rows), C is non-zero and D starts as a marker distinct
  ! from C, so a lost beta, a C/D swap or a wrong leading dimension is caught. C and the
  ! padding rows of D must come back untouched. The expected result is computed on the host.
  integer, parameter :: m = 3, n = 2, k = 4
  integer, parameter :: lda = m + 1, ldb = k + 1, ldc = m + 2, ldd = m + 2
  real(c_float), parameter :: marker = -7.0
  real(c_float), target :: alpha = 2.0, beta = -3.0
  ! Device-resident copies of the dual-mode scalars; the library reads them
  ! from device memory because the handle is in device pointer mode.
  type(c_ptr) :: d_alpha = c_null_ptr
  type(c_ptr) :: d_beta = c_null_ptr

  real(c_float), target :: hA(lda,k), hB(ldb,n), hC(ldc,n), hD(ldd,n), hC_out(ldc,n)
  type(c_ptr) :: dA, dB, dC, dD
  real(c_float) :: expected(m,n)
  type(c_ptr) :: handle = c_null_ptr
  integer :: i, j
  real(c_float) :: error
  real(c_float), parameter :: error_max = 10 * epsilon(error)

  write(*,"(a)",advance="no") "-- Running test 'gemm_ex_devptr' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  ! Stage the scalars in device memory for device pointer mode
  call hipCheck(hipMalloc(d_alpha, c_sizeof(alpha)))
  call hipCheck(hipMalloc(d_beta, c_sizeof(beta)))
  call hipCheck(hipMemcpy(d_alpha, c_loc(alpha), c_sizeof(alpha), hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d_beta, c_loc(beta), c_sizeof(beta), hipMemcpyHostToDevice))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device)) ! device pointer mode

  ! Small multiples of 1/2, so every product and sum is exact
  do j = 1, k
    do i = 1, lda
      hA(i,j) = real(mod(i + 2*j, 5) - 2, c_float)
    end do
  end do
  do j = 1, n
    do i = 1, ldb
      hB(i,j) = real(mod(3*i + j, 7) - 3, c_float) / 2
    end do
    do i = 1, ldc
      hC(i,j) = real(mod(i + 3*j, 5) - 1, c_float)
    end do
  end do
  hD = marker
  expected = alpha * matmul(hA(1:m, :), hB(1:k, :)) + beta * hC(1:m, :)

  call hipCheck(hipMalloc(dA, size(hA, kind=c_size_t) * 4))
  call hipCheck(hipMalloc(dB, size(hB, kind=c_size_t) * 4))
  call hipCheck(hipMalloc(dC, size(hC, kind=c_size_t) * 4))
  call hipCheck(hipMalloc(dD, size(hD, kind=c_size_t) * 4))
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), size(hA, kind=c_size_t) * 4, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), size(hB, kind=c_size_t) * 4, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), size(hC, kind=c_size_t) * 4, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), size(hD, kind=c_size_t) * 4, hipMemcpyHostToDevice))

  call rocblasCheck(rocblas_gemm_ex(handle, rocblas_operation_none, rocblas_operation_none, &
       m, n, k, d_alpha, dA, rocblas_datatype_f32_r, lda, &
       dB, rocblas_datatype_f32_r, ldb, d_beta, &
       dC, rocblas_datatype_f32_r, ldc, &
       dD, rocblas_datatype_f32_r, ldd, &
       rocblas_datatype_f32_r, rocblas_gemm_algo_standard, 0, 0))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, size(hD, kind=c_size_t) * 4, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hC_out(1,1)), dC, size(hC, kind=c_size_t) * 4, hipMemcpyDeviceToHost))

  do j = 1, n
    do i = 1, m
      error = abs(expected(i,j) - hD(i,j))
      if (error .gt. error_max) then
        write(*,*) "FAILED! Error bigger than max! Error = ", error, " at ", i, j
        call exit(1)
      end if
    end do
  end do
  if (any(hD(m+1:ldd, :) /= marker)) then
    write(*,*) "FAILED! wrote past m in D"
    call exit(1)
  end if
  if (any(hC_out /= hC)) then
    write(*,*) "FAILED! C was modified"
    call exit(1)
  end if

  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dB))
  call hipCheck(hipFree(dC))
  call hipCheck(hipFree(dD))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipFree(d_alpha))
  call hipCheck(hipFree(d_beta))

  write(*,*) "PASSED!"

end program rocblas_gemm_ex_test
