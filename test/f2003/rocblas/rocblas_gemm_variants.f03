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

! Calls every precision of rocBLAS gemm (hgemm, sgemm, dgemm, cgemm, zgemm) in
! its plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms on 3 x 4 by 4 x 2 matrices of small integers, one
! problem per batch entry, and checks C = alpha*A*B + beta*C against the host
! result. The half precision data are non-negative integers and the result
! stays below 2048, so it is exact.

program rocblas_gemm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_gemm_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_hgemm()
  call run_sgemm()
  call run_dgemm()
  call run_cgemm()
  call run_zgemm()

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

  ! IEEE half precision bits of a non-negative real that half represents exactly
  elemental function r2h(r) result(h)
    real(c_float), intent(in) :: r
    integer(c_int16_t) :: h
    integer :: e, m
    if (r == 0.0_c_float) then
      h = 0_c_int16_t
    else
      e = exponent(r) - 1
      m = nint((r/2.0_c_float**e - 1.0_c_float)*1024.0_c_float)
      h = int((e + 15)*1024 + m, c_int16_t)
    end if
  end function r2h

  ! Value of IEEE half precision bits
  elemental function h2r(h) result(r)
    integer(c_int16_t), intent(in) :: h
    real(c_float) :: r
    integer :: bits, e, m
    bits = iand(int(h), 65535)
    e = iand(ishft(bits, -10), 31)
    m = iand(bits, 1023)
    if (e == 0) then
      r = real(m, c_float)*2.0_c_float**(-24)
    else
      r = (1.0_c_float + real(m, c_float)/1024.0_c_float)*2.0_c_float**(e - 15)
    end if
    if (btest(bits, 15)) r = -r
  end function h2r

  subroutine run_hgemm()
    integer, parameter :: m = 3, n = 2, k = 4
    integer, parameter :: sz_A = m*k
    integer, parameter :: sz_B = k*n
    integer, parameter :: sz_C = m*n
    integer(c_int16_t), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    integer(c_int16_t), allocatable, target :: h_B(:,:)
    type(c_ptr) :: d_B, p_B
    integer(c_int16_t), allocatable, target :: h_C(:,:)
    real(c_float), allocatable :: e_C(:,:)
    type(c_ptr) :: d_C, p_C
    integer(c_int16_t), target :: sc_alpha
    real(c_float) :: alpha
    integer(c_int16_t), target :: sc_beta
    real(c_float) :: beta
    real(c_float), parameter :: tol = 1.0e-3_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_float) :: Am(m, k), Bm(k, n), Cm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*2_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*2_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*2_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*2_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*2_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*2_c_size_t, p_C)
    sc_alpha = r2h(real(2, c_float))
    alpha = h2r(sc_alpha)
    sc_beta = r2h(real(1, c_float))
    beta = h2r(sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, k
          do i = 1, m
            h_A((j-1)*m + i, b) = r2h(real(mod(i + j + b, 3), c_float))
          end do
        end do
        do j = 1, n
          do i = 1, k
            h_B((j-1)*k + i, b) = r2h(real(mod(2*i + j + b, 3), c_float))
          end do
        end do
        do j = 1, n
          do i = 1, m
            h_C((j-1)*m + i, b) = r2h(real(mod(i + b, 4), c_float))
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape(h2r(h_A(:,b)), [m, k])
        Bm = reshape(h2r(h_B(:,b)), [k, n])
        Cm = reshape(h2r(h_C(:,b)), [m, n])
        e_C(:,b) = reshape(alpha*matmul(Am, Bm) + beta*Cm, [m*n])
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*2_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_hgemm"
        nbv = 1
        call rocblasCheck(rocblas_hgemm(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), d_B, int(k, c_int), c_loc(sc_beta), d_C, int(m, c_int)))
      case (2)
        rname = "rocblas_hgemm_64"
        nbv = 1
        call rocblasCheck(rocblas_hgemm_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), d_B, int(k, c_int64_t), c_loc(sc_beta), d_C, &
            int(m, c_int64_t)))
      case (3)
        rname = "rocblas_hgemm_batched"
        nbv = nb
        call rocblasCheck(rocblas_hgemm_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            p_A, int(m, c_int), p_B, int(k, c_int), c_loc(sc_beta), p_C, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_hgemm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_hgemm_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), p_A, int(m, c_int64_t), p_B, int(k, c_int64_t), c_loc(sc_beta), p_C, &
            int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_hgemm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_hgemm_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), int(sz_A, c_int64_t), d_B, int(k, c_int), int(sz_B, c_int64_t), &
            c_loc(sc_beta), d_C, int(m, c_int), int(sz_C, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_hgemm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_hgemm_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(k, c_int64_t), &
            int(sz_B, c_int64_t), c_loc(sc_beta), d_C, int(m, c_int64_t), int(sz_C, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1,1)), d_C, int(sz_C*nb, c_size_t)*2_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_C
          err = abs(h2r(h_C(i,b)) - e_C(i,b))
          if (err > tol*max(1.0_c_float, abs(e_C(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_hgemm

  subroutine run_sgemm()
    integer, parameter :: m = 3, n = 2, k = 4
    integer, parameter :: sz_A = m*k
    integer, parameter :: sz_B = k*n
    integer, parameter :: sz_C = m*n
    real(c_float), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_float), allocatable, target :: h_B(:,:)
    type(c_ptr) :: d_B, p_B
    real(c_float), allocatable, target :: h_C(:,:)
    real(c_float), allocatable :: e_C(:,:)
    type(c_ptr) :: d_C, p_C
    real(c_float), target :: sc_alpha
    real(c_float) :: alpha
    real(c_float), target :: sc_beta
    real(c_float) :: beta
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_float) :: Am(m, k), Bm(k, n), Cm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*4_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*4_c_size_t, p_C)
    sc_alpha = real(2, c_float)
    alpha = (sc_alpha)
    sc_beta = real(1, c_float)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, k
          do i = 1, m
            h_A((j-1)*m + i, b) = real(mod(i + j + b, 3), c_float)
          end do
        end do
        do j = 1, n
          do i = 1, k
            h_B((j-1)*k + i, b) = real(mod(2*i + j + b, 3), c_float)
          end do
        end do
        do j = 1, n
          do i = 1, m
            h_C((j-1)*m + i, b) = real(mod(i + b, 4), c_float)
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape((h_A(:,b)), [m, k])
        Bm = reshape((h_B(:,b)), [k, n])
        Cm = reshape((h_C(:,b)), [m, n])
        e_C(:,b) = reshape(alpha*matmul(Am, Bm) + beta*Cm, [m*n])
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_sgemm"
        nbv = 1
        call rocblasCheck(rocblas_sgemm(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), d_B, int(k, c_int), c_loc(sc_beta), d_C, int(m, c_int)))
      case (2)
        rname = "rocblas_sgemm_64"
        nbv = 1
        call rocblasCheck(rocblas_sgemm_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), d_B, int(k, c_int64_t), c_loc(sc_beta), d_C, &
            int(m, c_int64_t)))
      case (3)
        rname = "rocblas_sgemm_batched"
        nbv = nb
        call rocblasCheck(rocblas_sgemm_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            p_A, int(m, c_int), p_B, int(k, c_int), c_loc(sc_beta), p_C, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_sgemm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sgemm_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), p_A, int(m, c_int64_t), p_B, int(k, c_int64_t), c_loc(sc_beta), p_C, &
            int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_sgemm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_sgemm_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), int(sz_A, c_int64_t), d_B, int(k, c_int), int(sz_B, c_int64_t), &
            c_loc(sc_beta), d_C, int(m, c_int), int(sz_C, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_sgemm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_sgemm_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(k, c_int64_t), &
            int(sz_B, c_int64_t), c_loc(sc_beta), d_C, int(m, c_int64_t), int(sz_C, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1,1)), d_C, int(sz_C*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_C
          err = abs((h_C(i,b)) - e_C(i,b))
          if (err > tol*max(1.0_c_float, abs(e_C(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_sgemm

  subroutine run_dgemm()
    integer, parameter :: m = 3, n = 2, k = 4
    integer, parameter :: sz_A = m*k
    integer, parameter :: sz_B = k*n
    integer, parameter :: sz_C = m*n
    real(c_double), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_double), allocatable, target :: h_B(:,:)
    type(c_ptr) :: d_B, p_B
    real(c_double), allocatable, target :: h_C(:,:)
    real(c_double), allocatable :: e_C(:,:)
    type(c_ptr) :: d_C, p_C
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
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*8_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*8_c_size_t, p_C)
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
      end do
      do b = 1, nb
        Am = reshape((h_A(:,b)), [m, k])
        Bm = reshape((h_B(:,b)), [k, n])
        Cm = reshape((h_C(:,b)), [m, n])
        e_C(:,b) = reshape(alpha*matmul(Am, Bm) + beta*Cm, [m*n])
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dgemm"
        nbv = 1
        call rocblasCheck(rocblas_dgemm(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), d_B, int(k, c_int), c_loc(sc_beta), d_C, int(m, c_int)))
      case (2)
        rname = "rocblas_dgemm_64"
        nbv = 1
        call rocblasCheck(rocblas_dgemm_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), d_B, int(k, c_int64_t), c_loc(sc_beta), d_C, &
            int(m, c_int64_t)))
      case (3)
        rname = "rocblas_dgemm_batched"
        nbv = nb
        call rocblasCheck(rocblas_dgemm_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            p_A, int(m, c_int), p_B, int(k, c_int), c_loc(sc_beta), p_C, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dgemm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dgemm_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), p_A, int(m, c_int64_t), p_B, int(k, c_int64_t), c_loc(sc_beta), p_C, &
            int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dgemm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dgemm_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), int(sz_A, c_int64_t), d_B, int(k, c_int), int(sz_B, c_int64_t), &
            c_loc(sc_beta), d_C, int(m, c_int), int(sz_C, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_dgemm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dgemm_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(k, c_int64_t), &
            int(sz_B, c_int64_t), c_loc(sc_beta), d_C, int(m, c_int64_t), int(sz_C, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1,1)), d_C, int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_C
          err = abs((h_C(i,b)) - e_C(i,b))
          if (err > tol*max(1.0_c_double, abs(e_C(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_dgemm

  subroutine run_cgemm()
    integer, parameter :: m = 3, n = 2, k = 4
    integer, parameter :: sz_A = m*k
    integer, parameter :: sz_B = k*n
    integer, parameter :: sz_C = m*n
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_float_complex), allocatable, target :: h_B(:,:)
    type(c_ptr) :: d_B, p_B
    complex(c_float_complex), allocatable, target :: h_C(:,:)
    complex(c_float_complex), allocatable :: e_C(:,:)
    type(c_ptr) :: d_C, p_C
    complex(c_float_complex), target :: sc_alpha
    complex(c_float_complex) :: alpha
    complex(c_float_complex), target :: sc_beta
    complex(c_float_complex) :: beta
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_float_complex) :: Am(m, k), Bm(k, n), Cm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*8_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*8_c_size_t, p_C)
    sc_alpha = cmplx(2, 1, c_float)
    alpha = (sc_alpha)
    sc_beta = cmplx(1, -1, c_float)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, k
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + j + b, 3), mod(i*j, 3) - 1, c_float)
          end do
        end do
        do j = 1, n
          do i = 1, k
            h_B((j-1)*k + i, b) = cmplx(mod(2*i + j + b, 3), 1 - mod(i + j, 3), c_float)
          end do
        end do
        do j = 1, n
          do i = 1, m
            h_C((j-1)*m + i, b) = cmplx(mod(i + b, 4), mod(j, 2), c_float)
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape((h_A(:,b)), [m, k])
        Bm = reshape((h_B(:,b)), [k, n])
        Cm = reshape((h_C(:,b)), [m, n])
        e_C(:,b) = reshape(alpha*matmul(Am, Bm) + beta*Cm, [m*n])
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_cgemm"
        nbv = 1
        call rocblasCheck(rocblas_cgemm(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), d_B, int(k, c_int), c_loc(sc_beta), d_C, int(m, c_int)))
      case (2)
        rname = "rocblas_cgemm_64"
        nbv = 1
        call rocblasCheck(rocblas_cgemm_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), d_B, int(k, c_int64_t), c_loc(sc_beta), d_C, &
            int(m, c_int64_t)))
      case (3)
        rname = "rocblas_cgemm_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgemm_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            p_A, int(m, c_int), p_B, int(k, c_int), c_loc(sc_beta), p_C, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_cgemm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgemm_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), p_A, int(m, c_int64_t), p_B, int(k, c_int64_t), c_loc(sc_beta), p_C, &
            int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_cgemm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_cgemm_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), int(sz_A, c_int64_t), d_B, int(k, c_int), int(sz_B, c_int64_t), &
            c_loc(sc_beta), d_C, int(m, c_int), int(sz_C, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_cgemm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_cgemm_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(k, c_int64_t), &
            int(sz_B, c_int64_t), c_loc(sc_beta), d_C, int(m, c_int64_t), int(sz_C, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1,1)), d_C, int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_C
          err = abs((h_C(i,b)) - e_C(i,b))
          if (err > tol*max(1.0_c_float, abs(e_C(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_cgemm

  subroutine run_zgemm()
    integer, parameter :: m = 3, n = 2, k = 4
    integer, parameter :: sz_A = m*k
    integer, parameter :: sz_B = k*n
    integer, parameter :: sz_C = m*n
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_double_complex), allocatable, target :: h_B(:,:)
    type(c_ptr) :: d_B, p_B
    complex(c_double_complex), allocatable, target :: h_C(:,:)
    complex(c_double_complex), allocatable :: e_C(:,:)
    type(c_ptr) :: d_C, p_C
    complex(c_double_complex), target :: sc_alpha
    complex(c_double_complex) :: alpha
    complex(c_double_complex), target :: sc_beta
    complex(c_double_complex) :: beta
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_double_complex) :: Am(m, k), Bm(k, n), Cm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*16_c_size_t, p_B)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*16_c_size_t, p_C)
    sc_alpha = cmplx(2, 1, c_double)
    alpha = (sc_alpha)
    sc_beta = cmplx(1, -1, c_double)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do j = 1, k
          do i = 1, m
            h_A((j-1)*m + i, b) = cmplx(mod(i + j + b, 3), mod(i*j, 3) - 1, c_double)
          end do
        end do
        do j = 1, n
          do i = 1, k
            h_B((j-1)*k + i, b) = cmplx(mod(2*i + j + b, 3), 1 - mod(i + j, 3), c_double)
          end do
        end do
        do j = 1, n
          do i = 1, m
            h_C((j-1)*m + i, b) = cmplx(mod(i + b, 4), mod(j, 2), c_double)
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape((h_A(:,b)), [m, k])
        Bm = reshape((h_B(:,b)), [k, n])
        Cm = reshape((h_C(:,b)), [m, n])
        e_C(:,b) = reshape(alpha*matmul(Am, Bm) + beta*Cm, [m*n])
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zgemm"
        nbv = 1
        call rocblasCheck(rocblas_zgemm(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), d_B, int(k, c_int), c_loc(sc_beta), d_C, int(m, c_int)))
      case (2)
        rname = "rocblas_zgemm_64"
        nbv = 1
        call rocblasCheck(rocblas_zgemm_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), d_B, int(k, c_int64_t), c_loc(sc_beta), d_C, &
            int(m, c_int64_t)))
      case (3)
        rname = "rocblas_zgemm_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgemm_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            p_A, int(m, c_int), p_B, int(k, c_int), c_loc(sc_beta), p_C, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_zgemm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgemm_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), p_A, int(m, c_int64_t), p_B, int(k, c_int64_t), c_loc(sc_beta), p_C, &
            int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_zgemm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zgemm_strided_batched(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), &
            d_A, int(m, c_int), int(sz_A, c_int64_t), d_B, int(k, c_int), int(sz_B, c_int64_t), &
            c_loc(sc_beta), d_C, int(m, c_int), int(sz_C, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_zgemm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zgemm_strided_batched_64(handle, int(rocblas_operation_none, c_int), &
            int(rocblas_operation_none, c_int), int(m, c_int64_t), int(n, c_int64_t), int(k, c_int64_t), &
            c_loc(sc_alpha), d_A, int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(k, c_int64_t), &
            int(sz_B, c_int64_t), c_loc(sc_beta), d_C, int(m, c_int64_t), int(sz_C, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_C(1,1)), d_C, int(sz_C*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_C
          err = abs((h_C(i,b)) - e_C(i,b))
          if (err > tol*max(1.0_c_double, abs(e_C(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_zgemm

end program rocblas_gemm_variants
