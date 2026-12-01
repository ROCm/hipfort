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

! hipFFT Xt descriptor execution in single precision, the direction-generic
! hipfftXtExecDescriptor and caller-supplied work areas on a two-GPU plan.
!
! A 16 x 16 C2C plan is spread over GPUs 0 and 1 with hipfftXtSetGPUs. The
! work buffers hipFFT allocated are replaced by ours, one per GPU, through
! hipfftXtSetWorkArea. The data go to a descriptor with hipfftXtMemcpy, are
! transformed forward with hipfftXtExecDescriptorC2C and backward with
! hipfftXtExecDescriptor(HIPFFT_BACKWARD), and come back to the host: hipFFT is
! unnormalized, so the result is 256 times the input.
! Needs two GPUs, else exits 77 (reported as skipped).
program hipfftxt_descriptor_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipfftxt

  implicit none

  integer(c_int), parameter :: NX = 16, NY = 16
  real, parameter :: error_max = 1.0e-4

  complex(c_float_complex), target :: hx(NX, NY), hx_input(NX, NY)
  integer(c_int), target :: gpus(2)
  type(c_ptr), target :: work_area(2)
  type(c_ptr) :: plan = c_null_ptr
  type(c_ptr) :: d = c_null_ptr
  type(hipLibXtDesc), pointer :: desc
  integer(c_size_t), target :: work(2)   ! one work size per GPU
  integer(c_int) :: ndev
  integer :: i, j
  real :: error

  write(*,"(a)",advance="no") "-- Running test 'hipfftxt_descriptor_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipGetDeviceCount(ndev))
  if (ndev < 2) then
     write(*,*) "SKIPPED (needs two GPUs, found ", ndev, ")"
     stop 77
  end if

  do j = 1, NY
     do i = 1, NX
        hx(i, j) = cmplx(real(i + j), real(NX - i), c_float_complex)
     end do
  end do
  hx_input = hx

  gpus = [0, 1]
  work = 0
  call hipfftCheck(hipfftCreate(plan))
  call hipfftCheck(hipfftXtSetGPUs(plan, 2, c_loc(gpus)))
  call hipfftCheck(hipfftMakePlan2d(plan, NY, NX, HIPFFT_C2C, c_loc(work)))

  ! One work buffer per GPU, on that GPU; none when the plan needs no scratch.
  work_area = c_null_ptr
  do i = 1, 2
     if (work(i) > 0) then
        call hipCheck(hipSetDevice(gpus(i)))
        call hipCheck(hipMalloc(work_area(i), work(i)))
     end if
  end do
  call hipCheck(hipSetDevice(0))
  call hipfftCheck(hipfftXtSetWorkArea(plan, work_area(1)))

  call hipfftCheck(hipfftXtMalloc(plan, d, HIPFFT_XT_FORMAT_INPLACE))
  call c_f_pointer(d, desc)

  call hipfftCheck(hipfftXtMemcpy(plan, d, c_loc(hx), HIPFFT_COPY_HOST_TO_DEVICE))
  call hipfftCheck(hipfftXtExecDescriptorC2C(plan, desc, desc, HIPFFT_FORWARD))
  call hipfftCheck(hipfftXtExecDescriptor(plan, desc, desc, HIPFFT_BACKWARD))
  call hipfftCheck(hipfftXtMemcpy(plan, c_loc(hx), d, HIPFFT_COPY_DEVICE_TO_HOST))
  call hipfftCheck(hipfftXtFree(desc))
  call hipfftCheck(hipfftDestroy(plan))

  do i = 1, 2
     if (c_associated(work_area(i))) then
        call hipCheck(hipSetDevice(gpus(i)))
        call hipCheck(hipFree(work_area(i)))
     end if
  end do
  call hipCheck(hipSetDevice(0))

  do j = 1, NY
     do i = 1, NX
        error = abs(hx(i, j) - NX * NY * hx_input(i, j)) / (NX * NY * max(1.0, abs(hx_input(i, j))))
        if (.not. (error <= error_max)) then
           write(*,*) "FAILED! i=", i, " j=", j, " error=", error
           call exit(1)
        end if
     end do
  end do

  write(*,*) "PASSED!"

end program hipfftxt_descriptor_variants
