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

program hip_zgemm_strided_batched

  use iso_c_binding
  use hip
  use hipblas

  implicit none

  ! C_b := alpha*A_b*B_b + beta*C_b for every batch entry b, with m, n, k distinct and
  ! varying entries that differ between the batch entries. Each stride leaves a gap
  ! after its matrix, which the routine must neither read into C nor write.
  integer(kind(HIPBLAS_OP_N)), parameter :: transa = HIPBLAS_OP_N, transb = HIPBLAS_OP_N
  complex(c_double_complex), allocatable, target :: alpha, beta

  ! Device-resident copies of the dual-mode scalars; the library reads them
  ! from device memory because the handle is in device pointer mode.
  type(c_ptr) :: d_alpha = c_null_ptr
  type(c_ptr) :: d_beta = c_null_ptr

  integer, parameter :: m = 37, n = 23, k = 19, batch_count = 4
  integer, parameter :: lda = m, ldb = k, ldc = m
  ! Strides larger than the matrices: a gap of a few elements after each one
  integer(c_int64_t), parameter :: stride_a = lda*k + 7, stride_b = ldb*n + 5, stride_c = ldc*n + 3
  integer, parameter :: size_a = int(stride_a), size_b = int(stride_b), size_c = int(stride_c)
  integer(c_size_t), parameter :: elem = 16
  integer(c_size_t), parameter :: Nabytes = size_a*batch_count*elem, &
                                  Nbbytes = size_b*batch_count*elem, &
                                  Ncbytes = size_c*batch_count*elem
  integer :: i, b

  complex(c_double_complex), allocatable, target, dimension(:,:) :: ha, hb, hc ! (elems, batch)
  complex(c_double_complex), allocatable, dimension(:,:) :: hc_exact

  type(c_ptr) :: da = c_null_ptr, db = c_null_ptr, dc = c_null_ptr
  type(c_ptr) :: handle = c_null_ptr

  real(c_double) :: error, error_max

  ! On the heap, so 16-byte aligned: the CUDA backend accesses a
  ! cuDoubleComplex scalar with an aligned load or store.
  allocate(alpha, beta)
  alpha = (1.5_c_double, -0.5_c_double)
  beta = (0.5_c_double, 0.25_c_double)

  write(*,"(a)",advance="no") "-- Running test 'ZGEMM_STRIDED_BATCHED_devptr' (Fortran 2003 interfaces) - "

  ! hipBLAS defaults to host pointer mode: no set-pointer-mode call needed
  call hipblasCheck(hipblasCreate(handle))

  ! Switch to device pointer mode and stage the scalars in device memory
  call hipblasCheck(hipblasSetPointerMode(handle, HIPBLAS_POINTER_MODE_DEVICE))
  call hipCheck(hipMalloc(d_alpha, c_sizeof(alpha)))
  call hipCheck(hipMalloc(d_beta, c_sizeof(beta)))
  call hipCheck(hipMemcpy(d_alpha, c_loc(alpha), c_sizeof(alpha), hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(d_beta, c_loc(beta), c_sizeof(beta), hipMemcpyHostToDevice))

  allocate(ha(size_a,0:batch_count-1))
  allocate(hb(size_b,0:batch_count-1))
  allocate(hc(size_c,0:batch_count-1))

  ! Element i of a buffer is entry (mod(i-1,ld)+1, (i-1)/ld+1); the gaps get values too
  do b = 0, batch_count-1
     do i = 1, size_a
        ha(i,b) = fill(mod(i-1,lda)+1, (i-1)/lda+1, 1+4*b)
     end do
     do i = 1, size_b
        hb(i,b) = fill(mod(i-1,ldb)+1, (i-1)/ldb+1, 2+4*b)
     end do
     do i = 1, size_c
        hc(i,b) = fill(mod(i-1,ldc)+1, (i-1)/ldc+1, 3+4*b)
     end do
  end do

  ! Host reference; the gaps after each C keep their initial values
  hc_exact = hc
  do b = 0, batch_count-1
     hc_exact(1:ldc*n,b) = reshape(alpha*matmul(reshape(ha(1:lda*k,b), [lda,k]), &
                                               reshape(hb(1:ldb*n,b), [ldb,n])) &
                                   + beta*reshape(hc(1:ldc*n,b), [ldc,n]), [ldc*n])
  end do
  error_max = 100*epsilon(error)*(abs(alpha)*k + abs(beta))

  ! Allocate device memory
  call hipCheck(hipMalloc(da,Nabytes))
  call hipCheck(hipMalloc(db,Nbbytes))
  call hipCheck(hipMalloc(dc,Ncbytes))

  ! Transfer from host to device
  call hipCheck(hipMemcpy(da, c_loc(ha(1,0)), Nabytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(db, c_loc(hb(1,0)), Nbbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dc, c_loc(hc(1,0)), Ncbytes, hipMemcpyHostToDevice))

  call hipblasCheck(hipblasZgemmStridedBatched(handle,transa,transb,m,n,k, &
       d_alpha,da,lda,stride_a,db,ldb,stride_b,d_beta,dc,ldc,stride_c,batch_count))

  call hipCheck(hipDeviceSynchronize())

  ! Transfer data back to host memory
  call hipCheck(hipMemcpy(c_loc(hc(1,0)), dc, Ncbytes, hipMemcpyDeviceToHost))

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
  deallocate(alpha, beta)

  write(*,*) "PASSED!"

contains

  ! Varying small multiples of 1/8; s tells the operands and batch entries apart.
  complex(c_double_complex) function fill(i, j, s)
    integer, intent(in) :: i, j, s
    fill = cmplx(real(mod(7*i + 3*j + s, 13) - 6, c_double) / 8, &
                 real(mod(5*i + 11*j + s, 17) - 8, c_double) / 8, c_double)
  end function fill

end program hip_zgemm_strided_batched
