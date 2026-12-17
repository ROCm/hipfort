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
! rocSOLVER steqr: every precision and variant that no other test calls
! (plain, _64, batched, strided_batched and their _64 forms where they exist).
! Eigenvalues and eigenvectors (evect tridiagonal, ldc = 3) of the symmetric tridiagonal matrix
! with 2 on the diagonal and 1 beside it, eigenvalues 2 - sqrt(2), 2, 2 + sqrt(2).
! D, overwritten in device memory with the eigenvalues in ascending order, and
! info are checked on the host, and the eigenvectors C by T * C = C * diag(D)
! and C^H * C = I. C and info are poisoned before the call.
!!!!!!!!!!!!!!
!
program rocsolver_steqr_variants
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
  integer(c_int), parameter :: ldc = 3
  integer(c_int), parameter :: batch = 2
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_steqr_variants' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_c()
  call run_z()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    real(c_float), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    real(c_float), target :: hC(ldc*n,nbatch)
    type(c_ptr) :: dC
    real(c_double) :: evref(n)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dC, int(ldc*n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    evref = [2.0_c_double - sqrt(2.0_c_double), 2.0_c_double, 2.0_c_double + sqrt(2.0_c_double)]

    ! rocsolver_ssteqr
    hD = 2
    hE = 1
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call poison(dC, int(ldc*n, c_size_t) * 4 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_ssteqr(handle, rocblas_evect_tridiagonal, n, dD, dE, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_ssteqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call expect(cmplx(hD(:,1), kind=c_double), cmplx(evref, kind=c_double), n, tol, "rocsolver_ssteqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, int(ldc*n, c_size_t) * 4, hipMemcpyDeviceToHost))
    call check_evec(cmplx(reshape(hC(:,1), [ldc,n]), kind=c_double), real(hD(:,1), c_double), tol, "rocsolver_ssteqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dInfo))
  end subroutine run_s

  subroutine run_c()
    real(c_float), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_float), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    complex(c_float_complex), target :: hC(ldc*n,nbatch)
    type(c_ptr) :: dC
    real(c_double) :: evref(n)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-3_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 4 * nbatch))
    call hipCheck(hipMalloc(dC, int(ldc*n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    evref = [2.0_c_double - sqrt(2.0_c_double), 2.0_c_double, 2.0_c_double + sqrt(2.0_c_double)]

    ! rocsolver_csteqr
    hD = 2
    hE = 1
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 4 * nbatch, hipMemcpyHostToDevice))
    call poison(dC, int(ldc*n, c_size_t) * 8 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_csteqr(handle, rocblas_evect_tridiagonal, n, dD, dE, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_csteqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 4 * nbatch, hipMemcpyDeviceToHost))
    call expect(cmplx(hD(:,1), kind=c_double), cmplx(evref, kind=c_double), n, tol, "rocsolver_csteqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, int(ldc*n, c_size_t) * 8, hipMemcpyDeviceToHost))
    call check_evec(cmplx(reshape(hC(:,1), [ldc,n]), kind=c_double), real(hD(:,1), c_double), tol, "rocsolver_csteqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dC))
    call hipCheck(hipFree(dInfo))
  end subroutine run_c

  subroutine run_z()
    real(c_double), target :: hD(n,nbatch)
    type(c_ptr) :: dD
    real(c_double), target :: hE(n,nbatch)
    type(c_ptr) :: dE
    complex(c_double_complex), target :: hC(ldc*n,nbatch)
    type(c_ptr) :: dC
    real(c_double) :: evref(n)
    type(c_ptr) :: dInfo
    integer :: k
    real(c_double), parameter :: tol = 1.0e-9_c_double

    call hipCheck(hipMalloc(dD, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dE, int(n, c_size_t) * 8 * nbatch))
    call hipCheck(hipMalloc(dC, int(ldc*n, c_size_t) * 16 * nbatch))
    call hipCheck(hipMalloc(dInfo, 8_c_size_t * nbatch))
    evref = [2.0_c_double - sqrt(2.0_c_double), 2.0_c_double, 2.0_c_double + sqrt(2.0_c_double)]

    ! rocsolver_zsteqr
    hD = 2
    hE = 1
    call hipCheck(hipMemcpy(dD, c_loc(hD(1,1)), int(n, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(dE, c_loc(hE(1,1)), int(n, c_size_t) * 8 * nbatch, hipMemcpyHostToDevice))
    call poison(dC, int(ldc*n, c_size_t) * 16 * nbatch)
    call poison(dInfo, 8_c_size_t * nbatch)
    call rocsolverCheck(rocsolver_zsteqr(handle, rocblas_evect_tridiagonal, n, dD, dE, dC, ldc, dInfo))
    call check_info(dInfo, 1, .false., "rocsolver_zsteqr")
    call hipCheck(hipMemcpy(c_loc(hD(1,1)), dD, int(n, c_size_t) * 8 * nbatch, hipMemcpyDeviceToHost))
    call expect(cmplx(hD(:,1), kind=c_double), cmplx(evref, kind=c_double), n, tol, "rocsolver_zsteqr")
    call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, int(ldc*n, c_size_t) * 16, hipMemcpyDeviceToHost))
    call check_evec(cmplx(reshape(hC(:,1), [ldc,n]), kind=c_double), real(hD(:,1), c_double), tol, "rocsolver_zsteqr")

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dC))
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

  ! C (ldc = n) must hold orthonormal eigenvectors of the tridiagonal T (2 on the
  ! diagonal, 1 beside it) for the eigenvalues D: T * C = C * diag(D), C^H * C = I
  subroutine check_evec(C, D, tol, what)
    complex(c_double), intent(in) :: C(ldc,n)
    real(c_double), intent(in) :: D(n)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double) :: T(n,n), CD(n,n), Id(n,n)
    integer :: i
    T = (0.0_c_double, 0.0_c_double)
    Id = (0.0_c_double, 0.0_c_double)
    do i = 1, n
      T(i,i) = (2.0_c_double, 0.0_c_double)
      Id(i,i) = (1.0_c_double, 0.0_c_double)
      if (i < n) then
        T(i,i+1) = (1.0_c_double, 0.0_c_double)
        T(i+1,i) = (1.0_c_double, 0.0_c_double)
      end if
      CD(:,i) = C(1:n,i) * D(i)
    end do
    call expect(matmul(T, C(1:n,:)), CD, n*n, tol, what // " T*C = C*diag(D)")
    call expect(matmul(conjg(transpose(C(1:n,:))), C(1:n,:)), Id, n*n, tol, what // " C^H*C = I")
  end subroutine check_evec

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


end program rocsolver_steqr_variants
