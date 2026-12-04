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

! Calls the rocBLAS handle memory and timing setters:
!   - rocblas_set_device_memory_size gives the handle 4 MiB of device memory,
!     which rocblas_get_device_memory_size must then report (at least 4 MiB),
!     and size 0 hands the memory management back to rocBLAS;
!   - rocblas_set_start_stop_events attaches two HIP events to the handle and
!     then detaches them;
!   - rocblas_set_workspace hands a second handle a 4 MiB user workspace.
! After each setter a ddot of x = 1 and y = (1, ..., n) runs on the handle and
! must return n*(n+1)/2.

program rocblas_workspace_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rocblas

  implicit none

  integer, parameter :: n = 64
  integer(c_size_t), parameter :: nbytes = n*8, wsize = 4*1024*1024

  real(c_double), target :: hx(n), hy(n)
  type(c_ptr) :: dx = c_null_ptr, dy = c_null_ptr, dwork = c_null_ptr
  type(c_ptr) :: handle = c_null_ptr, handle_ws = c_null_ptr
  type(c_ptr) :: start_event = c_null_ptr, stop_event = c_null_ptr
  integer(c_size_t) :: msize
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'rocblas_workspace_test' (Fortran 2003 interfaces) - "

  do i = 1, n
    hx(i) = 1.0_c_double
    hy(i) = real(i, c_double)
  end do
  call hipCheck(hipMalloc(dx, nbytes))
  call hipCheck(hipMalloc(dy, nbytes))
  call hipCheck(hipMemcpy(dx, c_loc(hx(1)), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dy, c_loc(hy(1)), nbytes, hipMemcpyHostToDevice))

  call rocblasCheck(rocblas_create_handle(handle))
  call rocblasCheck(rocblas_set_pointer_mode(handle, rocblas_pointer_mode_host))

  ! Device memory size owned by the handle
  call rocblasCheck(rocblas_set_device_memory_size(handle, wsize))
  msize = 0
  call rocblasCheck(rocblas_get_device_memory_size(handle, msize))
  if (msize < wsize) then
    write(*,*) "FAILED! rocblas_get_device_memory_size returned ", msize, " after setting ", wsize
    call exit(1)
  end if
  call check_ddot(handle, "rocblas_set_device_memory_size")
  call rocblasCheck(rocblas_set_device_memory_size(handle, 0_c_size_t))
  call check_ddot(handle, "rocblas_set_device_memory_size(0)")

  ! Start and stop events
  call hipCheck(hipEventCreate(start_event))
  call hipCheck(hipEventCreate(stop_event))
  call rocblasCheck(rocblas_set_start_stop_events(handle, start_event, stop_event))
  call check_ddot(handle, "rocblas_set_start_stop_events")
  call rocblasCheck(rocblas_set_start_stop_events(handle, c_null_ptr, c_null_ptr))
  call hipCheck(hipEventDestroy(start_event))
  call hipCheck(hipEventDestroy(stop_event))

  call rocblasCheck(rocblas_destroy_handle(handle))

  ! User workspace, on its own handle, freed once the handle is gone
  call hipCheck(hipMalloc(dwork, wsize))
  call rocblasCheck(rocblas_create_handle(handle_ws))
  call rocblasCheck(rocblas_set_pointer_mode(handle_ws, rocblas_pointer_mode_host))
  call rocblasCheck(rocblas_set_workspace(handle_ws, dwork, wsize))
  call check_ddot(handle_ws, "rocblas_set_workspace")
  call rocblasCheck(rocblas_destroy_handle(handle_ws))
  call hipCheck(hipFree(dwork))

  call hipCheck(hipFree(dx))
  call hipCheck(hipFree(dy))

  write(*,*) "PASSED!"

contains

  subroutine check_ddot(h, what)
    type(c_ptr), intent(in) :: h
    character(len=*), intent(in) :: what
    real(c_double), target :: res
    res = 0.0_c_double
    call rocblasCheck(rocblas_ddot(h, int(n, c_int), dx, int(1, c_int), dy, int(1, c_int), c_loc(res)))
    call hipCheck(hipDeviceSynchronize())
    if (abs(res - real(n*(n+1)/2, c_double)) > 1.0e-10_c_double) then
      write(*,*) "FAILED! ddot after ", what, " returned ", res
      call exit(1)
    end if
  end subroutine check_ddot

end program rocblas_workspace_test
