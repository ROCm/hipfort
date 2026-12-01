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

! Creation and destruction of a rocSOLVER refactorization info (rfinfo).
!
! rocsolver_create_rfinfo needs a rocBLAS handle. The new rfinfo must not be
! null and must report the default mode, rocsolver_rfinfo_mode_lu. The rfinfo
! is destroyed before the handle. rocSOLVER returns
! rocblas_status_not_implemented when it cannot load rocSPARSE, and the test
! then exits with code 77, which CTest reports as skipped.
program rocsolver_rfinfo_create_destroy
  use iso_c_binding
  use hipfort_check
  use hipfort_rocblas
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  type(c_ptr) :: handle = c_null_ptr
  type(c_ptr) :: rfinfo = c_null_ptr
  integer(kind(rocsolver_rfinfo_mode_lu)) :: mode
  integer(kind(rocblas_status_success)) :: status

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_rfinfo_create_destroy' (Fortran 2003 interfaces) - "

  call rocblasCheck(rocblas_create_handle(handle))

  status = rocsolver_create_rfinfo(rfinfo, handle)
  if (status == rocblas_status_not_implemented) then
     call rocblasCheck(rocblas_destroy_handle(handle))
     write(*,*) "SKIPPED: this rocSOLVER cannot load rocSPARSE, rfinfo not available"
     call exit(77)
  end if
  call rocsolverCheck(status)

  if (.not. c_associated(rfinfo)) then
     write(*,*) "FAILED! rocsolver_create_rfinfo left rfinfo null"
     STOP 1
  end if

  ! The mode is an output scalar passed directly.
  mode = -1
  call rocsolverCheck(rocsolver_get_rfinfo_mode(rfinfo, mode))
  if (mode /= rocsolver_rfinfo_mode_lu) then
     write(*,*) "FAILED! new rfinfo has mode ", mode, " instead of rocsolver_rfinfo_mode_lu"
     STOP 1
  end if

  call rocsolverCheck(rocsolver_destroy_rfinfo(rfinfo))
  call rocblasCheck(rocblas_destroy_handle(handle))

  write(*,*) "PASSED!"

end program rocsolver_rfinfo_create_destroy
