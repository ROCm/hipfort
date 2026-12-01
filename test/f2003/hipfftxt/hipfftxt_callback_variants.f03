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

! Clearing hipFFT callbacks and their shared memory size.
!
! On a 1D Z2Z plan of 16 points, hipfftXtClearCallback clears the load and the
! store callbacks (none were set) and hipfftXtSetCallbackSharedSize sets their
! shared memory size to 0. Every call must succeed, and the plan must still
! transform: a forward transform of ones gives 16 in bin 0 and zeros
! elsewhere.
! hipFFT forwards these calls to rocFFT; cuFFT only accepts callbacks in a
! statically linked application: ROCm only.
program hipfftxt_callback_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipfftxt

  implicit none

  integer(c_int), parameter :: N = 16
  integer(c_size_t), parameter :: Nbytes = int(N, c_size_t) * 16
  double precision, parameter :: tol = 1.0d-10

  complex(c_double_complex), target :: hx(N)
  complex(c_double_complex) :: expected
  type(c_ptr) :: plan = c_null_ptr
  type(c_ptr) :: dx = c_null_ptr
  integer :: j

  write(*,"(a)",advance="no") "-- Running test 'hipfftxt_callback_variants' (Fortran 2003 interfaces) - "

  call hipfftCheck(hipfftPlan1d(plan, N, HIPFFT_Z2Z, 1))

  call hipfftCheck(hipfftXtClearCallback(plan, HIPFFT_CB_LD_COMPLEX_DOUBLE))
  call hipfftCheck(hipfftXtClearCallback(plan, HIPFFT_CB_ST_COMPLEX_DOUBLE))
  call hipfftCheck(hipfftXtSetCallbackSharedSize(plan, HIPFFT_CB_LD_COMPLEX_DOUBLE, 0_c_size_t))
  call hipfftCheck(hipfftXtSetCallbackSharedSize(plan, HIPFFT_CB_ST_COMPLEX_DOUBLE, 0_c_size_t))

  hx(:) = (1.0d0, 0.0d0)
  call hipCheck(hipMalloc(dx, Nbytes))
  call hipCheck(hipMemcpy(dx, c_loc(hx(1)), Nbytes, hipMemcpyHostToDevice))
  call hipfftCheck(hipfftExecZ2Z(plan, dx, dx, HIPFFT_FORWARD))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(c_loc(hx(1)), dx, Nbytes, hipMemcpyDeviceToHost))

  do j = 1, N
     expected = (0.0d0, 0.0d0)
     if (j == 1) expected = cmplx(dble(N), 0.0d0, kind=c_double_complex)
     if (abs(hx(j) - expected) > tol * N) then
        write(*,*) "FAILED! wrong output at bin ", j - 1, ": ", hx(j)
        call exit(1)
     end if
  end do

  call hipfftCheck(hipfftDestroy(plan))
  call hipCheck(hipFree(dx))

  write(*,*) "PASSED!"

end program hipfftxt_callback_variants
