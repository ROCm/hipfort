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
! HIP runtime entry points and device selection (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! hipGetProcAddress looks up hipGetDeviceCount: the pointer it returns is
! called and must count the same devices as hipGetDeviceCount. The _spt form
! (no hipGetDeviceCount_spt exists, so it falls back to the plain symbol),
! hipGetDriverEntryPoint and hipGetDriverEntryPoint_spt must return the same
! pointer; an unknown name must be reported as not found.
! hipChooseDeviceR0600, given the properties of device 0, must choose a valid
! device; hipInitDevice must initialise device 0; hipDeviceGetLuid must either
! succeed or, on Linux where a LUID does not exist, return
! hipErrorNotSupported.
! hipGetProcAddress and hipInitDevice have no CUDA runtime counterpart with the
! same signature, so the test is ROCm only.
!!!!!!!!!!!!!!
!
program hip_entry_point_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types
  use hipfort_auxiliary

  implicit none

  abstract interface
     function get_count_fn(count) bind(c)
       import :: c_int
       implicit none
       integer(c_int) :: get_count_fn
       integer(c_int) :: count
     end function get_count_fn
  end interface

  character(len=18), target :: sname = "hipGetDeviceCount"//c_null_char
  character(len=18), target :: bad = "hipNoSuchFunction"//c_null_char
  character(kind=c_char), target :: luid(8)
  type(c_ptr) :: pfn = c_null_ptr, pfn2 = c_null_ptr
  type(c_funptr) :: fp
  procedure(get_count_fn), pointer :: get_count => null()
  type(hipDeviceProp_t) :: prop
  integer(kind(HIP_GET_PROC_ADDRESS_SUCCESS)) :: pstatus
  integer(kind(hipDriverEntryPointSuccess)), target :: dstatus
  integer(kind(hipSuccess)) :: stat
  integer(c_int) :: count, count2, dev, nodemask

  write(*,"(a)",advance="no") "-- Running test 'hip_entry_point_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipGetDeviceCount(count))

  ! hipGetProcAddress, and a call through the pointer it returns
  pstatus = -1
  call hipCheck(hipGetProcAddress(c_loc(sname), pfn, 700, 0_c_int64_t, pstatus))
  if (.not. c_associated(pfn) .or. pstatus /= HIP_GET_PROC_ADDRESS_SUCCESS) then
     write(*,*) "FAILED! hipGetProcAddress(hipGetDeviceCount): status ", pstatus
     call exit(1)
  end if
  fp = transfer(pfn, fp)
  call c_f_procpointer(fp, get_count)
  count2 = -1
  call hipCheck(get_count(count2))
  if (count2 /= count) then
     write(*,*) "FAILED! hipGetDeviceCount through hipGetProcAddress counted ", count2, " expected ", count
     call exit(1)
  end if

  pfn2 = c_null_ptr
  pstatus = -1
  call hipCheck(hipGetProcAddress_spt(c_loc(sname), pfn2, 700, 0_c_int64_t, pstatus))
  call check_same("hipGetProcAddress_spt", pfn2, pstatus == HIP_GET_PROC_ADDRESS_SUCCESS)

  pfn2 = c_null_ptr
  dstatus = -1
  call hipCheck(hipGetDriverEntryPoint(c_loc(sname), pfn2, 0_c_int64_t, dstatus))
  call check_same("hipGetDriverEntryPoint", pfn2, dstatus == hipDriverEntryPointSuccess)

  pfn2 = c_null_ptr
  dstatus = -1
  call hipCheck(hipGetDriverEntryPoint_spt(c_loc(sname), pfn2, 0_c_int64_t, c_loc(dstatus)))
  call check_same("hipGetDriverEntryPoint_spt", pfn2, dstatus == hipDriverEntryPointSuccess)

  pstatus = -1
  stat = hipGetProcAddress(c_loc(bad), pfn2, 700, 0_c_int64_t, pstatus)
  if (stat /= hipErrorInvalidValue .or. pstatus /= HIP_GET_PROC_ADDRESS_SYMBOL_NOT_FOUND) then
     write(*,*) "FAILED! hipGetProcAddress on an unknown name returned ", stat, " status ", pstatus
     call exit(1)
  end if
  stat = hipGetLastError()

  ! Device selection and initialisation
  call hipCheck(hipGetDeviceProperties(prop, 0))
  dev = -1
  call hipCheck(hipChooseDeviceR0600(dev, prop))
  if (dev < 0 .or. dev >= count) then
     write(*,*) "FAILED! hipChooseDeviceR0600 chose device ", dev, " of ", count
     call exit(1)
  end if
  call hipCheck(hipInitDevice(0, 0, 0))

  nodemask = 0
  stat = hipDeviceGetLuid(c_loc(luid), nodemask, 0)
  if (stat == hipSuccess) then
     if (nodemask == 0) then
        write(*,*) "FAILED! hipDeviceGetLuid returned an empty node mask"
        call exit(1)
     end if
  else if (stat == hipErrorNotSupported) then
     stat = hipGetLastError()
  else
     write(*,*) "FAILED! hipDeviceGetLuid returned ", stat
     call exit(1)
  end if

  write(*,*) "PASSED!"

contains

  subroutine check_same(what, p, ok)
    character(len=*), intent(in) :: what
    type(c_ptr), intent(in) :: p
    logical, intent(in) :: ok
    if (.not. ok .or. .not. c_associated(p, pfn)) then
       write(*,*) "FAILED! ", what, " did not return the hipGetDeviceCount entry point"
       call exit(1)
    end if
  end subroutine check_same

end program hip_entry_point_variants
