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
! rocSOLVER hegvdx: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist),
! eform ax, eigenvectors on, eigenvalues 1 to n by index, on two 3x3 pairs A = L M L^H,
! B = L L^H (see make_ab, lda = ldb = 4, uplo upper). The eigenvalues are those of M, known in
! closed form and checked on the host. info, nev and the eigenvalues live in device memory.
! Every output read back is poisoned (0xFF bytes) before each call, and the
! strictly lower triangles and padding rows of A and B hold garbage. The eigenvectors
! are read back and checked against the true A and B: A z = w B z, Z^H B Z = I.
!!!!!!!!!!!!!!
!
program rocsolver_hegvdx_variants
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
  integer(c_int), parameter :: ldb = 4
  integer(c_int), parameter :: strideB = 12
  integer(c_int), parameter :: ldz = 4
  integer(c_int), parameter :: strideZ = 12
  integer(c_int), parameter :: il = 1
  integer(c_int), parameter :: iu = 3
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideW_8 = strideW
  integer(c_int64_t), parameter :: strideB_8 = strideB
  integer(c_int64_t), parameter :: strideZ_8 = strideZ
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_hegvdx_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Bref(ldb,n,nbatch)
    real(c_double) :: evref(n,nbatch)
    type(c_ptr) :: dInfo
    real(c_float), target :: hW(n,nbatch)
    type(c_ptr) :: dW
    complex(c_float_complex), target :: hB(ldb,n,nbatch), hBo(ldb,n,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_float_complex), target :: hZ(ldz,n,nbatch), hZo(ldz,n,nbatch)
    type(c_ptr), target :: pZ(nbatch)
    type(c_ptr) :: hZp(nbatch), hZop(nbatch), dZ, dZarr
    integer(c_size_t) :: Zbytes
    integer(c_int64_t) :: nev(nbatch)
    type(c_ptr) :: dNev
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_ab(Aref, Bref, evref)
    hA = cmplx(garbled(Aref), kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dW, int(n, c_size_t) * 4 * nbatch))
    hB = cmplx(garbled(Bref), kind=c_float_complex)
    Bbytes = int(ldb, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    hZ = cmplx((0.0_c_double, 0.0_c_double), kind=c_float_complex)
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

    ! rocsolver_chegvdx_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call poison(dW, int(n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_m(1, dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_chegvdx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
         rocblas_erange_index, rocblas_fill_upper, n, dAarr, lda, dBarr, ldb, 0.0_c_float, 0.0_c_float, &
         il, iu, dNev, dW, strideW_8, dZarr, ldz, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_chegvdx_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_chegvdx_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_chegvdx_batched")
    call down(1, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), cmplx(hZo, kind=c_double), ldz, nbatch, tol, &
         "rocsolver_chegvdx_batched", Bref)

    ! rocsolver_chegvdx_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call poison(dW, int(n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_m(2, dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_chegvdx_strided_batched(handle, rocblas_eform_ax, &
         rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, lda, strideA_8, dB, &
         ldb, strideB_8, 0.0_c_float, 0.0_c_float, il, iu, dNev, dW, strideW_8, dZ, ldz, strideZ_8, &
         dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_chegvdx_strided_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_chegvdx_strided_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_chegvdx_strided_batched")
    call down(2, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), cmplx(hZo, kind=c_double), ldz, nbatch, tol, &
         "rocsolver_chegvdx_strided_batched", Bref)

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dZ))
    call freeptrs(pZ, dZarr)
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNev))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Bref(ldb,n,nbatch)
    real(c_double) :: evref(n,nbatch)
    type(c_ptr) :: dInfo
    real(c_double), target :: hW(n,nbatch)
    type(c_ptr) :: dW
    complex(c_double_complex), target :: hB(ldb,n,nbatch), hBo(ldb,n,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double_complex), target :: hZ(ldz,n,nbatch), hZo(ldz,n,nbatch)
    type(c_ptr), target :: pZ(nbatch)
    type(c_ptr) :: hZp(nbatch), hZop(nbatch), dZ, dZarr
    integer(c_size_t) :: Zbytes
    integer(c_int64_t) :: nev(nbatch)
    type(c_ptr) :: dNev
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_ab(Aref, Bref, evref)
    hA = cmplx(garbled(Aref), kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(dW, int(n, c_size_t) * 8 * nbatch))
    hB = cmplx(garbled(Bref), kind=c_double_complex)
    Bbytes = int(ldb, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    hZ = cmplx((0.0_c_double, 0.0_c_double), kind=c_double_complex)
    Zbytes = int(ldz, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dZ, Zbytes * nbatch))
    call mkptrs(pZ, dZarr, Zbytes)
    hZo = hZ
    do k = 1, nbatch
      hZp(k) = c_loc(hZ(1,1,k))
      hZop(k) = c_loc(hZo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    call hipCheck(hipMalloc(dNev, 8_c_size_t * nbatch))

    ! rocsolver_zhegvdx_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call poison(dW, int(n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_m(1, dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_zhegvdx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
         rocblas_erange_index, rocblas_fill_upper, n, dAarr, lda, dBarr, ldb, 0.0_c_double, &
         0.0_c_double, il, iu, dNev, dW, strideW_8, dZarr, ldz, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zhegvdx_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_zhegvdx_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_zhegvdx_batched")
    call down(1, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), cmplx(hZo, kind=c_double), ldz, nbatch, tol, &
         "rocsolver_zhegvdx_batched", Bref)

    ! rocsolver_zhegvdx_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call poison(dW, int(n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call poison(dNev, 8_c_size_t * nbatch)
    call poison_m(2, dZ, pZ, Zbytes)
    call rocsolverCheck(rocsolver_zhegvdx_strided_batched(handle, rocblas_eform_ax, &
         rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, lda, strideA_8, dB, &
         ldb, strideB_8, 0.0_c_double, 0.0_c_double, il, iu, dNev, dW, strideW_8, dZ, ldz, strideZ_8, &
         dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zhegvdx_strided_batched")
    call get_ints(dNev, nbatch, .false., nev)
    if (any(nev(1:nbatch) /= n)) then
      write(*,*) "FAILED! rocsolver_zhegvdx_strided_batched nev = ", nev(1:nbatch)
      call exit(1)
    end if
    call hipCheck(hipMemcpy(c_loc(hW(1,1)), dW, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call check_ev(evref, real(hW, c_double), nbatch, tol, "rocsolver_zhegvdx_strided_batched")
    call down(2, hZop, dZ, pZ, Zbytes)
    call check_evec(Aref, real(hW, c_double), cmplx(hZo, kind=c_double), ldz, nbatch, tol, &
         "rocsolver_zhegvdx_strided_batched", Bref)

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dZ))
    call freeptrs(pZ, dZarr)
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dNev))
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

  ! Entry 1 is the tridiagonal matrix below, entry 2 the same plus 2 I. The
  ! complex precisions add i above and -i below the diagonal, so the off
  ! diagonal entries have modulus sqrt(2) and the eigenvalues are 0, 2, 4
  ! instead of 2 - sqrt(2), 2, 2 + sqrt(2). scale multiplies the eigenvalues.
  subroutine make_a(Aref, evref, cplx, scale)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch)
    real(c_double), intent(out) :: evref(n,nbatch)
    logical, intent(in) :: cplx
    real(c_double), intent(in) :: scale
    integer :: i
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        2.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, 2.0_c_double, 1.0_c_double, &
        0.0_c_double, 1.0_c_double, 2.0_c_double &
        ], [3,3])
    if (cplx) then
      Aref(1:3,1:3,1) = Aref(1:3,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          0.0_c_double, -1.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, -1.0_c_double, &
          0.0_c_double, 1.0_c_double, 0.0_c_double &
          ], [3,3])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, n
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
    if (cplx) then
      evref(:,1) = [0.0_c_double, 2.0_c_double, 4.0_c_double]
    else
      evref(:,1) = [2.0_c_double - sqrt(2.0_c_double), 2.0_c_double, 2.0_c_double + sqrt(2.0_c_double)]
    end if
    evref(:,2) = evref(:,1) + 2.0_c_double
    evref = evref * scale
  end subroutine make_a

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

  ! Fill bytes bytes of device memory with 0xFF: NaN for the floating point
  ! outputs and -1 for the integer ones, so an output the routine did not write
  ! (or a stale one from the previous variant) fails the checks
  subroutine poison(d, bytes)
    type(c_ptr), intent(in) :: d
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMemset(d, 255, bytes))
  end subroutine poison

  ! Poison the matrices of every batch entry, same layouts as up
  subroutine poison_m(mode, dS, dP, bytes)
    integer, intent(in) :: mode
    type(c_ptr), intent(in) :: dS, dP(nbatch)
    integer(c_size_t), intent(in) :: bytes
    integer :: k
    if (mode == 1) then
      do k = 1, nbatch
        call poison(dP(k), bytes)
      end do
    else
      call poison(dS, bytes * nbatch)
    end if
  end subroutine poison_m

  ! The matrix as uploaded: the strictly lower triangle (not referenced with
  ! uplo upper) and the padding rows n+1:lda hold garbage, so a binding passing
  ! the wrong uplo or leading dimension gives a wrong answer
  function garbled(A) result(G)
    complex(c_double), intent(in) :: A(lda,n,nbatch)
    complex(c_double) :: G(lda,n,nbatch)
    integer :: j
    G = A
    do j = 1, n
      G(j+1:lda,j,:) = (99.0_c_double, -7.0_c_double)
    end do
  end function garbled

  ! The eigenvectors: the columns z_j of every Z(1:n,1:n,k) must satisfy
  ! A z_j = w_j B z_j and Z^H B Z = I, with the true Hermitian A and B
  ! (B = I when absent). Written so that a NaN entry also fails (maxval may skip it).
  subroutine check_evec(Aref, w, Z, ldz_, cnt, tol, what, Bref)
    integer, intent(in) :: ldz_, cnt
    complex(c_double), intent(in) :: Aref(lda,n,nbatch), Z(ldz_,n,nbatch)
    real(c_double), intent(in) :: w(n,nbatch), tol
    character(len=*), intent(in) :: what
    complex(c_double), intent(in), optional :: Bref(lda,n,nbatch)
    complex(c_double) :: A(n,n), B(n,n), V(n,n), R(n,n)
    real(c_double) :: err, scale
    integer :: j, k
    do k = 1, cnt
      A = Aref(1:n,1:n,k)
      B = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        B(j,j) = (1.0_c_double, 0.0_c_double)
      end do
      if (present(Bref)) B = Bref(1:n,1:n,k)
      V = Z(1:n,1:n,k)
      do j = 1, n
        R(:,j) = matmul(A, V(:,j)) - w(j,k) * matmul(B, V(:,j))
      end do
      err = maxval(abs(R))
      scale = max(1.0_c_double, maxval(abs(A)), maxval(abs(B)) * maxval(abs(w(:,k)))) * &
              max(1.0_c_double, maxval(abs(V)))
      if (.not. all(abs(R) <= tol * scale)) then
        write(*,*) "FAILED! ", what, " entry ", k, " residual ||A z - w B z|| = ", err
        call exit(1)
      end if
      R = matmul(conjg(transpose(V)), matmul(B, V))
      do j = 1, n
        R(j,j) = R(j,j) - 1.0_c_double
      end do
      err = maxval(abs(R))
      scale = max(1.0_c_double, maxval(abs(B))) * max(1.0_c_double, maxval(abs(V)))**2
      if (.not. all(abs(R) <= tol * scale)) then
        write(*,*) "FAILED! ", what, " entry ", k, " ||Z^H B Z - I|| = ", err
        call exit(1)
      end if
    end do
  end subroutine check_evec

  ! Generalized problem A z = lambda B z with B = L L^H and A = L M L^H, M the
  ! matrices of make_a: (A, B) has the eigenvalues of M. L is a different unit
  ! lower triangular complex matrix per batch entry, so neither B nor A is
  ! diagonal or shared between the entries, and A and B have exact entries.
  subroutine make_ab(Aref, Bref, evref)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch), Bref(lda,n,nbatch)
    real(c_double), intent(out) :: evref(n,nbatch)
    complex(c_double) :: M(lda,n,nbatch), L(n,n)
    integer :: k
    call make_a(M, evref, .true., 1.0_c_double)
    Aref = (0.0_c_double, 0.0_c_double)
    Bref = (0.0_c_double, 0.0_c_double)
    do k = 1, nbatch
      if (k == 1) then
        L = reshape([ &
            (1.0_c_double, 0.0_c_double), (0.0_c_double, 1.0_c_double), (0.0_c_double, 0.0_c_double), &
            (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), &
            (0.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double) &
            ], [3,3])
      else
        L = reshape([ &
            (1.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (0.0_c_double, -1.0_c_double), &
            (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), &
            (0.0_c_double, 0.0_c_double), (0.0_c_double, 0.0_c_double), (1.0_c_double, 0.0_c_double) &
            ], [3,3])
      end if
      Aref(1:n,1:n,k) = matmul(L, matmul(M(1:n,1:n,k), conjg(transpose(L))))
      Bref(1:n,1:n,k) = matmul(L, conjg(transpose(L)))
    end do
  end subroutine make_ab

end program rocsolver_hegvdx_variants
