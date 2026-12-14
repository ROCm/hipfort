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

! Checks the grouped batched gemm routines s/d gemmGroupedBatched and
! gemmGroupedBatchedEx (HIP_R_32F, HIPBLAS_COMPUTE_32F, separate output D), the
! gemmGroupedBatchedExWithFlags form (HIPBLAS_GEMM_FLAGS_NONE), and their ILP64
! _64 forms: 2 groups of 1 and 2 problems (m, n, k = 2, 2, 3 then
! 3, 1, 2), with per-group alpha and beta, small integer data and the matrices of
! each problem behind a device array of device pointers. Every problem must give
! alpha*A*B + beta*C (C left unchanged by the Ex form).
program gemm_grouped_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  ! nb problems: problem p belongs to group pg(p)
  integer(c_int), parameter :: nb = 3
  integer, parameter :: pg(nb) = [1, 2, 2]
  integer, parameter :: gm(2) = [2, 3], gn(2) = [2, 1], gk(2) = [3, 2], gs(2) = [1, 2]
  real(c_double), parameter :: galpha(2) = [2.0_c_double, 1.0_c_double]
  real(c_double), parameter :: gbeta(2) = [1.0_c_double, -1.0_c_double]
  real(c_double), parameter :: tol = 1.0e-5_c_double
  type(c_ptr) :: handle = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'gemm_grouped_test' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))

  call run_s()
  call run_s64()
  call run_d()
  call run_d64()
  call run_ex(.false.)
  call run_ex(.true.)
  call run_ex64(.false.)
  call run_ex64(.true.)

  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine run_s()
    integer(c_int), parameter :: ng = 2
    real(c_float), target :: ha(8, nb), hb(8, nb), hc(8, nb), hd(8, nb)
    real(c_float), target :: alpha_arr(ng), beta_arr(ng)
    integer(c_int), target :: transa(ng), transb(ng)
    integer(c_int), target :: m_arr(ng), n_arr(ng), k_arr(ng), lda_arr(ng), ldb_arr(ng), ldc_arr(ng)
    integer(c_int), target :: ldd_arr(ng), gsize(ng)
    real(c_double) :: e(8, nb)
    type(c_ptr) :: d_a = c_null_ptr, d_b = c_null_ptr, d_c = c_null_ptr, d_d = c_null_ptr
    type(c_ptr) :: p_a = c_null_ptr, p_b = c_null_ptr, p_c = c_null_ptr, p_d = c_null_ptr
    integer(c_size_t), parameter :: nbytes = 8*nb*4_c_size_t
    character(len=48) :: label
    integer :: i, j, l, p, g

    label = "hipblasSgemmGroupedBatched"
    transa = HIPBLAS_OP_N
    transb = HIPBLAS_OP_N
    do g = 1, ng
      m_arr(g) = gm(g)
      n_arr(g) = gn(g)
      k_arr(g) = gk(g)
      lda_arr(g) = gm(g)
      ldb_arr(g) = gk(g)
      ldc_arr(g) = gm(g)
      ldd_arr(g) = gm(g)
      gsize(g) = gs(g)
      alpha_arr(g) = real(galpha(g), kind(alpha_arr))
      beta_arr(g) = real(gbeta(g), kind(beta_arr))
    end do

    ha = 0
    hb = 0
    hc = 0
    hd = 0
    e = 0
    do p = 1, nb
      g = pg(p)
      do l = 1, gk(g)
        do i = 1, gm(g)
          ha(i+(l-1)*gm(g),p) = real(i + l + p, kind(ha))
        end do
      end do
      do j = 1, gn(g)
        do l = 1, gk(g)
          hb(l+(j-1)*gk(g),p) = real(l - j + p, kind(hb))
        end do
        do i = 1, gm(g)
          hc(i+(j-1)*gm(g),p) = real(i*j, kind(hc))
        end do
      end do
      do j = 1, gn(g)
        do i = 1, gm(g)
          e(i+(j-1)*gm(g),p) = gbeta(g)*real(i*j, c_double)
          do l = 1, gk(g)
            e(i+(j-1)*gm(g),p) = e(i+(j-1)*gm(g),p) + galpha(g)*real(i + l + p, c_double)*real(l - j + p, c_double)
          end do
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, nbytes))
    call hipCheck(hipMalloc(d_b, nbytes))
    call hipCheck(hipMalloc(d_c, nbytes))
    call hipCheck(hipMalloc(d_d, nbytes))
    call hipCheck(hipMemcpy(d_a, c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_b, c_loc(hb), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_c, c_loc(hc), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_d, c_loc(hd), nbytes, hipMemcpyHostToDevice))
    p_a = make_ptr_array(d_a, 8*4_c_int64_t)
    p_b = make_ptr_array(d_b, 8*4_c_int64_t)
    p_c = make_ptr_array(d_c, 8*4_c_int64_t)
    p_d = make_ptr_array(d_d, 8*4_c_int64_t)

    call hipblasCheck(hipblasSgemmGroupedBatched(handle, c_loc(transa), c_loc(transb), c_loc(m_arr), &
        c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, c_loc(lda_arr), p_b, c_loc(ldb_arr), &
        c_loc(beta_arr), p_c, c_loc(ldc_arr), ng, c_loc(gsize)))
    call hipCheck(hipDeviceSynchronize())

    call hipCheck(hipMemcpy(c_loc(hc), d_c, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hc, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(d_d))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(p_d))
  end subroutine run_s

  subroutine run_s64()
    integer(c_int64_t), parameter :: ng = 2
    real(c_float), target :: ha(8, nb), hb(8, nb), hc(8, nb), hd(8, nb)
    real(c_float), target :: alpha_arr(ng), beta_arr(ng)
    integer(c_int), target :: transa(ng), transb(ng)
    integer(c_int64_t), target :: m_arr(ng), n_arr(ng), k_arr(ng), lda_arr(ng), ldb_arr(ng), ldc_arr(ng)
    integer(c_int64_t), target :: ldd_arr(ng), gsize(ng)
    real(c_double) :: e(8, nb)
    type(c_ptr) :: d_a = c_null_ptr, d_b = c_null_ptr, d_c = c_null_ptr, d_d = c_null_ptr
    type(c_ptr) :: p_a = c_null_ptr, p_b = c_null_ptr, p_c = c_null_ptr, p_d = c_null_ptr
    integer(c_size_t), parameter :: nbytes = 8*nb*4_c_size_t
    character(len=48) :: label
    integer :: i, j, l, p, g

    label = "hipblasSgemmGroupedBatched_64"
    transa = HIPBLAS_OP_N
    transb = HIPBLAS_OP_N
    do g = 1, ng
      m_arr(g) = gm(g)
      n_arr(g) = gn(g)
      k_arr(g) = gk(g)
      lda_arr(g) = gm(g)
      ldb_arr(g) = gk(g)
      ldc_arr(g) = gm(g)
      ldd_arr(g) = gm(g)
      gsize(g) = gs(g)
      alpha_arr(g) = real(galpha(g), kind(alpha_arr))
      beta_arr(g) = real(gbeta(g), kind(beta_arr))
    end do

    ha = 0
    hb = 0
    hc = 0
    hd = 0
    e = 0
    do p = 1, nb
      g = pg(p)
      do l = 1, gk(g)
        do i = 1, gm(g)
          ha(i+(l-1)*gm(g),p) = real(i + l + p, kind(ha))
        end do
      end do
      do j = 1, gn(g)
        do l = 1, gk(g)
          hb(l+(j-1)*gk(g),p) = real(l - j + p, kind(hb))
        end do
        do i = 1, gm(g)
          hc(i+(j-1)*gm(g),p) = real(i*j, kind(hc))
        end do
      end do
      do j = 1, gn(g)
        do i = 1, gm(g)
          e(i+(j-1)*gm(g),p) = gbeta(g)*real(i*j, c_double)
          do l = 1, gk(g)
            e(i+(j-1)*gm(g),p) = e(i+(j-1)*gm(g),p) + galpha(g)*real(i + l + p, c_double)*real(l - j + p, c_double)
          end do
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, nbytes))
    call hipCheck(hipMalloc(d_b, nbytes))
    call hipCheck(hipMalloc(d_c, nbytes))
    call hipCheck(hipMalloc(d_d, nbytes))
    call hipCheck(hipMemcpy(d_a, c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_b, c_loc(hb), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_c, c_loc(hc), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_d, c_loc(hd), nbytes, hipMemcpyHostToDevice))
    p_a = make_ptr_array(d_a, 8*4_c_int64_t)
    p_b = make_ptr_array(d_b, 8*4_c_int64_t)
    p_c = make_ptr_array(d_c, 8*4_c_int64_t)
    p_d = make_ptr_array(d_d, 8*4_c_int64_t)

    call hipblasCheck(hipblasSgemmGroupedBatched_64(handle, c_loc(transa), c_loc(transb), c_loc(m_arr), &
        c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, c_loc(lda_arr), p_b, c_loc(ldb_arr), &
        c_loc(beta_arr), p_c, c_loc(ldc_arr), ng, c_loc(gsize)))
    call hipCheck(hipDeviceSynchronize())

    call hipCheck(hipMemcpy(c_loc(hc), d_c, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hc, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(d_d))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(p_d))
  end subroutine run_s64

  subroutine run_d()
    integer(c_int), parameter :: ng = 2
    real(c_double), target :: ha(8, nb), hb(8, nb), hc(8, nb), hd(8, nb)
    real(c_double), target :: alpha_arr(ng), beta_arr(ng)
    integer(c_int), target :: transa(ng), transb(ng)
    integer(c_int), target :: m_arr(ng), n_arr(ng), k_arr(ng), lda_arr(ng), ldb_arr(ng), ldc_arr(ng)
    integer(c_int), target :: ldd_arr(ng), gsize(ng)
    real(c_double) :: e(8, nb)
    type(c_ptr) :: d_a = c_null_ptr, d_b = c_null_ptr, d_c = c_null_ptr, d_d = c_null_ptr
    type(c_ptr) :: p_a = c_null_ptr, p_b = c_null_ptr, p_c = c_null_ptr, p_d = c_null_ptr
    integer(c_size_t), parameter :: nbytes = 8*nb*8_c_size_t
    character(len=48) :: label
    integer :: i, j, l, p, g

    label = "hipblasDgemmGroupedBatched"
    transa = HIPBLAS_OP_N
    transb = HIPBLAS_OP_N
    do g = 1, ng
      m_arr(g) = gm(g)
      n_arr(g) = gn(g)
      k_arr(g) = gk(g)
      lda_arr(g) = gm(g)
      ldb_arr(g) = gk(g)
      ldc_arr(g) = gm(g)
      ldd_arr(g) = gm(g)
      gsize(g) = gs(g)
      alpha_arr(g) = real(galpha(g), kind(alpha_arr))
      beta_arr(g) = real(gbeta(g), kind(beta_arr))
    end do

    ha = 0
    hb = 0
    hc = 0
    hd = 0
    e = 0
    do p = 1, nb
      g = pg(p)
      do l = 1, gk(g)
        do i = 1, gm(g)
          ha(i+(l-1)*gm(g),p) = real(i + l + p, kind(ha))
        end do
      end do
      do j = 1, gn(g)
        do l = 1, gk(g)
          hb(l+(j-1)*gk(g),p) = real(l - j + p, kind(hb))
        end do
        do i = 1, gm(g)
          hc(i+(j-1)*gm(g),p) = real(i*j, kind(hc))
        end do
      end do
      do j = 1, gn(g)
        do i = 1, gm(g)
          e(i+(j-1)*gm(g),p) = gbeta(g)*real(i*j, c_double)
          do l = 1, gk(g)
            e(i+(j-1)*gm(g),p) = e(i+(j-1)*gm(g),p) + galpha(g)*real(i + l + p, c_double)*real(l - j + p, c_double)
          end do
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, nbytes))
    call hipCheck(hipMalloc(d_b, nbytes))
    call hipCheck(hipMalloc(d_c, nbytes))
    call hipCheck(hipMalloc(d_d, nbytes))
    call hipCheck(hipMemcpy(d_a, c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_b, c_loc(hb), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_c, c_loc(hc), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_d, c_loc(hd), nbytes, hipMemcpyHostToDevice))
    p_a = make_ptr_array(d_a, 8*8_c_int64_t)
    p_b = make_ptr_array(d_b, 8*8_c_int64_t)
    p_c = make_ptr_array(d_c, 8*8_c_int64_t)
    p_d = make_ptr_array(d_d, 8*8_c_int64_t)

    call hipblasCheck(hipblasDgemmGroupedBatched(handle, c_loc(transa), c_loc(transb), c_loc(m_arr), &
        c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, c_loc(lda_arr), p_b, c_loc(ldb_arr), &
        c_loc(beta_arr), p_c, c_loc(ldc_arr), ng, c_loc(gsize)))
    call hipCheck(hipDeviceSynchronize())

    call hipCheck(hipMemcpy(c_loc(hc), d_c, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hc, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(d_d))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(p_d))
  end subroutine run_d

  subroutine run_d64()
    integer(c_int64_t), parameter :: ng = 2
    real(c_double), target :: ha(8, nb), hb(8, nb), hc(8, nb), hd(8, nb)
    real(c_double), target :: alpha_arr(ng), beta_arr(ng)
    integer(c_int), target :: transa(ng), transb(ng)
    integer(c_int64_t), target :: m_arr(ng), n_arr(ng), k_arr(ng), lda_arr(ng), ldb_arr(ng), ldc_arr(ng)
    integer(c_int64_t), target :: ldd_arr(ng), gsize(ng)
    real(c_double) :: e(8, nb)
    type(c_ptr) :: d_a = c_null_ptr, d_b = c_null_ptr, d_c = c_null_ptr, d_d = c_null_ptr
    type(c_ptr) :: p_a = c_null_ptr, p_b = c_null_ptr, p_c = c_null_ptr, p_d = c_null_ptr
    integer(c_size_t), parameter :: nbytes = 8*nb*8_c_size_t
    character(len=48) :: label
    integer :: i, j, l, p, g

    label = "hipblasDgemmGroupedBatched_64"
    transa = HIPBLAS_OP_N
    transb = HIPBLAS_OP_N
    do g = 1, ng
      m_arr(g) = gm(g)
      n_arr(g) = gn(g)
      k_arr(g) = gk(g)
      lda_arr(g) = gm(g)
      ldb_arr(g) = gk(g)
      ldc_arr(g) = gm(g)
      ldd_arr(g) = gm(g)
      gsize(g) = gs(g)
      alpha_arr(g) = real(galpha(g), kind(alpha_arr))
      beta_arr(g) = real(gbeta(g), kind(beta_arr))
    end do

    ha = 0
    hb = 0
    hc = 0
    hd = 0
    e = 0
    do p = 1, nb
      g = pg(p)
      do l = 1, gk(g)
        do i = 1, gm(g)
          ha(i+(l-1)*gm(g),p) = real(i + l + p, kind(ha))
        end do
      end do
      do j = 1, gn(g)
        do l = 1, gk(g)
          hb(l+(j-1)*gk(g),p) = real(l - j + p, kind(hb))
        end do
        do i = 1, gm(g)
          hc(i+(j-1)*gm(g),p) = real(i*j, kind(hc))
        end do
      end do
      do j = 1, gn(g)
        do i = 1, gm(g)
          e(i+(j-1)*gm(g),p) = gbeta(g)*real(i*j, c_double)
          do l = 1, gk(g)
            e(i+(j-1)*gm(g),p) = e(i+(j-1)*gm(g),p) + galpha(g)*real(i + l + p, c_double)*real(l - j + p, c_double)
          end do
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, nbytes))
    call hipCheck(hipMalloc(d_b, nbytes))
    call hipCheck(hipMalloc(d_c, nbytes))
    call hipCheck(hipMalloc(d_d, nbytes))
    call hipCheck(hipMemcpy(d_a, c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_b, c_loc(hb), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_c, c_loc(hc), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_d, c_loc(hd), nbytes, hipMemcpyHostToDevice))
    p_a = make_ptr_array(d_a, 8*8_c_int64_t)
    p_b = make_ptr_array(d_b, 8*8_c_int64_t)
    p_c = make_ptr_array(d_c, 8*8_c_int64_t)
    p_d = make_ptr_array(d_d, 8*8_c_int64_t)

    call hipblasCheck(hipblasDgemmGroupedBatched_64(handle, c_loc(transa), c_loc(transb), c_loc(m_arr), &
        c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, c_loc(lda_arr), p_b, c_loc(ldb_arr), &
        c_loc(beta_arr), p_c, c_loc(ldc_arr), ng, c_loc(gsize)))
    call hipCheck(hipDeviceSynchronize())

    call hipCheck(hipMemcpy(c_loc(hc), d_c, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hc, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(d_d))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(p_d))
  end subroutine run_d64

  subroutine run_ex(with_flags)
    logical, intent(in) :: with_flags
    integer(c_int), parameter :: ng = 2
    real(c_float), target :: ha(8, nb), hb(8, nb), hc(8, nb), hd(8, nb)
    real(c_float), target :: alpha_arr(ng), beta_arr(ng)
    integer(c_int), target :: transa(ng), transb(ng)
    integer(c_int), target :: m_arr(ng), n_arr(ng), k_arr(ng), lda_arr(ng), ldb_arr(ng), ldc_arr(ng)
    integer(c_int), target :: ldd_arr(ng), gsize(ng)
    real(c_double) :: e(8, nb)
    type(c_ptr) :: d_a = c_null_ptr, d_b = c_null_ptr, d_c = c_null_ptr, d_d = c_null_ptr
    type(c_ptr) :: p_a = c_null_ptr, p_b = c_null_ptr, p_c = c_null_ptr, p_d = c_null_ptr
    integer(c_size_t), parameter :: nbytes = 8*nb*4_c_size_t
    character(len=48) :: label
    integer :: i, j, l, p, g

    label = "hipblasGemmGroupedBatchedEx"
    if (with_flags) label = "hipblasGemmGroupedBatchedExWithFlags"
    transa = HIPBLAS_OP_N
    transb = HIPBLAS_OP_N
    do g = 1, ng
      m_arr(g) = gm(g)
      n_arr(g) = gn(g)
      k_arr(g) = gk(g)
      lda_arr(g) = gm(g)
      ldb_arr(g) = gk(g)
      ldc_arr(g) = gm(g)
      ldd_arr(g) = gm(g)
      gsize(g) = gs(g)
      alpha_arr(g) = real(galpha(g), kind(alpha_arr))
      beta_arr(g) = real(gbeta(g), kind(beta_arr))
    end do

    ha = 0
    hb = 0
    hc = 0
    hd = 0
    e = 0
    do p = 1, nb
      g = pg(p)
      do l = 1, gk(g)
        do i = 1, gm(g)
          ha(i+(l-1)*gm(g),p) = real(i + l + p, kind(ha))
        end do
      end do
      do j = 1, gn(g)
        do l = 1, gk(g)
          hb(l+(j-1)*gk(g),p) = real(l - j + p, kind(hb))
        end do
        do i = 1, gm(g)
          hc(i+(j-1)*gm(g),p) = real(i*j, kind(hc))
        end do
      end do
      do j = 1, gn(g)
        do i = 1, gm(g)
          e(i+(j-1)*gm(g),p) = gbeta(g)*real(i*j, c_double)
          do l = 1, gk(g)
            e(i+(j-1)*gm(g),p) = e(i+(j-1)*gm(g),p) + galpha(g)*real(i + l + p, c_double)*real(l - j + p, c_double)
          end do
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, nbytes))
    call hipCheck(hipMalloc(d_b, nbytes))
    call hipCheck(hipMalloc(d_c, nbytes))
    call hipCheck(hipMalloc(d_d, nbytes))
    call hipCheck(hipMemcpy(d_a, c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_b, c_loc(hb), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_c, c_loc(hc), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_d, c_loc(hd), nbytes, hipMemcpyHostToDevice))
    p_a = make_ptr_array(d_a, 8*4_c_int64_t)
    p_b = make_ptr_array(d_b, 8*4_c_int64_t)
    p_c = make_ptr_array(d_c, 8*4_c_int64_t)
    p_d = make_ptr_array(d_d, 8*4_c_int64_t)

    if (with_flags) then
      call hipblasCheck(hipblasGemmGroupedBatchedExWithFlags(handle, c_loc(transa), c_loc(transb), &
          c_loc(m_arr), c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, HIP_R_32F, c_loc(lda_arr), p_b, &
          HIP_R_32F, c_loc(ldb_arr), c_loc(beta_arr), p_c, HIP_R_32F, c_loc(ldc_arr), p_d, HIP_R_32F, &
          c_loc(ldd_arr), ng, c_loc(gsize), HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    else
      call hipblasCheck(hipblasGemmGroupedBatchedEx(handle, c_loc(transa), c_loc(transb), c_loc(m_arr), &
          c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, HIP_R_32F, c_loc(lda_arr), p_b, HIP_R_32F, &
          c_loc(ldb_arr), c_loc(beta_arr), p_c, HIP_R_32F, c_loc(ldc_arr), p_d, HIP_R_32F, c_loc(ldd_arr), &
          ng, c_loc(gsize), HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
    end if
    call hipCheck(hipDeviceSynchronize())

    call hipCheck(hipMemcpy(c_loc(hd), d_d, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hd, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)
    ! C is only read
    do p = 1, nb
      do i = 1, 8
        e(i,p) = real(hc(i,p), c_double)
      end do
    end do
    call hipCheck(hipMemcpy(c_loc(hc), d_c, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hc, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(d_d))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(p_d))
  end subroutine run_ex

  subroutine run_ex64(with_flags)
    logical, intent(in) :: with_flags
    integer(c_int64_t), parameter :: ng = 2
    real(c_float), target :: ha(8, nb), hb(8, nb), hc(8, nb), hd(8, nb)
    real(c_float), target :: alpha_arr(ng), beta_arr(ng)
    integer(c_int), target :: transa(ng), transb(ng)
    integer(c_int64_t), target :: m_arr(ng), n_arr(ng), k_arr(ng), lda_arr(ng), ldb_arr(ng), ldc_arr(ng)
    integer(c_int64_t), target :: ldd_arr(ng), gsize(ng)
    real(c_double) :: e(8, nb)
    type(c_ptr) :: d_a = c_null_ptr, d_b = c_null_ptr, d_c = c_null_ptr, d_d = c_null_ptr
    type(c_ptr) :: p_a = c_null_ptr, p_b = c_null_ptr, p_c = c_null_ptr, p_d = c_null_ptr
    integer(c_size_t), parameter :: nbytes = 8*nb*4_c_size_t
    character(len=48) :: label
    integer :: i, j, l, p, g

    label = "hipblasGemmGroupedBatchedEx_64"
    if (with_flags) label = "hipblasGemmGroupedBatchedExWithFlags_64"
    transa = HIPBLAS_OP_N
    transb = HIPBLAS_OP_N
    do g = 1, ng
      m_arr(g) = gm(g)
      n_arr(g) = gn(g)
      k_arr(g) = gk(g)
      lda_arr(g) = gm(g)
      ldb_arr(g) = gk(g)
      ldc_arr(g) = gm(g)
      ldd_arr(g) = gm(g)
      gsize(g) = gs(g)
      alpha_arr(g) = real(galpha(g), kind(alpha_arr))
      beta_arr(g) = real(gbeta(g), kind(beta_arr))
    end do

    ha = 0
    hb = 0
    hc = 0
    hd = 0
    e = 0
    do p = 1, nb
      g = pg(p)
      do l = 1, gk(g)
        do i = 1, gm(g)
          ha(i+(l-1)*gm(g),p) = real(i + l + p, kind(ha))
        end do
      end do
      do j = 1, gn(g)
        do l = 1, gk(g)
          hb(l+(j-1)*gk(g),p) = real(l - j + p, kind(hb))
        end do
        do i = 1, gm(g)
          hc(i+(j-1)*gm(g),p) = real(i*j, kind(hc))
        end do
      end do
      do j = 1, gn(g)
        do i = 1, gm(g)
          e(i+(j-1)*gm(g),p) = gbeta(g)*real(i*j, c_double)
          do l = 1, gk(g)
            e(i+(j-1)*gm(g),p) = e(i+(j-1)*gm(g),p) + galpha(g)*real(i + l + p, c_double)*real(l - j + p, c_double)
          end do
        end do
      end do
    end do

    call hipCheck(hipMalloc(d_a, nbytes))
    call hipCheck(hipMalloc(d_b, nbytes))
    call hipCheck(hipMalloc(d_c, nbytes))
    call hipCheck(hipMalloc(d_d, nbytes))
    call hipCheck(hipMemcpy(d_a, c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_b, c_loc(hb), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_c, c_loc(hc), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(d_d, c_loc(hd), nbytes, hipMemcpyHostToDevice))
    p_a = make_ptr_array(d_a, 8*4_c_int64_t)
    p_b = make_ptr_array(d_b, 8*4_c_int64_t)
    p_c = make_ptr_array(d_c, 8*4_c_int64_t)
    p_d = make_ptr_array(d_d, 8*4_c_int64_t)

    if (with_flags) then
      call hipblasCheck(hipblasGemmGroupedBatchedExWithFlags_64(handle, c_loc(transa), c_loc(transb), &
          c_loc(m_arr), c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, HIP_R_32F, c_loc(lda_arr), p_b, &
          HIP_R_32F, c_loc(ldb_arr), c_loc(beta_arr), p_c, HIP_R_32F, c_loc(ldc_arr), p_d, HIP_R_32F, &
          c_loc(ldd_arr), ng, c_loc(gsize), HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT, HIPBLAS_GEMM_FLAGS_NONE))
    else
      call hipblasCheck(hipblasGemmGroupedBatchedEx_64(handle, c_loc(transa), c_loc(transb), c_loc(m_arr), &
          c_loc(n_arr), c_loc(k_arr), c_loc(alpha_arr), p_a, HIP_R_32F, c_loc(lda_arr), p_b, HIP_R_32F, &
          c_loc(ldb_arr), c_loc(beta_arr), p_c, HIP_R_32F, c_loc(ldc_arr), p_d, HIP_R_32F, c_loc(ldd_arr), &
          ng, c_loc(gsize), HIPBLAS_COMPUTE_32F, HIPBLAS_GEMM_DEFAULT))
    end if
    call hipCheck(hipDeviceSynchronize())

    call hipCheck(hipMemcpy(c_loc(hd), d_d, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hd, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)
    ! C is only read
    do p = 1, nb
      do i = 1, 8
        e(i,p) = real(hc(i,p), c_double)
      end do
    end do
    call hipCheck(hipMemcpy(c_loc(hc), d_c, nbytes, hipMemcpyDeviceToHost))
    call check(label, cmplx(real(hc, c_double), kind=c_double), cmplx(e, kind=c_double), 8*nb, tol)

    call hipCheck(hipFree(d_a))
    call hipCheck(hipFree(d_b))
    call hipCheck(hipFree(d_c))
    call hipCheck(hipFree(d_d))
    call hipCheck(hipFree(p_a))
    call hipCheck(hipFree(p_b))
    call hipCheck(hipFree(p_c))
    call hipCheck(hipFree(p_d))
  end subroutine run_ex64

  ! Compare the first cnt entries of got and expected with a relative tolerance
  subroutine check(label, got, expected, cnt, tol)
    character(len=*), intent(in) :: label
    complex(c_double), intent(in) :: got(*), expected(*)
    integer, intent(in) :: cnt
    real(c_double), intent(in) :: tol
    integer :: i
    do i = 1, cnt
      if (abs(got(i) - expected(i)) > tol*max(1.0_c_double, abs(expected(i)))) then
        write(*,*) "FAILED! ", trim(label), " entry ", i, " got ", got(i), " expected ", expected(i)
        call exit(1)
      end if
    end do
  end subroutine check

  subroutine fail(label)
    character(len=*), intent(in) :: label
    write(*,*) "FAILED! ", trim(label)
    call exit(1)
  end subroutine fail

  ! Device array of nb device pointers base, base + stride_bytes, base + 2*stride_bytes, ...
  ! so a batched routine sees the same matrices as the strided batched one.
  function make_ptr_array(base, stride_bytes) result(dptr)
    type(c_ptr), intent(in) :: base
    integer(c_int64_t), intent(in) :: stride_bytes
    type(c_ptr) :: dptr
    type(c_ptr), target :: hp(nb)
    integer(c_intptr_t) :: addr
    integer :: b
    addr = transfer(base, addr)
    do b = 1, nb
      hp(b) = transfer(addr + int(b-1, c_intptr_t)*int(stride_bytes, c_intptr_t), base)
    end do
    dptr = c_null_ptr
    call hipCheck(hipMalloc(dptr, int(nb, c_size_t)*c_sizeof(hp(1))))
    call hipCheck(hipMemcpy(dptr, c_loc(hp(1)), int(nb, c_size_t)*c_sizeof(hp(1)), hipMemcpyHostToDevice))
  end function make_ptr_array

end program gemm_grouped_test
