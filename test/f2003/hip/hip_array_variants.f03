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

! HIP array allocation, queries and copies (Fortran 2003 interfaces).
!
! A 16 x 16 float array from hipMallocArray is checked with hipArrayGetInfo
! and hipGetChannelDesc (32-bit float channel, 16 x 16 extent). Each pair of
! copies below writes a different matrix into it and reads it back, and the
! host compares the result exactly:
!   hipMemcpy2DToArray / hipMemcpy2DFromArray, their _spt forms, their Async
!   forms and their Async_spt forms (on a created stream), and the whole-array
!   hipMemcpyToArray / hipMemcpyFromArray / hipMemcpyFromArray_spt.
! hipMemcpy2DArrayToArray copies that array into a second one.
! Two 64-float 1D arrays take hipMemcpyHtoA / hipMemcpyAtoH, their Async forms,
! hipMemcpyAtoD and hipMemcpyDtoA through a device buffer, and hipMemcpyAtoA.
! An 8 x 8 x 4 array from hipMalloc3DArray must report that extent through
! hipArray3DGetDescriptor and hipArrayGetInfo. Every array goes back with
! hipFreeArray.
! A 16 x 16 mipmapped array with two levels (hipMallocMipmappedArray) must give
! a 16 x 16 level 0 through hipGetMipmappedArrayLevel and an 8 x 8 level 1
! through hipMipmappedArrayGetLevel, then hipFreeMipmappedArray. The ROCm
! runtime may not support mipmaps on Linux: hipErrorNotSupported is accepted.
!
! Arrays need image support: without it the test stops with 77, which CTest
! reports as skipped.
program hip_array_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_size_t), parameter :: w = 16, h = 16, n1 = 64
  integer(c_size_t), parameter :: pitch = w * 4, bytes2d = w * h * 4, bytes1d = n1 * 4

  type(hipChannelFormatDesc) :: desc, back
  type(hipExtent) :: ext
  type(HIP_ARRAY3D_DESCRIPTOR) :: d3
  type(c_ptr) :: a2 = c_null_ptr, b2 = c_null_ptr
  type(c_ptr) :: c1 = c_null_ptr, d1 = c_null_ptr
  type(c_ptr) :: a3 = c_null_ptr
  type(c_ptr) :: mm = c_null_ptr, lev0 = c_null_ptr, lev1 = c_null_ptr
  type(c_ptr) :: dbuf = c_null_ptr
  type(c_ptr) :: stream = c_null_ptr
  real(c_float), target :: hm(w, h), rm(w, h)
  real(c_float), target :: v(n1), r1(n1)
  integer(c_int), target :: flags
  integer(c_int) :: images
  integer(kind(hipSuccess)) :: stat
  integer :: i, j

  write(*,"(a)",advance="no") "-- Running test 'hip_array_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  call hipCheck(hipDeviceGetAttribute(images, hipDeviceAttributeImageSupport, 0))
  if (images == 0) then
     write(*,*) "SKIPPED (the device has no image support)"
     stop 77
  end if

  call hipCheck(hipStreamCreate(stream))
  desc = hipCreateChannelDesc(32, 0, 0, 0, hipChannelFormatKindFloat)

  ! 1. A 2D float array and its queries.
  call hipCheck(hipMallocArray(a2, desc, w, h, hipArrayDefault))
  if (.not. c_associated(a2)) then
     write(*,*) "FAILED! hipMallocArray returned a null array"
     call exit(1)
  end if
  flags = -1
  call hipCheck(hipArrayGetInfo(back, ext, flags, a2))
  if (back%x /= 32 .or. back%y /= 0 .or. back%f /= hipChannelFormatKindFloat &
      .or. ext%width /= w .or. ext%height /= h .or. flags /= hipArrayDefault) then
     write(*,*) "FAILED! hipArrayGetInfo returned ", back%x, back%f, ext%width, ext%height, flags
     call exit(1)
  end if
  back = hipChannelFormatDesc(0, 0, 0, 0, -1)
  call hipCheck(hipGetChannelDesc(back, a2))
  if (back%x /= 32 .or. back%y /= 0 .or. back%z /= 0 .or. back%w /= 0 &
      .or. back%f /= hipChannelFormatKindFloat) then
     write(*,*) "FAILED! hipGetChannelDesc returned ", back%x, back%y, back%z, back%w, back%f
     call exit(1)
  end if

  ! 2. 2D copies, synchronous.
  call fill2d(0.0)
  call hipCheck(hipMemcpy2DToArray(a2, 0_c_size_t, 0_c_size_t, c_loc(hm), pitch, pitch, h, &
                                   hipMemcpyHostToDevice))
  rm = -1.0
  call hipCheck(hipMemcpy2DFromArray(c_loc(rm), pitch, a2, 0_c_size_t, 0_c_size_t, pitch, h, &
                                     hipMemcpyDeviceToHost))
  call check2d("hipMemcpy2DToArray/hipMemcpy2DFromArray")

  call fill2d(1000.0)
  call hipCheck(hipMemcpy2DToArray_spt(a2, 0_c_size_t, 0_c_size_t, c_loc(hm), pitch, pitch, h, &
                                       hipMemcpyHostToDevice))
  rm = -1.0
  call hipCheck(hipMemcpy2DFromArray_spt(c_loc(rm), pitch, a2, 0_c_size_t, 0_c_size_t, pitch, h, &
                                         hipMemcpyDeviceToHost))
  call check2d("hipMemcpy2DToArray_spt/hipMemcpy2DFromArray_spt")

  ! 3. 2D copies, asynchronous on a created stream.
  call fill2d(2000.0)
  rm = -1.0
  call hipCheck(hipMemcpy2DToArrayAsync(a2, 0_c_size_t, 0_c_size_t, c_loc(hm), pitch, pitch, h, &
                                        hipMemcpyHostToDevice, stream))
  call hipCheck(hipMemcpy2DFromArrayAsync(c_loc(rm), pitch, a2, 0_c_size_t, 0_c_size_t, pitch, h, &
                                          hipMemcpyDeviceToHost, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check2d("hipMemcpy2DToArrayAsync/hipMemcpy2DFromArrayAsync")

  call fill2d(3000.0)
  rm = -1.0
  call hipCheck(hipMemcpy2DToArrayAsync_spt(a2, 0_c_size_t, 0_c_size_t, c_loc(hm), pitch, pitch, h, &
                                            hipMemcpyHostToDevice, stream))
  call hipCheck(hipMemcpy2DFromArrayAsync_spt(c_loc(rm), pitch, a2, 0_c_size_t, 0_c_size_t, pitch, h, &
                                              hipMemcpyDeviceToHost, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check2d("hipMemcpy2DToArrayAsync_spt/hipMemcpy2DFromArrayAsync_spt")

  ! 4. Whole-array copies.
  call fill2d(4000.0)
  call hipCheck(hipMemcpyToArray(a2, 0_c_size_t, 0_c_size_t, c_loc(hm), bytes2d, hipMemcpyHostToDevice))
  rm = -1.0
  call hipCheck(hipMemcpyFromArray(c_loc(rm), a2, 0_c_size_t, 0_c_size_t, bytes2d, hipMemcpyDeviceToHost))
  call check2d("hipMemcpyToArray/hipMemcpyFromArray")
  rm = -1.0
  call hipCheck(hipMemcpyFromArray_spt(c_loc(rm), a2, 0_c_size_t, 0_c_size_t, bytes2d, &
                                       hipMemcpyDeviceToHost))
  call check2d("hipMemcpyFromArray_spt")

  ! 5. Array to array, 2D.
  call hipCheck(hipMallocArray(b2, desc, w, h, hipArrayDefault))
  call hipCheck(hipMemcpy2DArrayToArray(b2, 0_c_size_t, 0_c_size_t, a2, 0_c_size_t, 0_c_size_t, &
                                        pitch, h, hipMemcpyDeviceToDevice))
  rm = -1.0
  call hipCheck(hipMemcpy2DFromArray(c_loc(rm), pitch, b2, 0_c_size_t, 0_c_size_t, pitch, h, &
                                     hipMemcpyDeviceToHost))
  call check2d("hipMemcpy2DArrayToArray")

  ! 6. 1D arrays: host, device and array-to-array copies.
  call hipCheck(hipMallocArray(c1, desc, n1, 0_c_size_t, hipArrayDefault))
  call hipCheck(hipMallocArray(d1, desc, n1, 0_c_size_t, hipArrayDefault))
  call hipCheck(hipMalloc(dbuf, bytes1d))

  call fill1d(0.0)
  call hipCheck(hipMemcpyHtoA(c1, 0_c_size_t, c_loc(v), bytes1d))
  r1 = -1.0
  call hipCheck(hipMemcpyAtoH(c_loc(r1), c1, 0_c_size_t, bytes1d))
  call check1d("hipMemcpyHtoA/hipMemcpyAtoH")

  call fill1d(100.0)
  r1 = -1.0
  call hipCheck(hipMemcpyHtoAAsync(c1, 0_c_size_t, c_loc(v), bytes1d, stream))
  call hipCheck(hipMemcpyAtoHAsync(c_loc(r1), c1, 0_c_size_t, bytes1d, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check1d("hipMemcpyHtoAAsync/hipMemcpyAtoHAsync")

  ! c1 holds v: array to device, then device to the other array.
  call hipCheck(hipMemcpyAtoD(dbuf, c1, 0_c_size_t, bytes1d))
  r1 = -1.0
  call hipCheck(hipMemcpy(c_loc(r1), dbuf, bytes1d, hipMemcpyDeviceToHost))
  call check1d("hipMemcpyAtoD")
  call hipCheck(hipMemcpyDtoA(d1, 0_c_size_t, dbuf, bytes1d))
  r1 = -1.0
  call hipCheck(hipMemcpyAtoH(c_loc(r1), d1, 0_c_size_t, bytes1d))
  call check1d("hipMemcpyDtoA")

  call fill1d(200.0)
  call hipCheck(hipMemcpyHtoA(c1, 0_c_size_t, c_loc(v), bytes1d))
  call hipCheck(hipMemcpyAtoA(d1, 0_c_size_t, c1, 0_c_size_t, bytes1d))
  r1 = -1.0
  call hipCheck(hipMemcpyAtoH(c_loc(r1), d1, 0_c_size_t, bytes1d))
  call check1d("hipMemcpyAtoA")

  ! 7. A 3D array and its descriptor.
  ext = hipExtent(8_c_size_t, 8_c_size_t, 4_c_size_t)
  call hipCheck(hipMalloc3DArray(a3, desc, ext, hipArrayDefault))
  if (.not. c_associated(a3)) then
     write(*,*) "FAILED! hipMalloc3DArray returned a null array"
     call exit(1)
  end if
  call hipCheck(hipArray3DGetDescriptor(d3, a3))
  if (d3%Width /= 8 .or. d3%Height /= 8 .or. d3%Depth /= 4 .or. d3%Format /= HIP_AD_FORMAT_FLOAT &
      .or. d3%NumChannels /= 1) then
     write(*,*) "FAILED! hipArray3DGetDescriptor returned ", d3%Width, d3%Height, d3%Depth, &
                d3%Format, d3%NumChannels
     call exit(1)
  end if
  ext = hipExtent(0_c_size_t, 0_c_size_t, 0_c_size_t)
  call hipCheck(hipArrayGetInfo(back, ext, flags, a3))
  if (ext%width /= 8 .or. ext%height /= 8 .or. ext%depth /= 4) then
     write(*,*) "FAILED! hipArrayGetInfo on the 3D array returned ", ext%width, ext%height, ext%depth
     call exit(1)
  end if

  ! 8. A mipmapped array with two levels, where supported.
  stat = hipMallocMipmappedArray(mm, desc, hipExtent(w, h, 0_c_size_t), 2, hipArrayDefault)
  if (stat == hipSuccess) then
     call hipCheck(hipGetMipmappedArrayLevel(lev0, mm, 0))
     call hipCheck(hipMipmappedArrayGetLevel(lev1, mm, 1))
     if (.not. c_associated(lev0) .or. .not. c_associated(lev1)) then
        write(*,*) "FAILED! a mipmap level is a null array"
        call exit(1)
     end if
     call hipCheck(hipArrayGetInfo(back, ext, flags, lev0))
     if (ext%width /= w .or. ext%height /= h) then
        write(*,*) "FAILED! hipGetMipmappedArrayLevel(0) is ", ext%width, " x ", ext%height
        call exit(1)
     end if
     call hipCheck(hipArrayGetInfo(back, ext, flags, lev1))
     if (ext%width /= w / 2 .or. ext%height /= h / 2) then
        write(*,*) "FAILED! hipMipmappedArrayGetLevel(1) is ", ext%width, " x ", ext%height
        call exit(1)
     end if
     call hipCheck(hipFreeMipmappedArray(mm))
  else if (stat /= hipErrorNotSupported) then
     write(*,*) "FAILED! hipMallocMipmappedArray returned ", stat
     call exit(1)
  end if

  call hipCheck(hipFreeArray(a3))
  call hipCheck(hipFree(dbuf))
  call hipCheck(hipFreeArray(d1))
  call hipCheck(hipFreeArray(c1))
  call hipCheck(hipFreeArray(b2))
  call hipCheck(hipFreeArray(a2))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  subroutine fill2d(base)
    real, intent(in) :: base
    do j = 1, int(h)
       do i = 1, int(w)
          hm(i, j) = base + real(i + 100 * j)
       end do
    end do
  end subroutine

  subroutine check2d(label)
    character(len=*), intent(in) :: label
    if (any(rm /= hm)) then
       write(*,*) "FAILED! ", label, ": the matrix read back differs"
       call exit(1)
    end if
  end subroutine

  subroutine fill1d(base)
    real, intent(in) :: base
    do i = 1, int(n1)
       v(i) = base + real(i)
    end do
  end subroutine

  subroutine check1d(label)
    character(len=*), intent(in) :: label
    if (any(r1 /= v)) then
       write(*,*) "FAILED! ", label, ": the vector read back differs"
       call exit(1)
    end if
  end subroutine

end program hip_array_variants
