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

! Calls rocBLAS gemm_ex in double precision in its plain, ILP64 (_64), batched
! (gemm_batched_ex), batched_64, strided batched (gemm_strided_batched_ex) and
! strided_batched_64 forms on 3 x 4 by 4 x 2 matrices, one problem per batch
! entry, with a separate output D, and checks D = alpha*A*B + beta*C against the
! host result.

program rocblas_gemm_ex_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_gemm_ex_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_gemm_ex()

  call rocblasCheck(rocblas_destroy_handle(handle))

  write(*,*) "PASSED!"

contains

  ! Device array of nb device pointers into one buffer, entry b at byte offset (b-1)*stride_bytes
  subroutine make_batch_ptrs(base, stride_bytes, dptrs)
    type(c_ptr), intent(in) :: base
    integer(c_size_t), intent(in) :: stride_bytes
    type(c_ptr), intent(out) :: dptrs
    type(c_ptr), target :: hptrs(nb)
    integer :: b
    do b = 1, nb
      hptrs(b) = transfer(transfer(base, 0_c_intptr_t) + int(b-1, c_intptr_t)*int(stride_bytes, c_intptr_t), base)
    end do
    call hipCheck(hipMalloc(dptrs, int(nb, c_size_t)*c_sizeof(hptrs(1))))
    call hipCheck(hipMemcpy(dptrs, c_loc(hptrs(1)), int(nb, c_size_t)*c_sizeof(hptrs(1)), hipMemcpyHostToDevice))
  end subroutine make_batch_ptrs

  subroutine fail(rname, b, i, err)
    character(len=*), intent(in) :: rname
    integer, intent(in) :: b, i
    real(c_double), intent(in) :: err
    write(*,*) "FAILED! ", trim(rname), ": batch ", b, " element ", i, " error ", err
    call exit(1)
  end subroutine fail

  subroutine run_gemm_ex()
    integer, parameter :: m = 3, n = 2, k = 4
    integer, parameter :: sz_A = m*k
    integer, parameter :: sz_B = k*n
    integer, parameter :: sz_C = m*n
    integer, parameter :: sz_D = m*n
    real(c_double), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_double), allocatable, target :: h_B(:,:)
    type(c_ptr) :: d_B, p_B
    real(c_double), allocatable, target :: h_C(:,:)
    type(c_ptr) :: d_C, p_C
    real(c_double), allocatable, target :: h_D(:,:)
    real(c_double), allocatable :: e_D(:,:)
    type(c_ptr) :: d_D, p_D
    real(c_double), target :: sc_alpha
    real(c_double) :: alpha
    real(c_double), target :: sc_beta
    real(c_double) :: beta
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_double) :: Am(m, k), Bm(k, n), Cm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(h_C(sz_C, nb))
    allocate(h_D(sz_D, nb))
    allocate(e_D(sz_D, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*8_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*8_c_size_t, p_C)
    call hipCheck(hipMalloc(d_D, int(sz_D*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_D, int(sz_D, c_size_t)*8_c_size_t, p_D)
    sc_alpha = real(2, c_double)
    alpha = (sc_alpha)
    sc_beta = real(1, c_double)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, k
          do i = 1, m
            h_A((j-1)*m + i, b) = real(mod(i + j + b, 3), c_double)
          end do
        end do
        do j = 1, n
          do i = 1, k
            h_B((j-1)*k + i, b) = real(mod(2*i + j + b, 3), c_double)
          end do
        end do
        do j = 1, n
          do i = 1, m
            h_C((j-1)*m + i, b) = real(mod(i + b, 4), c_double)
          end do
        end do
        h_D(:,b) = real(-9, c_double)
      end do
      do b = 1, nb
        Am = reshape((h_A(:,b)), [m, k])
        Bm = reshape((h_B(:,b)), [k, n])
        Cm = reshape((h_C(:,b)), [m, n])
        e_D(:,b) = reshape(alpha*matmul(Am, Bm) + beta*Cm, [m*n])
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_D, c_loc(h_D(1,1)), int(sz_D*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_gemm_ex"
        nbv = 1
        call rocblasCheck(rocblas_gemm_ex(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(rocblas_datatype_f64_r, c_int), int(m, c_int), d_B, int(rocblas_datatype_f64_r, c_int), &
            int(k, c_int), c_loc(sc_beta), d_C, int(rocblas_datatype_f64_r, c_int), int(m, c_int), d_D, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int), int(rocblas_datatype_f64_r, c_int), &
            int(rocblas_gemm_algo_standard, c_int), int(0, c_int32_t), int(0, c_int32_t)))
      case (2)
        rname = "rocblas_gemm_ex_64"
        nbv = 1
        call rocblasCheck(rocblas_gemm_ex_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), d_B, &
            int(rocblas_datatype_f64_r, c_int), int(k, c_int64_t), c_loc(sc_beta), d_C, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), d_D, int(rocblas_datatype_f64_r, c_int), &
            int(m, c_int64_t), int(rocblas_datatype_f64_r, c_int), int(rocblas_gemm_algo_standard, c_int), &
            int(0, c_int32_t), int(0, c_int32_t)))
      case (3)
        rname = "rocblas_gemm_batched_ex"
        nbv = nb
        call rocblasCheck(rocblas_gemm_batched_ex(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            p_A, int(rocblas_datatype_f64_r, c_int), int(m, c_int), p_B, int(rocblas_datatype_f64_r, c_int), &
            int(k, c_int), c_loc(sc_beta), p_C, int(rocblas_datatype_f64_r, c_int), int(m, c_int), p_D, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int), int(nb, c_int), &
            int(rocblas_datatype_f64_r, c_int), int(rocblas_gemm_algo_standard, c_int), int(0, c_int32_t), &
            int(0, c_int32_t)))
      case (4)
        rname = "rocblas_gemm_batched_ex_64"
        nbv = nb
        call rocblasCheck(rocblas_gemm_batched_ex_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), p_A, int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), p_B, &
            int(rocblas_datatype_f64_r, c_int), int(k, c_int64_t), c_loc(sc_beta), p_C, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), p_D, int(rocblas_datatype_f64_r, c_int), &
            int(m, c_int64_t), int(nb, c_int64_t), int(rocblas_datatype_f64_r, c_int), &
            int(rocblas_gemm_algo_standard, c_int), int(0, c_int32_t), int(0, c_int32_t)))
      case (5)
        rname = "rocblas_gemm_strided_batched_ex"
        nbv = nb
        call rocblasCheck(rocblas_gemm_strided_batched_ex(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(rocblas_datatype_f64_r, c_int), int(m, c_int), int(sz_A, c_int64_t), d_B, &
            int(rocblas_datatype_f64_r, c_int), int(k, c_int), int(sz_B, c_int64_t), c_loc(sc_beta), d_C, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int), int(sz_C, c_int64_t), d_D, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int), int(sz_D, c_int64_t), int(nb, c_int), &
            int(rocblas_datatype_f64_r, c_int), int(rocblas_gemm_algo_standard, c_int), int(0, c_int32_t), &
            int(0, c_int32_t)))
      case (6)
        rname = "rocblas_gemm_strided_batched_ex_64"
        nbv = nb
        call rocblasCheck(rocblas_gemm_strided_batched_ex_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), int(sz_A, c_int64_t), &
            d_B, int(rocblas_datatype_f64_r, c_int), int(k, c_int64_t), int(sz_B, c_int64_t), c_loc(sc_beta), &
            d_C, int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), int(sz_C, c_int64_t), d_D, &
            int(rocblas_datatype_f64_r, c_int), int(m, c_int64_t), int(sz_D, c_int64_t), int(nb, c_int64_t), &
            int(rocblas_datatype_f64_r, c_int), int(rocblas_gemm_algo_standard, c_int), int(0, c_int32_t), &
            int(0, c_int32_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_D(1,1)), d_D, int(sz_D*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_D
          err = abs((h_D(i,b)) - e_D(i,b))
          if (err > tol*max(1.0_c_double, abs(e_D(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    call hipCheck(hipFree(p_D))
    call hipCheck(hipFree(d_D))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(h_C)
    deallocate(h_D)
    deallocate(e_D)
  end subroutine run_gemm_ex

end program rocblas_gemm_ex_variants
