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
! zunmqr example (double-complex multiplication by Q from a QR factorization,
! Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! Factorize A0 with geqrf to obtain Q (as Householder reflectors), then check
! C <- Q*C against a host reference Q*C0, where Q is rebuilt on the host from the
! reflectors and tau read back from the device (and validated by Q*R = A0).
! Finally C <- Q**H*C must give back the original C0.
!
! f2003 style: device buffers are type(c_ptr) allocated by byte count; host
! data is moved with hipMemcpy + c_loc.
!!!!!!!!!!!!!!/
!
program zunmqr
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver

  implicit none
  integer :: i, j ! indices for iterating over results

  integer(c_int), parameter :: M = 3
  integer(c_int), parameter :: N = 2
  integer(c_int), parameter :: K = 3
  integer(c_int), parameter :: lda = 3
  integer(c_int), parameter :: ldc = 3

  ! Matrix to factorize (column-major) and a separate C to multiply
  complex(c_double_complex), target :: hA(3,3) = reshape((/ &
    (1.0d0,1.0d0), (4.0d0,0.0d0), (7.0d0,0.0d0), &
    (2.0d0,0.0d0), (5.0d0,1.0d0), (8.0d0,0.0d0), &
    (3.0d0,0.0d0), (6.0d0,0.0d0), (10.0d0,1.0d0)/), (/3, 3/))
  complex(c_double_complex), target :: hC(3,2) = reshape((/ &
    (1.0d0,1.0d0), (2.0d0,0.0d0), (3.0d0,-1.0d0), &
    (4.0d0,0.0d0), (5.0d0,2.0d0), (6.0d0,0.0d0)/), (/3, 2/))
  complex(c_double_complex) :: hC0(3,2)   ! original C kept for verification
  complex(c_double_complex) :: hA0(3,3)    ! original A kept for verification
  complex(c_double_complex) :: hQ(3,3), hH(3,3), hR(3,3), v(3), hRef(3,2)
  integer :: l
  complex(c_double_complex), target :: hIpiv(3)

  integer(c_size_t) :: sza = 9
  integer(c_size_t) :: szc = 6
  integer(c_size_t) :: szp = 3

  type(c_ptr) :: dA, dC, dIpiv
  type(c_ptr) :: handle ! rocblas_handle

  real(c_double), parameter :: error_max = 1.0d-9
  !
  write(*,"(a)",advance="no") "-- Running test 'rocsolver_zunmqr' (Fortran 2003 interfaces) - "

  hC0 = hC ! keep original C for the round-trip check
  hA0 = hA ! keep original A for the Q*R check

  ! Allocate device-side memory
  call hipCheck(hipMalloc(dA, sza * 16))
  call hipCheck(hipMalloc(dC, szc * 16))
  call hipCheck(hipMalloc(dIpiv, szp * 16))

  ! Create rocBLAS handle
  call rocblasCheck(rocblas_create_handle(handle))

  ! Copy memory from host to device
  call hipCheck(hipMemcpy(dA, c_loc(hA(1,1)), sza * 16, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dC, c_loc(hC(1,1)), szc * 16, hipMemcpyHostToDevice))

  ! Factorize A0 = Q*R (Q stored as K Householder reflectors below the diagonal)
  call rocsolverCheck(rocsolver_zgeqrf(handle, M, K, dA, lda, dIpiv))

  ! Host reference: rebuild Q = H(1)*...*H(K) from the reflectors and tau read
  ! back from the device, H(l) = I - tau(l)*v*v**H with v(1:l-1) = 0, v(l) = 1,
  ! v(l+1:M) = A(l+1:M,l).
  call hipCheck(hipMemcpy(c_loc(hA(1,1)), dA, sza * 16, hipMemcpyDeviceToHost))
  call hipCheck(hipMemcpy(c_loc(hIpiv(1)), dIpiv, szp * 16, hipMemcpyDeviceToHost))
  hQ = 0
  do l = 1, M
    hQ(l,l) = 1
  end do
  do l = 1, K
    v = 0
    v(l) = 1
    v(l+1:M) = hA(l+1:M,l)
    hH = -hIpiv(l) * spread(v, 2, M) * spread(conjg(v), 1, M)
    do i = 1, M
      hH(i,i) = hH(i,i) + 1
    end do
    hQ = matmul(hQ, hH)
  end do
  ! Validate the rebuilt Q: Q*R must reproduce A0 (R = upper triangle of A)
  hR = 0
  do j = 1, K
    hR(1:j,j) = hA(1:j,j)
  end do
  call check("Q*R vs A0", matmul(hQ, hR), hA0)
  hRef = matmul(hQ, hC0)

  ! C <- Q*C, compared with the host reference Q*C0
  call rocsolverCheck(rocsolver_zunmqr(handle, rocblas_side_left, rocblas_operation_none, &
       M, N, K, dA, lda, dIpiv, dC, ldc))
  call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, szc * 16, hipMemcpyDeviceToHost))
  call check("Q*C", hC, hRef)

  ! C <- Q**H*C must give back the original C0
  call rocsolverCheck(rocsolver_zunmqr(handle, rocblas_side_left, rocblas_operation_conjugate_transpose, &
       M, N, K, dA, lda, dIpiv, dC, ldc))
  call hipCheck(hipMemcpy(c_loc(hC(1,1)), dC, szc * 16, hipMemcpyDeviceToHost))
  call check("Q**H*Q*C", hC, hC0)

  ! Clean up
  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dC))
  call hipCheck(hipFree(dIpiv))
  call rocblasCheck(rocblas_destroy_handle(handle))
  call hipCheck(hipDeviceReset())

  write(*,*) "PASSED!"

contains

  ! NaN-safe element-wise comparison
  subroutine check(what, got, ref)
    character(*), intent(in) :: what
    complex(c_double_complex), intent(in) :: got(:,:), ref(:,:)
    integer :: ii, jj
    real(c_double) :: err
    do jj = 1, size(ref,2)
      do ii = 1, size(ref,1)
        err = abs(got(ii,jj) - ref(ii,jj))
        if (.not. (err <= error_max)) then
          write(*,*) "FAILED! ", what, " mismatch! Error = ", err, " (", ii, ",", jj, ")"
          call exit(1)
        end if
      end do
    end do
  end subroutine check

end program zunmqr
