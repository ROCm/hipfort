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
! HIP runtime memset variants (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Linear: a 256-byte device buffer is filled with hipMemsetD8, hipMemsetD8Async,
! hipMemsetD16, hipMemsetD16Async, hipMemsetD32Async, hipMemset_spt and
! hipMemsetAsync_spt, each with a different value, and read back as bytes,
! 16-bit or 32-bit integers.
! 2D: a 4-row buffer of pitch 64 bytes is zeroed, then the first 32 bytes of
! every row are set with hipMemsetD2D8/16/32, their Async forms,
! hipMemset2DAsync, hipMemset2D_spt and hipMemset2DAsync_spt: those 32 bytes
! must hold the value and the rest of each row must stay zero.
! 3D: a hipMalloc3D allocation of 16 x 3 x 2 bytes is zeroed, then set with
! hipMemset3D, hipMemset3DAsync, hipMemset3D_spt and hipMemset3DAsync_spt: the
! first 16 bytes of every row must hold the value and the padding stay zero.
!!!!!!!!!!!!!!
!
program hip_memset_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_size_t), parameter :: nbytes = 256
  integer(c_size_t), parameter :: pitch = 64, width = 32, rows = 4
  integer(c_size_t), parameter :: xbytes = 16, ny = 3, nz = 2

  integer(c_int8_t), target :: hb(256), hb2(64, 4)
  integer(c_int16_t), target :: hs(128), hs2(32, 4)
  integer(c_int32_t), target :: hi(64), hi2(16, 4)
  integer(c_int8_t), allocatable, target :: hb3(:, :, :)
  type(c_ptr) :: d = c_null_ptr, dp = c_null_ptr
  type(c_ptr) :: stream = c_null_ptr
  type(hipPitchedPtr) :: pa
  type(hipExtent) :: ext
  integer(c_size_t) :: bytes3

  write(*,"(a)",advance="no") "-- Running test 'hip_memset_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(d, nbytes))
  call hipCheck(hipMalloc(dp, pitch * rows))

  ! Linear forms.
  call hipCheck(hipMemsetD8(d, achar(7, kind=c_char), nbytes))
  call check_bytes(7, "hipMemsetD8")
  call hipCheck(hipMemsetD8Async(d, achar(9, kind=c_char), nbytes, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(9, "hipMemsetD8Async")
  call hipCheck(hipMemsetD16(d, 1234_c_int16_t, nbytes / 2))
  call check_shorts(1234, "hipMemsetD16")
  call hipCheck(hipMemsetD16Async(d, 4321_c_int16_t, nbytes / 2, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_shorts(4321, "hipMemsetD16Async")
  call hipCheck(hipMemsetD32Async(d, 123456789_c_int32_t, nbytes / 4, stream))
  call hipCheck(hipStreamSynchronize(stream))
  hi = 0
  call hipCheck(hipMemcpy(c_loc(hi), d, nbytes, hipMemcpyDeviceToHost))
  if (any(hi /= 123456789)) then
     write(*,*) "FAILED! hipMemsetD32Async: wrong value ", hi(1)
     call exit(1)
  end if
  call hipCheck(hipMemset_spt(d, 5, nbytes))
  call check_bytes(5, "hipMemset_spt")
  call hipCheck(hipMemsetAsync_spt(d, 6, nbytes, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(6, "hipMemsetAsync_spt")

  ! 2D forms: width counts bytes for D8, 16-bit elements for D16, 32-bit for D32.
  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemsetD2D8(dp, pitch, achar(3, kind=c_char), width, rows))
  call check_2d_bytes(3, "hipMemsetD2D8")
  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemsetD2D8Async(dp, pitch, achar(4, kind=c_char), width, rows, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d_bytes(4, "hipMemsetD2D8Async")

  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemsetD2D16(dp, pitch, 555_c_int16_t, width / 2, rows))
  call check_2d_shorts(555, "hipMemsetD2D16")
  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemsetD2D16Async(dp, pitch, 666_c_int16_t, width / 2, rows, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d_shorts(666, "hipMemsetD2D16Async")

  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemsetD2D32(dp, pitch, 77777_c_int32_t, width / 4, rows))
  call check_2d_ints(77777, "hipMemsetD2D32")
  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemsetD2D32Async(dp, pitch, 88888_c_int32_t, width / 4, rows, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d_ints(88888, "hipMemsetD2D32Async")

  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemset2DAsync(dp, pitch, 11, width, rows, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d_bytes(11, "hipMemset2DAsync")
  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemset2D_spt(dp, pitch, 12, width, rows))
  call check_2d_bytes(12, "hipMemset2D_spt")
  call hipCheck(hipMemset(dp, 0, pitch * rows))
  call hipCheck(hipMemset2DAsync_spt(dp, pitch, 13, width, rows, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d_bytes(13, "hipMemset2DAsync_spt")

  ! 3D forms on a pitched allocation.
  ext = hipExtent(xbytes, ny, nz)
  call hipCheck(hipMalloc3D(pa, ext))
  if (pa%pitch < xbytes) then
     write(*,*) "FAILED! hipMalloc3D returned a pitch below the row size: ", pa%pitch
     call exit(1)
  end if
  bytes3 = pa%pitch * ny * nz
  allocate(hb3(pa%pitch, ny, nz))

  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call hipCheck(hipMemset3D(pa, 21, ext))
  call check_3d(21, "hipMemset3D")
  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call hipCheck(hipMemset3DAsync(pa, 22, ext, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_3d(22, "hipMemset3DAsync")
  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call hipCheck(hipMemset3D_spt(pa, 23, ext))
  call check_3d(23, "hipMemset3D_spt")
  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call hipCheck(hipMemset3DAsync_spt(pa, 24, ext, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_3d(24, "hipMemset3DAsync_spt")

  deallocate(hb3)
  call hipCheck(hipFree(pa%ptr))
  call hipCheck(hipFree(dp))
  call hipCheck(hipFree(d))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  subroutine check_bytes(want, what)
    integer, intent(in) :: want
    character(len=*), intent(in) :: what
    hb = 0
    call hipCheck(hipMemcpy(c_loc(hb), d, nbytes, hipMemcpyDeviceToHost))
    if (any(hb /= want)) then
       write(*,*) "FAILED! ", what, ": byte ", hb(1), " (expected ", want, ")"
       call exit(1)
    end if
  end subroutine check_bytes

  subroutine check_shorts(want, what)
    integer, intent(in) :: want
    character(len=*), intent(in) :: what
    hs = 0
    call hipCheck(hipMemcpy(c_loc(hs), d, nbytes, hipMemcpyDeviceToHost))
    if (any(hs /= want)) then
       write(*,*) "FAILED! ", what, ": value ", hs(1), " (expected ", want, ")"
       call exit(1)
    end if
  end subroutine check_shorts

  ! The first 32 bytes of every row hold want, the other 32 are zero.
  subroutine check_2d_bytes(want, what)
    integer, intent(in) :: want
    character(len=*), intent(in) :: what
    hb2 = -1
    call hipCheck(hipMemcpy(c_loc(hb2), dp, pitch * rows, hipMemcpyDeviceToHost))
    if (any(hb2(1:32, :) /= want) .or. any(hb2(33:64, :) /= 0)) then
       write(*,*) "FAILED! ", what, ": wrong bytes in the 2D region or its padding"
       call exit(1)
    end if
  end subroutine check_2d_bytes

  subroutine check_2d_shorts(want, what)
    integer, intent(in) :: want
    character(len=*), intent(in) :: what
    hs2 = -1
    call hipCheck(hipMemcpy(c_loc(hs2), dp, pitch * rows, hipMemcpyDeviceToHost))
    if (any(hs2(1:16, :) /= want) .or. any(hs2(17:32, :) /= 0)) then
       write(*,*) "FAILED! ", what, ": wrong values in the 2D region or its padding"
       call exit(1)
    end if
  end subroutine check_2d_shorts

  subroutine check_2d_ints(want, what)
    integer, intent(in) :: want
    character(len=*), intent(in) :: what
    hi2 = -1
    call hipCheck(hipMemcpy(c_loc(hi2), dp, pitch * rows, hipMemcpyDeviceToHost))
    if (any(hi2(1:8, :) /= want) .or. any(hi2(9:16, :) /= 0)) then
       write(*,*) "FAILED! ", what, ": wrong values in the 2D region or its padding"
       call exit(1)
    end if
  end subroutine check_2d_ints

  ! The first 16 bytes of every row of every slice hold want, padding is zero.
  subroutine check_3d(want, what)
    integer, intent(in) :: want
    character(len=*), intent(in) :: what
    hb3 = -1
    call hipCheck(hipMemcpy(c_loc(hb3), pa%ptr, bytes3, hipMemcpyDeviceToHost))
    if (any(hb3(1:xbytes, :, :) /= want)) then
       write(*,*) "FAILED! ", what, ": wrong bytes in the 3D region"
       call exit(1)
    end if
    if (pa%pitch > xbytes) then
       if (any(hb3(xbytes + 1:, :, :) /= 0)) then
          write(*,*) "FAILED! ", what, ": the row padding was written"
          call exit(1)
       end if
    end if
  end subroutine check_3d

end program hip_memset_variants
