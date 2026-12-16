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

! Calls every precision and form of hipblasXtrtri (s, d, c, z; plain, batched,
! strided batched): invA := inv(A) for a 3 x 3 unit upper triangular matrix
! (junk below the diagonal, and 2 or 3 stored on the diagonal, which must not be
! read), and checks the strict upper triangle of invA against a host back
! substitution.

program trtri_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'trtri_variants' (Fortran 2003 interfaces) - "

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
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_float), target :: h_inv(9,batch_count), r_inv(9,batch_count), e_inv(9,batch_count)
    logical :: k_inv(9,batch_count)
    type(c_ptr) :: d_inv = c_null_ptr
    type(c_ptr) :: d_inv_p = c_null_ptr
    type(c_ptr), target :: d_inv_b(batch_count)
    real(c_float) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasStrtri", &
      "hipblasStrtriBatched", &
      "hipblasStrtriStridedBatched"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = real(i+j-b, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = real(2+mod(i+b,2), wp)
          else
            h_A(i+(j-1)*3,b) = real(99, wp)
          end if
        end do
      end do
      h_inv(:,b) = real(0, wp)
    end do
    e_A = h_A
    e_inv = h_inv
    k_inv = .true.
    do b = 1, batch_count
      S2 = real(0, wp)
      do j = 1, 3
        do i = 1, j
          S2(i,j) = h_A(i+(j-1)*3,b)
        end do
        ! unit diagonal: the stored 2 or 3 must not be read
        S2(j,j) = 1
      end do
      ! Columns of inv(A) by back substitution on the identity
      do j = 1, 3
        do i = 3, 1, -1
          t = real(0, wp)
          if (i == j) t = real(1, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        do i = 1, 3
          e_inv(i+(j-1)*3,b) = z(i)
          ! only the strict upper triangle of invA is defined (unit diagonal)
          if (i >= j) k_inv(i+(j-1)*3,b) = .false.
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(9,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1))))
    end do
    call hipCheck(hipMalloc(d_inv_p, int(batch_count,c_size_t)*c_sizeof(d_inv_b(1))))
    call hipCheck(hipMemcpy(d_inv_p, c_loc(d_inv_b), int(batch_count,c_size_t)*c_sizeof(d_inv_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_inv, c_loc(h_inv), int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_inv_b(b), c_loc(h_inv(1,b)), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasStrtri(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, 3, d_A, &
             3, d_inv, 3))
      case (2)
        call hipblasCheck(hipblasStrtriBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, &
             3, d_A_p, 3, d_inv_p, 3, batch_count))
      case (3)
        call hipblasCheck(hipblasStrtriStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, &
             HIPBLAS_DIAG_UNIT, 3, d_A, 3, 9_c_int64_t, d_inv, 3, 9_c_int64_t, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_inv(1,b)), d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_inv), d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_inv(i,b) .and. abs(r_inv(i,b) - e_inv(i,b)) > tol*max(1.0_wp, abs(e_inv(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": invA(", i, ") of batch entry", b, &
                       " is", r_inv(i,b), " instead of", e_inv(i,b)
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
    call hipCheck(hipFree(d_inv))
    do b = 1, batch_count
      call hipCheck(hipFree(d_inv_b(b)))
    end do
    call hipCheck(hipFree(d_inv_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    real(c_double), target :: h_inv(9,batch_count), r_inv(9,batch_count), e_inv(9,batch_count)
    logical :: k_inv(9,batch_count)
    type(c_ptr) :: d_inv = c_null_ptr
    type(c_ptr) :: d_inv_p = c_null_ptr
    type(c_ptr), target :: d_inv_b(batch_count)
    real(c_double) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDtrtri", &
      "hipblasDtrtriBatched", &
      "hipblasDtrtriStridedBatched"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = real(i+j-b, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = real(2+mod(i+b,2), wp)
          else
            h_A(i+(j-1)*3,b) = real(99, wp)
          end if
        end do
      end do
      h_inv(:,b) = real(0, wp)
    end do
    e_A = h_A
    e_inv = h_inv
    k_inv = .true.
    do b = 1, batch_count
      S2 = real(0, wp)
      do j = 1, 3
        do i = 1, j
          S2(i,j) = h_A(i+(j-1)*3,b)
        end do
        ! unit diagonal: the stored 2 or 3 must not be read
        S2(j,j) = 1
      end do
      ! Columns of inv(A) by back substitution on the identity
      do j = 1, 3
        do i = 3, 1, -1
          t = real(0, wp)
          if (i == j) t = real(1, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        do i = 1, 3
          e_inv(i+(j-1)*3,b) = z(i)
          ! only the strict upper triangle of invA is defined (unit diagonal)
          if (i >= j) k_inv(i+(j-1)*3,b) = .false.
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(9,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1))))
    end do
    call hipCheck(hipMalloc(d_inv_p, int(batch_count,c_size_t)*c_sizeof(d_inv_b(1))))
    call hipCheck(hipMemcpy(d_inv_p, c_loc(d_inv_b), int(batch_count,c_size_t)*c_sizeof(d_inv_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_inv, c_loc(h_inv), int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_inv_b(b), c_loc(h_inv(1,b)), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDtrtri(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, 3, d_A, &
             3, d_inv, 3))
      case (2)
        call hipblasCheck(hipblasDtrtriBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, &
             3, d_A_p, 3, d_inv_p, 3, batch_count))
      case (3)
        call hipblasCheck(hipblasDtrtriStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, &
             HIPBLAS_DIAG_UNIT, 3, d_A, 3, 9_c_int64_t, d_inv, 3, 9_c_int64_t, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_inv(1,b)), d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_inv), d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_inv(i,b) .and. abs(r_inv(i,b) - e_inv(i,b)) > tol*max(1.0_wp, abs(e_inv(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": invA(", i, ") of batch entry", b, &
                       " is", r_inv(i,b), " instead of", e_inv(i,b)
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
    call hipCheck(hipFree(d_inv))
    do b = 1, batch_count
      call hipCheck(hipFree(d_inv_b(b)))
    end do
    call hipCheck(hipFree(d_inv_p))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_float_complex), target :: h_inv(9,batch_count), r_inv(9,batch_count), e_inv(9,batch_count)
    logical :: k_inv(9,batch_count)
    type(c_ptr) :: d_inv = c_null_ptr
    type(c_ptr) :: d_inv_p = c_null_ptr
    type(c_ptr), target :: d_inv_b(batch_count)
    complex(c_float_complex) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCtrtri", &
      "hipblasCtrtriBatched", &
      "hipblasCtrtriStridedBatched"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = cmplx(i+j-b, 1, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = cmplx(2+mod(i+b,2), 0, wp)
          else
            h_A(i+(j-1)*3,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
      h_inv(:,b) = cmplx(0, 0, wp)
    end do
    e_A = h_A
    e_inv = h_inv
    k_inv = .true.
    do b = 1, batch_count
      S2 = cmplx(0, 0, wp)
      do j = 1, 3
        do i = 1, j
          S2(i,j) = h_A(i+(j-1)*3,b)
        end do
        ! unit diagonal: the stored 2 or 3 must not be read
        S2(j,j) = 1
      end do
      ! Columns of inv(A) by back substitution on the identity
      do j = 1, 3
        do i = 3, 1, -1
          t = cmplx(0, 0, wp)
          if (i == j) t = cmplx(1, 0, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        do i = 1, 3
          e_inv(i+(j-1)*3,b) = z(i)
          ! only the strict upper triangle of invA is defined (unit diagonal)
          if (i >= j) k_inv(i+(j-1)*3,b) = .false.
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(9,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1))))
    end do
    call hipCheck(hipMalloc(d_inv_p, int(batch_count,c_size_t)*c_sizeof(d_inv_b(1))))
    call hipCheck(hipMemcpy(d_inv_p, c_loc(d_inv_b), int(batch_count,c_size_t)*c_sizeof(d_inv_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_inv, c_loc(h_inv), int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_inv_b(b), c_loc(h_inv(1,b)), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCtrtri(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, 3, d_A, &
             3, d_inv, 3))
      case (2)
        call hipblasCheck(hipblasCtrtriBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, &
             3, d_A_p, 3, d_inv_p, 3, batch_count))
      case (3)
        call hipblasCheck(hipblasCtrtriStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, &
             HIPBLAS_DIAG_UNIT, 3, d_A, 3, 9_c_int64_t, d_inv, 3, 9_c_int64_t, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_inv(1,b)), d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_inv), d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_inv(i,b) .and. abs(r_inv(i,b) - e_inv(i,b)) > tol*max(1.0_wp, abs(e_inv(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": invA(", i, ") of batch entry", b, &
                       " is", r_inv(i,b), " instead of", e_inv(i,b)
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
    call hipCheck(hipFree(d_inv))
    do b = 1, batch_count
      call hipCheck(hipFree(d_inv_b(b)))
    end do
    call hipCheck(hipFree(d_inv_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_double_complex), target :: h_inv(9,batch_count), r_inv(9,batch_count), e_inv(9,batch_count)
    logical :: k_inv(9,batch_count)
    type(c_ptr) :: d_inv = c_null_ptr
    type(c_ptr) :: d_inv_p = c_null_ptr
    type(c_ptr), target :: d_inv_b(batch_count)
    complex(c_double_complex) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZtrtri", &
      "hipblasZtrtriBatched", &
      "hipblasZtrtriStridedBatched"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = cmplx(i+j-b, 1, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = cmplx(2+mod(i+b,2), 0, wp)
          else
            h_A(i+(j-1)*3,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
      h_inv(:,b) = cmplx(0, 0, wp)
    end do
    e_A = h_A
    e_inv = h_inv
    k_inv = .true.
    do b = 1, batch_count
      S2 = cmplx(0, 0, wp)
      do j = 1, 3
        do i = 1, j
          S2(i,j) = h_A(i+(j-1)*3,b)
        end do
        ! unit diagonal: the stored 2 or 3 must not be read
        S2(j,j) = 1
      end do
      ! Columns of inv(A) by back substitution on the identity
      do j = 1, 3
        do i = 3, 1, -1
          t = cmplx(0, 0, wp)
          if (i == j) t = cmplx(1, 0, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        do i = 1, 3
          e_inv(i+(j-1)*3,b) = z(i)
          ! only the strict upper triangle of invA is defined (unit diagonal)
          if (i >= j) k_inv(i+(j-1)*3,b) = .false.
        end do
      end do
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_A, int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_A_b(b), int(9,c_size_t)*c_sizeof(h_A(1,1))))
    end do
    call hipCheck(hipMalloc(d_A_p, int(batch_count,c_size_t)*c_sizeof(d_A_b(1))))
    call hipCheck(hipMemcpy(d_A_p, c_loc(d_A_b), int(batch_count,c_size_t)*c_sizeof(d_A_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1))))
    end do
    call hipCheck(hipMalloc(d_inv_p, int(batch_count,c_size_t)*c_sizeof(d_inv_b(1))))
    call hipCheck(hipMemcpy(d_inv_p, c_loc(d_inv_b), int(batch_count,c_size_t)*c_sizeof(d_inv_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_inv, c_loc(h_inv), int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_inv_b(b), c_loc(h_inv(1,b)), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZtrtri(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, 3, d_A, &
             3, d_inv, 3))
      case (2)
        call hipblasCheck(hipblasZtrtriBatched(handle, HIPBLAS_FILL_MODE_UPPER, HIPBLAS_DIAG_UNIT, &
             3, d_A_p, 3, d_inv_p, 3, batch_count))
      case (3)
        call hipblasCheck(hipblasZtrtriStridedBatched(handle, HIPBLAS_FILL_MODE_UPPER, &
             HIPBLAS_DIAG_UNIT, 3, d_A, 3, 9_c_int64_t, d_inv, 3, 9_c_int64_t, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_inv(1,b)), d_inv_b(b), int(9,c_size_t)*c_sizeof(h_inv(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_inv), d_inv, int(9*batch_count,c_size_t)*c_sizeof(h_inv(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_inv(i,b) .and. abs(r_inv(i,b) - e_inv(i,b)) > tol*max(1.0_wp, abs(e_inv(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": invA(", i, ") of batch entry", b, &
                       " is", r_inv(i,b), " instead of", e_inv(i,b)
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
    call hipCheck(hipFree(d_inv))
    do b = 1, batch_count
      call hipCheck(hipFree(d_inv_b(b)))
    end do
    call hipCheck(hipFree(d_inv_p))
  end subroutine run_z

end program trtri_variants
