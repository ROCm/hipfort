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

! Calls every precision and form of hipblasXhemm (c, z; plain, _64, batched,
! batched_64, strided batched, strided batched_64) with m = 3, n = 2,
! C := alpha*A*B + beta*C with A Hermitian 3 x 3 (left side, upper triangle
! stored, junk below) and B, C 3 x 2 with ldb = ldc = 4, and checks all of C on
! the host (the padding must be left untouched).

program hemm_variants

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  integer, parameter :: batch_count = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hemm_variants' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_c()
  call run_z()

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_c()
    integer, parameter :: wp = c_float
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_float_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_float_complex), target :: h_B(9,batch_count), r_B(9,batch_count), e_B(9,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    complex(c_float_complex), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    complex(c_float_complex), target :: alpha
    complex(c_float_complex), target :: beta
    complex(c_float_complex) :: S2(3,3)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasChemm", &
      "hipblasChemm_64", &
      "hipblasChemmBatched", &
      "hipblasChemmBatched_64", &
      "hipblasChemmStridedBatched", &
      "hipblasChemmStridedBatched_64"]
    alpha = cmplx(1, 1, wp)
    beta = cmplx(1, -1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = cmplx(i+2*j-b, b-i, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = cmplx(j+b, 0, wp)
          else
            h_A(i+(j-1)*3,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
      do i = 1, 9
        h_B(i,b) = cmplx(i-b, mod(i,3), wp)
      end do
      do i = 1, 9
        h_C(i,b) = cmplx(b, -i, wp)
      end do
    end do
    e_A = h_A
    e_B = h_B
    e_C = h_C
    k_C = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          S2(i,j) = h_A(i+(j-1)*3,b)
          if (i < j) S2(j,i) = conjg(h_A(i+(j-1)*3,b))
        end do
      end do
      ! B and C are 3 x 2 with ldb = ldc = 4: the padding of C must be left untouched
      do j = 1, 2
        e_C(1+(j-1)*4:3+(j-1)*4,b) = alpha*matmul(S2, h_B(1+(j-1)*4:3+(j-1)*4,b)) + beta*h_C(1+(j-1)*4:3+(j-1)*4,b)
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
    call hipCheck(hipMalloc(d_B, int(9*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(9,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(9*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(9,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasChemm(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, 3, 2, &
             c_loc(alpha), d_A, 3, d_B, 4, c_loc(beta), d_C, 4))
      case (2)
        call hipblasCheck(hipblasChemm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, d_B, 4_c_int64_t, c_loc(beta), &
             d_C, 4_c_int64_t))
      case (3)
        call hipblasCheck(hipblasChemmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, 3, 2, &
             c_loc(alpha), d_A_p, 3, d_B_p, 4, c_loc(beta), d_C_p, 4, batch_count))
      case (4)
        call hipblasCheck(hipblasChemmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A_p, 3_c_int64_t, d_B_p, 4_c_int64_t, &
             c_loc(beta), d_C_p, 4_c_int64_t, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasChemmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
             3, 2, c_loc(alpha), d_A, 3, 9_c_int64_t, d_B, 4, 9_c_int64_t, c_loc(beta), d_C, 4, &
             9_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasChemmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, &
             HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, &
             9_c_int64_t, d_B, 4_c_int64_t, 9_c_int64_t, c_loc(beta), d_C, 4_c_int64_t, 9_c_int64_t, &
             int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": CP(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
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
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
  end subroutine run_c

  subroutine run_z()
    integer, parameter :: wp = c_double
    integer, parameter :: nforms = 6
    real(wp), parameter :: tol = 1000*epsilon(1.0_wp)
    complex(c_double_complex), target :: h_A(9,batch_count), r_A(9,batch_count), e_A(9,batch_count)
    type(c_ptr) :: d_A = c_null_ptr
    type(c_ptr) :: d_A_p = c_null_ptr
    type(c_ptr), target :: d_A_b(batch_count)
    complex(c_double_complex), target :: h_B(9,batch_count), r_B(9,batch_count), e_B(9,batch_count)
    type(c_ptr) :: d_B = c_null_ptr
    type(c_ptr) :: d_B_p = c_null_ptr
    type(c_ptr), target :: d_B_b(batch_count)
    complex(c_double_complex), target :: h_C(9,batch_count), r_C(9,batch_count), e_C(9,batch_count)
    logical :: k_C(9,batch_count)
    type(c_ptr) :: d_C = c_null_ptr
    type(c_ptr) :: d_C_p = c_null_ptr
    type(c_ptr), target :: d_C_b(batch_count)
    complex(c_double_complex), target :: alpha
    complex(c_double_complex), target :: beta
    complex(c_double_complex) :: S2(3,3)
    character(len=48) :: names(nforms)
    integer :: b, i, j, l, f, ncheck

    names = [character(len=48) :: &
      "hipblasZhemm", &
      "hipblasZhemm_64", &
      "hipblasZhemmBatched", &
      "hipblasZhemmBatched_64", &
      "hipblasZhemmStridedBatched", &
      "hipblasZhemmStridedBatched_64"]
    alpha = cmplx(1, 1, wp)
    beta = cmplx(1, -1, wp)

    ! Input data (distinct per batch entry) and the expected results
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, 3
          if (i < j) then
            h_A(i+(j-1)*3,b) = cmplx(i+2*j-b, b-i, wp)
          else if (i == j) then
            h_A(i+(j-1)*3,b) = cmplx(j+b, 0, wp)
          else
            h_A(i+(j-1)*3,b) = cmplx(99, -99, wp)
          end if
        end do
      end do
      do i = 1, 9
        h_B(i,b) = cmplx(i-b, mod(i,3), wp)
      end do
      do i = 1, 9
        h_C(i,b) = cmplx(b, -i, wp)
      end do
    end do
    e_A = h_A
    e_B = h_B
    e_C = h_C
    k_C = .true.
    do b = 1, batch_count
      do j = 1, 3
        do i = 1, j
          S2(i,j) = h_A(i+(j-1)*3,b)
          if (i < j) S2(j,i) = conjg(h_A(i+(j-1)*3,b))
        end do
      end do
      ! B and C are 3 x 2 with ldb = ldc = 4: the padding of C must be left untouched
      do j = 1, 2
        e_C(1+(j-1)*4:3+(j-1)*4,b) = alpha*matmul(S2, h_B(1+(j-1)*4:3+(j-1)*4,b)) + beta*h_C(1+(j-1)*4:3+(j-1)*4,b)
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
    call hipCheck(hipMalloc(d_B, int(9*batch_count,c_size_t)*c_sizeof(h_B(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_B_b(b), int(9,c_size_t)*c_sizeof(h_B(1,1))))
    end do
    call hipCheck(hipMalloc(d_B_p, int(batch_count,c_size_t)*c_sizeof(d_B_b(1))))
    call hipCheck(hipMemcpy(d_B_p, c_loc(d_B_b), int(batch_count,c_size_t)*c_sizeof(d_B_b(1)), &
                            hipMemcpyHostToDevice))
    call hipCheck(hipMalloc(d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1))))
    do b = 1, batch_count
      call hipCheck(hipMalloc(d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1))))
    end do
    call hipCheck(hipMalloc(d_C_p, int(batch_count,c_size_t)*c_sizeof(d_C_b(1))))
    call hipCheck(hipMemcpy(d_C_p, c_loc(d_C_b), int(batch_count,c_size_t)*c_sizeof(d_C_b(1)), &
                            hipMemcpyHostToDevice))

    do f = 1, nforms
      call hipCheck(hipMemcpy(d_A, c_loc(h_A), int(9*batch_count,c_size_t)*c_sizeof(h_A(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_A_b(b), c_loc(h_A(1,b)), int(9,c_size_t)*c_sizeof(h_A(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_B, c_loc(h_B), int(9*batch_count,c_size_t)*c_sizeof(h_B(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_B_b(b), c_loc(h_B(1,b)), int(9,c_size_t)*c_sizeof(h_B(1,1)), &
                                hipMemcpyHostToDevice))
      end do
      call hipCheck(hipMemcpy(d_C, c_loc(h_C), int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                              hipMemcpyHostToDevice))
      do b = 1, batch_count
        call hipCheck(hipMemcpy(d_C_b(b), c_loc(h_C(1,b)), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyHostToDevice))
      end do

      select case (f)
      case (1)
        call hipblasCheck(hipblasZhemm(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, 3, 2, &
             c_loc(alpha), d_A, 3, d_B, 4, c_loc(beta), d_C, 4))
      case (2)
        call hipblasCheck(hipblasZhemm_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, d_B, 4_c_int64_t, c_loc(beta), &
             d_C, 4_c_int64_t))
      case (3)
        call hipblasCheck(hipblasZhemmBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, 3, 2, &
             c_loc(alpha), d_A_p, 3, d_B_p, 4, c_loc(beta), d_C_p, 4, batch_count))
      case (4)
        call hipblasCheck(hipblasZhemmBatched_64(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
             3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A_p, 3_c_int64_t, d_B_p, 4_c_int64_t, &
             c_loc(beta), d_C_p, 4_c_int64_t, int(batch_count,c_int64_t)))
      case (5)
        call hipblasCheck(hipblasZhemmStridedBatched(handle, HIPBLAS_SIDE_LEFT, HIPBLAS_FILL_MODE_UPPER, &
             3, 2, c_loc(alpha), d_A, 3, 9_c_int64_t, d_B, 4, 9_c_int64_t, c_loc(beta), d_C, 4, &
             9_c_int64_t, batch_count))
      case (6)
        call hipblasCheck(hipblasZhemmStridedBatched_64(handle, HIPBLAS_SIDE_LEFT, &
             HIPBLAS_FILL_MODE_UPPER, 3_c_int64_t, 2_c_int64_t, c_loc(alpha), d_A, 3_c_int64_t, &
             9_c_int64_t, d_B, 4_c_int64_t, 9_c_int64_t, c_loc(beta), d_C, 4_c_int64_t, 9_c_int64_t, &
             int(batch_count,c_int64_t)))
      end select
      call hipCheck(hipDeviceSynchronize())

      ncheck = batch_count
      if (any(f == [1, 2])) ncheck = 1
      if (any(f == [3, 4])) then
        do b = 1, batch_count
          call hipCheck(hipMemcpy(c_loc(r_C(1,b)), d_C_b(b), int(9,c_size_t)*c_sizeof(h_C(1,1)), &
                                  hipMemcpyDeviceToHost))
        end do
      else
        call hipCheck(hipMemcpy(c_loc(r_C), d_C, int(9*batch_count,c_size_t)*c_sizeof(h_C(1,1)), &
                                hipMemcpyDeviceToHost))
      end if

      do b = 1, ncheck
        do i = 1, 9
          if (k_C(i,b) .and. abs(r_C(i,b) - e_C(i,b)) > tol*max(1.0_wp, abs(e_C(i,b)))) then
            write(*,*) "FAILED! ", trim(names(f)), ": CP(", i, ") of batch entry", b, &
                       " is", r_C(i,b), " instead of", e_C(i,b)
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
    call hipCheck(hipFree(d_B))
    do b = 1, batch_count
      call hipCheck(hipFree(d_B_b(b)))
    end do
    call hipCheck(hipFree(d_B_p))
    call hipCheck(hipFree(d_C))
    do b = 1, batch_count
      call hipCheck(hipFree(d_C_b(b)))
    end do
    call hipCheck(hipFree(d_C_p))
  end subroutine run_z

end program hemm_variants
