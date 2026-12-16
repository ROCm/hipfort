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
! rocSOLVER potri: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Each call inverts A = U^H * U from its given upper Cholesky factor U (upper triangle
! of inv(A) written),
! on two 3x3 matrices (lda = 4), and is checked on the host by A * inv(A) = I.
! info lives in device memory, int64 for the _64 routines.
!!!!!!!!!!!!!!
!
program rocsolver_potri_variants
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
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_potri_variants' (Fortran 2003 interfaces) - "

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
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, Ao, .false.)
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

    ! rocsolver_spotri
    call up(0, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_spotri(handle, rocblas_fill_upper, n, dA, lda, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_spotri")
    call down(0, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), 1, tol, "rocsolver_spotri")

    ! rocsolver_spotri_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_spotri_batched(handle, rocblas_fill_upper, n, dAarr, lda, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_spotri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_spotri_batched")

    ! rocsolver_spotri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_spotri_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_spotri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_spotri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, Ao, .false.)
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

    ! rocsolver_dpotri_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_dpotri_batched(handle, rocblas_fill_upper, n, dAarr, lda, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dpotri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_dpotri_batched")

    ! rocsolver_dpotri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_dpotri_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_dpotri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_dpotri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call make_a(Aref, Ao, .true.)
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

    ! rocsolver_cpotri
    call up(0, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cpotri(handle, rocblas_fill_upper, n, dA, lda, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_cpotri")
    call down(0, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), 1, tol, "rocsolver_cpotri")

    ! rocsolver_cpotri_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cpotri_batched(handle, rocblas_fill_upper, n, dAarr, lda, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cpotri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_cpotri_batched")

    ! rocsolver_cpotri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_cpotri_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_cpotri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_cpotri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    complex(c_double) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call make_a(Aref, Ao, .true.)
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

    ! rocsolver_zpotri
    call up(0, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zpotri(handle, rocblas_fill_upper, n, dA, lda, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zpotri")
    call down(0, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), 1, tol, "rocsolver_zpotri")

    ! rocsolver_zpotri_batched
    call up(1, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zpotri_batched(handle, rocblas_fill_upper, n, dAarr, lda, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zpotri_batched")
    call down(1, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_zpotri_batched")

    ! rocsolver_zpotri_strided_batched
    call up(2, hAp, dA, pA, Abytes)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zpotri_strided_batched(handle, rocblas_fill_upper, n, dA, lda, &
         strideA_8, dInfo, batch))
    call check_info(dInfo, nbatch, .false., "rocsolver_zpotri_strided_batched")
    call down(2, hAop, dA, pA, Abytes)
    call check_inv(Ao, cmplx(hAo, kind=c_double), nbatch, tol, "rocsolver_zpotri_strided_batched")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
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
  ! The complex precisions add an imaginary part. Ao is the matrix A these
  ! inputs stand for.
  subroutine make_a(Aref, Ao, cplx)
    complex(c_double), intent(out) :: Aref(lda,n,nbatch), Ao(n,n,nbatch)
    logical, intent(in) :: cplx
    complex(c_double) :: U(n,n), D(n,n), row(n)
    integer :: i, j, k
    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1:3,1:3,1) = reshape([ &
        2.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 3.0_c_double, 0.0_c_double, &
        1.0_c_double, 1.0_c_double, 2.0_c_double &
        ], [3,3])
    if (cplx) then
      Aref(1:3,1:3,1) = Aref(1:3,1:3,1) + (0.0_c_double, 1.0_c_double) * reshape([ &
          0.0_c_double, 0.0_c_double, 0.0_c_double, 1.0_c_double, 0.0_c_double, 0.0_c_double, &
          0.0_c_double, 1.0_c_double, 0.0_c_double &
          ], [3,3])
    end if
    Aref(:,:,2) = Aref(:,:,1)
    do i = 1, n
      Aref(i,i,2) = Aref(i,i,2) + 2.0_c_double
    end do
    do k = 1, nbatch
      ! A = U^H * U with U the upper triangle (the Cholesky factor)
      U = (0.0_c_double, 0.0_c_double)
      do j = 1, n
        U(1:j,j) = Aref(1:j,j,k)
      end do
      Ao(:,:,k) = matmul(conjg(transpose(U)), U)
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
      ! only the upper triangle of inv(A) is written, A is Hermitian
      do j = 1, n
        do i = 1, n
          if (i <= j) then
            G(i,j) = F(i,j,k)
          else
            G(i,j) = conjg(F(j,i,k))
          end if
        end do
      end do
      call expect(matmul(Ao(:,:,k), G), Id, n*n, tol, what)
    end do
  end subroutine check_inv

end program rocsolver_potri_variants
