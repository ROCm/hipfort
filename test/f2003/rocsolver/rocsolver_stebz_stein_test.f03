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
! stebz (s/d) and stein (s/d/c/z) (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! stebz computes all the eigenvalues of the 4x4 tridiagonal matrix tridiag(1, 2, 1),
! compared with 2 - 2*cos(i*pi/5). stein, in the real precision and in the complex
! one with the same real kind, then computes the eigenvectors from the stebz output
! left on the device: T*z = w*z and ||z|| = 1.
!!!!!!!!!!!!!!
!
program rocsolver_stebz_stein_test
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_stebz_stein_test' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))
  call run_s()
  call run_d()
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: n = 4
    real(c_float), target :: hD(n), hE(n-1), hW(n), hWex(n), hZ(n,n), hT(n,n)
    complex(c_float_complex), target :: hZc(n,n)
    type(c_ptr) :: dD, dE, dW, dNev, dNsplit, dIblock, dIsplit, dInfo, dZ, dZc, dIfail
    integer :: i, k
    real(c_double), parameter :: tol = 1.0d-3

    ! T = tridiag(1, 2, 1), eigenvalues 2 - 2*cos(i*pi/(n+1)) in increasing order
    hD = 2
    hE = 1
    hT = 0
    do i = 1, n
      hT(i,i) = hD(i)
      hWex(i) = 2 - 2 * cos(i * acos(-1.0_c_float) / (n + 1))
    end do
    do i = 1, n - 1
      hT(i+1,i) = hE(i)
      hT(i,i+1) = hE(i)
    end do

    call dalloc(dD, n, 4_c_size_t)
    call dalloc(dE, n - 1, 4_c_size_t)
    call dalloc(dW, n, 4_c_size_t)
    call dalloc(dNev, 1, 4_c_size_t)
    call dalloc(dNsplit, 1, 4_c_size_t)
    call dalloc(dIblock, n, 4_c_size_t)
    call dalloc(dIsplit, n, 4_c_size_t)
    call dalloc(dInfo, 1, 4_c_size_t)
    call dalloc(dZ, n*n, 4_c_size_t)
    call dalloc(dZc, n*n, 8_c_size_t)
    call dalloc(dIfail, n, 4_c_size_t)
    call putr_s(dD, hD, n)
    call putr_s(dE, hE, n - 1)

    ! stebz: all the eigenvalues, ordered for the entire matrix
    call rocsolverCheck(rocsolver_sstebz(handle, rocblas_erange_all, rocblas_eorder_entire, n, 0.0_c_float, &
        1.0_c_float, 1, n, 0.0_c_float, dD, dE, dNev, dNsplit, dW, dIblock, dIsplit, dInfo))
    call check_info(dInfo, 1, "sstebz")
    call check_ival(dNev, 1, n, "sstebz nev")
    call check_ival(dNsplit, 1, 1, "sstebz nsplit")
    call getr_s(hW, dW, n)
    call check_err(real(maxval(abs(hW - hWex)), c_double), tol, "sstebz eigenvalues")

    ! stein in the real and the complex precision: eigenvectors for the eigenvalues,
    ! blocks and splitting found by stebz, still on the device
    call rocsolverCheck(rocsolver_sstein(handle, n, dD, dE, dNev, dW, dIblock, dIsplit, dZ, n, dIfail, dInfo))
    call check_info(dInfo, 1, "sstein")
    call getr_s(hZ, dZ, n*n)
    call rocsolverCheck(rocsolver_cstein(handle, n, dD, dE, dNev, dW, dIblock, dIsplit, dZc, n, dIfail, dInfo))
    call check_info(dInfo, 1, "cstein")
    call get_c(hZc, dZc, n*n)
    do k = 1, n
      call check_err(real(maxval(abs(matmul(hT, hZ(:,k)) - hW(k) * hZ(:,k))), c_double), tol, "sstein residual")
      call check_err(real(abs(sqrt(sum(hZ(:,k)**2)) - 1), c_double), tol, "sstein norm")
      call check_err(real(maxval(abs(matmul(hT, hZc(:,k)) - hW(k) * hZc(:,k))), c_double), tol, "cstein residual")
      call check_err(real(abs(sqrt(sum(abs(hZc(:,k))**2)) - 1), c_double), tol, "cstein norm")
    end do

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dNev))
    call hipCheck(hipFree(dNsplit))
    call hipCheck(hipFree(dIblock))
    call hipCheck(hipFree(dIsplit))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dZc))
    call hipCheck(hipFree(dIfail))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 4
    real(c_double), target :: hD(n), hE(n-1), hW(n), hWex(n), hZ(n,n), hT(n,n)
    complex(c_double_complex), target :: hZc(n,n)
    type(c_ptr) :: dD, dE, dW, dNev, dNsplit, dIblock, dIsplit, dInfo, dZ, dZc, dIfail
    integer :: i, k
    real(c_double), parameter :: tol = 1.0d-10

    ! T = tridiag(1, 2, 1), eigenvalues 2 - 2*cos(i*pi/(n+1)) in increasing order
    hD = 2
    hE = 1
    hT = 0
    do i = 1, n
      hT(i,i) = hD(i)
      hWex(i) = 2 - 2 * cos(i * acos(-1.0_c_double) / (n + 1))
    end do
    do i = 1, n - 1
      hT(i+1,i) = hE(i)
      hT(i,i+1) = hE(i)
    end do

    call dalloc(dD, n, 8_c_size_t)
    call dalloc(dE, n - 1, 8_c_size_t)
    call dalloc(dW, n, 8_c_size_t)
    call dalloc(dNev, 1, 4_c_size_t)
    call dalloc(dNsplit, 1, 4_c_size_t)
    call dalloc(dIblock, n, 4_c_size_t)
    call dalloc(dIsplit, n, 4_c_size_t)
    call dalloc(dInfo, 1, 4_c_size_t)
    call dalloc(dZ, n*n, 8_c_size_t)
    call dalloc(dZc, n*n, 16_c_size_t)
    call dalloc(dIfail, n, 4_c_size_t)
    call putr_d(dD, hD, n)
    call putr_d(dE, hE, n - 1)

    ! stebz: all the eigenvalues, ordered for the entire matrix
    call rocsolverCheck(rocsolver_dstebz(handle, rocblas_erange_all, rocblas_eorder_entire, n, 0.0_c_double, &
        1.0_c_double, 1, n, 0.0_c_double, dD, dE, dNev, dNsplit, dW, dIblock, dIsplit, dInfo))
    call check_info(dInfo, 1, "dstebz")
    call check_ival(dNev, 1, n, "dstebz nev")
    call check_ival(dNsplit, 1, 1, "dstebz nsplit")
    call getr_d(hW, dW, n)
    call check_err(real(maxval(abs(hW - hWex)), c_double), tol, "dstebz eigenvalues")

    ! stein in the real and the complex precision: eigenvectors for the eigenvalues,
    ! blocks and splitting found by stebz, still on the device
    call rocsolverCheck(rocsolver_dstein(handle, n, dD, dE, dNev, dW, dIblock, dIsplit, dZ, n, dIfail, dInfo))
    call check_info(dInfo, 1, "dstein")
    call getr_d(hZ, dZ, n*n)
    call rocsolverCheck(rocsolver_zstein(handle, n, dD, dE, dNev, dW, dIblock, dIsplit, dZc, n, dIfail, dInfo))
    call check_info(dInfo, 1, "zstein")
    call get_z(hZc, dZc, n*n)
    do k = 1, n
      call check_err(real(maxval(abs(matmul(hT, hZ(:,k)) - hW(k) * hZ(:,k))), c_double), tol, "dstein residual")
      call check_err(real(abs(sqrt(sum(hZ(:,k)**2)) - 1), c_double), tol, "dstein norm")
      call check_err(real(maxval(abs(matmul(hT, hZc(:,k)) - hW(k) * hZc(:,k))), c_double), tol, "zstein residual")
      call check_err(real(abs(sqrt(sum(abs(hZc(:,k))**2)) - 1), c_double), tol, "zstein norm")
    end do

    call hipCheck(hipFree(dD))
    call hipCheck(hipFree(dE))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dNev))
    call hipCheck(hipFree(dNsplit))
    call hipCheck(hipFree(dIblock))
    call hipCheck(hipFree(dIsplit))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dZc))
    call hipCheck(hipFree(dIfail))
  end subroutine run_d

  subroutine put_s(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_s

  subroutine get_s(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_s

  subroutine cmp1_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_s

  subroutine cmp2_s(got, want, tol, what)
    real(c_float), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_s

  subroutine check_orth_s(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    real(c_float), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_float) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(transpose(Q), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_s

  subroutine put_d(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_d

  subroutine get_d(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_d

  subroutine cmp1_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_d

  subroutine cmp2_d(got, want, tol, what)
    real(c_double), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_d

  subroutine check_orth_d(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    real(c_double), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    real(c_double) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(transpose(Q), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_d

  subroutine put_c(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    complex(c_float_complex), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_c

  subroutine get_c(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    complex(c_float_complex), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_c

  subroutine cmp1_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_c

  subroutine cmp2_c(got, want, tol, what)
    complex(c_float_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_float, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_c

  subroutine check_orth_c(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    complex(c_float_complex), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_float_complex) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(conjg(transpose(Q)), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_c

  subroutine put_z(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    complex(c_double_complex), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 16_c_size_t, hipMemcpyHostToDevice))
  end subroutine put_z

  subroutine get_z(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    complex(c_double_complex), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 16_c_size_t, hipMemcpyDeviceToHost))
  end subroutine get_z

  subroutine cmp1_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:), want(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp1_z

  subroutine cmp2_z(got, want, tol, what)
    complex(c_double_complex), intent(in) :: got(:,:), want(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    call check_err(real(maxval(abs(got - want)) / max(1.0_c_double, maxval(abs(want))), c_double), tol, what)
  end subroutine cmp2_z

  subroutine check_orth_z(Q, tol, what)
    ! Q^H * Q = I (orthonormal columns)
    complex(c_double_complex), intent(in) :: Q(:,:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    complex(c_double_complex) :: G(size(Q,2), size(Q,2))
    integer :: i
    G = matmul(conjg(transpose(Q)), Q)
    do i = 1, size(Q,2)
      G(i,i) = G(i,i) - 1
    end do
    call check_err(real(maxval(abs(G)), c_double), tol, what // " orthonormality")
  end subroutine check_orth_z

  subroutine putr_s(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4_c_size_t, hipMemcpyHostToDevice))
  end subroutine putr_s

  subroutine getr_s(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_float), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4_c_size_t, hipMemcpyDeviceToHost))
  end subroutine getr_s

  subroutine putr_d(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 8_c_size_t, hipMemcpyHostToDevice))
  end subroutine putr_d

  subroutine getr_d(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    real(c_double), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 8_c_size_t, hipMemcpyDeviceToHost))
  end subroutine getr_d

  subroutine check_err(err, tol, what)
    real(c_double), intent(in) :: err, tol
    character(len=*), intent(in) :: what
    ! written so that a NaN error also fails
    if (.not. (err <= tol)) then
      write(*,*) "FAILED! ", what, " error = ", err, " tolerance = ", tol
      call exit(1)
    end if
  end subroutine check_err

  subroutine check_ival(d, cnt, expected, what)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt, expected
    character(len=*), intent(in) :: what
    integer(c_int), target :: h(cnt)
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
    if (any(h /= expected)) then
      write(*,*) "FAILED! ", what, " = ", h, " expected ", expected
      call exit(1)
    end if
  end subroutine check_ival

  subroutine check_info(d, cnt, what)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    character(len=*), intent(in) :: what
    call check_ival(d, cnt, 0, what // " info")
  end subroutine check_info

  subroutine dalloc(d, cnt, bytes)
    type(c_ptr), intent(inout) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_size_t), intent(in) :: bytes
    call hipCheck(hipMalloc(d, int(cnt, c_size_t) * bytes))
  end subroutine dalloc

  subroutine put_ptrs(d, h, cnt)
    type(c_ptr), intent(inout) :: d
    integer(c_int), intent(in) :: cnt
    type(c_ptr), target, intent(in) :: h(cnt)
    call hipCheck(hipMalloc(d, int(cnt, c_size_t) * c_sizeof(c_null_ptr)))
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * c_sizeof(c_null_ptr), hipMemcpyHostToDevice))
  end subroutine put_ptrs

  subroutine put_i(d, h, cnt)
    type(c_ptr), intent(in) :: d
    integer(c_int), intent(in) :: cnt
    integer(c_int), target, intent(in) :: h(cnt)
    call hipCheck(hipMemcpy(d, c_loc(h), int(cnt, c_size_t) * 4, hipMemcpyHostToDevice))
  end subroutine put_i

  subroutine get_i(h, d, cnt)
    integer(c_int), intent(in) :: cnt
    integer(c_int), target, intent(out) :: h(cnt)
    type(c_ptr), intent(in) :: d
    call hipCheck(hipMemcpy(c_loc(h), d, int(cnt, c_size_t) * 4, hipMemcpyDeviceToHost))
  end subroutine get_i

end program rocsolver_stebz_stein_test
