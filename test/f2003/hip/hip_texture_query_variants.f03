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

! HIP texture object queries (Fortran 2003 interfaces).
!
! hipDeviceGetTexture1DLinearMaxWidth for a 32-bit float channel must return
! hipDeviceProp_t%maxTexture1DLinear / 4.
! A texture object made by hipCreateTextureObject on a 16 x 16 float array
! (clamp addressing, point filtering, a Float1 16 x 16 view) is read back with
! the runtime getters hipGetTextureObjectResourceDesc,
! hipGetTextureObjectTextureDesc and hipGetTextureObjectResourceViewDesc and
! with the driver getters hipTexObjectGetResourceDesc,
! hipTexObjectGetTextureDesc and hipTexObjectGetResourceViewDesc: each must
! give back the array handle, the address and filter modes and the view format
! and extent it was created with.
!
! Textures need image support: without it the test stops with 77, which CTest
! reports as skipped.
program hip_texture_query_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_size_t), parameter :: w = 16, h = 16

  type(hipChannelFormatDesc) :: desc
  type(hipDeviceProp_t) :: props
  type(hipResourceDesc) :: res, res_back
  type(hipTextureDesc) :: tex, tex_back
  type(hipResourceViewDesc) :: view, view_back
  type(HIP_RESOURCE_DESC) :: dres_back
  type(HIP_TEXTURE_DESC) :: dtex_back
  type(HIP_RESOURCE_VIEW_DESC) :: dview_back
  type(c_ptr) :: arr = c_null_ptr
  type(c_ptr) :: texobj = c_null_ptr
  integer(c_size_t), target :: max_width
  integer(c_int) :: images
  integer(c_int) :: device = 0

  write(*,"(a)",advance="no") "-- Running test 'hip_texture_query_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(device))

  call hipCheck(hipDeviceGetAttribute(images, hipDeviceAttributeImageSupport, device))
  if (images == 0) then
     write(*,*) "SKIPPED (the device has no image support)"
     stop 77
  end if

  desc = hipCreateChannelDesc(32, 0, 0, 0, hipChannelFormatKindFloat)

  ! 1. Largest 1D texture on linear memory, in float elements.
  call hipCheck(hipGetDeviceProperties(props, device))
  max_width = 0
  call hipCheck(hipDeviceGetTexture1DLinearMaxWidth(max_width, desc, device))
  if (max_width /= int(props%maxTexture1DLinear, c_size_t) / 4) then
     write(*,*) "FAILED! hipDeviceGetTexture1DLinearMaxWidth returned ", max_width, &
                " expected ", props%maxTexture1DLinear / 4
     call exit(1)
  end if

  ! 2. A texture object on a 2D float array.
  call hipCheck(hipMallocArray(arr, desc, w, h, hipArrayDefault))
  res%resType = hipResourceTypeArray
  res%res = 0_c_int64_t
  res%res(1) = transfer(arr, 0_c_int64_t)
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

  ! 3. Runtime getters.
  res_back%resType = -1
  res_back%res = 0_c_int64_t
  call hipCheck(hipGetTextureObjectResourceDesc(res_back, texobj))
  if (res_back%resType /= hipResourceTypeArray .or. res_back%res(1) /= res%res(1)) then
     write(*,*) "FAILED! hipGetTextureObjectResourceDesc returned type ", res_back%resType
     call exit(1)
  end if

  tex_back%addressMode = -1
  tex_back%filterMode = -1
  tex_back%normalizedCoords = -1
  call hipCheck(hipGetTextureObjectTextureDesc(tex_back, texobj))
  if (any(tex_back%addressMode /= hipAddressModeClamp) .or. tex_back%filterMode /= hipFilterModePoint &
      .or. tex_back%normalizedCoords /= 0) then
     write(*,*) "FAILED! hipGetTextureObjectTextureDesc returned ", tex_back%addressMode, &
                tex_back%filterMode, tex_back%normalizedCoords
     call exit(1)
  end if

  view_back%format = -1
  view_back%width = 0
  view_back%height = 0
  call hipCheck(hipGetTextureObjectResourceViewDesc(view_back, texobj))
  if (view_back%format /= hipResViewFormatFloat1 .or. view_back%width /= w .or. view_back%height /= h) then
     write(*,*) "FAILED! hipGetTextureObjectResourceViewDesc returned ", view_back%format, &
                view_back%width, view_back%height
     call exit(1)
  end if

  ! 4. Driver getters on the same object.
  dres_back%resType = -1
  dres_back%res = 0_c_int64_t
  call hipCheck(hipTexObjectGetResourceDesc(dres_back, texobj))
  if (dres_back%resType /= HIP_RESOURCE_TYPE_ARRAY .or. dres_back%res(1) /= res%res(1)) then
     write(*,*) "FAILED! hipTexObjectGetResourceDesc returned type ", dres_back%resType
     call exit(1)
  end if

  dtex_back%addressMode = -1
  dtex_back%filterMode = -1
  call hipCheck(hipTexObjectGetTextureDesc(dtex_back, texobj))
  if (any(dtex_back%addressMode /= HIP_TR_ADDRESS_MODE_CLAMP) &
      .or. dtex_back%filterMode /= HIP_TR_FILTER_MODE_POINT) then
     write(*,*) "FAILED! hipTexObjectGetTextureDesc returned ", dtex_back%addressMode, dtex_back%filterMode
     call exit(1)
  end if

  dview_back%format = -1
  dview_back%width = 0
  dview_back%height = 0
  call hipCheck(hipTexObjectGetResourceViewDesc(dview_back, texobj))
  if (dview_back%format /= HIP_RES_VIEW_FORMAT_FLOAT_1X32 .or. dview_back%width /= w &
      .or. dview_back%height /= h) then
     write(*,*) "FAILED! hipTexObjectGetResourceViewDesc returned ", dview_back%format, &
                dview_back%width, dview_back%height
     call exit(1)
  end if

  call hipCheck(hipDestroyTextureObject(texobj))
  call hipCheck(hipFreeArray(arr))

  write(*,*) "PASSED!"

end program hip_texture_query_variants
