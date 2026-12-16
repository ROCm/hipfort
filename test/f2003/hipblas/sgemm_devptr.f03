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

!!!!!!!!!!!!!!
! hipblas SGEMM example, device pointer mode (C = alpha*A*B + beta*C)
!
! Device-pointer-mode variant of sgemm.f03. The handle is switched to
! HIPBLAS_POINTER_MODE_DEVICE and alpha/beta are staged in device memory, so
! hipBLAS reads the scalars with a device load rather than a host one. This
! exercises the type(c_ptr),value scalar binding with a device address.
! sgemm.f03 covers the host address.
!
! hc_exact is still computed from the HOST alpha/beta, so a library that read
! the scalars from host memory would produce a wrong answer rather than pass.
!!!!!!!!!!!!!!
!
program hip_sgemm_devptr

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas

  implicit none

  ! C := alpha*A*B + beta*C with A m x k, B k x n and m, n, k distinct, varying
  ! entries and padded leading dimensions, so that swapped dimensions, operands or
  ! leading dimensions change the result. The padding rows of C must stay untouched.
  integer(kind(HIPBLAS_OP_N)), parameter :: transa = HIPBLAS_OP_N, transb = HIPBLAS_OP_N
  real(c_float), target :: alpha = 1.5_c_float, beta = 0.5_c_float

  ! Device-resident copies of the dual-mode scalars; the library reads them
  ! from device memory because the handle is in device pointer mode.
  type(c_ptr) :: d_alpha = c_null_ptr
  type(c_ptr) :: d_beta = c_null_ptr

  integer, parameter :: m = 67, n = 45, k = 29
  integer, parameter :: lda = m + 3, ldb = k + 2, ldc = m + 1
  integer(c_size_t), parameter :: elem = 4
  integer(c_size_t), parameter :: Nabytes = int(lda,c_size_t)*k*elem, &
                                  Nbbytes = int(ldb,c_size_t)*n*elem, &
                                  Ncbytes = int(ldc,c_size_t)*n*elem

  real(c_float), allocatable, target, dimension(:,:) :: ha, hb, hc
  real(c_float), allocatable, dimension(:,:) :: hc_exact

  type(c_ptr) :: da = c_null_ptr, db = c_null_ptr, dc = c_null_ptr
  type(c_ptr) :: handle = c_null_ptr

  integer :: i, j
  real(c_float) :: error, error_max

  write(*,"(a)",advance="no") "-- Running test 'SGEMM_devptr' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  ! Switch to device pointer mode and stage the scalars in device memory
  call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))
  call hipCheck(hipMalloc(d_alpha, c_sizeof(alpha)))
  call hipCheck(hipMalloc(d_beta, c_sizeof(beta)))
  call hipCheck(hipMemcpy(d_alpha, c_loc(alpha), c_sizeof(alpha), hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d_beta, c_loc(beta), c_sizeof(beta), hipMemcpyHostToDevice))

  allocate(ha(lda,k), hb(ldb,n), hc(ldc,n), hc_exact(ldc,n))
  do j = 1, k
    do i = 1, lda
      ha(i,j) = fill(i, j, 1)
    end do
  end do
  do j = 1, n
    do i = 1, ldb
      hb(i,j) = fill(i, j, 2)
    end do
    do i = 1, ldc
      hc(i,j) = fill(i, j, 3)
    end do
  end do

  ! Host reference; the padding rows of C keep their initial values
  hc_exact = hc
  hc_exact(1:m,1:n) = alpha*matmul(ha(1:m,1:k), hb(1:k,1:n)) + beta*hc(1:m,1:n)
  error_max = 100*epsilon(error)*(abs(alpha)*k + abs(beta))

  call hipCheck(hipMalloc(da,Nabytes))
  call hipCheck(hipMalloc(db,Nbbytes))
  call hipCheck(hipMalloc(dc,Ncbytes))

  call hipCheck(hipMemcpy(da, c_loc(ha(1,1)), Nabytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(db, c_loc(hb(1,1)), Nbbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dc, c_loc(hc(1,1)), Ncbytes, hipMemcpyHostToDevice))

  call hipblasCheck(hipblasSgemm(handle,transa,transb,m,n,k,d_alpha,da,lda,db,ldb,d_beta,dc,ldc))

  call hipCheck(hipDeviceSynchronize())

  call hipCheck(hipMemcpy(c_loc(hc(1,1)), dc, Ncbytes, hipMemcpyDeviceToHost))

  error = maxval(abs(hc - hc_exact))
  if (error > error_max) then
    write(*,*) "FAILED! Error bigger than max! Error = ", error
    call exit(1)
  end if

  call hipCheck(hipFree(da))
  call hipCheck(hipFree(db))
  call hipCheck(hipFree(dc))
  call hipCheck(hipFree(d_alpha))
  call hipCheck(hipFree(d_beta))

  call hipblasCheck(hipblasDestroy(handle))

  deallocate(ha, hb, hc, hc_exact)

  write(*,*) "PASSED!"

contains

  ! Varying small multiples of 1/8; s tells the operands and batch entries apart.
  real(c_float) function fill(i, j, s)
    integer, intent(in) :: i, j, s
    fill = real(mod(7*i + 3*j + s, 13) - 6, c_float) / 8
  end function fill

end program hip_sgemm_devptr
