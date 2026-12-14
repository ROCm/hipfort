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

! hipFFT advanced-layout entry points with 64-bit sizes, the size estimate and
! the plan scale factor.
!
! hipfftEstimateMany must succeed for 3 batched Z2Z transforms of 16 points.
! A plan created with hipfftCreate gets a scale factor of 1/2 through
! hipfftExtPlanScaleFactor, then is made by hipfftMakePlanMany64 for the same
! layout (64-bit sizes, contiguous batches); hipfftGetSizeMany64 on that plan
! must report the work size hipfftMakePlanMany64 returned. A forward transform
! of ones then gives 16 * 1/2 = 8 in bin 0 of every batch and zeros elsewhere.
! hipfftExtPlanScaleFactor has no cuFFT counterpart: ROCm only.
program hipfft_many64_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipfft

  implicit none

  integer(c_int), parameter :: N = 16, NBATCH = 3
  integer(c_size_t), parameter :: Nbytes = int(N * NBATCH, c_size_t) * 16
  double precision, parameter :: tol = 1.0d-10

  integer(c_int), target :: n32(1)
  integer(c_int64_t), target :: n64(1)
  integer(c_int) :: rank = 1, stride = 1, dist = N, batch = NBATCH
  integer(c_int64_t) :: stride64 = 1, dist64 = N, batch64 = NBATCH
  integer(c_size_t) :: est_size = 0, work_size = 0, work_size2 = 0

  complex(c_double_complex), allocatable, target :: hx(:)
  complex(c_double_complex) :: expected
  type(c_ptr) :: dx = c_null_ptr
  type(c_ptr) :: plan = c_null_ptr
  integer :: b, j

  write(*,"(a)",advance="no") "-- Running test 'hipfft_many64_variants' (Fortran 2003 interfaces) - "

  n32(1) = N
  n64(1) = N

  call hipfftCheck(hipfftEstimateMany(rank, c_loc(n32), c_null_ptr, stride, dist, &
       c_null_ptr, stride, dist, HIPFFT_Z2Z, batch, est_size))

  call hipfftCheck(hipfftCreate(plan))
  call hipfftCheck(hipfftExtPlanScaleFactor(plan, 0.5d0))
  call hipfftCheck(hipfftMakePlanMany64(plan, rank, c_loc(n64), c_null_ptr, stride64, dist64, &
       c_null_ptr, stride64, dist64, HIPFFT_Z2Z, batch64, work_size))
  call hipfftCheck(hipfftGetSizeMany64(plan, rank, c_loc(n64), c_null_ptr, stride64, dist64, &
       c_null_ptr, stride64, dist64, HIPFFT_Z2Z, batch64, work_size2))
  if (work_size2 /= work_size) then
    write(*,*) "FAILED! hipfftGetSizeMany64 gave ", work_size2, " but hipfftMakePlanMany64 gave ", work_size
    STOP 1
  end if

  allocate(hx(N * NBATCH))
  hx(:) = (1.0d0, 0.0d0)
  call hipCheck(hipMalloc(dx, Nbytes))
  call hipCheck(hipMemcpy(dx, c_loc(hx(1)), Nbytes, hipMemcpyHostToDevice))

  call hipfftCheck(hipfftExecZ2Z(plan, dx, dx, HIPFFT_FORWARD))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(c_loc(hx(1)), dx, Nbytes, hipMemcpyDeviceToHost))

  do b = 0, NBATCH - 1
    do j = 0, N - 1
      expected = (0.0d0, 0.0d0)
      if (j == 0) expected = cmplx(0.5d0 * N, 0.0d0, kind=c_double_complex)
      if (abs(hx(b * N + j + 1) - expected) > tol * N) then
        write(*,*) "FAILED! wrong output at batch ", b, " bin ", j, ": ", hx(b * N + j + 1)
        STOP 1
      end if
    end do
  end do

  call hipfftCheck(hipfftDestroy(plan))
  call hipCheck(hipFree(dx))
  deallocate(hx)

  write(*,*) "PASSED!"

end program hipfft_many64_variants
