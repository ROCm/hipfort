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

! Checks rocblas_gemm_grouped_batched_ex and its _64 form (all f32_r) with one group of
! NB problems: D_b := alpha*A*B_b + beta*C with A all ones, B_b all b and C all 3, so every
! entry of D_b is alpha*k*b + beta*3. The per-group sizes, operations and scalars are host
! arrays, the matrices are device arrays of device pointers.
program rocblas_gemm_grouped_batched_ex_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: NB = 3 ! problems in the single group
  integer, parameter :: m = 4, n = 3, k = 2
  integer, parameter :: size_a = m*k, size_b = k*n, size_c = m*n

  ! Group parameters, host arrays of length group_count = 1
  integer(c_int), target :: transa(1), transb(1)
  integer(c_int), target :: m32(1), n32(1), k32(1), lda32(1), ldb32(1), ldc32(1), ldd32(1), gsize32(1)
  integer(c_int64_t), target :: m64(1), n64(1), k64(1), lda64(1), ldb64(1), ldc64(1), ldd64(1), gsize64(1)
  real(c_float), target :: alpha(1), beta(1)

  real(c_float), target :: ha(size_a*NB), hb(size_b*NB), hc(size_c*NB), hd(size_c*NB)
  type(c_ptr) :: da, db, dc, dd, pa, pb, pc, pd
  type(c_ptr) :: handle = c_null_ptr
  real(c_float) :: expected
  integer :: v, b, i

  write(*,"(a)",advance="no") "-- Running test 'rocblas_gemm_grouped_batched_ex_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  transa(1) = rocblas_operation_none
  transb(1) = rocblas_operation_none
  m32(1) = m
  n32(1) = n
  k32(1) = k
  lda32(1) = m
  ldb32(1) = k
  ldc32(1) = m
  ldd32(1) = m
  gsize32(1) = NB
  m64 = m32
  n64 = n32
  k64 = k32
  lda64 = lda32
  ldb64 = ldb32
  ldc64 = ldc32
  ldd64 = ldd32
  gsize64 = gsize32
  alpha(1) = 2.0_c_float
  beta(1) = -1.0_c_float

  ha = 1.0_c_float
  do b = 0, NB-1
    hb(b*size_b+1:(b+1)*size_b) = real(b+1, c_float)
  end do
  hc = 3.0_c_float

  call hipCheck(hipMalloc(da, int(size_a*NB, c_size_t)*4_c_size_t))
  call hipCheck(hipMalloc(db, int(size_b*NB, c_size_t)*4_c_size_t))
  call hipCheck(hipMalloc(dc, int(size_c*NB, c_size_t)*4_c_size_t))
  call hipCheck(hipMalloc(dd, int(size_c*NB, c_size_t)*4_c_size_t))
  call hipCheck(hipMemcpy(da, c_loc(ha(1)), int(size_a*NB, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(db, c_loc(hb(1)), int(size_b*NB, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dc, c_loc(hc(1)), int(size_c*NB, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
  call make_ptr_array(da, int(size_a, c_size_t)*4_c_size_t, pa)
  call make_ptr_array(db, int(size_b, c_size_t)*4_c_size_t, pb)
  call make_ptr_array(dc, int(size_c, c_size_t)*4_c_size_t, pc)
  call make_ptr_array(dd, int(size_c, c_size_t)*4_c_size_t, pd)

  do v = 1, 2
    hd = 0.0_c_float
    call hipCheck(hipMemcpy(dd, c_loc(hd(1)), int(size_c*NB, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
    if (v == 1) then
      call rocblasCheck(rocblas_gemm_grouped_batched_ex(handle, c_loc(transa), c_loc(transb), &
           c_loc(m32), c_loc(n32), c_loc(k32), c_loc(alpha), &
           pa, rocblas_datatype_f32_r, c_loc(lda32), pb, rocblas_datatype_f32_r, c_loc(ldb32), &
           c_loc(beta), pc, rocblas_datatype_f32_r, c_loc(ldc32), pd, rocblas_datatype_f32_r, c_loc(ldd32), &
           1, c_loc(gsize32), rocblas_datatype_f32_r, rocblas_gemm_algo_standard, 0_c_int32_t))
    else
      call rocblasCheck(rocblas_gemm_grouped_batched_ex_64(handle, c_loc(transa), c_loc(transb), &
           c_loc(m64), c_loc(n64), c_loc(k64), c_loc(alpha), &
           pa, rocblas_datatype_f32_r, c_loc(lda64), pb, rocblas_datatype_f32_r, c_loc(ldb64), &
           c_loc(beta), pc, rocblas_datatype_f32_r, c_loc(ldc64), pd, rocblas_datatype_f32_r, c_loc(ldd64), &
           1_c_int64_t, c_loc(gsize64), rocblas_datatype_f32_r, rocblas_gemm_algo_standard, 0_c_int32_t))
    end if
    call hipCheck(hipDeviceSynchronize())
    call hipCheck(hipMemcpy(c_loc(hd(1)), dd, int(size_c*NB, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))
    do b = 0, NB-1
      expected = alpha(1)*k*real(b+1, c_float) + beta(1)*3.0_c_float
      do i = 1, size_c
        if (abs(hd(b*size_c+i) - expected) > 1.0e-4_c_float*max(1.0_c_float, abs(expected))) then
          write(*,*) "FAILED! variant ", v, " problem ", b, " index ", i, " got ", hd(b*size_c+i), &
                     " expected ", expected
          call exit(1)
        end if
      end do
    end do
  end do

  call hipCheck(hipFree(da))
  call hipCheck(hipFree(db))
  call hipCheck(hipFree(dc))
  call hipCheck(hipFree(dd))
  call hipCheck(hipFree(pa))
  call hipCheck(hipFree(pb))
  call hipCheck(hipFree(pc))
  call hipCheck(hipFree(pd))
  call rocblasCheck(rocblas_destroy_handle(handle))

  write(*,*) "PASSED!"

contains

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

end program rocblas_gemm_grouped_batched_ex_test
