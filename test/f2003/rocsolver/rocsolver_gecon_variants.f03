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
! rocSOLVER gecon: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Reciprocal condition number in the one norm of A = diag(1, 2, 4), given as its
! LU factors (L = I, U = A, lda = 4) with anorm = ||A||_1 = 4 in device memory:
! rcond = 1 / (||A||_1 * ||inv(A)||_1) = 1/4, read back from device memory.
!!!!!!!!!!!!!!
!
program rocsolver_gecon_variants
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
  integer(c_int), parameter :: batch = 2
  integer(c_int64_t), parameter :: n_8 = n
  integer(c_int64_t), parameter :: lda_8 = lda
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_gecon_variants' (Fortran 2003 interfaces) - "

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
    real(c_float), target :: hanorm(1,nbatch)
    type(c_ptr) :: danorm
    real(c_float), target :: hrcond(1,nbatch)
    type(c_ptr) :: drcond
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1,1,:) = 1
    Aref(2,2,:) = 2
    Aref(3,3,:) = 4
    hA = real(Aref, c_float)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 4
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(danorm, int(1, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(drcond, int(1, c_size_t) * 4 * nbatch))
    hanorm = 4
    call hipCheck(hipMemcpy(danorm, c_loc(hanorm(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_sgecon
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_sgecon(handle, rocsolver_norm_type_one, n, dA, lda, danorm, drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_sgecon")

    ! rocsolver_sgecon_64
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_sgecon_64(handle, rocsolver_norm_type_one, n_8, dA, lda_8, danorm, &
         drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_sgecon_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(danorm))
    call hipCheck(hipFree(drcond))
  end subroutine run_s

  subroutine run_d()
    real(c_double), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_double), target :: hanorm(1,nbatch)
    type(c_ptr) :: danorm
    real(c_double), target :: hrcond(1,nbatch)
    type(c_ptr) :: drcond
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1,1,:) = 1
    Aref(2,2,:) = 2
    Aref(3,3,:) = 4
    hA = real(Aref, c_double)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(danorm, int(1, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(drcond, int(1, c_size_t) * 8 * nbatch))
    hanorm = 4
    call hipCheck(hipMemcpy(danorm, c_loc(hanorm(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_dgecon_64
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_dgecon_64(handle, rocsolver_norm_type_one, n_8, dA, lda_8, danorm, &
         drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_dgecon_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(danorm))
    call hipCheck(hipFree(drcond))
  end subroutine run_d

  subroutine run_c()
    complex(c_float_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_float), target :: hanorm(1,nbatch)
    type(c_ptr) :: danorm
    real(c_float), target :: hrcond(1,nbatch)
    type(c_ptr) :: drcond
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1,1,:) = 1
    Aref(2,2,:) = 2
    Aref(3,3,:) = 4
    hA = cmplx(Aref, kind=c_float_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 8
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(danorm, int(1, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(drcond, int(1, c_size_t) * 4 * nbatch))
    hanorm = 4
    call hipCheck(hipMemcpy(danorm, c_loc(hanorm(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_cgecon
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_cgecon(handle, rocsolver_norm_type_one, n, dA, lda, danorm, drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_cgecon")

    ! rocsolver_cgecon_64
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_cgecon_64(handle, rocsolver_norm_type_one, n_8, dA, lda_8, danorm, &
         drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_cgecon_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(danorm))
    call hipCheck(hipFree(drcond))
  end subroutine run_c

  subroutine run_z()
    complex(c_double_complex), target :: hA(lda,n,nbatch), hAo(lda,n,nbatch)
    type(c_ptr), target :: pA(nbatch)
    type(c_ptr) :: hAp(nbatch), hAop(nbatch), dA, dAarr
    integer(c_size_t) :: Abytes
    real(c_double), target :: hanorm(1,nbatch)
    type(c_ptr) :: danorm
    real(c_double), target :: hrcond(1,nbatch)
    type(c_ptr) :: drcond
    complex(c_double) :: Aref(lda,n,nbatch)
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    Aref = (0.0_c_double, 0.0_c_double)
    Aref(1,1,:) = 1
    Aref(2,2,:) = 2
    Aref(3,3,:) = 4
    hA = cmplx(Aref, kind=c_double_complex)
    Abytes = int(lda, c_size_t) * int(n, c_size_t) * 16
    call hipCheck(hipMalloc(dA, Abytes * nbatch))
    call mkptrs(pA, dAarr, Abytes)
    hAo = hA
    do k = 1, nbatch
      hAp(k) = c_loc(hA(1,1,k))
      hAop(k) = c_loc(hAo(1,1,k))
    end do
    call hipCheck(hipMalloc(danorm, int(1, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(drcond, int(1, c_size_t) * 8 * nbatch))
    hanorm = 4
    call hipCheck(hipMemcpy(danorm, c_loc(hanorm(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))

    ! rocsolver_zgecon
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_zgecon(handle, rocsolver_norm_type_one, n, dA, lda, danorm, drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_zgecon")

    ! rocsolver_zgecon_64
    hrcond = -1
    call hipCheck(hipMemcpy(drcond, c_loc(hrcond(1,1)), int(1, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call up(0, hAp, dA, pA, Abytes)
    call rocsolverCheck(rocsolver_zgecon_64(handle, rocsolver_norm_type_one, n_8, dA, lda_8, danorm, &
         drcond))
    call hipCheck(hipMemcpy(c_loc(hrcond(1,1)), drcond, int(1, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call expect([cmplx(hrcond(1,1), kind=c_double)], [(0.25_c_double, 0.0_c_double)], 1, tol, "rocsolver_zgecon_64")

    call hipCheck(hipFree(dA))
    call freeptrs(pA, dAarr)
    call hipCheck(hipFree(danorm))
    call hipCheck(hipFree(drcond))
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


end program rocsolver_gecon_variants
