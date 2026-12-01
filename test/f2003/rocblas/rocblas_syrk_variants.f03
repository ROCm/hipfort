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

! Calls every precision of rocBLAS syrk (ssyrk, dsyrk, csyrk, zsyrk) in its
! plain, ILP64 (_64), batched, batched_64, strided_batched and
! strided_batched_64 forms with uplo = upper and trans = none on a 3 x 2 matrix
! A, one problem per batch entry. Checks that the upper triangle of C holds
! alpha*A*A**T + beta*C and that the strictly lower triangle is unchanged.

program rocblas_syrk_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: nb = 3 ! batch count of the batched and strided batched forms
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocblas_syrk_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  call run_ssyrk()
  call run_dsyrk()
  call run_csyrk()
  call run_zsyrk()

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

  subroutine run_ssyrk()
    integer, parameter :: n = 3, k = 2
    integer, parameter :: sz_A = n*k
    integer, parameter :: sz_C = n*n
    real(c_float), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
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
    real(c_float) :: Am(n, k), Cm(n, n), Fm(n, n)

    allocate(h_A(sz_A, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*4_c_size_t, p_A)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*4_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*4_c_size_t, p_C)
    sc_alpha = real(2, c_float)
    alpha = (sc_alpha)
    sc_beta = real(1, c_float)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n*k
          h_A(i,b) = real(mod(i + b, 5) - 2, c_float)
        end do
        do j = 1, n
          do i = 1, n
            if (i == j) then
              h_C((j-1)*n + i, b) = real(mod(i + b, 4) - 1, c_float)
            else
              h_C((j-1)*n + i, b) = real(mod(i + 2*j + b, 4) - 1, c_float)
            end if
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [n, k])
        Cm = reshape(h_C(:,b), [n, n])
        Fm = alpha*matmul(Am, transpose(Am)) + beta*Cm
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              e_C((j-1)*n + i, b) = Fm(i,j)
            else
              e_C((j-1)*n + i, b) = Cm(i,j)
            end if
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*4_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_ssyrk"
        nbv = 1
        call rocblasCheck(rocblas_ssyrk(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), c_loc(sc_beta), d_C, int(n, c_int)))
      case (2)
        rname = "rocblas_ssyrk_64"
        nbv = 1
        call rocblasCheck(rocblas_ssyrk_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t)))
      case (3)
        rname = "rocblas_ssyrk_batched"
        nbv = nb
        call rocblasCheck(rocblas_ssyrk_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), p_A, &
            int(n, c_int), c_loc(sc_beta), p_C, int(n, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_ssyrk_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ssyrk_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), p_A, &
            int(n, c_int64_t), c_loc(sc_beta), p_C, int(n, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_ssyrk_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_ssyrk_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int), int(sz_C, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_ssyrk_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_ssyrk_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t), &
            int(sz_C, c_int64_t), int(nb, c_int64_t)))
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
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_ssyrk

  subroutine run_dsyrk()
    integer, parameter :: n = 3, k = 2
    integer, parameter :: sz_A = n*k
    integer, parameter :: sz_C = n*n
    real(c_double), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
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
    real(c_double) :: Am(n, k), Cm(n, n), Fm(n, n)

    allocate(h_A(sz_A, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*8_c_size_t, p_C)
    sc_alpha = real(2, c_double)
    alpha = (sc_alpha)
    sc_beta = real(1, c_double)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n*k
          h_A(i,b) = real(mod(i + b, 5) - 2, c_double)
        end do
        do j = 1, n
          do i = 1, n
            if (i == j) then
              h_C((j-1)*n + i, b) = real(mod(i + b, 4) - 1, c_double)
            else
              h_C((j-1)*n + i, b) = real(mod(i + 2*j + b, 4) - 1, c_double)
            end if
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [n, k])
        Cm = reshape(h_C(:,b), [n, n])
        Fm = alpha*matmul(Am, transpose(Am)) + beta*Cm
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              e_C((j-1)*n + i, b) = Fm(i,j)
            else
              e_C((j-1)*n + i, b) = Cm(i,j)
            end if
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_dsyrk"
        nbv = 1
        call rocblasCheck(rocblas_dsyrk(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), c_loc(sc_beta), d_C, int(n, c_int)))
      case (2)
        rname = "rocblas_dsyrk_64"
        nbv = 1
        call rocblasCheck(rocblas_dsyrk_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t)))
      case (3)
        rname = "rocblas_dsyrk_batched"
        nbv = nb
        call rocblasCheck(rocblas_dsyrk_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), p_A, &
            int(n, c_int), c_loc(sc_beta), p_C, int(n, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_dsyrk_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dsyrk_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), p_A, &
            int(n, c_int64_t), c_loc(sc_beta), p_C, int(n, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_dsyrk_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_dsyrk_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int), int(sz_C, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_dsyrk_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_dsyrk_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t), &
            int(sz_C, c_int64_t), int(nb, c_int64_t)))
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
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_dsyrk

  subroutine run_csyrk()
    integer, parameter :: n = 3, k = 2
    integer, parameter :: sz_A = n*k
    integer, parameter :: sz_C = n*n
    complex(c_float_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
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
    complex(c_float_complex) :: Am(n, k), Cm(n, n), Fm(n, n)

    allocate(h_A(sz_A, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*8_c_size_t, p_A)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*8_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*8_c_size_t, p_C)
    sc_alpha = cmplx(2, 1, c_float)
    alpha = (sc_alpha)
    sc_beta = cmplx(1, -1, c_float)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n*k
          h_A(i,b) = cmplx(mod(i + b, 5) - 2, mod(2*i + b, 3) - 1, c_float)
        end do
        do j = 1, n
          do i = 1, n
            if (i == j) then
              h_C((j-1)*n + i, b) = cmplx(mod(i + b, 4) - 1, 0, c_float)
            else
              h_C((j-1)*n + i, b) = cmplx(mod(i + 2*j + b, 4) - 1, mod(i + j, 3) - 1, c_float)
            end if
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [n, k])
        Cm = reshape(h_C(:,b), [n, n])
        Fm = alpha*matmul(Am, transpose(Am)) + beta*Cm
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              e_C((j-1)*n + i, b) = Fm(i,j)
            else
              e_C((j-1)*n + i, b) = Cm(i,j)
            end if
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*8_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_csyrk"
        nbv = 1
        call rocblasCheck(rocblas_csyrk(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), c_loc(sc_beta), d_C, int(n, c_int)))
      case (2)
        rname = "rocblas_csyrk_64"
        nbv = 1
        call rocblasCheck(rocblas_csyrk_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t)))
      case (3)
        rname = "rocblas_csyrk_batched"
        nbv = nb
        call rocblasCheck(rocblas_csyrk_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), p_A, &
            int(n, c_int), c_loc(sc_beta), p_C, int(n, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_csyrk_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_csyrk_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), p_A, &
            int(n, c_int64_t), c_loc(sc_beta), p_C, int(n, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_csyrk_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_csyrk_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int), int(sz_C, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_csyrk_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_csyrk_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t), &
            int(sz_C, c_int64_t), int(nb, c_int64_t)))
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
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_csyrk

  subroutine run_zsyrk()
    integer, parameter :: n = 3, k = 2
    integer, parameter :: sz_A = n*k
    integer, parameter :: sz_C = n*n
    complex(c_double_complex), allocatable, target :: h_A(:,:)
    type(c_ptr) :: d_A, p_A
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
    complex(c_double_complex) :: Am(n, k), Cm(n, n), Fm(n, n)

    allocate(h_A(sz_A, nb))
    allocate(h_C(sz_C, nb))
    allocate(e_C(sz_C, nb))
    call hipCheck(hipMalloc(d_A, int(sz_A*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_A, int(sz_A, c_size_t)*16_c_size_t, p_A)
    call hipCheck(hipMalloc(d_C, int(sz_C*nb, c_size_t)*16_c_size_t))
    call make_batch_ptrs(d_C, int(sz_C, c_size_t)*16_c_size_t, p_C)
    sc_alpha = cmplx(2, 1, c_double)
    alpha = (sc_alpha)
    sc_beta = cmplx(1, -1, c_double)
    beta = (sc_beta)

    do v = 1, 6
      ! Fresh inputs for every batch entry, and the expected result computed on the host
      do b = 1, nb
        do i = 1, n*k
          h_A(i,b) = cmplx(mod(i + b, 5) - 2, mod(2*i + b, 3) - 1, c_double)
        end do
        do j = 1, n
          do i = 1, n
            if (i == j) then
              h_C((j-1)*n + i, b) = cmplx(mod(i + b, 4) - 1, 0, c_double)
            else
              h_C((j-1)*n + i, b) = cmplx(mod(i + 2*j + b, 4) - 1, mod(i + j, 3) - 1, c_double)
            end if
          end do
        end do
      end do
      do b = 1, nb
        Am = reshape(h_A(:,b), [n, k])
        Cm = reshape(h_C(:,b), [n, n])
        Fm = alpha*matmul(Am, transpose(Am)) + beta*Cm
        do j = 1, n
          do i = 1, n
            if (i <= j) then
              e_C((j-1)*n + i, b) = Fm(i,j)
            else
              e_C((j-1)*n + i, b) = Cm(i,j)
            end if
          end do
        end do
      end do
      call hipCheck(hipMemcpy(d_A, c_loc(h_A(1,1)), int(sz_A*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C(1,1)), int(sz_C*nb, c_size_t)*16_c_size_t, hipMemcpyHostToDevice))

      select case (v)
      case (1)
        rname = "rocblas_zsyrk"
        nbv = 1
        call rocblasCheck(rocblas_zsyrk(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), c_loc(sc_beta), d_C, int(n, c_int)))
      case (2)
        rname = "rocblas_zsyrk_64"
        nbv = 1
        call rocblasCheck(rocblas_zsyrk_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t)))
      case (3)
        rname = "rocblas_zsyrk_batched"
        nbv = nb
        call rocblasCheck(rocblas_zsyrk_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), p_A, &
            int(n, c_int), c_loc(sc_beta), p_C, int(n, c_int), int(nb, c_int)))
      case (4)
        rname = "rocblas_zsyrk_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zsyrk_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), p_A, &
            int(n, c_int64_t), c_loc(sc_beta), p_C, int(n, c_int64_t), int(nb, c_int64_t)))
      case (5)
        rname = "rocblas_zsyrk_strided_batched"
        nbv = nb
        call rocblasCheck(rocblas_zsyrk_strided_batched(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int), int(k, c_int), c_loc(sc_alpha), d_A, &
            int(n, c_int), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int), int(sz_C, c_int64_t), &
            int(nb, c_int)))
      case (6)
        rname = "rocblas_zsyrk_strided_batched_64"
        nbv = nb
        call rocblasCheck(rocblas_zsyrk_strided_batched_64(handle, int(rocblas_fill_upper, c_int), &
            int(rocblas_operation_none, c_int), int(n, c_int64_t), int(k, c_int64_t), c_loc(sc_alpha), d_A, &
            int(n, c_int64_t), int(sz_A, c_int64_t), c_loc(sc_beta), d_C, int(n, c_int64_t), &
            int(sz_C, c_int64_t), int(nb, c_int64_t)))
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
    call hipCheck(hipFree(p_C))
    call hipCheck(hipFree(d_C))
    deallocate(h_A)
    deallocate(h_C)
    deallocate(e_C)
  end subroutine run_zsyrk

end program rocblas_syrk_variants
