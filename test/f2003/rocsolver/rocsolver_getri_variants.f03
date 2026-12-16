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

!!!!!!!!!!!!!!
! rocSOLVER getri: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Each call inverts A = P * L * U from given LU factors (unit L and U upper
! triangular, different for each entry, with pivots (2, 2, 3) for entry 1 and
! (1, 3, 3) for entry 2), on two 3x3 matrices (lda = 4), and is checked on the host
! by A * inv(A) = I.
! info and ipiv live in device memory, int64 for the _64 routines.
!!!!!!!!!!!!!!
!
program rocsolver_getri_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: n = 3
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: strideA = 12
  integer(c_int), parameter :: strideP = 3
  integer(c_int), parameter :: batch = 2
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideP_8 = strideP
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_getri_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    real(c_float), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, Ao, piv, .false.)
    hA = real(Aref, c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))

    ! rocsolver_sgetri
    call up(0, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * 1, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_sgetri(handle, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_sgetri")
    call down(0, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), 1, tol, "rocsolver_sgetri")

    ! rocsolver_sgetri_batched
    call up(1, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_sgetri_batched(handle, n, dAarr, lda, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgetri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_sgetri_batched")

    ! rocsolver_sgetri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_sgetri_strided_batched(handle, n, dA, lda, strideA_8, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgetri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_sgetri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dIpiv))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, Ao, piv, .false.)
    hA = real(Aref, c_double)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))

    ! rocsolver_dgetri_batched
    call up(1, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_dgetri_batched(handle, n, dAarr, lda, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgetri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_dgetri_batched")

    ! rocsolver_dgetri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_dgetri_strided_batched(handle, n, dA, lda, strideA_8, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgetri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_dgetri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dIpiv))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, Ao, piv, .true.)
    hA = cmplx(Aref, kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))

    ! rocsolver_cgetri
    call up(0, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * 1, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cgetri(handle, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_cgetri")
    call down(0, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), 1, tol, "rocsolver_cgetri")

    ! rocsolver_cgetri_batched
    call up(1, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cgetri_batched(handle, n, dAarr, lda, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgetri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_cgetri_batched")

    ! rocsolver_cgetri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cgetri_strided_batched(handle, n, dA, lda, strideA_8, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgetri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_cgetri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dIpiv))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, Ao, piv, .true.)
    hA = cmplx(Aref, kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dIpiv, 8_c_size_t * n * nbatch))

    ! rocsolver_zgetri
    call up(0, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * 1, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zgetri(handle, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zgetri")
    call down(0, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), 1, tol, "rocsolver_zgetri")

    ! rocsolver_zgetri_batched
    call up(1, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zgetri_batched(handle, n, dAarr, lda, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgetri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_zgetri_batched")

    ! rocsolver_zgetri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call put_ints(dIpiv, n * nbatch, .false., piv)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zgetri_strided_batched(handle, n, dA, lda, strideA_8, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgetri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_zgetri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dIpiv))
  end subroutine run_z

  ! Copy one matrix per batch entry to the device. mode 0: the plain routine,
  ! only entry 1 into dS. mode 1: the batched routine, entry k into its own
  ! allocation dP(k). mode 2: the strided routine, all entries back to back in dS.
  subroutine up(mode, h, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: h(nbatch), dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 0) then
      call hipCheck(hipMemcpy(dS, h(1), bytes, hipMemcpyHostToDevice))
    else if (mode == 1) then
      do k = 1, nbatch
        call hipCheck(hipMemcpy(dP(k), h(k), bytes, hipMemcpyHostToDevice))
      end do
    else
      call hipCheck(hipMemcpy(dS, h(1), bytes * nbatch, hipMemcpyHostToDevice))
    end if
  end subroutine up

  ! Copy the matrices back to the host, same layouts as up
  subroutine down(mode, h, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: h(nbatch), dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 0) then
      call hipCheck(hipMemcpy(h(1), dS, bytes, hipMemcpyDeviceToHost))
    else if (mode == 1) then
      do k = 1, nbatch
        call hipCheck(hipMemcpy(h(k), dP(k), bytes, hipMemcpyDeviceToHost))
      end do
    else
      call hipCheck(hipMemcpy(h(1), dS, bytes * nbatch, hipMemcpyDeviceToHost))
    end if
  end subroutine down

  ! One device allocation per batch entry and the device array of their addresses
  subroutine mkptrs(dP, dArr, bytes)
    type(c_ptr), target, intent(inout) :: dP(nbatch)
    type(c_ptr), intent(inout) :: dArr
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    do k = 1, nbatch
      call hipCheck(hipMalloc(dP(k), bytes))
    end do
    call hipCheck(hipMalloc(dArr, c_sizeof(c_null_ptr) * nbatch))
    call hipCheck(hipMemcpy(dArr, c_loc(dP(1)), c_sizeof(c_null_ptr) * nbatch, hipMemcpyHostToDevice))
  end subroutine mkptrs

  subroutine freeptrs(dP, dArr)
    type(c_ptr), intent(inout) :: dP(nbatch), dArr
    integer :: k
    do k = 1, nbatch
      call hipCheck(hipFree(dP(k)))
    end do
    call hipCheck(hipFree(dArr))
  end subroutine freeptrs

  ! Fill a device buffer with 0xFF bytes before a call: NaN for the floating point
  ! outputs and -1 for the integer ones, so a variant that writes nothing fails
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, -1, bytes))
  end subroutine poison

  ! Read cnt integers (int32, or int64 for the _64 routines) from the device
  subroutine get_ints(d, cnt, is64, vals)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    integer(c_int64_t), intent(out) :: vals(cnt)
    integer(c_int), target :: i4(cnt)
    integer(c_int64_t), target :: i8(cnt)
    if (is64) then
      call hipCheck(hipMemcpy(c_loc(i8(1)), d, int(cnt, c_size_t) * 8, hipMemcpyDeviceToHost))
      vals = i8
    else
      call hipCheck(hipMemcpy(c_loc(i4(1)), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
      vals = int(i4, c_int64_t)
    end if
  end subroutine get_ints

  ! Write cnt integers (int32, or int64 for the _64 routines) to the device
  subroutine put_ints(d, cnt, is64, vals)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    integer(c_int64_t), intent(in) :: vals(cnt)
    integer(c_int), target :: i4(cnt)
    integer(c_int64_t), target :: i8(cnt)
    if (is64) then
      i8 = vals
      call hipCheck(hipMemcpy(d, c_loc(i8(1)), int(cnt, c_size_t) * 8, hipMemcpyHostToDevice))
    else
      i4 = int(vals, c_int)
      call hipCheck(hipMemcpy(d, c_loc(i4(1)), int(cnt, c_size_t) * 4, hipMemcpyHostToDevice))
    end if
  end subroutine put_ints

  ! The info values rocSOLVER wrote on the device must all be 0
  subroutine check_info(d, cnt, is64, what)
    type(c_ptr), intent(in) :: d
    integer, intent(in) :: cnt
    logical, intent(in) :: is64
    character(len=*), intent(in) :: what
    integer(c_int64_t) :: vals(cnt)
    call get_ints(d, cnt, is64, vals)
    if (any(vals /= 0)) then
      write(*,*) "FAILED! ", what, " info = ", vals
      call exit(1)
    end if
  end subroutine check_info

  ! got must match ref within tol times the largest entry of ref (at least 1).
  ! Written so that a NaN also fails.
  subroutine expect(got, ref, cnt, tol, what)
    integer, intent(in) :: cnt
    complex(c_double), intent(in) :: got(cnt), ref(cnt)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: scale
    integer :: i
    scale = max(1.0_c_double, maxval(abs(ref)))
    do i = 1, cnt
      if (.not. (abs(got(i) - ref(i)) <= tol * scale)) then
        write(*,*) "FAILED! ", what, " entry ", i, " got ", got(i), " expected ", ref(i)
        call exit(1)
      end if
    end do
  end subroutine expect

  ! LU factors as getrf stores them: unit L strictly below the diagonal, U on and
  ! above. Entry 1 is the U below, entry 2 the same plus 2 on the diagonal, each
  ! with its own L and its own pivots, (2, 2, 3) and (1, 3, 3). The complex precisions
  ! add an imaginary part. Ao is the matrix A = P * L * U these inputs stand for,
  ! P applying the interchanges of ipiv in reverse order.
  subroutine make_a(Aref, Ao, piv, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    integer(c_int64_t), intent(out) :: piv(n*nbatch)
    logical, intent(in) :: cplx
    complex(c_double) :: L(n,n), U(n,n), row(n)
    integer :: i, j, k, p
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        4.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 3.0_c_double, 0.0_c_double, &
        2.0_c_double, 1.0_c_double, 2.0_c_double &
        ], [3,3])
    if (cplx) then
      Aref(1:3,1:3,1) = Aref(1:3,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double, 0.0_c_double, &
          0.0_c_double, 1.0_c_double, 1.0_c_double &
          ], [3,3])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, n
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
    Aref(2,1,1) = 0.5_c_double
    Aref(3,1,1) = -0.25_c_double
    Aref(3,2,1) = 0.5_c_double
    Aref(2,1,2) = -0.5_c_double
    Aref(3,1,2) = 0.75_c_double
    Aref(3,2,2) = -0.25_c_double
    piv = [2_c_int64_t, 2_c_int64_t, 3_c_int64_t, 1_c_int64_t, 3_c_int64_t, 3_c_int64_t]
    do k = 1, nbatch
      L = (0.0_c_double, 0.0_c_double)
      U = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        L(j,j) = (1.0_c_double, 0.0_c_double)
        L(j+1:n,j) = Aref(j+1:n,j,k)
        U(1:j,j) = Aref(1:j,j,k)
      end do
      Ao(:,:,k) = matmul(L, U)
      do i = n, 1, -1
        p = int(piv((k - 1) * n + i))
        row = Ao(i,:,k)
        Ao(i,:,k) = Ao(p,:,k)
        Ao(p,:,k) = row
      end do
    end do
  end subroutine make_a

  ! A * inv(A) must be the identity for every entry
  subroutine check_inv(Ao, F, cnt, tol, what)
    complex(c_double), intent(in) :: Ao(n,n,nbatch), F(lda,n,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double) :: G(n,n), Id(n,n)
    integer :: i, j, k
    Id = (0.0_c_double, 0.0_c_double)
    do i = 1, n
      Id(i,i) = (1.0_c_double, 0.0_c_double)
    end do
    do k = 1, cnt
      G = F(1:n,1:n,k)
      call expect(matmul(Ao(:,:,k), G), Id, n*n, tol, what)
    end do
  end subroutine check_inv

end program rocsolver_getri_variants
