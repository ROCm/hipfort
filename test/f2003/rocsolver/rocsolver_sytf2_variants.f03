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
! rocSOLVER sytf2: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Bunch-Kaufman factorization (uplo upper) of two different 3x3 symmetric
! matrices that need pivoting (a 2x2 pivot in entry 1), complex symmetric for c
! and z (lda = 4). U * D * U^T rebuilt on the host from the factor and ipiv must
! give back A. info and ipiv live in device memory and are poisoned before each
! call.
!!!!!!!!!!!!!!
!
program rocsolver_sytf2_variants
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

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sytf2_variants' (Fortran 2003 interfaces) - "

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
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, .false.)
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

    ! rocsolver_ssytf2
    call up(0, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_ssytf2(handle, rocblas_fill_upper, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_ssytf2")
    call down(0, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * 1, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, 1, tol, "rocsolver_ssytf2")

    ! rocsolver_ssytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_ssytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_ssytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_ssytf2_batched")

    ! rocsolver_ssytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_ssytf2_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_ssytf2_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_ssytf2_strided_batched")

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
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, .false.)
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

    ! rocsolver_dsytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_dsytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dsytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_dsytf2_batched")

    ! rocsolver_dsytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_dsytf2_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dsytf2_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_dsytf2_strided_batched")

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
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, .true.)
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

    ! rocsolver_csytf2
    call up(0, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_csytf2(handle, rocblas_fill_upper, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_csytf2")
    call down(0, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * 1, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, 1, tol, "rocsolver_csytf2")

    ! rocsolver_csytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_csytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_csytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_csytf2_batched")

    ! rocsolver_csytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_csytf2_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_csytf2_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_csytf2_strided_batched")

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
    complex(c_double) :: Aref(lda,n,nbatch)
    integer(c_int64_t) :: piv(n*nbatch)
    type(c_ptr) :: dInfo, dIpiv
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, .true.)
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

    ! rocsolver_zsytf2
    call up(0, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_zsytf2(handle, rocblas_fill_upper, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zsytf2")
    call down(0, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * 1, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, 1, tol, "rocsolver_zsytf2")

    ! rocsolver_zsytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_zsytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zsytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_zsytf2_batched")

    ! rocsolver_zsytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dIpiv, 8_c_size_t * n * nbatch)
    call rocsolverCheck(rocsolver_zsytf2_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dIpiv, strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zsytf2_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_zsytf2_strided_batched")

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

  ! Fill an output buffer with 0xFF bytes before a call (NaN for floats, -1 for
  ! integers), so a call that does not write it cannot pass on stale results
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, bytes))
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

  ! got must match ref within tol times the largest entry of ref (at least 1)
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

  ! Two different matrices with A(3,3) = 0, so Bunch-Kaufman has to pivot at the
  ! first step: with reference LAPACK, entry 1 takes a 2x2 pivot with an
  ! interchange (ipiv = 1, -1, -1) and entry 2 a 1x1 pivot with an interchange
  ! (ipiv = 1, 2, 1). The complex precisions add a (symmetric) imaginary part.
  subroutine make_a(Aref, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch)
    logical, intent(in) :: cplx
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        1.0_c_double, 2.0_c_double, 4.0_c_double, 2.0_c_double, 1.0_c_double, 0.0_c_double, &
        4.0_c_double, 0.0_c_double, 0.0_c_double &
        ], [3,3])
    Aref(1:3,1:3,2) = reshape([ &
        6.0_c_double, 1.0_c_double, 3.0_c_double, 1.0_c_double, 4.0_c_double, -1.0_c_double, &
        3.0_c_double, -1.0_c_double, 0.0_c_double &
        ], [3,3])
    if (cplx) then
      Aref(1:3,1:3,1) = Aref(1:3,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, -1.0_c_double, 0.5_c_double, -1.0_c_double, 0.0_c_double, 1.0_c_double, &
          0.5_c_double, 1.0_c_double, 0.0_c_double &
          ], [3,3])
      Aref(1:3,1:3,2) = Aref(1:3,1:3,2) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, -1.0_c_double, 0.5_c_double, -1.0_c_double, 0.0_c_double, 1.0_c_double, &
          0.5_c_double, 1.0_c_double, 0.0_c_double &
          ], [3,3])
    end if
  end subroutine make_a

  ! U * D * U^T rebuilt from the factor (upper triangle of the output) and ipiv
  ! must give back A. ipiv must be a valid pivot sequence and, as A(n,n) = 0,
  ! show a pivot at the first step (ipiv(n) /= n). The exact pivots are not
  ! compared, so any valid Bunch-Kaufman choice passes.
  subroutine check_udu(Aref, F, piv, cnt, tol, what)
    complex(c_double), intent(in) :: Aref(lda,n,nbatch), F(lda,n,nbatch)
    integer(c_int64_t), intent(in) :: piv(n,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double) :: R(n,n)
    logical :: ok
    integer :: k
    do k = 1, cnt
      if (piv(n,k) == n) then
        write(*,*) "FAILED! ", what, " entry ", k, " no pivot at the first step, ipiv = ", piv(:,k)
        call exit(1)
      end if
      call rebuild(F(1:n,1:n,k), piv(:,k), R, ok)
      if (.not. ok) then
        write(*,*) "FAILED! ", what, " entry ", k, " invalid ipiv = ", piv(:,k)
        call exit(1)
      end if
      call expect(R, Aref(1:n,1:n,k), n*n, tol, what)
    end do
  end subroutine check_udu

  ! A = U * D * U^T rebuilt on the host from a Bunch-Kaufman factor F (uplo upper)
  ! and its ipiv, LAPACK sytrf convention (1-based): going from k = n down,
  ! ipiv(k) > 0 is a 1x1 block with rows k and ipiv(k) interchanged, and
  ! ipiv(k-1) = ipiv(k) < 0 a 2x2 block (k-1:k) with rows k-1 and -ipiv(k)
  ! interchanged. U = P(n) * U(n) * ... * P(k) * U(k) * ..., U(k) the identity
  ! with F(1:k-s,k-s+1:k) above the block. ok is false for an invalid ipiv.
  subroutine rebuild(F, piv, A, ok)
    complex(c_double), intent(in) :: F(n,n)
    integer(c_int64_t), intent(in) :: piv(n)
    complex(c_double), intent(out) :: A(n,n)
    logical, intent(out) :: ok
    complex(c_double) :: Uk(n,n), tmp(n)
    integer :: kb(n), ks(n), kp(n), nb, k, s, b, i, p
    ok = .false.
    A = (0.0_c_double, 0.0_c_double)
    nb = 0
    k = n
    do while (k >= 1)
      nb = nb + 1
      kb(nb) = k
      if (piv(k) > 0) then
        if (piv(k) > k) return
        ks(nb) = 1
        kp(nb) = int(piv(k))
      else
        if (k < 2 .or. piv(k) == 0 .or. piv(k-1) /= piv(k) .or. -piv(k) > k - 1) return
        ks(nb) = 2
        kp(nb) = int(-piv(k))
      end if
      k = k - ks(nb)
    end do
    do b = 1, nb
      k = kb(b)
      s = ks(b)
      A(k-s+1:k,k-s+1:k) = F(k-s+1:k,k-s+1:k)
      A(k,k-s+1) = F(k-s+1,k)
    end do
    do b = nb, 1, -1
      k = kb(b)
      s = ks(b)
      Uk = (0.0_c_double, 0.0_c_double)
      do i = 1, n
        Uk(i,i) = (1.0_c_double, 0.0_c_double)
      end do
      Uk(1:k-s,k-s+1:k) = F(1:k-s,k-s+1:k)
      A = matmul(matmul(Uk, A), transpose(Uk))
      i = k - s + 1
      p = kp(b)
      if (p /= i) then
        tmp = A(i,:)
        A(i,:) = A(p,:)
        A(p,:) = tmp
        tmp = A(:,i)
        A(:,i) = A(:,p)
        A(:,p) = tmp
      end if
    end do
    ok = .true.
  end subroutine rebuild

end program rocsolver_sytf2_variants
