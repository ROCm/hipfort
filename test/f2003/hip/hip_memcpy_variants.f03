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
! HIP runtime copy variants (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Linear copies: 64 integers go host -> device -> device -> host with
! hipMemcpyHtoD, hipMemcpyDtoD and hipMemcpyDtoH, then with their Async forms on
! a stream, then with hipMemcpy_spt and hipMemcpyAsync_spt; each round trip must
! return the data unchanged.
! 2D copies: an 8 x 4 integer matrix (rows of 32 bytes) goes to a device buffer
! of pitch 64 bytes and back with hipMemcpy2D_spt and hipMemcpy2DAsync_spt, then
! host -> device with hipMemcpyParam2D, device -> device with
! hipDrvMemcpy2DUnaligned and device -> host with hipMemcpyParam2DAsync.
! 3D copies: a 4 x 3 x 2 integer box goes to a hipMalloc3D allocation with
! hipMemcpy3D, then from allocation to allocation with hipMemcpy3DAsync,
! hipMemcpy3D_spt, hipMemcpy3DPeer and hipMemcpy3DPeerAsync (device 0 to device
! 0), hipDrvMemcpy3D and hipDrvMemcpy3DAsync, and back to the host with
! hipMemcpy3DAsync_spt. Every destination is zeroed before it is written, so the
! box only comes back intact if every copy did its job.
!!!!!!!!!!!!!!
!
program hip_memcpy_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer, parameter :: n = 64
  integer(c_size_t), parameter :: nbytes = n * 4
  ! 2D: W integers per row, NH rows, host pitch 32 bytes, device pitch 64 bytes.
  integer, parameter :: W = 8, NH = 4
  integer(c_size_t), parameter :: wbytes = W * 4, hpitch = W * 4, dpitch = 64
  ! 3D: X integers per row, Y rows per slice, Z slices.
  integer, parameter :: X = 4, Y = 3, Z = 2
  integer(c_size_t), parameter :: xbytes = X * 4

  integer(c_int), target :: h(n), r(n)
  integer(c_int), target :: h2(W, NH), r2(W, NH)
  integer(c_int), target :: h3(X, Y, Z), r3(X, Y, Z)
  type(c_ptr) :: d1 = c_null_ptr, d2 = c_null_ptr
  type(c_ptr) :: dp = c_null_ptr, dq = c_null_ptr
  type(c_ptr) :: stream = c_null_ptr
  type(hipPitchedPtr) :: pa, pb, pc, hp, rp
  type(hipExtent) :: ext
  type(hipMemcpy3DParms) :: p3
  type(hipMemcpy3DPeerParms) :: pp
  type(hip_Memcpy2D) :: m2
  type(HIP_MEMCPY3D) :: m3
  integer(c_size_t) :: bytes3
  integer :: i, j, k

  write(*,"(a)",advance="no") "-- Running test 'hip_memcpy_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(d1, nbytes))
  call hipCheck(hipMalloc(d2, nbytes))

  ! Linear, synchronous driver-style copies.
  do i = 1, n
     h(i) = i
  end do
  r = 0
  call hipCheck(hipMemcpyHtoD(d1, c_loc(h), nbytes))
  call hipCheck(hipMemcpyDtoD(d2, d1, nbytes))
  call hipCheck(hipMemcpyDtoH(c_loc(r), d2, nbytes))
  call check_linear("hipMemcpyHtoD/DtoD/DtoH")

  ! Linear, asynchronous driver-style copies.
  h = 2 * h
  r = 0
  call hipCheck(hipMemcpyHtoDAsync(d1, c_loc(h), nbytes, stream))
  call hipCheck(hipMemcpyDtoDAsync(d2, d1, nbytes, stream))
  call hipCheck(hipMemcpyDtoHAsync(c_loc(r), d2, nbytes, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_linear("hipMemcpyHtoDAsync/DtoDAsync/DtoHAsync")

  ! Linear, per-thread default stream forms.
  h = h + 1
  r = 0
  call hipCheck(hipMemcpy_spt(d1, c_loc(h), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpyAsync_spt(c_loc(r), d1, nbytes, hipMemcpyDeviceToHost, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_linear("hipMemcpy_spt/hipMemcpyAsync_spt")

  ! 2D copies.
  call hipCheck(hipMalloc(dp, dpitch * NH))
  call hipCheck(hipMalloc(dq, dpitch * NH))
  do j = 1, NH
     do i = 1, W
        h2(i, j) = 100 * j + i
     end do
  end do
  r2 = 0
  call hipCheck(hipMemcpy2D_spt(dp, dpitch, c_loc(h2), hpitch, wbytes, int(NH, c_size_t), &
                                hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy2DAsync_spt(c_loc(r2), hpitch, dp, dpitch, wbytes, int(NH, c_size_t), &
                                     hipMemcpyDeviceToHost, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d("hipMemcpy2D_spt/hipMemcpy2DAsync_spt")

  h2 = -h2
  r2 = 0
  call hipCheck(hipMemset(dp, 0, dpitch * NH))
  call hipCheck(hipMemset(dq, 0, dpitch * NH))
  ! Host -> dq.
  call clear_m2()
  m2%srcMemoryType = hipMemoryTypeHost
  m2%srcHost = c_loc(h2)
  m2%srcPitch = hpitch
  m2%dstMemoryType = hipMemoryTypeDevice
  m2%dstDevice = dq
  m2%dstPitch = dpitch
  call hipCheck(hipMemcpyParam2D(m2))
  ! dq -> dp.
  call clear_m2()
  m2%srcMemoryType = hipMemoryTypeDevice
  m2%srcDevice = dq
  m2%srcPitch = dpitch
  m2%dstMemoryType = hipMemoryTypeDevice
  m2%dstDevice = dp
  m2%dstPitch = dpitch
  call hipCheck(hipDrvMemcpy2DUnaligned(m2))
  ! dp -> host.
  call clear_m2()
  m2%srcMemoryType = hipMemoryTypeDevice
  m2%srcDevice = dp
  m2%srcPitch = dpitch
  m2%dstMemoryType = hipMemoryTypeHost
  m2%dstHost = c_loc(r2)
  m2%dstPitch = hpitch
  call hipCheck(hipMemcpyParam2DAsync(m2, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_2d("hipMemcpyParam2D/hipDrvMemcpy2DUnaligned/hipMemcpyParam2DAsync")

  ! 3D copies.
  do k = 1, Z
     do j = 1, Y
        do i = 1, X
           h3(i, j, k) = 1000 * k + 100 * j + i
        end do
     end do
  end do
  r3 = 0
  ext = hipExtent(xbytes, int(Y, c_size_t), int(Z, c_size_t))
  call hipCheck(hipMalloc3D(pa, ext))
  call hipCheck(hipMalloc3D(pb, ext))
  call hipCheck(hipMalloc3D(pc, ext))
  if (pa%pitch < xbytes .or. pb%pitch < xbytes .or. pc%pitch < xbytes) then
     write(*,*) "FAILED! hipMalloc3D returned a pitch below the row size: ", pa%pitch
     call exit(1)
  end if
  bytes3 = pa%pitch * Y * Z
  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call hipCheck(hipMemset(pb%ptr, 0, bytes3))
  call hipCheck(hipMemset(pc%ptr, 0, bytes3))
  hp = hipPitchedPtr(c_loc(h3), xbytes, xbytes, int(Y, c_size_t))
  rp = hipPitchedPtr(c_loc(r3), xbytes, xbytes, int(Y, c_size_t))

  ! host -> pa
  call set_p3(hp, pa, hipMemcpyHostToDevice)
  call hipCheck(hipMemcpy3D(p3))
  ! pa -> pb
  call set_p3(pa, pb, hipMemcpyDeviceToDevice)
  call hipCheck(hipMemcpy3DAsync(p3, stream))
  call hipCheck(hipStreamSynchronize(stream))
  ! pb -> pc
  call set_p3(pb, pc, hipMemcpyDeviceToDevice)
  call hipCheck(hipMemcpy3D_spt(p3))
  ! pc -> pa, device 0 to device 0
  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call set_pp(pc, pa)
  call hipCheck(hipMemcpy3DPeer(pp))
  ! pa -> pb
  call hipCheck(hipMemset(pb%ptr, 0, bytes3))
  call set_pp(pa, pb)
  call hipCheck(hipMemcpy3DPeerAsync(pp, stream))
  call hipCheck(hipStreamSynchronize(stream))
  ! pb -> pc with the driver descriptor
  call hipCheck(hipMemset(pc%ptr, 0, bytes3))
  call set_m3(pb, pc)
  call hipCheck(hipDrvMemcpy3D(m3))
  ! pc -> pa
  call hipCheck(hipMemset(pa%ptr, 0, bytes3))
  call set_m3(pc, pa)
  call hipCheck(hipDrvMemcpy3DAsync(m3, stream))
  call hipCheck(hipStreamSynchronize(stream))
  ! pa -> host
  call set_p3(pa, rp, hipMemcpyDeviceToHost)
  call hipCheck(hipMemcpy3DAsync_spt(p3, stream))
  call hipCheck(hipStreamSynchronize(stream))
  do k = 1, Z
     do j = 1, Y
        do i = 1, X
           if (r3(i, j, k) /= h3(i, j, k)) then
              write(*,*) "FAILED! 3D copy chain: r3(", i, ",", j, ",", k, ") = ", r3(i, j, k), &
                         " (expected ", h3(i, j, k), ")"
              call exit(1)
           end if
        end do
     end do
  end do

  call hipCheck(hipFree(pa%ptr))
  call hipCheck(hipFree(pb%ptr))
  call hipCheck(hipFree(pc%ptr))
  call hipCheck(hipFree(dp))
  call hipCheck(hipFree(dq))
  call hipCheck(hipFree(d1))
  call hipCheck(hipFree(d2))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  subroutine check_linear(what)
    character(len=*), intent(in) :: what
    if (any(r /= h)) then
       write(*,*) "FAILED! ", what, ": data changed in the round trip"
       call exit(1)
    end if
  end subroutine check_linear

  subroutine check_2d(what)
    character(len=*), intent(in) :: what
    if (any(r2 /= h2)) then
       write(*,*) "FAILED! ", what, ": data changed in the round trip"
       call exit(1)
    end if
  end subroutine check_2d

  ! A W x NH copy with every other field zero or null.
  subroutine clear_m2()
    m2%srcXInBytes = 0
    m2%srcY = 0
    m2%srcMemoryType = 0
    m2%srcHost = c_null_ptr
    m2%srcDevice = c_null_ptr
    m2%srcArray = c_null_ptr
    m2%srcPitch = 0
    m2%dstXInBytes = 0
    m2%dstY = 0
    m2%dstMemoryType = 0
    m2%dstHost = c_null_ptr
    m2%dstDevice = c_null_ptr
    m2%dstArray = c_null_ptr
    m2%dstPitch = 0
    m2%WidthInBytes = wbytes
    m2%Height = NH
  end subroutine clear_m2

  subroutine set_p3(src, dst, cpkind)
    type(hipPitchedPtr), intent(in) :: src, dst
    integer(kind(hipMemcpyHostToDevice)), intent(in) :: cpkind
    p3%srcArray = c_null_ptr
    p3%srcPos = hipPos(0, 0, 0)
    p3%srcPtr = src
    p3%dstArray = c_null_ptr
    p3%dstPos = hipPos(0, 0, 0)
    p3%dstPtr = dst
    p3%extent = ext
    p3%kind = cpkind
  end subroutine set_p3

  subroutine set_pp(src, dst)
    type(hipPitchedPtr), intent(in) :: src, dst
    pp%srcArray = c_null_ptr
    pp%srcPos = hipPos(0, 0, 0)
    pp%srcPtr = src
    pp%srcDevice = 0
    pp%dstArray = c_null_ptr
    pp%dstPos = hipPos(0, 0, 0)
    pp%dstPtr = dst
    pp%dstDevice = 0
    pp%extent = ext
  end subroutine set_pp

  ! Device to device, both sides pitched allocations of Y rows per slice.
  subroutine set_m3(src, dst)
    type(hipPitchedPtr), intent(in) :: src, dst
    m3%srcXInBytes = 0
    m3%srcY = 0
    m3%srcZ = 0
    m3%srcLOD = 0
    m3%srcMemoryType = hipMemoryTypeDevice
    m3%srcHost = c_null_ptr
    m3%srcDevice = src%ptr
    m3%srcArray = c_null_ptr
    m3%srcPitch = src%pitch
    m3%srcHeight = Y
    m3%dstXInBytes = 0
    m3%dstY = 0
    m3%dstZ = 0
    m3%dstLOD = 0
    m3%dstMemoryType = hipMemoryTypeDevice
    m3%dstHost = c_null_ptr
    m3%dstDevice = dst%ptr
    m3%dstArray = c_null_ptr
    m3%dstPitch = dst%pitch
    m3%dstHeight = Y
    m3%WidthInBytes = xbytes
    m3%Height = Y
    m3%Depth = Z
  end subroutine set_m3

end program hip_memcpy_variants
