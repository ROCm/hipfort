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

program rocblas_zhemm_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  ! C := alpha*A*B + beta*C (side left) and C := alpha*B*A + beta*C (side right) with A
  ! Hermitian, for both stored triangles, with alpha = 2 - i, beta = -3 + i. m /= n, every
  ! matrix is padded (ld > rows) and C starts non-zero, so a side, fill or m/n swap, a
  ! wrong leading dimension or a lost beta is caught. The unreferenced triangle of A
  ! holds junk that must not be read. A has complex off-diagonal
  ! entries, so a symm call in place of hemm is caught. The padding rows of C must come back
  ! untouched. The expected result is computed on the host.
  integer, parameter :: m = 3, n = 2, ldb = m + 2, ldc = m + 1
  integer(kind(rocblas_side_left)), parameter :: sides(2) = [rocblas_side_left, rocblas_side_right]
  integer(kind(rocblas_fill_upper)), parameter :: uplos(2) = [rocblas_fill_upper, rocblas_fill_lower]
  complex(c_double_complex), target :: alpha = (2.0_c_double, -1.0_c_double), beta = (-3.0_c_double, 1.0_c_double)
  ! Device-resident copies of the dual-mode scalars; the library reads them
  ! from device memory because the handle is in device pointer mode.
  type(c_ptr) :: d_alpha = c_null_ptr
  type(c_ptr) :: d_beta = c_null_ptr

  complex(c_double_complex), allocatable, target :: hA(:,:)
  complex(c_double_complex), target :: hB(ldb,n), hC(ldc,n), hC0(ldc,n)
  type(c_ptr) :: dA = c_null_ptr, dB = c_null_ptr, dC = c_null_ptr
  complex(c_double_complex), allocatable :: Afull(:,:)
  complex(c_double_complex) :: expected(m,n)
  type(c_ptr) :: handle = c_null_ptr
  integer :: is, iu, i, j, ka, lda
  logical :: referenced
  real(c_double) :: error
  real(c_double), parameter :: error_max = 10 * epsilon(error)

  write(*,"(a)",advance="no") "-- Running test 'zhemm_devptr' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  ! Stage the scalars in device memory for device pointer mode
  call hipCheck(hipMalloc(d_alpha, c_sizeof(alpha)))
  call hipCheck(hipMalloc(d_beta, c_sizeof(beta)))
  call hipCheck(hipMemcpy(d_alpha, c_loc(alpha), c_sizeof(alpha), hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d_beta, c_loc(beta), c_sizeof(beta), hipMemcpyHostToDevice))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device)) ! device pointer mode

  do j = 1, n
    do i = 1, ldb
      hB(i,j) = fill_b(i, j)
    end do
    do i = 1, ldc
      hC0(i,j) = fill_c(i, j)
    end do
  end do

  do is = 1, 2
    do iu = 1, 2
      ! A is ka x ka: m x m on the left, n x n on the right
      if (sides(is) == rocblas_side_left) then
        ka = m
      else
        ka = n
      end if
      lda = ka + 1
      allocate(hA(lda, ka), Afull(ka, ka))
      do j = 1, ka
        do i = 1, lda
          if (uplos(iu) == rocblas_fill_upper) then
            referenced = i <= j
          else
            referenced = i >= j .and. i <= ka
          end if
          if (referenced .or. i > ka) then
            hA(i,j) = fill_a(i, j)
          else
            hA(i,j) = cmplx(99, 99, c_double)
          end if
          if (i == j) hA(i,j) = cmplx(real(hA(i,j)), 0, c_double) ! Hermitian A: real diagonal
        end do
      end do
      ! Full Hermitian A rebuilt from the referenced triangle
      do j = 1, ka
        do i = 1, ka
          if ((uplos(iu) == rocblas_fill_upper .and. i <= j) .or. &
              (uplos(iu) == rocblas_fill_lower .and. i >= j)) then
            Afull(i,j) = hA(i,j)
          else
            Afull(i,j) = conjg(hA(j,i))
          end if
        end do
      end do
      if (sides(is) == rocblas_side_left) then
        expected = alpha * matmul(Afull, hB(1:m, :)) + beta * hC0(1:m, :)
      else
        expected = alpha * matmul(hB(1:m, :), Afull) + beta * hC0(1:m, :)
      end if
      hC = hC0

      call hipCheck(hipMalloc(dA, size(hA, kind=c_size_t) * 16))
      call hipCheck(hipMalloc(dB, size(hB, kind=c_size_t) * 16))
      call hipCheck(hipMalloc(dC, size(hC, kind=c_size_t) * 16))
      call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), size(hA, kind=c_size_t) * 16, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), size(hB, kind=c_size_t) * 16, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), size(hC, kind=c_size_t) * 16, hipMemcpyHostToDevice))

      call rocblasCheck(rocblas_zhemm(handle, sides(is), uplos(iu), m, n, &
           d_alpha, dA, lda, dB, ldb, d_beta, dC, ldc))
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, size(hC, kind=c_size_t) * 16, hipMemcpyDeviceToHost))

      do j = 1, n
        do i = 1, m
          error = abs(expected(i,j) - hC(i,j))
          if (error .gt. error_max) then
            write(*,*) "FAILED! Error bigger than max! Error = ", error, " at ", i, j, " case ", is, iu
            call exit(1)
          end if
        end do
      end do
      if (any(hC(m+1:ldc, :) /= hC0(m+1:ldc, :))) then
        write(*,*) "FAILED! wrote past m in C, case ", is, iu
        call exit(1)
      end if

      call hipCheck(hipFree(dA))
      call hipCheck(hipFree(dB))
      call hipCheck(hipFree(dC))
      deallocate(hA, Afull)
    end do
  end do

  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipFree(d_alpha))
  call hipCheck(hipFree(d_beta))

  write(*,*) "PASSED!"

contains

  ! Small integers, so every product and sum is exact
  complex(c_double_complex) function fill_a(i, j)
    integer, intent(in) :: i, j
    fill_a = cmplx(mod(i + 2*j, 5) - 2, mod(2*i + j, 3) - 1, c_double)
  end function fill_a

  complex(c_double_complex) function fill_b(i, j)
    integer, intent(in) :: i, j
    fill_b = cmplx(mod(2*i + j, 3) - 1, 1 - mod(i + j, 3), c_double)
  end function fill_b

  complex(c_double_complex) function fill_c(i, j)
    integer, intent(in) :: i, j
    fill_c = cmplx(mod(3*i + j, 4) - 1, mod(i + 2*j, 3) - 1, c_double)
  end function fill_c

end program rocblas_zhemm_test
