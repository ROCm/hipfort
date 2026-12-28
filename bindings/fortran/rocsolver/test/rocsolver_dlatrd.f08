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
! dlatrd example (rocSOLVER)
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/auxiliary.html
!
! Reduces the first k columns of a symmetric matrix A to symmetric tridiagonal
! form (uplo = lower). This test passes A, E, tau and W as native Fortran device
! arrays: W is a 2-D matrix (dimension(:,:)) and tau a 1-D vector (dimension(:)).
! Before the binding fix, W was a bare type(c_ptr) and tau a scalar, so this
! call could not be expressed with typed arrays at all.
!!!!!!!!!!!!!!
!
program dlatrd
  use iso_c_binding
  use hip
  use rocblas
  use rocsolver

  implicit none

  integer(c_int), parameter :: n = 4, k = 2, lda = 4, ldw = 4

  ! Symmetric 4x4 matrix (column-major), lower triangle stored. With uplo=lower
  ! the strictly upper triangle is not referenced: it holds garbage.
  real(c_double) :: hA(n,n) = reshape([ &
      10.0d0,  2.0d0,  3.0d0,  6.0d0, &
      91.0d0, 11.0d0,  1.0d0,  0.0d0, &
     -92.0d0, 93.0d0, 12.0d0,  2.0d0, &
      94.0d0,-95.0d0, 96.0d0, 13.0d0], [n,n])

  ! Host reference: LAPACK dlatrd (uplo=L, nb=k) on the matrix above, computed in
  ! numpy following the reference implementation (dlarfg sign convention
  ! beta = -sign(alpha)*||x||). Validated by checking that the reflectors map A to
  ! Q**T*A*Q with the first k columns tridiagonal.
  real(c_double), parameter :: E_ref(k)   = [-7.0d0, 1.1639811617631983d0]
  real(c_double), parameter :: tau_ref(k) = [1.2857142857142858d0, 1.9993849937917665d0]
  ! W(2:n,1) and W(3:n,2) (W(1:i,i) is workspace and is not checked)
  real(c_double), parameter :: W1_ref(n-1) = [-1.683673469387756d0, 2.724489795918366d0, &
                                              1.1632653061224474d0]
  real(c_double), parameter :: W2_ref(n-2) = [0.006374022095776866d0, -0.3634310500110381d0]
  ! Reduced diagonal A(1,1), A(2,2) and the stored reflector entries A(3:n,1), A(4,2)
  real(c_double), parameter :: D_ref(k)    = [10.0d0, 14.367346938775512d0]
  real(c_double), parameter :: V1_ref(n-2) = [0.3333333333333333d0, 0.6666666666666666d0]
  real(c_double), parameter :: V2_ref      = 0.01753846319839626d0
  real(c_double) :: hE(n-1)   = 0.0d0
  real(c_double) :: htau(n-1) = 0.0d0
  real(c_double) :: hW(n,k)   = 0.0d0

  real(c_double), pointer :: dA(:,:)   ! GPU buffer for A
  real(c_double), pointer :: dE(:)     ! GPU buffer for the off-diagonal E
  real(c_double), pointer :: dtau(:)   ! GPU buffer for the Householder scalars
  real(c_double), pointer :: dW(:,:)   ! GPU buffer for the update matrix W

  type(c_ptr) :: handle ! rocblas_handle

  real(c_double), parameter :: rtol = 1.0d-10

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_dlatrd' (Fortran 2008 interfaces) - "

  ! Allocate device-side memory & copy the inputs from host to device
  call hipCheck(hipMalloc(dA,   source=hA))
  call hipCheck(hipMalloc(dE,   source=hE))
  call hipCheck(hipMalloc(dtau, source=htau))
  call hipCheck(hipMalloc(dW,   source=hW))

  call rocblasCheck(rocblas_create_handle(handle))

  ! Reduce the first k columns to tridiagonal form. A/E/tau/W are all passed as
  ! native Fortran device arrays (resolves to the _full_rank generic wrapper).
  call rocsolverCheck(rocsolver_dlatrd(handle, rocblas_fill_lower, n, k, dA, lda, dE, dtau, dW, ldw))

  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(hE, dE, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(htau, dtau, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(hW, dW, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(hA, dA, hipMemcpyDeviceToHost))

  ! Compare every output against the host reference (NaN-safe).
  call check("E",   hE(1:k),     E_ref)
  call check("tau", htau(1:k),   tau_ref)
  call check("W1",  hW(2:n,1),   W1_ref)
  call check("W2",  hW(3:n,2),   W2_ref)
  call check("D",   [hA(1,1), hA(2,2)], D_ref)
  call check("V1",  hA(3:n,1),   V1_ref)
  call check("V2",  [hA(4,2)],   [V2_ref])

  ! Clean up
  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dE))
  call hipCheck(hipFree(dtau))
  call hipCheck(hipFree(dW))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  subroutine check(name, got, ref)
    character(*), intent(in) :: name
    real(c_double), intent(in) :: got(:), ref(:)
    integer :: i
    do i = 1, size(ref)
       if (.not. (abs(got(i) - ref(i)) <= rtol * max(1.0d0, abs(ref(i))))) then
          write(*,*) "FAILED! ", name, "(", i, ") = ", got(i), " expected ", ref(i)
          call exit(1)
       end if
    end do
  end subroutine check

end program dlatrd
