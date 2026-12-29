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

! Calls every precision of rocBLAS trsm (strsm, dtrsm, ctrsm, ztrsm) in its
! plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms with side = left, uplo = lower, trans = transpose
! (conjugate transpose for c and z), a non-unit diagonal of 2 and alpha = 2
! (2 + i for c and z), one problem per batch entry. A holds the (conjugate)
! transpose of an upper triangular Am, so op(A) = Am; the strictly upper part of A
! is filled with 7 and must not be read. B is Am*Xt for a known Xt of small
! integers, so the solve is exact and B must equal alpha*Xt.

program rocblas_trsm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_trsm_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_strsm()
  call run_dtrsm()
  call run_ctrsm()
  call run_ztrsm()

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

  subroutine run_strsm()
    integer, parameter :: m = 3, n = 2
    integer, parameter :: sz_A = m*m
    integer, parameter :: sz_B = m*n
    real(c_float), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_float), allocatable, target :: h_B(:,:)
    real(c_float), allocatable :: e_B(:,:)
    type(c_ptr) :: d_B, p_B
    real(c_float), target :: sc_alpha
    real(c_float) :: alpha
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_float) :: Am(m, m), Xm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(e_B(sz_B, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*4_c_size_t, p_B)
    sc_alpha = real(2, c_float)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = real(0, c_float)
        do j = 1, m
          do i = 1, m
            if (i < j) then
              Am(i,j) = real(mod(i + j + b, 3) - 1, c_float)
              h_A((i-1)*m + j, b) = Am(i,j)
            else if (i == j) then
              Am(i,j) = real(2, c_float)
              h_A((i-1)*m + j, b) = Am(i,j)
            else
              h_A((i-1)*m + j, b) = real(7, c_float)
            end if
          end do
        end do
        do j = 1, n
          do i = 1, m
            Xm(i,j) = real(i - j + b, c_float)
          end do
        end do
        h_B(:,b) = reshape(matmul(Am, Xm), [m*n])
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_B((j-1)*m + i, b) = alpha*real(i - j + b, c_float)
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_strsm"
        nbv = 1
        call rocblasCheck(rocblas_strsm(handle, int(rocblas_side_left, c_int), int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_B, int(m, c_int)))
      case (2)
        rname = "rocblas_strsm_64"
        nbv = 1
        call rocblasCheck(rocblas_strsm_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), d_B, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_strsm_batched"
        nbv = nb
        call rocblasCheck(rocblas_strsm_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_A, &
            int(m, c_int), p_B, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_strsm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_strsm_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, &
            int(m, c_int64_t), p_B, int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_strsm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_strsm_strided_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), d_B, int(m, c_int), int(sz_B, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_strsm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_strsm_strided_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(m, c_int64_t), int(sz_B, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_B(1,1)), d_B, int(sz_B*nb, c_size_t)*4_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_B
          err = abs((h_B(i,b)) - e_B(i,b))
          if (err > tol*max(1.0_c_float, abs(e_B(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(e_B)
  end subroutine run_strsm

  subroutine run_dtrsm()
    integer, parameter :: m = 3, n = 2
    integer, parameter :: sz_A = m*m
    integer, parameter :: sz_B = m*n
    real(c_double), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    real(c_double), allocatable, target :: h_B(:,:)
    real(c_double), allocatable :: e_B(:,:)
    type(c_ptr) :: d_B, p_B
    real(c_double), target :: sc_alpha
    real(c_double) :: alpha
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    real(c_double) :: Am(m, m), Xm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(e_B(sz_B, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*8_c_size_t, p_B)
    sc_alpha = real(2, c_double)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = real(0, c_double)
        do j = 1, m
          do i = 1, m
            if (i < j) then
              Am(i,j) = real(mod(i + j + b, 3) - 1, c_double)
              h_A((i-1)*m + j, b) = Am(i,j)
            else if (i == j) then
              Am(i,j) = real(2, c_double)
              h_A((i-1)*m + j, b) = Am(i,j)
            else
              h_A((i-1)*m + j, b) = real(7, c_double)
            end if
          end do
        end do
        do j = 1, n
          do i = 1, m
            Xm(i,j) = real(i - j + b, c_double)
          end do
        end do
        h_B(:,b) = reshape(matmul(Am, Xm), [m*n])
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_B((j-1)*m + i, b) = alpha*real(i - j + b, c_double)
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dtrsm"
        nbv = 1
        call rocblasCheck(rocblas_dtrsm(handle, int(rocblas_side_left, c_int), int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_B, int(m, c_int)))
      case (2)
        rname = "rocblas_dtrsm_64"
        nbv = 1
        call rocblasCheck(rocblas_dtrsm_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), d_B, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_dtrsm_batched"
        nbv = nb
        call rocblasCheck(rocblas_dtrsm_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_A, &
            int(m, c_int), p_B, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dtrsm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dtrsm_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, &
            int(m, c_int64_t), p_B, int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dtrsm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dtrsm_strided_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), d_B, int(m, c_int), int(sz_B, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_dtrsm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dtrsm_strided_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(m, c_int64_t), int(sz_B, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_B(1,1)), d_B, int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_B
          err = abs((h_B(i,b)) - e_B(i,b))
          if (err > tol*max(1.0_c_double, abs(e_B(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(e_B)
  end subroutine run_dtrsm

  subroutine run_ctrsm()
    integer, parameter :: m = 3, n = 2
    integer, parameter :: sz_A = m*m
    integer, parameter :: sz_B = m*n
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_float_complex), allocatable, target :: h_B(:,:)
    complex(c_float_complex), allocatable :: e_B(:,:)
    type(c_ptr) :: d_B, p_B
    complex(c_float_complex), target :: sc_alpha
    complex(c_float_complex) :: alpha
    real(c_float), parameter :: tol = 1.0e-4_c_float
    real(c_float) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_float_complex) :: Am(m, m), Xm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(e_B(sz_B, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*8_c_size_t, p_B)
    sc_alpha = cmplx(2, 1, c_float)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = cmplx(0, 0, c_float)
        do j = 1, m
          do i = 1, m
            if (i < j) then
              Am(i,j) = cmplx(mod(i + j + b, 3) - 1, mod(i*j, 3) - 1, c_float)
              h_A((i-1)*m + j, b) = conjg(Am(i,j))
            else if (i == j) then
              Am(i,j) = cmplx(2, 0, c_float)
              h_A((i-1)*m + j, b) = conjg(Am(i,j))
            else
              h_A((i-1)*m + j, b) = cmplx(7, 7, c_float)
            end if
          end do
        end do
        do j = 1, n
          do i = 1, m
            Xm(i,j) = cmplx(i - j + b, j - b, c_float)
          end do
        end do
        h_B(:,b) = reshape(matmul(Am, Xm), [m*n])
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_B((j-1)*m + i, b) = alpha*cmplx(i - j + b, j - b, c_float)
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ctrsm"
        nbv = 1
        call rocblasCheck(rocblas_ctrsm(handle, int(rocblas_side_left, c_int), int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_B, int(m, c_int)))
      case (2)
        rname = "rocblas_ctrsm_64"
        nbv = 1
        call rocblasCheck(rocblas_ctrsm_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), d_B, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_ctrsm_batched"
        nbv = nb
        call rocblasCheck(rocblas_ctrsm_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_A, &
            int(m, c_int), p_B, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ctrsm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ctrsm_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, &
            int(m, c_int64_t), p_B, int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ctrsm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ctrsm_strided_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), d_B, int(m, c_int), int(sz_B, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ctrsm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ctrsm_strided_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(m, c_int64_t), int(sz_B, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_B(1,1)), d_B, int(sz_B*nb, c_size_t)*8_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_B
          err = abs((h_B(i,b)) - e_B(i,b))
          if (err > tol*max(1.0_c_float, abs(e_B(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(e_B)
  end subroutine run_ctrsm

  subroutine run_ztrsm()
    integer, parameter :: m = 3, n = 2
    integer, parameter :: sz_A = m*m
    integer, parameter :: sz_B = m*n
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
    complex(c_double_complex), allocatable, target :: h_B(:,:)
    complex(c_double_complex), allocatable :: e_B(:,:)
    type(c_ptr) :: d_B, p_B
    complex(c_double_complex), target :: sc_alpha
    complex(c_double_complex) :: alpha
    real(c_double), parameter :: tol = 1.0e-10_c_double
    real(c_double) :: err
    character(len=64) :: rname
    integer :: v, b, i, j, nbv
    complex(c_double_complex) :: Am(m, m), Xm(m, n)

    allocate(h_A(sz_A, nb))
    allocate(h_B(sz_B, nb))
    allocate(e_B(sz_B, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_B, int(sz_B*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_B, int(sz_B, c_size_t)*16_c_size_t, p_B)
    sc_alpha = cmplx(2, 1, c_double)
    alpha = (sc_alpha)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        Am = cmplx(0, 0, c_double)
        do j = 1, m
          do i = 1, m
            if (i < j) then
              Am(i,j) = cmplx(mod(i + j + b, 3) - 1, mod(i*j, 3) - 1, c_double)
              h_A((i-1)*m + j, b) = conjg(Am(i,j))
            else if (i == j) then
              Am(i,j) = cmplx(2, 0, c_double)
              h_A((i-1)*m + j, b) = conjg(Am(i,j))
            else
              h_A((i-1)*m + j, b) = cmplx(7, 7, c_double)
            end if
          end do
        end do
        do j = 1, n
          do i = 1, m
            Xm(i,j) = cmplx(i - j + b, j - b, c_double)
          end do
        end do
        h_B(:,b) = reshape(matmul(Am, Xm), [m*n])
      end do
      do b = 1, nb
        do j = 1, n
          do i = 1, m
            e_B((j-1)*m + i, b) = alpha*cmplx(i - j + b, j - b, c_double)
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B(1,1)), int(sz_B*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ztrsm"
        nbv = 1
        call rocblasCheck(rocblas_ztrsm(handle, int(rocblas_side_left, c_int), int(rocblas_fill_lower, c_int), &
            int(rocblas_operation_conjugate_transpose, c_int), int(rocblas_diagonal_non_unit, c_int), int(m, c_int), &
            int(n, c_int), c_loc(sc_alpha), d_A, int(m, c_int), d_B, int(m, c_int)))
      case (2)
        rname = "rocblas_ztrsm_64"
        nbv = 1
        call rocblasCheck(rocblas_ztrsm_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), d_B, int(m, c_int64_t)))
      case (3)
        rname = "rocblas_ztrsm_batched"
        nbv = nb
        call rocblasCheck(rocblas_ztrsm_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), p_A, &
            int(m, c_int), p_B, int(m, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ztrsm_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ztrsm_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), p_A, &
            int(m, c_int64_t), p_B, int(m, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ztrsm_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ztrsm_strided_batched(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int), int(n, c_int), c_loc(sc_alpha), d_A, &
            int(m, c_int), int(sz_A, c_int64_t), d_B, int(m, c_int), int(sz_B, c_int64_t), int(nb, c_int)))
      case (6)
        rname = "rocblas_ztrsm_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ztrsm_strided_batched_64(handle, int(rocblas_side_left, c_int), &
            int(rocblas_fill_lower, c_int), int(rocblas_operation_conjugate_transpose, c_int), &
            int(rocblas_diagonal_non_unit, c_int), int(m, c_int64_t), int(n, c_int64_t), c_loc(sc_alpha), d_A, &
            int(m, c_int64_t), int(sz_A, c_int64_t), d_B, int(m, c_int64_t), int(sz_B, c_int64_t), &
            int(nb, c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      call hipCheck(hipMemcpy(c_loc(h_B(1,1)), d_B, int(sz_B*nb, c_size_t)*16_c_size_t, hipMemcpyDeviceToHost))

      ! Check every batch entry the routine wrote
      do b = 1, nbv
        do i = 1, sz_B
          err = abs((h_B(i,b)) - e_B(i,b))
          if (err > tol*max(1.0_c_double, abs(e_B(i,b)))) call fail(rname, b, i, real(err, c_double))
        end do
      end do
    end do

    call hipCheck(hipFree(p_A))
    call hipCheck(hipFree(d_A))
    call hipCheck(hipFree(p_B))
    call hipCheck(hipFree(d_B))
    deallocate(h_A)
    deallocate(h_B)
    deallocate(e_B)
  end subroutine run_ztrsm

end program rocblas_trsm_variants
