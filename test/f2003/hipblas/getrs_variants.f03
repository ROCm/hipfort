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

! Calls every precision and form of hipblasXgetrs (s, d, c, z; plain, batched,
! strided batched) with n = 3, nrhs = 2. A holds the LU factors (L = I, U upper
! triangular) of P**T*U, with the row interchanges ipiv = 3, 3, 3 and 2, 2, 3 for
! the two batch entries; B = P**T*U*X_true is built on the host by applying the
! interchanges in reverse order, and the solution and the host info are checked.
! The batched form reads ipiv as one contiguous array with stride n.

program getrs_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'getrs_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    real(c_float), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    logical :: k_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    integer(c_int), target :: info
    real(c_float) :: S2(3,3), X2(3,2)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSgetrs", &
      "hipblasSgetrsBatched", &
      "hipblasSgetrsStridedBatched"]
    info = -1

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = real(i+j-b, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = real(1+mod(i+b,2), wp)
          else
            h_A(i+(j-1)*3,b) = real(0, wp)
          end if
        end do
      end do
      do i = 1, 3
        h_ipiv(i,b) = max(i, 4-b)
      end do
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 2
        do i = 1, 3
          X2(i,j) = real(i-j+b, wp)
        end do
      end do
      h_B(:,b) = reshape(matmul(S2, X2), [6])
      ! A is the LU factorization of P**T*U: undo the interchanges on the rows of B
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) h_B([i,l,i+3,l+3],b) = h_B([l,i,l+3,i+3],b)
      end do
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_B = h_B
    k_B = .true.
    do b = 1, batch_count
      do j = 1, 2
        do i = 1, 3
          e_B(i+(j-1)*3,b) = real(i-j+b, wp)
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
    call hipCheck(hipMalloc(d_ipiv, int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1))))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasSgetrs(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, d_ipiv, d_B, 3, c_loc(info)))
      case (2)
        call hipblasCheck(hipblasSgetrsBatched(handle, HIPBLAS_OP_N, 3, 2, d_A_p, 3, d_ipiv, d_B_p, 3, &
             c_loc(info), batch_count))
      case (3)
        call hipblasCheck(hipblasSgetrsStridedBatched(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, 9_c_int64_t, &
             d_ipiv, 3_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(info), batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_B(1,b)), d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_B), d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
          if (k_B(i,b) .and. abs(r_B(i,b) - e_B(i,b)) > tol*max(1.0_wp, abs(e_B(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": B(", i, ") of batch entry", b, &
                       " is", r_B(i,b), " instead of", e_B(i,b)
            call exit(1)
          end if
        end do
      end do
      if (info /= 0) then
        write(*,*) "FAILED! ", trim(names(f)), ": info = ", info
        call exit(1)
      end if
      info = -1
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    real(c_double), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    logical :: k_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    integer(c_int), target :: info
    real(c_double) :: S2(3,3), X2(3,2)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDgetrs", &
      "hipblasDgetrsBatched", &
      "hipblasDgetrsStridedBatched"]
    info = -1

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = real(i+j-b, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = real(1+mod(i+b,2), wp)
          else
            h_A(i+(j-1)*3,b) = real(0, wp)
          end if
        end do
      end do
      do i = 1, 3
        h_ipiv(i,b) = max(i, 4-b)
      end do
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 2
        do i = 1, 3
          X2(i,j) = real(i-j+b, wp)
        end do
      end do
      h_B(:,b) = reshape(matmul(S2, X2), [6])
      ! A is the LU factorization of P**T*U: undo the interchanges on the rows of B
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) h_B([i,l,i+3,l+3],b) = h_B([l,i,l+3,i+3],b)
      end do
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_B = h_B
    k_B = .true.
    do b = 1, batch_count
      do j = 1, 2
        do i = 1, 3
          e_B(i+(j-1)*3,b) = real(i-j+b, wp)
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
    call hipCheck(hipMalloc(d_ipiv, int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1))))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasDgetrs(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, d_ipiv, d_B, 3, c_loc(info)))
      case (2)
        call hipblasCheck(hipblasDgetrsBatched(handle, HIPBLAS_OP_N, 3, 2, d_A_p, 3, d_ipiv, d_B_p, 3, &
             c_loc(info), batch_count))
      case (3)
        call hipblasCheck(hipblasDgetrsStridedBatched(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, 9_c_int64_t, &
             d_ipiv, 3_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(info), batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_B(1,b)), d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_B), d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
          if (k_B(i,b) .and. abs(r_B(i,b) - e_B(i,b)) > tol*max(1.0_wp, abs(e_B(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": B(", i, ") of batch entry", b, &
                       " is", r_B(i,b), " instead of", e_B(i,b)
            call exit(1)
          end if
        end do
      end do
      if (info /= 0) then
        write(*,*) "FAILED! ", trim(names(f)), ": info = ", info
        call exit(1)
      end if
      info = -1
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    complex(c_float_complex), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    logical :: k_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    integer(c_int), target :: info
    complex(c_float_complex) :: S2(3,3), X2(3,2)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCgetrs", &
      "hipblasCgetrsBatched", &
      "hipblasCgetrsStridedBatched"]
    info = -1

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = cmplx(i+j-b, 1, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = cmplx(1+mod(i+b,2), 0, wp)
          else
            h_A(i+(j-1)*3,b) = cmplx(0, 0, wp)
          end if
        end do
      end do
      do i = 1, 3
        h_ipiv(i,b) = max(i, 4-b)
      end do
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 2
        do i = 1, 3
          X2(i,j) = cmplx(i-j+b, j, wp)
        end do
      end do
      h_B(:,b) = reshape(matmul(S2, X2), [6])
      ! A is the LU factorization of P**T*U: undo the interchanges on the rows of B
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) h_B([i,l,i+3,l+3],b) = h_B([l,i,l+3,i+3],b)
      end do
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_B = h_B
    k_B = .true.
    do b = 1, batch_count
      do j = 1, 2
        do i = 1, 3
          e_B(i+(j-1)*3,b) = cmplx(i-j+b, j, wp)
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
    call hipCheck(hipMalloc(d_ipiv, int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1))))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasCgetrs(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, d_ipiv, d_B, 3, c_loc(info)))
      case (2)
        call hipblasCheck(hipblasCgetrsBatched(handle, HIPBLAS_OP_N, 3, 2, d_A_p, 3, d_ipiv, d_B_p, 3, &
             c_loc(info), batch_count))
      case (3)
        call hipblasCheck(hipblasCgetrsStridedBatched(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, 9_c_int64_t, &
             d_ipiv, 3_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(info), batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_B(1,b)), d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_B), d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
          if (k_B(i,b) .and. abs(r_B(i,b) - e_B(i,b)) > tol*max(1.0_wp, abs(e_B(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": B(", i, ") of batch entry", b, &
                       " is", r_B(i,b), " instead of", e_B(i,b)
            call exit(1)
          end if
        end do
      end do
      if (info /= 0) then
        write(*,*) "FAILED! ", trim(names(f)), ": info = ", info
        call exit(1)
      end if
      info = -1
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 3
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    complex(c_double_complex), target :: h_B(6,batch_count), r_B(6,batch_count), e_B(6,batch_count)
    logical :: k_B(6,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    integer(c_int), target :: info
    complex(c_double_complex) :: S2(3,3), X2(3,2)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZgetrs", &
      "hipblasZgetrsBatched", &
      "hipblasZgetrsStridedBatched"]
    info = -1

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = cmplx(i+j-b, 1, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = cmplx(1+mod(i+b,2), 0, wp)
          else
            h_A(i+(j-1)*3,b) = cmplx(0, 0, wp)
          end if
        end do
      end do
      do i = 1, 3
        h_ipiv(i,b) = max(i, 4-b)
      end do
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 2
        do i = 1, 3
          X2(i,j) = cmplx(i-j+b, j, wp)
        end do
      end do
      h_B(:,b) = reshape(matmul(S2, X2), [6])
      ! A is the LU factorization of P**T*U: undo the interchanges on the rows of B
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) h_B([i,l,i+3,l+3],b) = h_B([l,i,l+3,i+3],b)
      end do
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_B = h_B
    k_B = .true.
    do b = 1, batch_count
      do j = 1, 2
        do i = 1, 3
          e_B(i+(j-1)*3,b) = cmplx(i-j+b, j, wp)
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
    call hipCheck(hipMalloc(d_ipiv, int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1))))
    call hipCheck(hipMalloc(d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZgetrs(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, d_ipiv, d_B, 3, c_loc(info)))
      case (2)
        call hipblasCheck(hipblasZgetrsBatched(handle, HIPBLAS_OP_N, 3, 2, d_A_p, 3, d_ipiv, d_B_p, 3, &
             c_loc(info), batch_count))
      case (3)
        call hipblasCheck(hipblasZgetrsStridedBatched(handle, HIPBLAS_OP_N, 3, 2, d_A, 3, 9_c_int64_t, &
             d_ipiv, 3_c_int64_t, d_B, 3, 6_c_int64_t, c_loc(info), batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) ncheck = 1
      if (any(f == [2])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_B(1,b)), d_B_b(b), int(6,c_size_t)*c_sizeof(h_B(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_B), d_B, int(6*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 6
          if (k_B(i,b) .and. abs(r_B(i,b) - e_B(i,b)) > tol*max(1.0_wp, abs(e_B(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": B(", i, ") of batch entry", b, &
                       " is", r_B(i,b), " instead of", e_B(i,b)
            call exit(1)
          end if
        end do
      end do
      if (info /= 0) then
        write(*,*) "FAILED! ", trim(names(f)), ": info = ", info
        call exit(1)
      end if
      info = -1
    end do

    call hipCheck(hipFree(d_A))
    do b = 1, batch_count
      call hipCheck(hipFree(d_A_b(b)))
    end do
    call hipCheck(hipFree(d_A_p))
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
  end subroutine run_z

end program getrs_variants
