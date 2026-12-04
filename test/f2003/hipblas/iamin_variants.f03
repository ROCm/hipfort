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

! Calls every precision and form of hipblasIXamin (s, d, c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64) on vectors of length 4 whose
! element of smallest magnitude sits at index b+1 in batch entry b, with the
! results in host memory, and checks the returned 1-based index.

program iamin_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'iamin_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    integer(c_int), target :: res(batch_count)
    integer(c_int64_t), target :: res64(batch_count)
    integer(c_int) :: e_res(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasIsamin", &
      "hipblasIsamin_64", &
      "hipblasIsaminBatched", &
      "hipblasIsaminBatched_64", &
      "hipblasIsaminStridedBatched", &
      "hipblasIsaminStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 4
        h_x(i,b) = real(10+i, wp)
      end do
      ! the smallest magnitude, |re| + |im| for complex, is at index b+1
      h_x(b+1,b) = real(-1, wp)
    end do
    e_x = h_x
    do b = 1, batch_count
      e_res(b) = b+1
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      res = 0
      res64 = 0

      select case (f)
      case (1)
        call hipblasCheck(hipblasIsamin(handle, 4, d_x, 1, c_loc(res)))
      case (2)
        call hipblasCheck(hipblasIsamin_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, c_loc(res64)))
      case (3)
        call hipblasCheck(hipblasIsaminBatched(handle, 4, d_x_p, 1, batch_count, c_loc(res)))
      case (4)
        call hipblasCheck(hipblasIsaminBatched_64(handle, 4_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t), c_loc(res64)))
      case (5)
        call hipblasCheck(hipblasIsaminStridedBatched(handle, 4, d_x, 1, 4_c_int64_t, batch_count, &
             c_loc(res)))
      case (6)
        call hipblasCheck(hipblasIsaminStridedBatched_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, &
             4_c_int64_t, int(batch_count,c_int64_t), c_loc(res64)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1

      do b = 1, ncheck
        if (any(f == [2, 4, 6])) then
          if (res64(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res64(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        else
          if (res(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        end if
      end do
    end do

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
    real(c_double), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    integer(c_int), target :: res(batch_count)
    integer(c_int64_t), target :: res64(batch_count)
    integer(c_int) :: e_res(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasIdamin", &
      "hipblasIdamin_64", &
      "hipblasIdaminBatched", &
      "hipblasIdaminBatched_64", &
      "hipblasIdaminStridedBatched", &
      "hipblasIdaminStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 4
        h_x(i,b) = real(10+i, wp)
      end do
      ! the smallest magnitude, |re| + |im| for complex, is at index b+1
      h_x(b+1,b) = real(-1, wp)
    end do
    e_x = h_x
    do b = 1, batch_count
      e_res(b) = b+1
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      res = 0
      res64 = 0

      select case (f)
      case (1)
        call hipblasCheck(hipblasIdamin(handle, 4, d_x, 1, c_loc(res)))
      case (2)
        call hipblasCheck(hipblasIdamin_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, c_loc(res64)))
      case (3)
        call hipblasCheck(hipblasIdaminBatched(handle, 4, d_x_p, 1, batch_count, c_loc(res)))
      case (4)
        call hipblasCheck(hipblasIdaminBatched_64(handle, 4_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t), c_loc(res64)))
      case (5)
        call hipblasCheck(hipblasIdaminStridedBatched(handle, 4, d_x, 1, 4_c_int64_t, batch_count, &
             c_loc(res)))
      case (6)
        call hipblasCheck(hipblasIdaminStridedBatched_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, &
             4_c_int64_t, int(batch_count,c_int64_t), c_loc(res64)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1

      do b = 1, ncheck
        if (any(f == [2, 4, 6])) then
          if (res64(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res64(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        else
          if (res(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        end if
      end do
    end do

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
    complex(c_float_complex), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    integer(c_int), target :: res(batch_count)
    integer(c_int64_t), target :: res64(batch_count)
    integer(c_int) :: e_res(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasIcamin", &
      "hipblasIcamin_64", &
      "hipblasIcaminBatched", &
      "hipblasIcaminBatched_64", &
      "hipblasIcaminStridedBatched", &
      "hipblasIcaminStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 4
        h_x(i,b) = cmplx(10+i, -i, wp)
      end do
      ! the smallest magnitude, |re| + |im| for complex, is at index b+1
      h_x(b+1,b) = cmplx(-1, 1, wp)
    end do
    e_x = h_x
    do b = 1, batch_count
      e_res(b) = b+1
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      res = 0
      res64 = 0

      select case (f)
      case (1)
        call hipblasCheck(hipblasIcamin(handle, 4, d_x, 1, c_loc(res)))
      case (2)
        call hipblasCheck(hipblasIcamin_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, c_loc(res64)))
      case (3)
        call hipblasCheck(hipblasIcaminBatched(handle, 4, d_x_p, 1, batch_count, c_loc(res)))
      case (4)
        call hipblasCheck(hipblasIcaminBatched_64(handle, 4_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t), c_loc(res64)))
      case (5)
        call hipblasCheck(hipblasIcaminStridedBatched(handle, 4, d_x, 1, 4_c_int64_t, batch_count, &
             c_loc(res)))
      case (6)
        call hipblasCheck(hipblasIcaminStridedBatched_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, &
             4_c_int64_t, int(batch_count,c_int64_t), c_loc(res64)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1

      do b = 1, ncheck
        if (any(f == [2, 4, 6])) then
          if (res64(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res64(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        else
          if (res(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        end if
      end do
    end do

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
    complex(c_double_complex), target :: h_x(4,batch_count), r_x(4,batch_count), e_x(4,batch_count)
    type(c_ptr) :: d_x = c_null_ptr
    type(c_ptr) :: d_x_p = c_null_ptr
    type(c_ptr), target :: d_x_b(batch_count)
    integer(c_int), target :: res(batch_count)
    integer(c_int64_t), target :: res64(batch_count)
    integer(c_int) :: e_res(batch_count)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasIzamin", &
      "hipblasIzamin_64", &
      "hipblasIzaminBatched", &
      "hipblasIzaminBatched_64", &
      "hipblasIzaminStridedBatched", &
      "hipblasIzaminStridedBatched_64"]

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do i = 1, 4
        h_x(i,b) = cmplx(10+i, -i, wp)
      end do
      ! the smallest magnitude, |re| + |im| for complex, is at index b+1
      h_x(b+1,b) = cmplx(-1, 1, wp)
    end do
    e_x = h_x
    do b = 1, batch_count
      e_res(b) = b+1
    end do

    ! One strided buffer per operand, plus one buffer per batch entry and a
    ! device array of their addresses for the batched forms
    call hipCheck(hipMalloc(d_x, int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_x_b(b), int(4,c_size_t)*c_sizeof(h_x(1,1))))
    end do
    call hipCheck(hipMalloc(d_x_p, int(batch_count,c_size_t)*c_sizeof(d_x_b(1))))
    call hipCheck(hipMemcpy(d_x_p, c_loc(d_x_b), int(batch_count,c_size_t)*c_sizeof(d_x_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_x, c_loc(h_x), int(4*batch_count,c_size_t)*c_sizeof(h_x(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_x_b(b), c_loc(h_x(1,b)), int(4,c_size_t)*c_sizeof(h_x(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      res = 0
      res64 = 0

      select case (f)
      case (1)
        call hipblasCheck(hipblasIzamin(handle, 4, d_x, 1, c_loc(res)))
      case (2)
        call hipblasCheck(hipblasIzamin_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, c_loc(res64)))
      case (3)
        call hipblasCheck(hipblasIzaminBatched(handle, 4, d_x_p, 1, batch_count, c_loc(res)))
      case (4)
        call hipblasCheck(hipblasIzaminBatched_64(handle, 4_c_int64_t, d_x_p, 1_c_int64_t, &
             int(batch_count,c_int64_t), c_loc(res64)))
      case (5)
        call hipblasCheck(hipblasIzaminStridedBatched(handle, 4, d_x, 1, 4_c_int64_t, batch_count, &
             c_loc(res)))
      case (6)
        call hipblasCheck(hipblasIzaminStridedBatched_64(handle, 4_c_int64_t, d_x, 1_c_int64_t, &
             4_c_int64_t, int(batch_count,c_int64_t), c_loc(res64)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1

      do b = 1, ncheck
        if (any(f == [2, 4, 6])) then
          if (res64(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res64(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        else
          if (res(b) /= e_res(b)) then
            write(*,*) "FAILED! ", trim(names(f)), ": result of batch entry", b, " is", res(b), &
                       " instead of", e_res(b)
            call exit(1)
          end if
        end if
      end do
    end do

    call hipCheck(hipFree(d_x))
    do b = 1, batch_count
      call hipCheck(hipFree(d_x_b(b)))
    end do
    call hipCheck(hipFree(d_x_p))
  end subroutine run_z

end program iamin_variants
