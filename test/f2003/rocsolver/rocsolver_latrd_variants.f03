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
! rocSOLVER latrd: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Reduction of the first k = 2 columns of a 4x4 Hermitian matrix (symmetric for s,
! lda = 4, uplo lower, garbage in the strictly upper triangle). E, tau and W are
! poisoned before the call, then E(1:k), tau(1:k), W and the reflectors left in A
! are checked on the host against the true A by invariants that hold whatever the
! sign convention of the reflectors (see check_latrd).
!!!!!!!!!!!!!!
!
program rocsolver_latrd_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: n = 4
  integer(c_int), parameter :: kk = 2
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: ldw = 4
  integer(c_int), parameter :: batch = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_latrd_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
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
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    real(c_float), target :: htau(n,nbatch)
    type(c_ptr) :: dtau
    real(c_float), target :: hW(ldw*kk,nbatch)
    type(c_ptr) :: dW
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, .false.)
    hA = real(garbled(Aref), c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dtau, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dW, int(ldw*kk, c_size_t) * 4 * nbatch))

    ! rocsolver_slatrd
    call up(0, hAp, dA, pA, Abytes)
    call poison(dE, int(n, c_size_t) * 4 * nbatch)
    call poison(dtau, int(n, c_size_t) * 4 * nbatch)
    call poison(dW, int(ldw*kk, c_size_t) * 4 * nbatch)
    call rocsolverCheck(rocsolver_slatrd(handle, rocblas_fill_lower, n, kk, dA, lda, dE, dtau, dW, ldw))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(htau(1,1)), dtau, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(ldw*kk, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call down(0, hAop, dA, pA, Abytes)
    call check_latrd(Aref(:,:,1), cmplx(hAo(:,:,1), kind=c_double), real(hE(:,1), c_double), &
         cmplx(htau(:,1), kind=c_double), reshape(cmplx(hW(:,1), kind=c_double), [ldw,kk]), tol, &
         "rocsolver_slatrd")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dtau))
    call hipCheck(hipFree(dW))
  end subroutine run_s

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    complex(c_float_complex), target :: htau(n,nbatch)
    type(c_ptr) :: dtau
    complex(c_float_complex), target :: hW(ldw*kk,nbatch)
    type(c_ptr) :: dW
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, .true.)
    hA = cmplx(garbled(Aref), kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dtau, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dW, int(ldw*kk, c_size_t) * 8 * nbatch))

    ! rocsolver_clatrd
    call up(0, hAp, dA, pA, Abytes)
    call poison(dE, int(n, c_size_t) * 4 * nbatch)
    call poison(dtau, int(n, c_size_t) * 8 * nbatch)
    call poison(dW, int(ldw*kk, c_size_t) * 8 * nbatch)
    call rocsolverCheck(rocsolver_clatrd(handle, rocblas_fill_lower, n, kk, dA, lda, dE, dtau, dW, ldw))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(htau(1,1)), dtau, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(ldw*kk, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call down(0, hAop, dA, pA, Abytes)
    call check_latrd(Aref(:,:,1), cmplx(hAo(:,:,1), kind=c_double), real(hE(:,1), c_double), &
         cmplx(htau(:,1), kind=c_double), reshape(cmplx(hW(:,1), kind=c_double), [ldw,kk]), tol, &
         "rocsolver_clatrd")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dtau))
    call hipCheck(hipFree(dW))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_double), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    complex(c_double_complex), target :: htau(n,nbatch)
    type(c_ptr) :: dtau
    complex(c_double_complex), target :: hW(ldw*kk,nbatch)
    type(c_ptr) :: dW
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, .true.)
    hA = cmplx(garbled(Aref), kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dtau, int(n, c_size_t) * 16 * nbatch))
    call hipCheck(hipMalloc(dW, int(ldw*kk, c_size_t) * 16 * nbatch))

    ! rocsolver_zlatrd
    call up(0, hAp, dA, pA, Abytes)
    call poison(dE, int(n, c_size_t) * 8 * nbatch)
    call poison(dtau, int(n, c_size_t) * 16 * nbatch)
    call poison(dW, int(ldw*kk, c_size_t) * 16 * nbatch)
    call rocsolverCheck(rocsolver_zlatrd(handle, rocblas_fill_lower, n, kk, dA, lda, dE, dtau, dW, ldw))
    call hipCheck(hipMemcpy(c_loc(hE(1,1)), dE, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(htau(1,1)), dtau, int(n, c_size_t) * 16 * nbatch, hipMemcpyDeviceToHost))
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(ldw*kk, c_size_t) * 16 * nbatch, hipMemcpyDeviceToHost))
    call down(0, hAop, dA, pA, Abytes)
    call check_latrd(Aref(:,:,1), cmplx(hAo(:,:,1), kind=c_double), real(hE(:,1), c_double), &
         cmplx(htau(:,1), kind=c_double), reshape(cmplx(hW(:,1), kind=c_double), [ldw,kk]), tol, &
         "rocsolver_zlatrd")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dtau))
    call hipCheck(hipFree(dW))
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
      ! written so that a NaN also fails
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
    Aref(1:4,1:4,1) = reshape([ &
        10.0_c_double, 2.0_c_double, 3.0_c_double, 6.0_c_double, 2.0_c_double, 11.0_c_double, &
        1.0_c_double, 0.0_c_double, 3.0_c_double, 1.0_c_double, 12.0_c_double, 2.0_c_double, &
        6.0_c_double, 0.0_c_double, 2.0_c_double, 13.0_c_double &
        ], [4,4])
    if (cplx) then
      Aref(1:4,1:4,1) = Aref(1:4,1:4,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          0.0_c_double, -1.0_c_double, 2.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, &
          -1.0_c_double, -1.0_c_double, -2.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, &
          0.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double &
          ], [4,4])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, min(n, 4)
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
  end subroutine make_a

  ! Fill bytes bytes of device memory with 0xFF (NaN), so an output the routine
  ! did not write fails the checks
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, bytes))
  end subroutine poison

  ! The matrix as uploaded: the strictly upper triangle (not referenced with
  ! uplo lower) holds garbage, so a binding passing the wrong uplo fails
  function garbled(A) result(G)
    complex(c_double), intent(in) :: A(lda,n,nbatch)
    complex(c_double) :: G(lda,n,nbatch)
    integer :: j
    G = A
    do j = 2, n
      G(1:j-1,j,:) = (99.0_c_double, -7.0_c_double)
    end do
  end function garbled

  ! err (relative to scale) must be at most tol; any NaN in d fails
  subroutine check_res(d, scale, tol, what)
    complex(c_double), intent(in) :: d(:,:)
    real(c_double), intent(in) :: scale, tol
    character(len=*), intent(in) :: what
    if (.not. all(abs(d) <= tol * scale)) then
      write(*,*) "FAILED! ", what, " error = ", maxval(abs(d)) / scale, " tolerance = ", tol
      call exit(1)
    end if
  end subroutine check_res

  ! Check latrd (uplo lower) against the true Hermitian A whatever the sign
  ! convention of the reflectors: with v_i = (0, .., 0, 1, Aout(i+2:n,i)) and
  ! H(i) = I - tau(i) v_i v_i^H, Q = H(1) ... H(kk) must be unitary, T = Q^H A Q
  ! must be tridiagonal in its first kk columns with the diagonal of Aout and
  ! the subdiagonal E(1:kk), and the trailing block of T must be the update
  ! A22 - V2 W2^H - W2 V2^H that W is returned for (rows kk+1:n of V and W).
  subroutine check_latrd(Aref, Aout, E, tau, W, tol, what)
    complex(c_double), intent(in) :: Aref(lda,n), Aout(lda,n), tau(n), W(ldw,kk)
    real(c_double), intent(in) :: E(n), tol
    character(len=*), intent(in) :: what
    complex(c_double) :: Id(n,n), Q(n,n), T(n,n), R(n,n), V(n,kk)
    real(c_double) :: scale
    integer :: i
    Id = (0.0_c_double, 0.0_c_double)
    do i = 1, n
      Id(i,i) = (1.0_c_double, 0.0_c_double)
    end do
    V = (0.0_c_double, 0.0_c_double)
    Q = Id
    do i = 1, kk
      V(i+1,i) = (1.0_c_double, 0.0_c_double)
      V(i+2:n,i) = Aout(i+2:n,i)
      Q = matmul(Q, Id - tau(i) * matmul(reshape(V(:,i), [n,1]), reshape(conjg(V(:,i)), [1,n])))
    end do
    scale = max(1.0_c_double, maxval(abs(Aref(1:n,1:n))))
    call check_res(matmul(conjg(transpose(Q)), Q) - Id, 1.0_c_double, tol, what // " Q^H Q - I")
    T = matmul(conjg(transpose(Q)), matmul(Aref(1:n,1:n), Q))
    R = (0.0_c_double, 0.0_c_double)
    do i = 1, kk
      R(i,i) = T(i,i) - Aout(i,i)
      R(i+1,i) = T(i+1,i) - E(i)
      R(i+2:n,i) = T(i+2:n,i)
    end do
    call check_res(R, scale, tol, what // " tridiagonal block (diagonal, E, zeros)")
    call check_res(T(kk+1:n,kk+1:n) - (Aref(kk+1:n,kk+1:n) &
         - matmul(V(kk+1:n,:), conjg(transpose(W(kk+1:n,:)))) &
         - matmul(W(kk+1:n,:), conjg(transpose(V(kk+1:n,:))))), scale, tol, what // " trailing update (W)")
  end subroutine check_latrd

end program rocsolver_latrd_variants
