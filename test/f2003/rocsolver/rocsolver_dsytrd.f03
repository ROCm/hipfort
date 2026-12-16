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
! dsytrd example (rocSOLVER)
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! Reduces a real symmetric matrix A to symmetric tridiagonal form
! (A = Q T Q**T). The device buffers are passed as type(c_ptr), which resolves
! to the raw bind(c) interface, where tau is a type(c_ptr) so a device tau array
! can be supplied.
!!!!!!!!!!!!!!
!
program dsytrd
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver

  implicit none

  integer(c_int), parameter :: n = 4, lda = 4

  ! Symmetric 4x4 matrix A0 (column-major) used for the checks
  real(c_double), parameter :: hA0(n,n) = reshape([ &
      10.0d0,  2.0d0,  3.0d0,  6.0d0, &
       2.0d0, 11.0d0,  1.0d0,  0.0d0, &
       3.0d0,  1.0d0, 12.0d0,  2.0d0, &
       6.0d0,  0.0d0,  2.0d0, 13.0d0], [n,n])
  ! Device input: lower triangle of A0; with uplo=lower the strictly upper
  ! triangle is not referenced, so it holds garbage.
  real(c_double), target :: hA(n,n) = reshape([ &
      10.0d0,  2.0d0,  3.0d0,  6.0d0, &
      91.0d0, 11.0d0,  1.0d0,  0.0d0, &
     -92.0d0, 93.0d0, 12.0d0,  2.0d0, &
      94.0d0,-95.0d0, 96.0d0, 13.0d0], [n,n])

  ! Host reference tridiagonal form T = Q**T*A0*Q (LAPACK dsytd2, uplo=L, computed
  ! in numpy; eigenvalues of T match those of A0). Since Q*e1 = e1, D and |E|
  ! are unique (implicit Q theorem), whatever the reflector sign convention.
  real(c_double), parameter :: D_ref(n)   = [10.0d0, 14.367346938775512d0, &
                                             10.170925425196202d0, 11.461727636028282d0]
  real(c_double), parameter :: E_ref(n-1) = [-7.0d0, 1.1639811617631983d0, 0.15923762680602577d0]
  real(c_double), target :: hD(n) = 0.0d0
  real(c_double), target :: hE(n-1) = 0.0d0
  real(c_double), target :: htau(n-1) = 0.0d0

  integer(c_size_t) :: size_A   = n*n
  integer(c_size_t) :: size_D   = n
  integer(c_size_t) :: size_E   = n-1
  integer(c_size_t) :: size_tau = n-1

  type(c_ptr) :: dA, dD, dE, dtau
  type(c_ptr) :: handle ! rocblas_handle

  real(c_double) :: error
  real(c_double) :: Q(n,n), H(n,n), v(n), T(n,n), Tref(n,n)
  integer :: i, j
  real(c_double), parameter :: rtol = 1.0d-9

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_dsytrd' (Fortran 2003 interfaces) - "

  call hipCheck(hipMalloc(dA,   size_A   * 8))
  call hipCheck(hipMalloc(dD,   size_D   * 8))
  call hipCheck(hipMalloc(dE,   size_E   * 8))
  call hipCheck(hipMalloc(dtau, size_tau * 8))

  call rocblasCheck(rocblas_create_handle(handle))

  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), size_A * 8, hipMemcpyHostToDevice))

  ! Device buffers passed as type(c_ptr) (resolves to the raw bind(c) interface).
  call rocsolverCheck(rocsolver_dsytrd(handle, rocblas_fill_lower, n, dA, lda, dD, dE, dtau))

  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(c_loc(hD(1)), dD, size_D * 8, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hE(1)), dE, size_E * 8, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(htau(1)), dtau, size_tau * 8, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hA(1,1)), dA, size_A * 8, hipMemcpyDeviceToHost))

  ! D and |E| against the host reference (NaN-safe comparisons throughout)
  do i = 1, n
     error = abs(hD(i) - D_ref(i))
     if (.not. (error <= rtol * max(1.0d0, abs(D_ref(i))))) then
        write(*,*) "FAILED! D(", i, ") = ", hD(i), " expected ", D_ref(i)
        call exit(1)
     end if
  end do
  do i = 1, n-1
     error = abs(abs(hE(i)) - abs(E_ref(i)))
     if (.not. (error <= rtol * max(1.0d0, abs(E_ref(i))))) then
        write(*,*) "FAILED! |E(", i, ")| = ", abs(hE(i)), " expected ", abs(E_ref(i))
        call exit(1)
     end if
  end do

  ! Real Householder scalars satisfy tau = 0 or 1 <= tau <= 2
  do i = 1, n-1
     if (.not. (htau(i) == 0.0d0 .or. (htau(i) >= 1.0d0 .and. htau(i) <= 2.0d0))) then
        write(*,*) "FAILED! tau(", i, ") = ", htau(i), " out of range"
        call exit(1)
     end if
  end do

  ! Rebuild Q = H(1)*...*H(n-1) from the reflectors stored below the subdiagonal,
  ! H(i) = I - tau(i)*v*v**T with v(1:i) = 0, v(i+1) = 1, v(i+2:n) = A(i+2:n,i),
  ! and check Q**T*A0*Q = tridiag(D, E) with the device D and E.
  Q = 0.0d0
  do i = 1, n
     Q(i,i) = 1.0d0
  end do
  do i = 1, n-1
     v = 0.0d0
     v(i+1) = 1.0d0
     v(i+2:n) = hA(i+2:n,i)
     H = -htau(i) * spread(v, 2, n) * spread(v, 1, n)
     do j = 1, n
        H(j,j) = H(j,j) + 1.0d0
     end do
     Q = matmul(Q, H)
  end do
  T = matmul(transpose(Q), matmul(hA0, Q))
  Tref = 0.0d0
  do i = 1, n
     Tref(i,i) = hD(i)
     if (i < n) then
        Tref(i+1,i) = hE(i)
        Tref(i,i+1) = hE(i)
     end if
  end do
  do j = 1, n
     do i = 1, n
        error = abs(T(i,j) - Tref(i,j))
        if (.not. (error <= rtol * 100.0d0)) then
           write(*,*) "FAILED! (Q**T*A*Q - T)(", i, ",", j, ") = ", error
           call exit(1)
        end if
     end do
  end do

  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dD))
  call hipCheck(hipFree(dE))
  call hipCheck(hipFree(dtau))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

end program dsytrd
