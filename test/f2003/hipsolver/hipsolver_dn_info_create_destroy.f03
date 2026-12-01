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

! Creation and destruction of the hipSOLVER Jacobi parameter objects through
! their hipsolverDn* names.
!
! hipsolverDnCreateGesvdjInfo and hipsolverDnCreateSyevjInfo must return
! success and a non-null object. Each object is then used once by setting its
! maximum number of sweeps, and the two are destroyed in reverse order.
program hipsolver_dn_info_create_destroy
  use iso_c_binding
  use hipfort_check
  use hipfort_hipsolver
  use hipfort_hipsolver_enums

  implicit none

  type(c_ptr) :: gesvdj_info = c_null_ptr
  type(c_ptr) :: syevj_info = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hipsolver_dn_info_create_destroy' (Fortran 2003 interfaces) - "

  call hipsolverCheck(hipsolverDnCreateGesvdjInfo(gesvdj_info))
  if (.not. c_associated(gesvdj_info)) then
     write(*,*) "FAILED! hipsolverDnCreateGesvdjInfo left the info null"
     STOP 1
  end if

  call hipsolverCheck(hipsolverDnCreateSyevjInfo(syevj_info))
  if (.not. c_associated(syevj_info)) then
     write(*,*) "FAILED! hipsolverDnCreateSyevjInfo left the info null"
     STOP 1
  end if

  call hipsolverCheck(hipsolverDnXgesvdjSetMaxSweeps(gesvdj_info, 50))
  call hipsolverCheck(hipsolverDnXsyevjSetMaxSweeps(syevj_info, 50))

  call hipsolverCheck(hipsolverDnDestroySyevjInfo(syevj_info))
  call hipsolverCheck(hipsolverDnDestroyGesvdjInfo(gesvdj_info))

  write(*,*) "PASSED!"

end program hipsolver_dn_info_create_destroy
