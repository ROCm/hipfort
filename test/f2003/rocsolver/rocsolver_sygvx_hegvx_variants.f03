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
! sygvx (s/d) and hegvx (c/z), single, batched and strided batched (rocSOLVER).
! see: https://rocm.docs.amd.com/projects/rocSOLVER/en/latest/reference/lapack.html
!
! Generalized eigenproblems A*z = w*B*z with the index range il = 1, iu = n (all
! eigenvalues) for two 3x3 pairs, the second (2*A, B). nev must be n and every
! eigenpair in W and Z must satisfy A*z = w*B*z with z^H*B*z = 1, in increasing order.
!!!!!!!!!!!!!!
!
program rocsolver_sygvx_hegvx_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle ! rocblas_handle

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_sygvx_hegvx_variants' (Fortran 2003 interfaces) - "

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
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n, strideW = n, strideZ = n*n, strideF = n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    integer, parameter :: bre(9) = (/4, 2, 0, 2, 5, 1, 0, 1, 3/), bim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    real(c_float), target :: hA(n,n,batch), hB(n,n,batch), hZ(n,n,batch)
    real(c_float), target :: hW(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch), pZ(batch)
    type(c_ptr) :: dA, dAarr, dW, dInfo, dB, dBarr, dZ, dZarr, dNev, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! A Hermitian (real symmetric for s/d), B Hermitian positive definite. Entry 2 is (2*A, B)
    hA(:,:,1) = real(reshape(are, (/n, n/)), c_float)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = real(reshape(bre, (/n, n/)), c_float)
    hB(:,:,2) = hB(:,:,1)

    call dalloc(dA, n*n*batch, 4_c_size_t)
    call dalloc(dW, n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dB, n*n*batch, 4_c_size_t)
    call dalloc(dZ, n*n*batch, 4_c_size_t)
    call dalloc(dNev, batch, 4_c_size_t)
    call dalloc(dIfail, n*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 4_c_size_t)
      call dalloc(pB(b), n*n, 4_c_size_t)
      call dalloc(pZ(b), n*n, 4_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_ptrs(dZarr, pZ, batch)

    ! One problem
    call put_s(dA, hA, n*n*batch)
    call put_s(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_ssygvx(handle, rocblas_eform_ax, rocblas_evect_original, &
        rocblas_erange_index, rocblas_fill_upper, n, dA, n, dB, n, 0.0_c_float, 1.0_c_float, 1, n, 0.0_c_float, dNev, &
        dW, dZ, n, dIfail, dInfo))
    call check_info(dInfo, 1, "ssygvx")
    call check_ival(dNev, 1, n, "ssygvx nev")
    call getr_s(hW, dW, n)
    call get_s(hZ, dZ, n*n)
    call check_gev_s(hA(:,:,1), hB(:,:,1), hZ(:,:,1), hW(:,1), tol, "ssygvx")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_s(pA(b), hA(1,1,b), n*n)
      call put_s(pB(b), hB(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_ssygvx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
        rocblas_erange_index, rocblas_fill_upper, n, dAarr, n, dBarr, n, 0.0_c_float, 1.0_c_float, 1, n, 0.0_c_float, &
        dNev, dW, strideW, dZarr, n, dIfail, strideF, dInfo, batch))
    call check_info(dInfo, batch, "ssygvx_batched")
    call check_ival(dNev, batch, n, "ssygvx_batched nev")
    call getr_s(hW, dW, n*batch)
    do b = 1, batch
      call get_s(hZ(1,1,b), pZ(b), n*n)
    end do
    do b = 1, batch
      call check_gev_s(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "ssygvx_batched")
    end do

    ! Strided batched
    call put_s(dA, hA, n*n*batch)
    call put_s(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_ssygvx_strided_batched(handle, rocblas_eform_ax, &
        rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, n, strideA, dB, n, strideB, &
        0.0_c_float, 1.0_c_float, 1, n, 0.0_c_float, dNev, dW, strideW, dZ, n, strideZ, dIfail, strideF, dInfo, &
        batch))
    call check_info(dInfo, batch, "ssygvx_strided_batched")
    call check_ival(dNev, batch, n, "ssygvx_strided_batched nev")
    call getr_s(hW, dW, n*batch)
    call get_s(hZ, dZ, n*n*batch)
    do b = 1, batch
      call check_gev_s(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "ssygvx_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
      call hipCheck(hipFree(pZ(b)))
    end do
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dZarr))
    call hipCheck(hipFree(dNev))
    call hipCheck(hipFree(dIfail))
  end subroutine run_s

  subroutine run_d()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n, strideW = n, strideZ = n*n, strideF = n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    integer, parameter :: bre(9) = (/4, 2, 0, 2, 5, 1, 0, 1, 3/), bim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    real(c_double), target :: hA(n,n,batch), hB(n,n,batch), hZ(n,n,batch)
    real(c_double), target :: hW(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch), pZ(batch)
    type(c_ptr) :: dA, dAarr, dW, dInfo, dB, dBarr, dZ, dZarr, dNev, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! A Hermitian (real symmetric for s/d), B Hermitian positive definite. Entry 2 is (2*A, B)
    hA(:,:,1) = real(reshape(are, (/n, n/)), c_double)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = real(reshape(bre, (/n, n/)), c_double)
    hB(:,:,2) = hB(:,:,1)

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dW, n*batch, 8_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dB, n*n*batch, 8_c_size_t)
    call dalloc(dZ, n*n*batch, 8_c_size_t)
    call dalloc(dNev, batch, 4_c_size_t)
    call dalloc(dIfail, n*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pB(b), n*n, 8_c_size_t)
      call dalloc(pZ(b), n*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_ptrs(dZarr, pZ, batch)

    ! One problem
    call put_d(dA, hA, n*n*batch)
    call put_d(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_dsygvx(handle, rocblas_eform_ax, rocblas_evect_original, rocblas_erange_index, &
        rocblas_fill_upper, n, dA, n, dB, n, 0.0_c_double, 1.0_c_double, 1, n, 0.0_c_double, dNev, dW, dZ, n, dIfail, &
        dInfo))
    call check_info(dInfo, 1, "dsygvx")
    call check_ival(dNev, 1, n, "dsygvx nev")
    call getr_d(hW, dW, n)
    call get_d(hZ, dZ, n*n)
    call check_gev_d(hA(:,:,1), hB(:,:,1), hZ(:,:,1), hW(:,1), tol, "dsygvx")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_d(pA(b), hA(1,1,b), n*n)
      call put_d(pB(b), hB(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_dsygvx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
        rocblas_erange_index, rocblas_fill_upper, n, dAarr, n, dBarr, n, 0.0_c_double, 1.0_c_double, 1, n, &
        0.0_c_double, dNev, dW, strideW, dZarr, n, dIfail, strideF, dInfo, batch))
    call check_info(dInfo, batch, "dsygvx_batched")
    call check_ival(dNev, batch, n, "dsygvx_batched nev")
    call getr_d(hW, dW, n*batch)
    do b = 1, batch
      call get_d(hZ(1,1,b), pZ(b), n*n)
    end do
    do b = 1, batch
      call check_gev_d(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "dsygvx_batched")
    end do

    ! Strided batched
    call put_d(dA, hA, n*n*batch)
    call put_d(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_dsygvx_strided_batched(handle, rocblas_eform_ax, &
        rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, n, strideA, dB, n, strideB, &
        0.0_c_double, 1.0_c_double, 1, n, 0.0_c_double, dNev, dW, strideW, dZ, n, strideZ, dIfail, strideF, dInfo, &
        batch))
    call check_info(dInfo, batch, "dsygvx_strided_batched")
    call check_ival(dNev, batch, n, "dsygvx_strided_batched nev")
    call getr_d(hW, dW, n*batch)
    call get_d(hZ, dZ, n*n*batch)
    do b = 1, batch
      call check_gev_d(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "dsygvx_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
      call hipCheck(hipFree(pZ(b)))
    end do
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dZarr))
    call hipCheck(hipFree(dNev))
    call hipCheck(hipFree(dIfail))
  end subroutine run_d

  subroutine run_c()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n, strideW = n, strideZ = n*n, strideF = n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    integer, parameter :: bre(9) = (/4, 2, 0, 2, 5, 1, 0, 1, 3/), bim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    complex(c_float_complex), target :: hA(n,n,batch), hB(n,n,batch), hZ(n,n,batch)
    real(c_float), target :: hW(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch), pZ(batch)
    type(c_ptr) :: dA, dAarr, dW, dInfo, dB, dBarr, dZ, dZarr, dNev, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-3

    ! A Hermitian (real symmetric for s/d), B Hermitian positive definite. Entry 2 is (2*A, B)
    hA(:,:,1) = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_float)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = cmplx(reshape(bre, (/n, n/)), reshape(bim, (/n, n/)), kind=c_float)
    hB(:,:,2) = hB(:,:,1)

    call dalloc(dA, n*n*batch, 8_c_size_t)
    call dalloc(dW, n*batch, 4_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dB, n*n*batch, 8_c_size_t)
    call dalloc(dZ, n*n*batch, 8_c_size_t)
    call dalloc(dNev, batch, 4_c_size_t)
    call dalloc(dIfail, n*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 8_c_size_t)
      call dalloc(pB(b), n*n, 8_c_size_t)
      call dalloc(pZ(b), n*n, 8_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_ptrs(dZarr, pZ, batch)

    ! One problem
    call put_c(dA, hA, n*n*batch)
    call put_c(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_chegvx(handle, rocblas_eform_ax, rocblas_evect_original, &
        rocblas_erange_index, rocblas_fill_upper, n, dA, n, dB, n, 0.0_c_float, 1.0_c_float, 1, n, 0.0_c_float, dNev, &
        dW, dZ, n, dIfail, dInfo))
    call check_info(dInfo, 1, "chegvx")
    call check_ival(dNev, 1, n, "chegvx nev")
    call getr_s(hW, dW, n)
    call get_c(hZ, dZ, n*n)
    call check_gev_c(hA(:,:,1), hB(:,:,1), hZ(:,:,1), hW(:,1), tol, "chegvx")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_c(pA(b), hA(1,1,b), n*n)
      call put_c(pB(b), hB(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_chegvx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
        rocblas_erange_index, rocblas_fill_upper, n, dAarr, n, dBarr, n, 0.0_c_float, 1.0_c_float, 1, n, 0.0_c_float, &
        dNev, dW, strideW, dZarr, n, dIfail, strideF, dInfo, batch))
    call check_info(dInfo, batch, "chegvx_batched")
    call check_ival(dNev, batch, n, "chegvx_batched nev")
    call getr_s(hW, dW, n*batch)
    do b = 1, batch
      call get_c(hZ(1,1,b), pZ(b), n*n)
    end do
    do b = 1, batch
      call check_gev_c(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "chegvx_batched")
    end do

    ! Strided batched
    call put_c(dA, hA, n*n*batch)
    call put_c(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_chegvx_strided_batched(handle, rocblas_eform_ax, &
        rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, n, strideA, dB, n, strideB, &
        0.0_c_float, 1.0_c_float, 1, n, 0.0_c_float, dNev, dW, strideW, dZ, n, strideZ, dIfail, strideF, dInfo, &
        batch))
    call check_info(dInfo, batch, "chegvx_strided_batched")
    call check_ival(dNev, batch, n, "chegvx_strided_batched nev")
    call getr_s(hW, dW, n*batch)
    call get_c(hZ, dZ, n*n*batch)
    do b = 1, batch
      call check_gev_c(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "chegvx_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
      call hipCheck(hipFree(pZ(b)))
    end do
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dZarr))
    call hipCheck(hipFree(dNev))
    call hipCheck(hipFree(dIfail))
  end subroutine run_c

  subroutine run_z()
    integer(c_int), parameter :: n = 3, batch = 2
    integer(c_int64_t), parameter :: strideA = n*n, strideB = n*n, strideW = n, strideZ = n*n, strideF = n
    integer, parameter :: are(9) = (/2, 1, 0, 1, 3, 1, 0, 1, 4/), aim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    integer, parameter :: bre(9) = (/4, 2, 0, 2, 5, 1, 0, 1, 3/), bim(9) = (/0, -1, 0, 1, 0, 1, 0, -1, 0/)
    complex(c_double_complex), target :: hA(n,n,batch), hB(n,n,batch), hZ(n,n,batch)
    real(c_double), target :: hW(n,batch)
    type(c_ptr), target :: pA(batch), pB(batch), pZ(batch)
    type(c_ptr) :: dA, dAarr, dW, dInfo, dB, dBarr, dZ, dZarr, dNev, dIfail
    integer :: b
    real(c_double), parameter :: tol = 1.0d-10

    ! A Hermitian (real symmetric for s/d), B Hermitian positive definite. Entry 2 is (2*A, B)
    hA(:,:,1) = cmplx(reshape(are, (/n, n/)), reshape(aim, (/n, n/)), kind=c_double)
    hA(:,:,2) = 2 * hA(:,:,1)
    hB(:,:,1) = cmplx(reshape(bre, (/n, n/)), reshape(bim, (/n, n/)), kind=c_double)
    hB(:,:,2) = hB(:,:,1)

    call dalloc(dA, n*n*batch, 16_c_size_t)
    call dalloc(dW, n*batch, 8_c_size_t)
    call dalloc(dInfo, batch, 4_c_size_t)
    call dalloc(dB, n*n*batch, 16_c_size_t)
    call dalloc(dZ, n*n*batch, 16_c_size_t)
    call dalloc(dNev, batch, 4_c_size_t)
    call dalloc(dIfail, n*batch, 4_c_size_t)
    do b = 1, batch
      call dalloc(pA(b), n*n, 16_c_size_t)
      call dalloc(pB(b), n*n, 16_c_size_t)
      call dalloc(pZ(b), n*n, 16_c_size_t)
    end do
    call put_ptrs(dAarr, pA, batch)
    call put_ptrs(dBarr, pB, batch)
    call put_ptrs(dZarr, pZ, batch)

    ! One problem
    call put_z(dA, hA, n*n*batch)
    call put_z(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_zhegvx(handle, rocblas_eform_ax, rocblas_evect_original, rocblas_erange_index, &
        rocblas_fill_upper, n, dA, n, dB, n, 0.0_c_double, 1.0_c_double, 1, n, 0.0_c_double, dNev, dW, dZ, n, dIfail, &
        dInfo))
    call check_info(dInfo, 1, "zhegvx")
    call check_ival(dNev, 1, n, "zhegvx nev")
    call getr_d(hW, dW, n)
    call get_z(hZ, dZ, n*n)
    call check_gev_z(hA(:,:,1), hB(:,:,1), hZ(:,:,1), hW(:,1), tol, "zhegvx")

    ! Batched: device arrays of device pointers
    do b = 1, batch
      call put_z(pA(b), hA(1,1,b), n*n)
      call put_z(pB(b), hB(1,1,b), n*n)
    end do
    call rocsolverCheck(rocsolver_zhegvx_batched(handle, rocblas_eform_ax, rocblas_evect_original, &
        rocblas_erange_index, rocblas_fill_upper, n, dAarr, n, dBarr, n, 0.0_c_double, 1.0_c_double, 1, n, &
        0.0_c_double, dNev, dW, strideW, dZarr, n, dIfail, strideF, dInfo, batch))
    call check_info(dInfo, batch, "zhegvx_batched")
    call check_ival(dNev, batch, n, "zhegvx_batched nev")
    call getr_d(hW, dW, n*batch)
    do b = 1, batch
      call get_z(hZ(1,1,b), pZ(b), n*n)
    end do
    do b = 1, batch
      call check_gev_z(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "zhegvx_batched")
    end do

    ! Strided batched
    call put_z(dA, hA, n*n*batch)
    call put_z(dB, hB, n*n*batch)
    call rocsolverCheck(rocsolver_zhegvx_strided_batched(handle, rocblas_eform_ax, &
        rocblas_evect_original, rocblas_erange_index, rocblas_fill_upper, n, dA, n, strideA, dB, n, strideB, &
        0.0_c_double, 1.0_c_double, 1, n, 0.0_c_double, dNev, dW, strideW, dZ, n, strideZ, dIfail, strideF, dInfo, &
        batch))
    call check_info(dInfo, batch, "zhegvx_strided_batched")
    call check_ival(dNev, batch, n, "zhegvx_strided_batched nev")
    call getr_d(hW, dW, n*batch)
    call get_z(hZ, dZ, n*n*batch)
    do b = 1, batch
      call check_gev_z(hA(:,:,b), hB(:,:,b), hZ(:,:,b), hW(:,b), tol, "zhegvx_strided_batched")
    end do

    do b = 1, batch
      call hipCheck(hipFree(pA(b)))
      call hipCheck(hipFree(pB(b)))
      call hipCheck(hipFree(pZ(b)))
    end do
    call hipCheck(hipFree(dA))
    call hipCheck(hipFree(dAarr))
    call hipCheck(hipFree(dW))
    call hipCheck(hipFree(dInfo))
    call hipCheck(hipFree(dB))
    call hipCheck(hipFree(dBarr))
    call hipCheck(hipFree(dZ))
    call hipCheck(hipFree(dZarr))
    call hipCheck(hipFree(dNev))
    call hipCheck(hipFree(dIfail))
  end subroutine run_z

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

  subroutine check_gev_s(A, B, Z, W, tol, what)
    ! A*z_k = w_k*B*z_k, z_k^H*B*z_k = 1 and eigenvalues in increasing order
    real(c_float), intent(in) :: A(:,:), B(:,:), Z(:,:)
    real(c_float), intent(in) :: W(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    integer :: k
    do k = 1, size(W)
      call check_err(real(maxval(abs(matmul(A, Z(:,k)) - W(k) * matmul(B, Z(:,k)))), c_double), tol, what // " residual")
      call check_err(real(abs(dot_product(Z(:,k), matmul(B, Z(:,k))) - 1), c_double), tol, what // " normalization")
      if (k > 1) call check_err(real(max(0.0_c_float, W(k-1) - W(k)), c_double), tol, what // " ordering")
    end do
  end subroutine check_gev_s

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

  subroutine check_gev_d(A, B, Z, W, tol, what)
    ! A*z_k = w_k*B*z_k, z_k^H*B*z_k = 1 and eigenvalues in increasing order
    real(c_double), intent(in) :: A(:,:), B(:,:), Z(:,:)
    real(c_double), intent(in) :: W(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    integer :: k
    do k = 1, size(W)
      call check_err(real(maxval(abs(matmul(A, Z(:,k)) - W(k) * matmul(B, Z(:,k)))), c_double), tol, what // " residual")
      call check_err(real(abs(dot_product(Z(:,k), matmul(B, Z(:,k))) - 1), c_double), tol, what // " normalization")
      if (k > 1) call check_err(real(max(0.0_c_double, W(k-1) - W(k)), c_double), tol, what // " ordering")
    end do
  end subroutine check_gev_d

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

  subroutine check_gev_c(A, B, Z, W, tol, what)
    ! A*z_k = w_k*B*z_k, z_k^H*B*z_k = 1 and eigenvalues in increasing order
    complex(c_float_complex), intent(in) :: A(:,:), B(:,:), Z(:,:)
    real(c_float), intent(in) :: W(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    integer :: k
    do k = 1, size(W)
      call check_err(real(maxval(abs(matmul(A, Z(:,k)) - W(k) * matmul(B, Z(:,k)))), c_double), tol, what // " residual")
      call check_err(real(abs(dot_product(Z(:,k), matmul(B, Z(:,k))) - 1), c_double), tol, what // " normalization")
      if (k > 1) call check_err(real(max(0.0_c_float, W(k-1) - W(k)), c_double), tol, what // " ordering")
    end do
  end subroutine check_gev_c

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

  subroutine check_gev_z(A, B, Z, W, tol, what)
    ! A*z_k = w_k*B*z_k, z_k^H*B*z_k = 1 and eigenvalues in increasing order
    complex(c_double_complex), intent(in) :: A(:,:), B(:,:), Z(:,:)
    real(c_double), intent(in) :: W(:)
    real(c_double), intent(in) :: tol
    character(len=*), intent(in) :: what
    integer :: k
    do k = 1, size(W)
      call check_err(real(maxval(abs(matmul(A, Z(:,k)) - W(k) * matmul(B, Z(:,k)))), c_double), tol, what // " residual")
      call check_err(real(abs(dot_product(Z(:,k), matmul(B, Z(:,k))) - 1), c_double), tol, what // " normalization")
      if (k > 1) call check_err(real(max(0.0_c_double, W(k-1) - W(k)), c_double), tol, what // " ordering")
    end do
  end subroutine check_gev_z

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

end program rocsolver_sygvx_hegvx_variants
