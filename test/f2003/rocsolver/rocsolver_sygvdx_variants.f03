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
! rocSOLVER sygvdx: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist),
! eform ax, eigenvectors on, eigenvalues 1 to n by index, on two 3x3 symmetric definite pencils (A, B)
! (lda = 4, ldb = ldz = 5, uplo upper). The eigenvalues are known in closed form and checked on
! the host. info, nev and the eigenvalues live in device memory.
! Every output read back is poisoned (0xFF bytes) before every call and the strictly lower
! triangle of the uploaded matrices holds garbage, so a call that does not write its
! outputs or reads the wrong triangle fails.
! The eigenvectors are read back and checked through A Z = B Z diag(W) and
! Z^T B Z = I.
!!!!!!!!!!!!!!
!
program rocsolver_sygvdx_variants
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
  integer(c_int), parameter :: strideD = 3
  integer(c_int), parameter :: strideE = 3
  integer(c_int), parameter :: strideW = 3
  integer(c_int), parameter :: batch = 2
  integer(c_int), parameter :: ldb = 5
  integer(c_int), parameter :: strideB = 15
  integer(c_int), parameter :: ldz = 5
  integer(c_int), parameter :: strideZ = 15
  integer(c_int), parameter :: il = 1
  integer(c_int), parameter :: iu = 3
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideW_8 = strideW
  integer(c_int64_t), parameter :: strideB_8 = strideB
  integer(c_int64_t), parameter :: strideZ_8 = strideZ
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sygvdx_variants' (Fortran 2003 interfaces) - "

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
    complex(c_double) :: Aref(lda,n,nbatch), Bref(ldb,n,nbatch)
    real(c_double) :: evref(n,nbatch)
    type(c_ptr) :: dInfo
    real(c_float), target :: hW(n,nbatch)
    type(c_ptr) :: dW
    real(c_float), target :: hB(ldb,n,nbatch), hBo(ldb,n,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    real(c_float), target :: hZ(ldz,n,nbatch), hZo(ldz,n,nbatch)
    type(c_ptr), target :: pZ(nbatch)
    type(c_ptr) :: hZp(nbatch), hZop(nbatch), dZ, dZarr
    integer(c_size_t) :: Zbytes
    integer(c_int64_t) :: nev(nbatch)
    type(c_ptr) :: dNev
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_ab(Aref, Bref, evref)
    hA = real(upper_only(Aref), c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dW, int(n, c_size_t) * 4 * nbatch))
    hB = real(upper_only(Bref), c_float)
    Bbytes = int(ldb, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    hZ = real((0.0_c_double, 0.0_c_double), c_float)
    Zbytes = int(ldz, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dZ, Zbytes * nbatch))
    call mkptrs(pZ, dZarr, Zbytes)
    hZo = hZ
    do k = 1, nbatch
      hZp(k) = c_loc(hZ(1,1,k))
      hZop(k) = c_loc(hZo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dNev, 8_c_size_t * nbatch))

    ! rocsolver_ssygvdx_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call poison(dW, c_sizeof(hW))
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_mat(dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_ssygvdx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
         rocblas_erange_index, rocblas_fill_upper, n, dAarr, lda, dBarr, ldb, 0.0_c_float, 0.0_c_float, &
         il, iu, dNev, dW, strideW_8, dZarr, ldz, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_ssygvdx_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_ssygvdx_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_ssygvdx_batched")
    call down(1, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), real(hZo, c_double), nbatch, tol, &
         "rocsolver_ssygvdx_batched", Bref)

    ! rocsolver_ssygvdx_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call poison(dW, c_sizeof(hW))
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_mat(dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_ssygvdx_strided_batched(handle, rocblas_eform_ax, &
         rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, lda, strideA_8, dB, &
         ldb, strideB_8, 0.0_c_float, 0.0_c_float, il, iu, dNev, dW, strideW_8, dZ, ldz, strideZ_8, &
         dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_ssygvdx_strided_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_ssygvdx_strided_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_ssygvdx_strided_batched")
    call down(2, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), real(hZo, c_double), nbatch, tol, &
         "rocsolver_ssygvdx_strided_batched", Bref)

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dZ))
    call freeptrs(pZ, dZarr)
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNev))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Bref(ldb,n,nbatch)
    real(c_double) :: evref(n,nbatch)
    type(c_ptr) :: dInfo
    real(c_double), target :: hW(n,nbatch)
    type(c_ptr) :: dW
    real(c_double), target :: hB(ldb,n,nbatch), hBo(ldb,n,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    real(c_double), target :: hZ(ldz,n,nbatch), hZo(ldz,n,nbatch)
    type(c_ptr), target :: pZ(nbatch)
    type(c_ptr) :: hZp(nbatch), hZop(nbatch), dZ, dZarr
    integer(c_size_t) :: Zbytes
    integer(c_int64_t) :: nev(nbatch)
    type(c_ptr) :: dNev
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_ab(Aref, Bref, evref)
    hA = real(upper_only(Aref), c_double)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dW, int(n, c_size_t) * 8 * nbatch))
    hB = real(upper_only(Bref), c_double)
    Bbytes = int(ldb, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    hZ = real((0.0_c_double, 0.0_c_double), c_double)
    Zbytes = int(ldz, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dZ, Zbytes * nbatch))
    call mkptrs(pZ, dZarr, Zbytes)
    hZo = hZ
    do k = 1, nbatch
      hZp(k) = c_loc(hZ(1,1,k))
      hZop(k) = c_loc(hZo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dNev, 8_c_size_t * nbatch))

    ! rocsolver_dsygvdx_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call poison(dW, c_sizeof(hW))
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_mat(dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_dsygvdx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
         rocblas_erange_index, rocblas_fill_upper, n, dAarr, lda, dBarr, ldb, 0.0_c_double, &
         0.0_c_double, il, iu, dNev, dW, strideW_8, dZarr, ldz, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dsygvdx_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_dsygvdx_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_dsygvdx_batched")
    call down(1, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), real(hZo, c_double), nbatch, tol, &
         "rocsolver_dsygvdx_batched", Bref)

    ! rocsolver_dsygvdx_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call poison(dW, c_sizeof(hW))
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_mat(dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_dsygvdx_strided_batched(handle, rocblas_eform_ax, &
         rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, lda, strideA_8, dB, &
         ldb, strideB_8, 0.0_c_double, 0.0_c_double, il, iu, dNev, dW, strideW_8, dZ, ldz, strideZ_8, &
         dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dsygvdx_strided_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_dsygvdx_strided_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_dsygvdx_strided_batched")
    call down(2, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), real(hZo, c_double), nbatch, tol, &
         "rocsolver_dsygvdx_strided_batched", Bref)

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dZ))
    call freeptrs(pZ, dZarr)
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNev))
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

  ! Entry k is the pencil (A, B) with B = M^T M symmetric positive definite and
  ! A = M^T diag(t) M, so A z = lambda B z has the eigenvalues t: M = [1 1 0;
  ! 0 1 1; 0 0 1], t = -1, 2, 5 for entry 1 and M = [2 0 1; 1 1 0; 0 1 2],
  ! t = 1, 3, 4 for entry 2 (checked on the host with numpy). Both matrices are
  ! symmetric, so the order of the reshape does not matter.
  subroutine make_ab(Aref, Bref, evref)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch), Bref(ldb,n,nbatch)
    real(c_double), intent(out) :: evref(n,nbatch)
    Aref = (0.0_c_double, 0.0_c_double)
    Bref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = cmplx(reshape([-1, -1, 0, -1, 1, 2, 0, 2, 7], [3,3]), kind=c_double)
    Bref(1:3,1:3,1) = cmplx(reshape([1, 1, 0, 1, 2, 1, 0, 1, 2], [3,3]), kind=c_double)
    Aref(1:3,1:3,2) = cmplx(reshape([7, 3, 2, 3, 7, 8, 2, 8, 17], [3,3]), kind=c_double)
    Bref(1:3,1:3,2) = cmplx(reshape([5, 1, 2, 1, 2, 2, 2, 2, 5], [3,3]), kind=c_double)
    evref(:,1) = [-1.0_c_double, 2.0_c_double, 5.0_c_double]
    evref(:,2) = [1.0_c_double, 3.0_c_double, 4.0_c_double]
  end subroutine make_ab

  ! Fill bytes of device memory with 0xFF bytes: NaN for the floating point
  ! outputs and -1 for the integer ones, so an output the routine did not write
  ! fails its check
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, bytes))
  end subroutine poison

  ! Poison both the strided allocation dS and every batched allocation dP(k)
  subroutine poison_mat(dS, dP, bytes)
    type(c_ptr), intent(in) :: dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    call poison(dS, bytes * nbatch)
    do k = 1, nbatch
      call poison(dP(k), bytes)
    end do
  end subroutine poison_mat

  ! The copy of a symmetric matrix that is uploaded with uplo upper: its
  ! strictly lower triangle holds garbage, so reading the wrong triangle fails
  function upper_only(Mref) result(Mg)
    complex(c_double), intent(in) :: Mref(:,:,:)
    complex(c_double) :: Mg(size(Mref,1),size(Mref,2),size(Mref,3))
    integer :: i, j
    Mg = Mref
    do j = 1, n
      do i = j + 1, n
        Mg(i,j,:) = (7.0_c_double, 0.0_c_double)
      end do
    end do
  end function upper_only

  ! The eigenvectors Z of the first cnt entries: A Z = B Z diag(ev) and
  ! Z^T B Z = I (B = I when Bref is absent), relative to the norms of A and B.
  ! The norms are sums, so a NaN left by the poison fails the check.
  subroutine check_evec(Aref, ev, Z, cnt, tol, what, Bref)
    complex(c_double), intent(in) :: Aref(:,:,:)
    real(c_double), intent(in) :: ev(n,nbatch), Z(:,:,:)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double), intent(in), optional :: Bref(:,:,:)
    real(c_double) :: A(n,n), B(n,n), V(n,n), R(n,n), G(n,n), res, orth
    integer :: i, k
    do k = 1, cnt
      A = real(Aref(1:n,1:n,k), c_double)
      B = 0
      do i = 1, n
        B(i,i) = 1
      end do
      if (present(Bref)) B = real(Bref(1:n,1:n,k), c_double)
      V = Z(1:n,1:n,k)
      G = matmul(B, V)
      R = matmul(A, V)
      do i = 1, n
        R(:,i) = R(:,i) - ev(i,k) * G(:,i)
      end do
      G = matmul(transpose(V), G)
      do i = 1, n
        G(i,i) = G(i,i) - 1
      end do
      res = sqrt(sum(R**2)) / (sqrt(sum(A**2)) + sqrt(sum(ev(:,k)**2)) * sqrt(sum(B**2)))
      orth = sqrt(sum(G**2))
      if (.not. (res <= tol .and. orth <= tol)) then
        write(*,*) "FAILED! ", what, " entry ", k, " eigenvector residual ", res, " orthonormality ", orth
        call exit(1)
      end if
    end do
  end subroutine check_evec

  ! The eigenvalues of every entry, in ascending order
  subroutine check_ev(evref, ev, cnt, tol, what)
    real(c_double), intent(in) :: evref(n,nbatch), ev(n,nbatch)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    integer :: k
    do k = 1, cnt
      call expect(cmplx(ev(:,k), kind=c_double), cmplx(evref(:,k), kind=c_double), n, tol, what)
    end do
  end subroutine check_ev

end program rocsolver_sygvdx_variants
