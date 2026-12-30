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
! HIP runtime batched prefetch and discard of managed memory
! (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Needs hipDeviceAttributeConcurrentManagedAccess (HMM), else exits 77
! (skipped). Two managed buffers hold known values. hipMemPrefetchBatchAsync
! moves both to device 0 in one call: their contents must be intact.
! hipMemDiscardBatchAsync, hipMemDiscardAndPrefetchBatchAsync and their
! hipDrv forms then discard both (the contents become undefined); after each,
! the buffers are written again and read back, so they must still be usable.
!
! Also exits 77 on gfx950, where hipMemPrefetchBatchAsync sometimes corrupts
! the first buffer (https://github.com/ROCm/hipfort/issues/685).
!!!!!!!!!!!!!!
!
program hip_prefetch_batch_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer, parameter :: n = 1024
  integer(c_size_t), parameter :: nbytes = 8 * n

  real(c_double), target :: ha(n), hb(n), hout(n)
  type(c_ptr) :: ptrs(2), stream = c_null_ptr
  integer(c_size_t), target :: sizes(2), locidx(1)
  type(hipMemLocation) :: locs(1)
  type(hipDeviceProp_t) :: prop
  character(len=6) :: arch
  integer(c_int) :: hmm
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_prefetch_batch_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipDeviceGetAttribute(hmm, hipDeviceAttributeConcurrentManagedAccess, 0))
  if (hmm == 0) then
     write(*,*) "SKIPPED (no concurrent managed access)"
     stop 77
  end if
  call hipCheck(hipGetDeviceProperties(prop, 0))
  do i = 1, len(arch)
     arch(i:i) = prop%gcnArchName(i)
  end do
  if (arch == "gfx950") then
     write(*,*) "SKIPPED (gfx950, see hipfort issue 685)"
     stop 77
  end if

  do i = 1, n
     ha(i) = real(i, c_double)
     hb(i) = real(3 * i, c_double)
  end do
  ptrs = c_null_ptr
  call hipCheck(hipMallocManaged(ptrs(1), nbytes, hipMemAttachGlobal))
  call hipCheck(hipMallocManaged(ptrs(2), nbytes, hipMemAttachGlobal))
  call hipCheck(hipStreamCreate(stream))
  call fill()

  sizes = nbytes
  locs(1)%type = hipMemLocationTypeDevice
  locs(1)%id = 0
  locidx = 0

  call hipCheck(hipMemPrefetchBatchAsync(ptrs, c_loc(sizes), 2_c_size_t, locs, c_loc(locidx), 1_c_size_t, 0_c_int64_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipMemPrefetchBatchAsync")

  call hipCheck(hipMemDiscardBatchAsync(ptrs, c_loc(sizes), 2_c_size_t, 0_c_int64_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call fill()
  call check("hipMemDiscardBatchAsync")

  call hipCheck(hipMemDiscardAndPrefetchBatchAsync(ptrs, c_loc(sizes), 2_c_size_t, locs, c_loc(locidx), 1_c_size_t, &
                                                   0_c_int64_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call fill()
  call check("hipMemDiscardAndPrefetchBatchAsync")

  call hipCheck(hipDrvMemDiscardBatchAsync(ptrs, c_loc(sizes), 2_c_size_t, 0_c_int64_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call fill()
  call check("hipDrvMemDiscardBatchAsync")

  call hipCheck(hipDrvMemDiscardAndPrefetchBatchAsync(ptrs, c_loc(sizes), 2_c_size_t, locs, c_loc(locidx), 1_c_size_t, &
                                                      0_c_int64_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call fill()
  call check("hipDrvMemDiscardAndPrefetchBatchAsync")

  call hipCheck(hipStreamDestroy(stream))
  call hipCheck(hipFree(ptrs(1)))
  call hipCheck(hipFree(ptrs(2)))

  write(*,*) "PASSED!"

contains

  subroutine fill()
    call hipCheck(hipMemcpy(ptrs(1), c_loc(ha), nbytes, hipMemcpyHostToDevice))
    call hipCheck(hipMemcpy(ptrs(2), c_loc(hb), nbytes, hipMemcpyHostToDevice))
  end subroutine fill

  subroutine check(what)
    character(len=*), intent(in) :: what
    hout = 0
    call hipCheck(hipMemcpy(c_loc(hout), ptrs(1), nbytes, hipMemcpyDeviceToHost))
    if (any(hout /= ha)) then
       write(*,*) "FAILED! ", what, ": first buffer changed"
       call exit(1)
    end if
    hout = 0
    call hipCheck(hipMemcpy(c_loc(hout), ptrs(2), nbytes, hipMemcpyDeviceToHost))
    if (any(hout /= hb)) then
       write(*,*) "FAILED! ", what, ": second buffer changed"
       call exit(1)
    end if
  end subroutine check

end program hip_prefetch_batch_variants
