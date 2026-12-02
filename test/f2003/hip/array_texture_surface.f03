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
! HIP arrays, textures and surfaces (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Exercises hipArrayCreate, hipArray3DCreate, hipArrayDestroy,
! hipCreateTextureObject and hipDestroyTextureObject, hipTexObjectCreate and
! hipTexObjectDestroy, hipCreateSurfaceObject and hipDestroySurfaceObject, and
! hipMipmappedArrayCreate and hipMipmappedArrayDestroy.
!
! A 16x16 float array backs both texture objects (runtime and driver forms),
! read back with hipArrayGetDescriptor. An 8x8x4 float array created with
! hipArraySurfaceLoadStore backs the surface object. The resource descriptors
! keep their union as raw 64-bit words, so the array handle goes in the first.
! The bindings pass the resource view by reference, so each texture gets a view
! matching the array format.
!
! Arrays need image support: without it the test stops with 77, which CTest
! reports as skipped. The ROCm runtime has no mipmap support on Linux, so
! hipMipmappedArrayCreate may return hipErrorNotSupported, which is accepted.
!!!!!!!!!!!!!!
!
program array_texture_surface
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_size_t), parameter :: w = 16, h = 16
  type(HIP_ARRAY_DESCRIPTOR) :: desc2d, back2d
  type(HIP_ARRAY3D_DESCRIPTOR) :: desc3d, descmip
  type(hipResourceDesc) :: res
  type(hipTextureDesc) :: tex
  type(hipResourceViewDesc) :: view
  type(HIP_RESOURCE_DESC) :: dres
  type(HIP_TEXTURE_DESC) :: dtex
  type(HIP_RESOURCE_VIEW_DESC) :: dview
  type(c_ptr) :: arr2d = c_null_ptr
  type(c_ptr) :: arr3d = c_null_ptr
  type(c_ptr) :: mipmap = c_null_ptr
  type(c_ptr) :: texobj = c_null_ptr
  type(c_ptr) :: dtexobj = c_null_ptr
  type(c_ptr) :: surfobj = c_null_ptr
  integer(c_int) :: images
  integer(kind(hipSuccess)) :: stat

  write(*,"(a)",advance="no") &
    "-- Running test 'hip array_texture_surface' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  call hipCheck(hipDeviceGetAttribute(images, hipDeviceAttributeImageSupport, 0))
  if (images == 0) then
     write(*,*) "SKIPPED (the device has no image support)"
     stop 77
  end if

  ! 1. A 2D float array, and its descriptor read back.
  desc2d%Width = w
  desc2d%Height = h
  desc2d%Format = HIP_AD_FORMAT_FLOAT
  desc2d%NumChannels = 1
  call hipCheck(hipArrayCreate(arr2d, desc2d))
  if (.not. c_associated(arr2d)) then
     write(*,*) "FAILED! hipArrayCreate returned a null array"
     call exit(1)
  end if
  call hipCheck(hipArrayGetDescriptor(back2d, arr2d))
  if (back2d%Width /= w .or. back2d%Height /= h .or. back2d%Format /= HIP_AD_FORMAT_FLOAT &
      .or. back2d%NumChannels /= 1) then
     write(*,*) "FAILED! hipArrayGetDescriptor returned ", back2d%Width, back2d%Height, &
                back2d%Format, back2d%NumChannels
     call exit(1)
  end if

  ! 2. A 3D float array usable as a surface.
  desc3d%Width = 8
  desc3d%Height = 8
  desc3d%Depth = 4
  desc3d%Format = HIP_AD_FORMAT_FLOAT
  desc3d%NumChannels = 1
  desc3d%Flags = hipArraySurfaceLoadStore
  call hipCheck(hipArray3DCreate(arr3d, desc3d))
  if (.not. c_associated(arr3d)) then
     write(*,*) "FAILED! hipArray3DCreate returned a null array"
     call exit(1)
  end if

  ! 3. Runtime texture object on the 2D array.
  res%resType = hipResourceTypeArray
  res%res = 0_c_int64_t
  res%res(1) = transfer(arr2d, 0_c_int64_t)
  tex%addressMode = hipAddressModeClamp
  tex%filterMode = hipFilterModePoint
  tex%readMode = hipReadModeElementType
  tex%sRGB = 0
  tex%borderColor = 0.0_c_float
  tex%normalizedCoords = 0
  tex%maxAnisotropy = 0
  tex%mipmapFilterMode = hipFilterModePoint
  tex%mipmapLevelBias = 0.0_c_float
  tex%minMipmapLevelClamp = 0.0_c_float
  tex%maxMipmapLevelClamp = 0.0_c_float
  view%format = hipResViewFormatFloat1
  view%width = w
  view%height = h
  view%depth = 0
  view%firstMipmapLevel = 0
  view%lastMipmapLevel = 0
  view%firstLayer = 0
  view%lastLayer = 0
  call hipCheck(hipCreateTextureObject(texobj, res, tex, view))
  if (.not. c_associated(texobj)) then
     write(*,*) "FAILED! hipCreateTextureObject returned a null object"
     call exit(1)
  end if

  ! 4. Driver texture object on the same array.
  dres%resType = HIP_RESOURCE_TYPE_ARRAY
  dres%res = 0_c_int64_t
  dres%res(1) = transfer(arr2d, 0_c_int64_t)
  dres%flags = 0
  dtex%addressMode = HIP_TR_ADDRESS_MODE_CLAMP
  dtex%filterMode = HIP_TR_FILTER_MODE_POINT
  dtex%flags = 0
  dtex%maxAnisotropy = 0
  dtex%mipmapFilterMode = HIP_TR_FILTER_MODE_POINT
  dtex%mipmapLevelBias = 0.0_c_float
  dtex%minMipmapLevelClamp = 0.0_c_float
  dtex%maxMipmapLevelClamp = 0.0_c_float
  dtex%borderColor = 0.0_c_float
  dtex%reserved = 0
  dview%format = HIP_RES_VIEW_FORMAT_FLOAT_1X32
  dview%width = w
  dview%height = h
  dview%depth = 0
  dview%firstMipmapLevel = 0
  dview%lastMipmapLevel = 0
  dview%firstLayer = 0
  dview%lastLayer = 0
  dview%reserved = 0
  call hipCheck(hipTexObjectCreate(dtexobj, dres, dtex, dview))
  if (.not. c_associated(dtexobj)) then
     write(*,*) "FAILED! hipTexObjectCreate returned a null object"
     call exit(1)
  end if

  ! 5. Surface object on the 3D array.
  res%resType = hipResourceTypeArray
  res%res = 0_c_int64_t
  res%res(1) = transfer(arr3d, 0_c_int64_t)
  call hipCheck(hipCreateSurfaceObject(surfobj, res))
  if (.not. c_associated(surfobj)) then
     write(*,*) "FAILED! hipCreateSurfaceObject returned a null object"
     call exit(1)
  end if

  ! 6. A 16x16 float mipmapped array with two levels, where supported.
  descmip%Width = w
  descmip%Height = h
  descmip%Depth = 0
  descmip%Format = HIP_AD_FORMAT_FLOAT
  descmip%NumChannels = 1
  descmip%Flags = hipArrayDefault
  stat = hipMipmappedArrayCreate(mipmap, descmip, 2)
  if (stat == hipSuccess) then
     if (.not. c_associated(mipmap)) then
        write(*,*) "FAILED! hipMipmappedArrayCreate returned a null array"
        call exit(1)
     end if
     call hipCheck(hipMipmappedArrayDestroy(mipmap))
  else if (stat /= hipErrorNotSupported) then
     write(*,*) "FAILED! hipMipmappedArrayCreate returned ", stat
     call exit(1)
  end if

  ! Destroy in the reverse order.
  call hipCheck(hipDestroySurfaceObject(surfobj))
  call hipCheck(hipTexObjectDestroy(dtexobj))
  call hipCheck(hipDestroyTextureObject(texobj))
  call hipCheck(hipArrayDestroy(arr3d))
  call hipCheck(hipArrayDestroy(arr2d))

  write(*,*) "PASSED!"

end program array_texture_surface
