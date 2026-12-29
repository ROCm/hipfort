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
! dsygvdx example (partial generalized symmetric-definite eigensolver)
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! sygvdx solves a selected subset of A*x = lambda*B*x (itype=eform_ax).
! erange=index with il=2, iu=N requests all but the smallest eigenpair, so
! nev = N-1. B is a non-diagonal SPD matrix, and only the upper triangles are
! referenced (uplo=upper): the strictly lower triangles hold garbage that must
! be ignored. Checks: eigenvalues against a host reference,
! A0*v_k = lambda_k*B0*v_k and Z**T*B0*Z = I.
!!!!!!!!!!!!!!/
!
program dsygvdx
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none
  integer :: i, j, k

  integer(c_int), parameter :: N = 3, lda = 3, ldb = 3, ldz = 3
  integer(c_int), parameter :: il = 2, iu = N, nev_ref = iu - il + 1

  ! Symmetric A0 and SPD B0 used for the checks
  real(c_double), parameter :: hA0(3,3) = reshape((/2, -1, 0, -1, 2, -1, 0, -1, 2/), (/3, 3/))
  real(c_double), parameter :: hB0(3,3) = reshape((/4, 2, 1, 2, 5, 2, 1, 2, 3/), (/3, 3/))
  ! Generalized eigenvalues of (A0, B0) in ascending order (host reference: eigenvalues
  ! of L**-1 * A0 * L**-T with B0 = L*L**T, computed with numpy)
  real(c_double), parameter :: lambda_ref(3) = &
       (/0.07722770370648008d0, 0.7882587247314754d0, 1.8773707144191873d0/)

  ! Device inputs: upper triangles of A0/B0, garbage in the strictly lower triangles
  real(c_double) :: hA(3,3) = reshape((/2, 99, -77, -1, 2, 55, 0, -1, 2/), (/3, 3/))
  real(c_double) :: hB(3,3) = reshape((/4, 88, -66, 2, 5, 44, 1, 2, 3/), (/3, 3/))
  real(c_double) :: hW(3)
  real(c_double) :: hZ(3,3)
  integer(c_int) :: hNev
  real(c_double) :: lhs(3), rhs(3), ZtBZ(nev_ref,nev_ref)

  real(c_double), pointer :: dA(:,:), dB(:,:), dZ(:,:)
  real(c_double), pointer :: dW(:)
  integer(c_int), pointer :: dNev(:), dInfo(:)
  integer(c_int) :: hInfo(1)

  type(c_ptr) :: handle

  real(c_double) :: error
  real(c_double), parameter :: error_max = 1.0d-10
  !
  write(*,"(a)",advance="no") "-- Running test 'rocsolver_dsygvdx' (Fortran 2008 interfaces) - "

  call hipCheck(hipMalloc(dA, source=hA))
  call hipCheck(hipMalloc(dB, source=hB))
  call hipCheck(hipMalloc(dW, mold=hW))
  call hipCheck(hipMalloc(dZ, mold=hZ))
  call hipCheck(hipMalloc(dNev, 1))
  call hipCheck(hipMalloc(dInfo, 1))

  call rocblasCheck(rocblas_create_handle(handle))

  call rocsolverCheck(rocsolver_dsygvdx(handle, rocblas_eform_ax, rocblas_evect_original, &
       rocblas_erange_index, rocblas_fill_upper, N, c_loc(dA(1,1)), lda, c_loc(dB(1,1)), ldb, &
       0.0d0, 0.0d0, il, iu, c_loc(dNev(1)), c_loc(dW(1)), c_loc(dZ(1,1)), ldz, c_loc(dInfo(1))))
  call hipCheck(hipMemcpy(hInfo, dInfo, hipMemcpyDeviceToHost))
  if (hInfo(1) /= 0) then
    write(*,*) "FAILED! info = ", hInfo(1), " (expected 0)"; call exit(1)
  end if

  call hipCheck(hipMemcpy(hNev, dNev(1), hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(hW, dW, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(hZ, dZ, hipMemcpyDeviceToHost))

  if (hNev /= nev_ref) then
    write(*,*) "FAILED! nev = ", hNev, " expected ", nev_ref; call exit(1)
  end if

  ! Selected eigenvalues lambda(il:iu) against the host reference (NaN-safe)
  do k = 1,nev_ref
    error = abs(hW(k) - lambda_ref(il+k-1))
    if (.not. (error <= error_max)) then
      write(*,*) "FAILED! W(", k, ") = ", hW(k), " expected ", lambda_ref(il+k-1); call exit(1)
    end if
  end do

  ! Residual A0*v_k - lambda_k*B0*v_k
  do k = 1,nev_ref
    lhs = matmul(hA0, hZ(:,k))
    rhs = hW(k) * matmul(hB0, hZ(:,k))
    do i = 1,N
        error = abs(lhs(i) - rhs(i))
        if (.not. (error <= error_max)) then
            write(*,*) "FAILED! Error bigger than max! Error = ", error, " eigenpair ", k; call exit(1)
        end if
    end do
  end do

  ! Eigenvectors are B-orthonormal (itype 1): Z**T*B0*Z = I
  ZtBZ = matmul(transpose(hZ(:,1:nev_ref)), matmul(hB0, hZ(:,1:nev_ref)))
  do j = 1,nev_ref
    do i = 1,nev_ref
      error = abs(ZtBZ(i,j) - merge(1.0d0, 0.0d0, i == j))
      if (.not. (error <= error_max)) then
        write(*,*) "FAILED! (Z**T*B*Z - I)(", i, ",", j, ") = ", error; call exit(1)
      end if
    end do
  end do

  call hipCheck(hipFree(dA)); call hipCheck(hipFree(dB)); call hipCheck(hipFree(dW))
  call hipCheck(hipFree(dZ)); call hipCheck(hipFree(dNev)); call hipCheck(hipFree(dInfo))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

end program dsygvdx
