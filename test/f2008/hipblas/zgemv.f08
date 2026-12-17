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

program hipblas_zgemv_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas

  implicit none

  complex(kind=8), allocatable, target :: alpha, beta
  integer, parameter :: m = 512, n = 384

  complex(kind=8), allocatable, target, dimension(:,:) :: hA
  complex(kind=8), allocatable, target, dimension(:) :: hx, hy
  complex(kind=8), pointer, dimension(:,:) :: dA
  complex(kind=8), pointer, dimension(:)   :: dx, dy
  type(c_ptr) :: handle = c_null_ptr

  complex(kind=8), allocatable :: y_exact(:)
  double precision :: error
  double precision :: error_max
  integer :: i, j
  ! On the heap, so 16-byte aligned: the CUDA backend accesses a
  ! cuDoubleComplex scalar with an aligned load or store.
  allocate(alpha, beta)
  alpha = (1.5d0, -0.5d0)
  beta = (0.5d0, 0.25d0)

  write(*,"(a)",advance="no") "-- Running test 'ZGEMV' (Fortran 2008 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  allocate(hA(m,n), hx(n), hy(m))
  ! Varying complex entries (small multiples of 1/8), so a swapped dimension, a lost
  ! imaginary part or a wrong alpha/beta changes the result; reference on the host
  do j = 1, n
    do i = 1, m
      hA(i,j) = cmplx(mod(7*i + 3*j, 13) - 6, mod(5*i + 11*j, 17) - 8, kind=8) / 8
    end do
    hx(j) = cmplx(mod(3*j, 11) - 5, mod(7*j, 13) - 6, kind=8) / 8
  end do
  do i = 1, m
    hy(i) = cmplx(mod(5*i, 7) - 3, mod(2*i, 9) - 4, kind=8) / 8
  end do
  y_exact = alpha * matmul(hA, hx) + beta * hy
  error_max = 100 * epsilon(real(1.0,kind=8)) * (abs(alpha) * n + abs(beta))

  call hipCheck(hipMalloc(dA, source=hA))
  call hipCheck(hipMalloc(dx, source=hx))
  call hipCheck(hipMalloc(dy, source=hy))

  call hipblasCheck(hipblasZgemv(handle, HIPBLAS_OP_N, m, n, alpha, dA, size(dA,1), dx, 1, beta, dy, 1))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(hy, dy, hipMemcpyDeviceToHost))

  do i = 1, m
    error = abs(y_exact(i) - hy(i))
    if (error > error_max) then
      write(*,*) "FAILED! Error bigger than max! Error = ", error
      call exit(1)
    end if
  end do

  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dx))
  call hipCheck(hipFree(dy))
  call hipblasCheck(hipblasDestroy(handle))
  deallocate(hA, hx, hy, alpha, beta)
  write(*,*) "PASSED!"

end program hipblas_zgemv_test
