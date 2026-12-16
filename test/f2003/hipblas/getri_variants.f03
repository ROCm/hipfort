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

! Calls hipblasXgetriBatched in every precision (s, d, c, z): C := inv(A) out of
! place, where A holds the LU factors (L = I, U upper triangular) of P**T*U with
! the row interchanges ipiv = 3, 3, 3 and 2, 2, 3 for the two batch entries.
! Checks all of C against inv(U)*P, a host back substitution followed by the
! column interchanges in reverse order, and the device info array.

program getri_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'getri_variants' (Fortran 2003 interfaces) - "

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
    integer, parameter :: nforms = 1
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_float), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    real(c_float), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    integer(c_int), target :: h_info(1,batch_count), r_info(1,batch_count), e_info(1,batch_count)
    logical :: k_info(1,batch_count)
    type(c_ptr) :: d_info = c_null_ptr
    real(c_float) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasSgetriBatched"]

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
      h_C(:,b) = real(0, wp)
      h_info(1,b) = -1
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_C = h_C
    k_C = .true.
    e_info = h_info
    k_info = .true.
    do b = 1, batch_count
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 3
        do i = 3, 1, -1
          t = real(0, wp)
          if (i == j) t = real(1, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        e_C(1+(j-1)*3:3+(j-1)*3,b) = z
      end do
      ! inv(P**T*U) = inv(U)*P: interchange the columns in reverse order
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) then
          z = e_C(3*i-2:3*i,b)
          e_C(3*i-2:3*i,b) = e_C(3*l-2:3*l,b)
          e_C(3*l-2:3*l,b) = z
        end if
      end do
      e_info(1,b) = 0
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
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1))))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyHostToDevice))

      select case (f)
      case (1)
        call hipblasCheck(hipblasSgetriBatched(handle, 3, d_A_p, 3, d_ipiv, d_C_p, 3, d_info, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      call hipCheck(hipMemcpy(c_loc(r_info), d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyDeviceToHost))

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": C(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_info(i,b) .and. r_info(i,b) /= e_info(i,b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": myInfo(", i, ") of batch entry", b, &
                       " is", r_info(i,b), " instead of", e_info(i,b)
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
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
    call hipCheck(hipFree(d_info))
  end subroutine run_s

  subroutine run_d()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 1
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    real(c_double), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    real(c_double), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    integer(c_int), target :: h_info(1,batch_count), r_info(1,batch_count), e_info(1,batch_count)
    logical :: k_info(1,batch_count)
    type(c_ptr) :: d_info = c_null_ptr
    real(c_double) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasDgetriBatched"]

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
      h_C(:,b) = real(0, wp)
      h_info(1,b) = -1
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_C = h_C
    k_C = .true.
    e_info = h_info
    k_info = .true.
    do b = 1, batch_count
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 3
        do i = 3, 1, -1
          t = real(0, wp)
          if (i == j) t = real(1, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        e_C(1+(j-1)*3:3+(j-1)*3,b) = z
      end do
      ! inv(P**T*U) = inv(U)*P: interchange the columns in reverse order
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) then
          z = e_C(3*i-2:3*i,b)
          e_C(3*i-2:3*i,b) = e_C(3*l-2:3*l,b)
          e_C(3*l-2:3*l,b) = z
        end if
      end do
      e_info(1,b) = 0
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
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1))))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyHostToDevice))

      select case (f)
      case (1)
        call hipblasCheck(hipblasDgetriBatched(handle, 3, d_A_p, 3, d_ipiv, d_C_p, 3, d_info, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      call hipCheck(hipMemcpy(c_loc(r_info), d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyDeviceToHost))

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": C(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_info(i,b) .and. r_info(i,b) /= e_info(i,b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": myInfo(", i, ") of batch entry", b, &
                       " is", r_info(i,b), " instead of", e_info(i,b)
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
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
    call hipCheck(hipFree(d_info))
  end subroutine run_d

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 1
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    complex(c_float_complex), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    integer(c_int), target :: h_info(1,batch_count), r_info(1,batch_count), e_info(1,batch_count)
    logical :: k_info(1,batch_count)
    type(c_ptr) :: d_info = c_null_ptr
    complex(c_float_complex) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasCgetriBatched"]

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
      h_C(:,b) = cmplx(0, 0, wp)
      h_info(1,b) = -1
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_C = h_C
    k_C = .true.
    e_info = h_info
    k_info = .true.
    do b = 1, batch_count
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 3
        do i = 3, 1, -1
          t = cmplx(0, 0, wp)
          if (i == j) t = cmplx(1, 0, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        e_C(1+(j-1)*3:3+(j-1)*3,b) = z
      end do
      ! inv(P**T*U) = inv(U)*P: interchange the columns in reverse order
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) then
          z = e_C(3*i-2:3*i,b)
          e_C(3*i-2:3*i,b) = e_C(3*l-2:3*l,b)
          e_C(3*l-2:3*l,b) = z
        end if
      end do
      e_info(1,b) = 0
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
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1))))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyHostToDevice))

      select case (f)
      case (1)
        call hipblasCheck(hipblasCgetriBatched(handle, 3, d_A_p, 3, d_ipiv, d_C_p, 3, d_info, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      call hipCheck(hipMemcpy(c_loc(r_info), d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyDeviceToHost))

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": C(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_info(i,b) .and. r_info(i,b) /= e_info(i,b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": myInfo(", i, ") of batch entry", b, &
                       " is", r_info(i,b), " instead of", e_info(i,b)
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
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
    call hipCheck(hipFree(d_info))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 1
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    integer(c_int), target :: h_ipiv(3,batch_count), r_ipiv(3,batch_count), e_ipiv(3,batch_count)
    type(c_ptr) :: d_ipiv = c_null_ptr
    complex(c_double_complex), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    integer(c_int), target :: h_info(1,batch_count), r_info(1,batch_count), e_info(1,batch_count)
    logical :: k_info(1,batch_count)
    type(c_ptr) :: d_info = c_null_ptr
    complex(c_double_complex) :: S2(3,3), z(3), t
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZgetriBatched"]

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
      h_C(:,b) = cmplx(0, 0, wp)
      h_info(1,b) = -1
    end do
    e_A = h_A
    e_ipiv = h_ipiv
    e_C = h_C
    k_C = .true.
    e_info = h_info
    k_info = .true.
    do b = 1, batch_count
      S2 = reshape(h_A(:,b), [3,3])
      do j = 1, 3
        do i = 3, 1, -1
          t = cmplx(0, 0, wp)
          if (i == j) t = cmplx(1, 0, wp)
          do l = i+1, 3
            t = t - S2(i,l)*z(l)
          end do
          z(i) = t/S2(i,i)
        end do
        e_C(1+(j-1)*3:3+(j-1)*3,b) = z
      end do
      ! inv(P**T*U) = inv(U)*P: interchange the columns in reverse order
      do i = 3, 1, -1
        l = h_ipiv(i,b)
        if (l /= i) then
          z = e_C(3*i-2:3*i,b)
          e_C(3*i-2:3*i,b) = e_C(3*l-2:3*l,b)
          e_C(3*l-2:3*l,b) = z
        end if
      end do
      e_info(1,b) = 0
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
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1))))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_ipiv, c_loc(h_ipiv), int(3*batch_count,c_size_t)*c_sizeof(h_ipiv(1,1)), &
                              hipMemcpyHostToDevice))
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_info, c_loc(h_info), int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyHostToDevice))

      select case (f)
      case (1)
        call hipblasCheck(hipblasZgetriBatched(handle, 3, d_A_p, 3, d_ipiv, d_C_p, 3, d_info, batch_count))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if
      call hipCheck(hipMemcpy(c_loc(r_info), d_info, int(1*batch_count,c_size_t)*c_sizeof(h_info(1,1)), &
                              hipMemcpyDeviceToHost))

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": C(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
            call exit(1)
          end if
        end do
      end do
      do b = 1, ncheck
        do i = 1, 1
          if (k_info(i,b) .and. r_info(i,b) /= e_info(i,b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": myInfo(", i, ") of batch entry", b, &
                       " is", r_info(i,b), " instead of", e_info(i,b)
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
    call hipCheck(hipFree(d_ipiv))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
    call hipCheck(hipFree(d_info))
  end subroutine run_z

end program getri_variants
