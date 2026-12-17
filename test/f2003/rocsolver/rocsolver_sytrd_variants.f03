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
! rocSOLVER sytrd: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Tridiagonal reduction (uplo upper) of two symmetric 3x3 matrices (lda = 4).
! D and |E| (E is unique up to sign), in device memory, are checked on the host
! against a Householder reduction of A. D, E and tau are poisoned before each call.
!!!!!!!!!!!!!!
!
program rocsolver_sytrd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: m = 3
  integer(c_int), parameter :: n = 3
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: strideA = 12
  integer(c_int), parameter :: strideD = 3
  integer(c_int), parameter :: strideE = 3
  integer(c_int), parameter :: strideQ = 3
  integer(c_int), parameter :: strideP = 3
  integer(c_int), parameter :: batch = 2
  integer(c_int), parameter :: ilo = 1
  integer(c_int), parameter :: ihi = 3
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideD_8 = strideD
  integer(c_int64_t), parameter :: strideE_8 = strideE
  integer(c_int64_t), parameter :: strideP_8 = strideP
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sytrd_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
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
    real(c_float), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    real(c_float), target :: htau(n,nbatch)
    type(c_ptr) :: dtau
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
    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dtau, int(n, c_size_t) * 4 * nbatch))

    ! rocsolver_ssytrd
    call up(0, hAp, dA, pA, Abytes)
    call poison(dD, int(n, c_size_t) * 4 * nbatch)
    call poison(dE, int(n, c_size_t) * 4 * nbatch)
    call poison(dtau, int(n, c_size_t) * 4 * nbatch)
    call rocsolverCheck(rocsolver_ssytrd(handle, rocblas_fill_upper, n, dA, lda, dD, dE, dtau))
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_td(Aref, real(hD, c_double), real(hE, c_double), 1, tol, "rocsolver_ssytrd")

    ! rocsolver_ssytrd_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dD, int(n, c_size_t) * 4 * nbatch)
    call poison(dE, int(n, c_size_t) * 4 * nbatch)
    call poison(dtau, int(n, c_size_t) * 4 * nbatch)
    call rocsolverCheck(rocsolver_ssytrd_batched(handle, rocblas_fill_upper, n, dAarr, lda, dD, &
         strideD_8, dE, strideE_8, dtau, strideP_8, batch))
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_td(Aref, real(hD, c_double), real(hE, c_double), nbatch, tol, "rocsolver_ssytrd_batched")

    ! rocsolver_ssytrd_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dD, int(n, c_size_t) * 4 * nbatch)
    call poison(dE, int(n, c_size_t) * 4 * nbatch)
    call poison(dtau, int(n, c_size_t) * 4 * nbatch)
    call rocsolverCheck(rocsolver_ssytrd_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dD, strideD_8, dE, strideE_8, dtau, strideP_8, batch))
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_td(Aref, real(hD, c_double), real(hE, c_double), nbatch, tol, "rocsolver_ssytrd_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dtau))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch)
    real(c_double), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_double), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    real(c_double), target :: htau(n,nbatch)
    type(c_ptr) :: dtau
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
    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dtau, int(n, c_size_t) * 8 * nbatch))

    ! rocsolver_dsytrd_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dD, int(n, c_size_t) * 8 * nbatch)
    call poison(dE, int(n, c_size_t) * 8 * nbatch)
    call poison(dtau, int(n, c_size_t) * 8 * nbatch)
    call rocsolverCheck(rocsolver_dsytrd_batched(handle, rocblas_fill_upper, n, dAarr, lda, dD, &
         strideD_8, dE, strideE_8, dtau, strideP_8, batch))
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call check_td(Aref, real(hD, c_double), real(hE, c_double), nbatch, tol, "rocsolver_dsytrd_batched")

    ! rocsolver_dsytrd_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dD, int(n, c_size_t) * 8 * nbatch)
    call poison(dE, int(n, c_size_t) * 8 * nbatch)
    call poison(dtau, int(n, c_size_t) * 8 * nbatch)
    call rocsolverCheck(rocsolver_dsytrd_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dD, strideD_8, dE, strideE_8, dtau, strideP_8, batch))
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call check_td(Aref, real(hD, c_double), real(hE, c_double), nbatch, tol, "rocsolver_dsytrd_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dtau))
  end subroutine run_d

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

  ! Entry 1 is the matrix below, entry 2 the same plus 2 on the diagonal.
  ! The complex precisions add an imaginary part.
  subroutine make_a(Aref, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch)
    logical, intent(in) :: cplx
    integer :: i
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        4.0_c_double, 2.0_c_double, 1.0_c_double, 2.0_c_double, 5.0_c_double, 3.0_c_double, &
        1.0_c_double, 3.0_c_double, 6.0_c_double &
        ], [3,3])
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, min(n, 3)
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
  end subroutine make_a

  ! T = Q^T * A * Q is symmetric tridiagonal (D on the diagonal, E beside it).
  ! With Q * e_n = e_n (uplo upper), D is unique and E unique up to sign: both are
  ! checked against a host Householder reduction of A, each relative to its own
  ! largest reference entry
  subroutine check_td(Aref, D, E, cnt, tol, what)
    complex(c_double), intent(in) :: Aref(lda,n,nbatch)
    real(c_double), intent(in) :: D(n,nbatch), E(n,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: Dref(n), Eref(n-1)
    integer :: k
    do k = 1, cnt
      call trd_ref(Aref(1:n,1:n,k), n, .true., Dref, Eref)
      call expect(cmplx(D(:,k), kind=c_double), cmplx(Dref, kind=c_double), n, tol, what // " D")
      call expect(cmplx(abs(E(1:n-1,k)), kind=c_double), cmplx(Eref, kind=c_double), n - 1, tol, what // " |E|")
    end do
  end subroutine check_td

  ! Host reference of the Householder reduction of the Hermitian A to the
  ! tridiagonal T = Q^H * A * Q, LAPACK convention: uplo upper annihilates from
  ! the last column (Q * e_n = e_n), lower from the first (Q * e_1 = e_1). With
  ! that column of Q fixed, D is unique and E is unique up to sign: E = |E|.
  subroutine trd_ref(A, nn, upper, D, E)
    integer, intent(in) :: nn
    complex(c_double), intent(in) :: A(nn,nn)
    logical, intent(in) :: upper
    real(c_double), intent(out) :: D(nn), E(nn-1)
    complex(c_double) :: W(nn,nn), v(nn), H(nn,nn), beta
    real(c_double) :: nx
    integer :: i, j, l, lo, hi, t, m
    W = A
    E = 0
    do j = 1, nn - 1
      ! reflector on rows lo:hi of column i + 1 (upper) or i (lower), mapping
      ! them onto row t
      if (upper) then
        i = nn - j
        lo = 1
        hi = i
        t = i
        v(lo:hi) = W(lo:hi,i+1)
      else
        i = j
        lo = i + 1
        hi = nn
        t = i + 1
        v(lo:hi) = W(lo:hi,i)
      end if
      m = hi - lo + 1
      nx = sqrt(sum(abs(v(lo:hi))**2))
      E(i) = nx
      if (nx == 0) cycle
      beta = -nx
      if (abs(v(t)) > 0) beta = -nx * v(t) / abs(v(t))
      v(t) = v(t) - beta
      H(1:m,1:m) = -2 / sum(abs(v(lo:hi))**2) * &
          matmul(reshape(v(lo:hi), [m,1]), reshape(conjg(v(lo:hi)), [1,m]))
      do l = 1, m
        H(l,l) = H(l,l) + 1
      end do
      W(lo:hi,lo:hi) = matmul(H(1:m,1:m), matmul(W(lo:hi,lo:hi), H(1:m,1:m)))
    end do
    do i = 1, nn
      D(i) = real(W(i,i), c_double)
    end do
  end subroutine trd_ref

end program rocsolver_sytrd_variants
