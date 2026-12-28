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

!!!!!!!!!!!!!/
! dsygvd example (generalized symmetric-definite eigensolver, Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! sygvd solves A*x = lambda*B*x (itype=eform_ax). f2003 style: device buffers are
! type(c_ptr). B is a non-diagonal SPD matrix, so the generalized problem does not
! reduce to a scaled standard one. Only the upper triangles are referenced
! (uplo=upper): the strictly lower triangles hold garbage that must be ignored.
! Checks: eigenvalues against a host reference, A0*v_k = lambda_k*B0*v_k and
! Z**T*B0*Z = I.
!!!!!!!!!!!!!!/
!
program dsygvd
  use iso_c_binding
  use hip
  use rocblas
  use rocsolver

  implicit none
  integer :: i, j, k

  integer(c_int), parameter :: N = 3, lda = 3, ldb = 3

  ! Symmetric A0 and SPD B0 used for the checks
  real(c_double), parameter :: hA0(3,3) = reshape((/2, -1, 0, -1, 2, -1, 0, -1, 2/), (/3, 3/))
  real(c_double), parameter :: hB0(3,3) = reshape((/4, 2, 1, 2, 5, 2, 1, 2, 3/), (/3, 3/))
  ! Generalized eigenvalues of (A0, B0) in ascending order (host reference: eigenvalues
  ! of L**-1 * A0 * L**-T with B0 = L*L**T, computed with numpy)
  real(c_double), parameter :: lambda_ref(3) = &
       (/0.07722770370648008d0, 0.7882587247314754d0, 1.8773707144191873d0/)

  ! Device inputs: upper triangles of A0/B0, garbage in the strictly lower triangles
  real(c_double), target :: hA(3,3) = reshape((/2, 99, -77, -1, 2, 55, 0, -1, 2/), (/3, 3/))
  real(c_double), target :: hB(3,3) = reshape((/4, 88, -66, 2, 5, 44, 1, 2, 3/), (/3, 3/))
  real(c_double), target :: hD(3)
  real(c_double), target :: hE(3)
  real(c_double) :: lhs(3), rhs(3), ZtBZ(3,3)
  integer(c_int), target :: hInfo

  integer(c_size_t) :: sizeA = 9, sizeB = 9, sizeD = 3

  type(c_ptr) :: dA, dB, dD, dE, dInfo
  type(c_ptr) :: handle

  real(c_double) :: error
  real(c_double), parameter :: error_max = 1.0d-10
  !
  write(*,"(a)",advance="no") "-- Running test 'rocsolver_dsygvd' (Fortran 2003 interfaces) - "

  call hipCheck(hipMalloc(dA, sizeA * 8))
  call hipCheck(hipMalloc(dB, sizeB * 8))
  call hipCheck(hipMalloc(dD, sizeD * 8))
  call hipCheck(hipMalloc(dE, sizeD * 8))
  call hipCheck(hipMalloc(dInfo, 4_c_size_t))

  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), sizeA * 8, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dB, c_loc(hB(1,1)), sizeB * 8, hipMemcpyHostToDevice))

  call rocblasCheck(rocblas_create_handle(handle))

  hInfo = -1
  call hipCheck(hipMemcpy(dInfo, c_loc(hInfo), 4_c_size_t, hipMemcpyHostToDevice))
  call rocsolverCheck(rocsolver_dsygvd(handle, rocblas_eform_ax, rocblas_evect_original, &
       rocblas_fill_upper, N, dA, lda, dB, ldb, dD, dE, dInfo))
  call hipCheck(hipMemcpy(c_loc(hInfo), dInfo, 4_c_size_t, hipMemcpyDeviceToHost))
  if (hInfo /= 0) then
    write(*,*) "FAILED! info = ", hInfo, " (expected 0)"; call exit(1)
  end if

  call hipCheck(hipMemcpy(c_loc(hA(1,1)), dA, sizeA * 8, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hD(1)), dD, sizeD * 8, hipMemcpyDeviceToHost))

  ! Eigenvalues against the host reference (NaN-safe comparisons throughout)
  do k = 1,N
    error = abs(hD(k) - lambda_ref(k))
    if (.not. (error <= error_max)) then
      write(*,*) "FAILED! lambda(", k, ") = ", hD(k), " expected ", lambda_ref(k); call exit(1)
    end if
  end do

  ! Residual A0*v_k - lambda_k*B0*v_k
  do k = 1,N
    lhs = matmul(hA0, hA(:,k))
    rhs = hD(k) * matmul(hB0, hA(:,k))
    error = abs(abs(dot_product(hA(:,k), matmul(hB0, hA(:,k)))) - 1)
    if(.not. (error .le. error_max)) then
        write(*,*) "FAILED! eigenvector ", k, " B-norm error = ", error; call exit(1)
    end if
    do i = 1,N
        error = abs(lhs(i) - rhs(i))
        if (.not. (error <= error_max)) then
            write(*,*) "FAILED! Error bigger than max! Error = ", error, " eigenpair ", k; call exit(1)
        end if
    end do
  end do

  ! Eigenvectors are B-orthonormal (itype 1): Z**T*B0*Z = I
  ZtBZ = matmul(transpose(hA), matmul(hB0, hA))
  do j = 1,N
    do i = 1,N
      error = abs(ZtBZ(i,j) - merge(1.0d0, 0.0d0, i == j))
      if (.not. (error <= error_max)) then
        write(*,*) "FAILED! (Z**T*B*Z - I)(", i, ",", j, ") = ", error; call exit(1)
      end if
    end do
  end do

  call hipCheck(hipFree(dA)); call hipCheck(hipFree(dB))
  call hipCheck(hipFree(dD)); call hipCheck(hipFree(dE)); call hipCheck(hipFree(dInfo))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

end program dsygvd
