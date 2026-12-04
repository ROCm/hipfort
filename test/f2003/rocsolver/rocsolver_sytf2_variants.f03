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
! Bunch-Kaufman factorization (uplo upper) of two diagonally dominant 3x3
! symmetric matrices, complex symmetric for c and z (lda = 4). The pivots must be
! 1x1 without interchange and U * D * U^T must give back A. info and ipiv live in
! device memory.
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
    call rocsolverCheck(rocsolver_ssytf2(handle, rocblas_fill_upper, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_ssytf2")
    call down(0, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * 1, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, 1, tol, "rocsolver_ssytf2")

    ! rocsolver_ssytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_ssytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_ssytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_ssytf2_batched")

    ! rocsolver_ssytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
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
    call rocsolverCheck(rocsolver_dsytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dsytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_dsytf2_batched")

    ! rocsolver_dsytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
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
    call rocsolverCheck(rocsolver_csytf2(handle, rocblas_fill_upper, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_csytf2")
    call down(0, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * 1, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, 1, tol, "rocsolver_csytf2")

    ! rocsolver_csytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_csytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_csytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_csytf2_batched")

    ! rocsolver_csytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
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
    call rocsolverCheck(rocsolver_zsytf2(handle, rocblas_fill_upper, n, dA, lda, dIpiv, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zsytf2")
    call down(0, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * 1, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, 1, tol, "rocsolver_zsytf2")

    ! rocsolver_zsytf2_batched
    call up(1, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_zsytf2_batched(handle, rocblas_fill_upper, n, dAarr, lda, dIpiv, &
         strideP_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zsytf2_batched")
    call down(1, hAop, dA, pA, Abytes)
    call get_ints(dIpiv, n * nbatch, .false., piv)
    call check_udu(Aref, cmplx(hAo, kind=c_double), piv, nbatch, tol, "rocsolver_zsytf2_batched")

    ! rocsolver_zsytf2_strided_batched
    call up(2, hAp, dA, pA, Abytes)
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
      if (abs(got(i) - ref(i)) > tol * scale) then
        write(*,*) "FAILED! ", what, " entry ", i, " got ", got(i), " expected ", ref(i)
        call exit(1)
      end if
    end do
  end subroutine expect

  ! Entry 1 is the matrix below, entry 2 the same plus 2 on the diagonal.
  ! The complex precisions add an imaginary part.
  subroutine make_a(Aref, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch)
    logical, intent(in) :: cplx
    integer :: i
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        10.0_c_double, 1.0_c_double, 2.0_c_double, 1.0_c_double, 10.0_c_double, 1.0_c_double, &
        2.0_c_double, 1.0_c_double, 10.0_c_double &
        ], [3,3])
    if (cplx) then
      Aref(1:3,1:3,1) = Aref(1:3,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double, 1.0_c_double, &
          0.0_c_double, 1.0_c_double, 1.0_c_double &
          ], [3,3])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, min(n, 3)
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
  end subroutine make_a

  ! A is strongly diagonally dominant, so Bunch-Kaufman keeps 1x1 pivots with no
  ! interchange: ipiv(i) = i, and U * D * U^T = A with U unit upper triangular
  ! (strict upper triangle of the output) and D its diagonal
  subroutine check_udu(Aref, F, piv, cnt, tol, what)
    complex(c_double), intent(in) :: Aref(lda,n,nbatch), F(lda,n,nbatch)
    integer(c_int64_t), intent(in) :: piv(n,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double) :: U(n,n), D(n,n)
    integer :: i, j, k
    do k = 1, cnt
      do i = 1, n
        if (piv(i,k) /= i) then
          write(*,*) "FAILED! ", what, " entry ", k, " ipiv(", i, ") = ", piv(i,k)
          call exit(1)
        end if
      end do
      U = (0.0_c_double, 0.0_c_double)
      D = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        U(1:j-1,j) = F(1:j-1,j,k)
        U(j,j) = (1.0_c_double, 0.0_c_double)
        D(j,j) = F(j,j,k)
      end do
      call expect(matmul(matmul(U, D), transpose(U)), Aref(1:n,1:n,k), n*n, tol, what)
    end do
  end subroutine check_udu

end program rocsolver_sytf2_variants
