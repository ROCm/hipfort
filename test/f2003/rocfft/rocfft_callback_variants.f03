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

! The JIT callback and communicator entry points of rocFFT, in their "none"
! forms that Fortran can supply.
!
! A plan description gets no communicator (rocfft_plan_description_set_comm
! with rocfft_comm_none and a null handle) and null JIT load and store
! callbacks (rocfft_plan_description_set_load_callback/_store_callback with a
! null symbol and bitcode, which clears any registration). An execution info
! gets null callback data through rocfft_execution_info_set_load_callback_data
! and rocfft_execution_info_set_store_callback_data (null with a count of 0).
! Every call must succeed, and a forward then inverse 1D Z2Z transform of 1024
! points made with that description and info must return 1024 times the input.
program rocfft_callback_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocfft
  use hipfort_rocfft_enums

  implicit none

  integer(c_size_t), parameter :: N = 1024
  integer(c_size_t), parameter :: Nbytes = N*8*2

  type double2
     double precision :: x
     double precision :: y
  end type double2

  type(double2), allocatable, target, dimension(:) :: hx, hx_input
  type(c_ptr) :: dx = c_null_ptr
  type(c_ptr) :: plan_fwd = c_null_ptr
  type(c_ptr) :: plan_bwd = c_null_ptr
  type(c_ptr) :: desc = c_null_ptr
  type(c_ptr) :: info = c_null_ptr
  integer(c_size_t), target :: lengths(1)
  integer(c_size_t), parameter :: one = 1
  integer :: i
  double precision :: error
  double precision, parameter :: error_max = 1.0d-8

  write(*,"(a)",advance="no") "-- Running test 'rocfft_callback_variants' (Fortran 2003 interfaces) - "

  call rocfftCheck(rocfft_setup())

  lengths(1) = N
  allocate(hx(N), hx_input(N))
  do i = 1, int(N)
     hx(i)%x = dble(mod(i,7)) - 3.0d0
     hx(i)%y = dble(mod(i,5)) - 2.0d0
  end do
  hx_input(:) = hx(:)

  call hipCheck(hipMalloc(dx, Nbytes))
  call hipCheck(hipMemcpy(dx, c_loc(hx(1)), Nbytes, hipMemcpyHostToDevice))

  call rocfftCheck(rocfft_plan_description_create(desc))
  call rocfftCheck(rocfft_plan_description_set_comm(desc, rocfft_comm_none, c_null_ptr))
  call rocfftCheck(rocfft_plan_description_set_load_callback(desc, c_null_ptr, c_null_ptr, &
                                                             0_c_size_t, 0_c_size_t))
  call rocfftCheck(rocfft_plan_description_set_store_callback(desc, c_null_ptr, c_null_ptr, &
                                                              0_c_size_t, 0_c_size_t))

  call rocfftCheck(rocfft_execution_info_create(info))
  call rocfftCheck(rocfft_execution_info_set_load_callback_data(info, c_null_ptr, 0_c_size_t))
  call rocfftCheck(rocfft_execution_info_set_store_callback_data(info, c_null_ptr, 0_c_size_t))

  call rocfftCheck(rocfft_plan_create(plan_fwd, rocfft_placement_inplace, &
                                      rocfft_transform_type_complex_forward, rocfft_precision_double, &
                                      one, c_loc(lengths(1)), one, desc))
  call rocfftCheck(rocfft_execute(plan_fwd, dx, c_null_ptr, info))
  call hipCheck(hipDeviceSynchronize())
  call rocfftCheck(rocfft_plan_destroy(plan_fwd))

  call rocfftCheck(rocfft_plan_create(plan_bwd, rocfft_placement_inplace, &
                                      rocfft_transform_type_complex_inverse, rocfft_precision_double, &
                                      one, c_loc(lengths(1)), one, desc))
  call rocfftCheck(rocfft_execute(plan_bwd, dx, c_null_ptr, info))
  call hipCheck(hipDeviceSynchronize())
  call rocfftCheck(rocfft_plan_destroy(plan_bwd))

  call rocfftCheck(rocfft_execution_info_destroy(info))
  call rocfftCheck(rocfft_plan_description_destroy(desc))

  call hipCheck(hipMemcpy(c_loc(hx(1)), dx, Nbytes, hipMemcpyDeviceToHost))
  call hipCheck(hipFree(dx))

  ! rocFFT is unnormalized: the round trip yields N times the input.
  do i = 1, int(N)
     error = abs(hx(i)%x - N * hx_input(i)%x) + abs(hx(i)%y - N * hx_input(i)%y)
     if (error > error_max * N) then
        write(*,*) "FAILED! i=", i, " error=", error
        call rocfftCheck(rocfft_cleanup())
        STOP 1
     end if
  end do

  deallocate(hx, hx_input)
  call rocfftCheck(rocfft_cleanup())

  write(*,*) "PASSED!"

end program rocfft_callback_variants
