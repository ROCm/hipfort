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
! rocSOLVER gels: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Least squares solve (trans none) of two consistent overdetermined 4x3 systems
! with 2 right-hand sides, B = A * X (lda = ldb = 4): the first n rows of B must
! come back as X. info lives in device memory.
!!!!!!!!!!!!!!
!
program rocsolver_gels_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer, parameter :: nbatch = 2
  integer(c_int), parameter :: m = 4
  integer(c_int), parameter :: n = 3
  integer(c_int), parameter :: nrhs = 2
  integer(c_int), parameter :: lda = 4
  integer(c_int), parameter :: ldb = 4
  integer(c_int), parameter :: strideA = 12
  integer(c_int), parameter :: strideB = 8
  integer(c_int), parameter :: batch = 2
  integer(c_int64_t), parameter :: strideA_8 = strideA
  integer(c_int64_t), parameter :: strideB_8 = strideB
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_gels_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: Aref(lda,n,nbatch), X(n,nrhs), Bref(ldb,nrhs,nbatch)
    type(c_ptr) :: dInfo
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
    call make_x(X, .false.)
    do k = 1, nbatch
      Bref(:,:,k) = matmul(Aref(1:m,1:n,k), X)
    end do
    hB = real(Bref, c_float)
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 4
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_sgels_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_sgels_batched(handle, rocblas_operation_none, m, n, nrhs, dAarr, lda, &
         dBarr, ldb, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgels_batched")
    call down(1, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_sgels_batched")
    end do

    ! rocsolver_sgels_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_sgels_strided_batched(handle, rocblas_operation_none, m, n, nrhs, dA, &
         lda, strideA_8, dB, ldb, strideB_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_sgels_strided_batched")
    call down(2, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_sgels_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_double), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: Aref(lda,n,nbatch), X(n,nrhs), Bref(ldb,nrhs,nbatch)
    type(c_ptr) :: dInfo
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
    call make_x(X, .false.)
    do k = 1, nbatch
      Bref(:,:,k) = matmul(Aref(1:m,1:n,k), X)
    end do
    hB = real(Bref, c_double)
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_dgels_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_dgels_batched(handle, rocblas_operation_none, m, n, nrhs, dAarr, lda, &
         dBarr, ldb, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgels_batched")
    call down(1, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_dgels_batched")
    end do

    ! rocsolver_dgels_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_dgels_strided_batched(handle, rocblas_operation_none, m, n, nrhs, dA, &
         lda, strideA_8, dB, ldb, strideB_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dgels_strided_batched")
    call down(2, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_dgels_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_float_complex), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: Aref(lda,n,nbatch), X(n,nrhs), Bref(ldb,nrhs,nbatch)
    type(c_ptr) :: dInfo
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
    call make_x(X, .true.)
    do k = 1, nbatch
      Bref(:,:,k) = matmul(Aref(1:m,1:n,k), X)
    end do
    hB = cmplx(Bref, kind=c_float_complex)
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 8
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_cgels_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_cgels_batched(handle, rocblas_operation_none, m, n, nrhs, dAarr, lda, &
         dBarr, ldb, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgels_batched")
    call down(1, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_cgels_batched")
    end do

    ! rocsolver_cgels_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_cgels_strided_batched(handle, rocblas_operation_none, m, n, nrhs, dA, &
         lda, strideA_8, dB, ldb, strideB_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cgels_strided_batched")
    call down(2, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_cgels_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double_complex), target :: hB(ldb,nrhs,nbatch), hBo(ldb,nrhs,nbatch)
    type(c_ptr), target :: pB(nbatch)
    type(c_ptr) :: hBp(nbatch), hBop(nbatch), dB, dBarr
    integer(c_size_t) :: Bbytes
    complex(c_double) :: Aref(lda,n,nbatch), X(n,nrhs), Bref(ldb,nrhs,nbatch)
    type(c_ptr) :: dInfo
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
    call make_x(X, .true.)
    do k = 1, nbatch
      Bref(:,:,k) = matmul(Aref(1:m,1:n,k), X)
    end do
    hB = cmplx(Bref, kind=c_double_complex)
    Bbytes = int(ldb, c_size_t) * int(nrhs, c_size_t) * 16
    call hipCheck(hipMalloc(dB, Bbytes * nbatch))
    call mkptrs(pB, dBarr, Bbytes)
    hBo = hB
    do k = 1, nbatch
      hBp(k) = c_loc(hB(1,1,k))
      hBop(k) = c_loc(hBo(1,1,k))
    end do
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))

    ! rocsolver_zgels_batched
    call up(1, hAp, dA, pA, Abytes)
    call up(1, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_zgels_batched(handle, rocblas_operation_none, m, n, nrhs, dAarr, lda, &
         dBarr, ldb, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgels_batched")
    call down(1, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_zgels_batched")
    end do

    ! rocsolver_zgels_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call up(2, hBp, dB, pB, Bbytes)
    call rocsolverCheck(rocsolver_zgels_strided_batched(handle, rocblas_operation_none, m, n, nrhs, dA, &
         lda, strideA_8, dB, ldb, strideB_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zgels_strided_batched")
    call down(2, hBop, dB, pB, Bbytes)
    do k = 1, nbatch
      call expect(cmplx(hBo(1:n,:,k), kind=c_double), X, n*nrhs, tol, "rocsolver_zgels_strided_batched")
    end do

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dB))
    call freeptrs(pB, dBarr)
    call hipCheck(hipFree(dInfo))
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
    Aref(1:4,1:3,1) = reshape([ &
        2.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double, 3.0_c_double, &
        1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 4.0_c_double, 1.0_c_double &
        ], [4,3])
    if (cplx) then
      Aref(1:4,1:3,1) = Aref(1:4,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, &
          0.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double &
          ], [4,3])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, min(n, 4)
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
  end subroutine make_a

  subroutine make_x(X, cplx)
    complex(c_double), intent(out) :: X(n,nrhs)
    logical, intent(in) :: cplx
    X(1:3,1:2) = reshape([ &
        1.0_c_double, -1.0_c_double, 2.0_c_double, 2.0_c_double, 0.0_c_double, 1.0_c_double &
        ], [3,2])
    if (cplx) then
      X(1:3,1:2) = X(1:3,1:2) + (0.0_c_double, 1.0_c_double) * reshape([ &
          1.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, 1.0_c_double, 1.0_c_double &
          ], [3,2])
    end if
  end subroutine make_x

end program rocsolver_gels_variants
