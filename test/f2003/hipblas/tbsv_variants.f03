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

! Calls every precision and form of hipblasXtbsv (s, d, c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64): solves A*x = b for a 4 x 4
! upper triangular band matrix with one super-diagonal (lda = 3, the padding
! row holds junk), untransposed, where b = A*x_true is built on the host from a
! known x_true, and checks x against x_true. The _64 forms use a unit diagonal
! instead (the stored one, not 1, must be ignored) and are checked against the
! host back substitution of b.

program tbsv_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'tbsv_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_d()
  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_float), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    logical :: k_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_float) :: S2(4,4), xt(4)
    real(c_float) :: e_xn(4,batch_count), e_xu(4,batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasStbsv", &
      "hipblasStbsv_64", &
      "hipblasStbsvBatched", &
      "hipblasStbsvBatched_64", &
      "hipblasStbsvStridedBatched", &
      "hipblasStbsvStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 4
        h_A(1+(j-1)*3,b) = real(j+b, wp)
        h_A(2+(j-1)*3,b) = real(2+mod(j+b,2), wp)
        h_A(3+(j-1)*3,b) = real(99, wp)
      end do
      S2 = real(0, wp)
      do j = 1, 4
        do i = max(1,j-1), j
          S2(i,j) = h_A(2+i-j+(j-1)*3,b)
        end do
      end do
      do i = 1, 4
        xt(i) = real(i-b, wp)
      end do
      h_x(:,b) = matmul(S2, xt)
      do i = 1, 4
        S2(i,i) = real(1, wp)
      end do
      do i = 4, 1, -1
        e_xu(i,b) = h_x(i,b) - sum(S2(i,i+1:4)*e_xu(i+1:4,b))
      end do
    end do
    e_A = h_A
    e_x = h_x
    k_x = .true.
    do b = 1, batch_count
      do i = 1, 4
        e_x(i,b) = real(i-b, wp)
      end do
    end do
    e_xn = e_x

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasStbsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, d_x, 1))
      case (2)
        call hipblasCheck(hipblasStbsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        call hipblasCheck(hipblasStbsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A_p, 3, d_x_p, 1, batch_count))
      case (4)
        call hipblasCheck(hipblasStbsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A_p, 3_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasStbsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, 12_c_int64_t, d_x, 1, 4_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasStbsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, 12_c_int64_t, d_x, &
             1_c_int64_t, 4_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      ! The _64 forms use a unit diagonal, so the stored one must be ignored
      e_x = e_xn
      if (mod(f, 2) == 0) e_x = e_xu

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x(1,b)), d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x), d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 4
          if (k_x(i,b) .and. abs(r_x(i,b) - e_x(i,b)) > tol*max(1.0_wp, abs(e_x(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x(", i, ") of batch entry", b, &
                       " is", r_x(i,b), " instead of", e_x(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_double), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    logical :: k_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    real(c_double) :: S2(4,4), xt(4)
    real(c_double) :: e_xn(4,batch_count), e_xu(4,batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDtbsv", &
      "hipblasDtbsv_64", &
      "hipblasDtbsvBatched", &
      "hipblasDtbsvBatched_64", &
      "hipblasDtbsvStridedBatched", &
      "hipblasDtbsvStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 4
        h_A(1+(j-1)*3,b) = real(j+b, wp)
        h_A(2+(j-1)*3,b) = real(2+mod(j+b,2), wp)
        h_A(3+(j-1)*3,b) = real(99, wp)
      end do
      S2 = real(0, wp)
      do j = 1, 4
        do i = max(1,j-1), j
          S2(i,j) = h_A(2+i-j+(j-1)*3,b)
        end do
      end do
      do i = 1, 4
        xt(i) = real(i-b, wp)
      end do
      h_x(:,b) = matmul(S2, xt)
      do i = 1, 4
        S2(i,i) = real(1, wp)
      end do
      do i = 4, 1, -1
        e_xu(i,b) = h_x(i,b) - sum(S2(i,i+1:4)*e_xu(i+1:4,b))
      end do
    end do
    e_A = h_A
    e_x = h_x
    k_x = .true.
    do b = 1, batch_count
      do i = 1, 4
        e_x(i,b) = real(i-b, wp)
      end do
    end do
    e_xn = e_x

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDtbsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, d_x, 1))
      case (2)
        call hipblasCheck(hipblasDtbsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        call hipblasCheck(hipblasDtbsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A_p, 3, d_x_p, 1, batch_count))
      case (4)
        call hipblasCheck(hipblasDtbsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A_p, 3_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasDtbsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, 12_c_int64_t, d_x, 1, 4_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasDtbsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, 12_c_int64_t, d_x, &
             1_c_int64_t, 4_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      ! The _64 forms use a unit diagonal, so the stored one must be ignored
      e_x = e_xn
      if (mod(f, 2) == 0) e_x = e_xu

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x(1,b)), d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x), d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 4
          if (k_x(i,b) .and. abs(r_x(i,b) - e_x(i,b)) > tol*max(1.0_wp, abs(e_x(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x(", i, ") of batch entry", b, &
                       " is", r_x(i,b), " instead of", e_x(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_float_complex), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    logical :: k_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    complex(c_float_complex) :: S2(4,4), xt(4)
    complex(c_float_complex) :: e_xn(4,batch_count), e_xu(4,batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCtbsv", &
      "hipblasCtbsv_64", &
      "hipblasCtbsvBatched", &
      "hipblasCtbsvBatched_64", &
      "hipblasCtbsvStridedBatched", &
      "hipblasCtbsvStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 4
        h_A(1+(j-1)*3,b) = cmplx(j+b, j-2, wp)
        h_A(2+(j-1)*3,b) = cmplx(2+mod(j+b,2), 0, wp)
        h_A(3+(j-1)*3,b) = cmplx(99, -99, wp)
      end do
      S2 = cmplx(0, 0, wp)
      do j = 1, 4
        do i = max(1,j-1), j
          S2(i,j) = h_A(2+i-j+(j-1)*3,b)
        end do
      end do
      do i = 1, 4
        xt(i) = cmplx(i-b, i+1, wp)
      end do
      h_x(:,b) = matmul(S2, xt)
      do i = 1, 4
        S2(i,i) = cmplx(1, 0, wp)
      end do
      do i = 4, 1, -1
        e_xu(i,b) = h_x(i,b) - sum(S2(i,i+1:4)*e_xu(i+1:4,b))
      end do
    end do
    e_A = h_A
    e_x = h_x
    k_x = .true.
    do b = 1, batch_count
      do i = 1, 4
        e_x(i,b) = cmplx(i-b, i+1, wp)
      end do
    end do
    e_xn = e_x

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCtbsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, d_x, 1))
      case (2)
        call hipblasCheck(hipblasCtbsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        call hipblasCheck(hipblasCtbsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A_p, 3, d_x_p, 1, batch_count))
      case (4)
        call hipblasCheck(hipblasCtbsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A_p, 3_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasCtbsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, 12_c_int64_t, d_x, 1, 4_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasCtbsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, 12_c_int64_t, d_x, &
             1_c_int64_t, 4_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      ! The _64 forms use a unit diagonal, so the stored one must be ignored
      e_x = e_xn
      if (mod(f, 2) == 0) e_x = e_xu

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x(1,b)), d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x), d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 4
          if (k_x(i,b) .and. abs(r_x(i,b) - e_x(i,b)) > tol*max(1.0_wp, abs(e_x(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x(", i, ") of batch entry", b, &
                       " is", r_x(i,b), " instead of", e_x(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_A(12,batch_count), r_A(12,batch_count), e_A(12,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_double_complex), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    logical :: k_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    complex(c_double_complex) :: S2(4,4), xt(4)
    complex(c_double_complex) :: e_xn(4,batch_count), e_xu(4,batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZtbsv", &
      "hipblasZtbsv_64", &
      "hipblasZtbsvBatched", &
      "hipblasZtbsvBatched_64", &
      "hipblasZtbsvStridedBatched", &
      "hipblasZtbsvStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 4
        h_A(1+(j-1)*3,b) = cmplx(j+b, j-2, wp)
        h_A(2+(j-1)*3,b) = cmplx(2+mod(j+b,2), 0, wp)
        h_A(3+(j-1)*3,b) = cmplx(99, -99, wp)
      end do
      S2 = cmplx(0, 0, wp)
      do j = 1, 4
        do i = max(1,j-1), j
          S2(i,j) = h_A(2+i-j+(j-1)*3,b)
        end do
      end do
      do i = 1, 4
        xt(i) = cmplx(i-b, i+1, wp)
      end do
      h_x(:,b) = matmul(S2, xt)
      do i = 1, 4
        S2(i,i) = cmplx(1, 0, wp)
      end do
      do i = 4, 1, -1
        e_xu(i,b) = h_x(i,b) - sum(S2(i,i+1:4)*e_xu(i+1:4,b))
      end do
    end do
    e_A = h_A
    e_x = h_x
    k_x = .true.
    do b = 1, batch_count
      do i = 1, 4
        e_x(i,b) = cmplx(i-b, i+1, wp)
      end do
    end do
    e_xn = e_x

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(12,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(12*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(12,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZtbsv(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, d_x, 1))
      case (2)
        call hipblasCheck(hipblasZtbsv_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, d_x, 1_c_int64_t))
      case (3)
        call hipblasCheck(hipblasZtbsvBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A_p, 3, d_x_p, 1, batch_count))
      case (4)
        call hipblasCheck(hipblasZtbsvBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A_p, 3_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasZtbsvStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_NON_UNIT, 4, 1, d_A, 3, 12_c_int64_t, d_x, 1, 4_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasZtbsvStridedBatched_64(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_OP_N, &
             HIPBLAS_DIAG_UNIT, 4_c_int64_t, 1_c_int64_t, d_A, 3_c_int64_t, 12_c_int64_t, d_x, &
             1_c_int64_t, 4_c_int64_t, int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())
      ! The _64 forms use a unit diagonal, so the stored one must be ignored
      e_x = e_xn
      if (mod(f, 2) == 0) e_x = e_xu

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_x(1,b)), d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_x), d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 4
          if (k_x(i,b) .and. abs(r_x(i,b) - e_x(i,b)) > tol*max(1.0_wp, abs(e_x(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": x(", i, ") of batch entry", b, &
                       " is", r_x(i,b), " instead of", e_x(i,b)
            call exit(1)
          end if
        end do
      end do
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
  end subroutine run_z

end program tbsv_variants
