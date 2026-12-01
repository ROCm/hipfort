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

! rocSOLVER multi-level logging session.
!
! Opens a session with rocsolver_log_begin, turns on profile logging and a
! trace depth of 2, prints and flushes the (empty) profile, restores the
! defaults and closes the session with rocsolver_log_end. The log routines
! other than log_begin need an open session, so they all sit between the
! begin and end calls. rocsolver_log_set_max_levels must also reject 0.
! No rocSOLVER routine runs while logging is on, so nothing is printed.
program rocsolver_log_toggles
  use iso_c_binding
  use hipfort_check
  use hipfort_rocblas_enums
  use hipfort_rocsolver
  use hipfort_rocsolver_enums

  implicit none

  integer(kind(rocblas_status_success)) :: status

  write(*,"(a)",advance="no") "-- Running test 'rocsolver_log_toggles' (Fortran 2003 interfaces) - "

  call rocsolverCheck(rocsolver_log_begin())

  call rocsolverCheck(rocsolver_log_set_layer_mode(rocblas_layer_mode_log_profile))
  call rocsolverCheck(rocsolver_log_set_max_levels(2))

  ! The trace depth must be at least 1.
  status = rocsolver_log_set_max_levels(0)
  if (status /= rocblas_status_invalid_value) then
     write(*,*) "FAILED! rocsolver_log_set_max_levels(0) returned ", status, &
                " instead of rocblas_status_invalid_value"
     STOP 1
  end if

  call rocsolverCheck(rocsolver_log_write_profile())
  call rocsolverCheck(rocsolver_log_flush_profile())

  ! Back to no logging and a depth of 1 before closing the session.
  call rocsolverCheck(rocsolver_log_restore_defaults())
  call rocsolverCheck(rocsolver_log_end())

  write(*,*) "PASSED!"

end program rocsolver_log_toggles
