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
! HIP contexts, execution contexts and extended streams (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Exercises hipCtxCreate and hipCtxDestroy, hipExtStreamCreateWithCUMask,
! hipGetStreamDeviceId, hipGreenCtxCreate, hipExecutionCtxStreamCreate,
! hipExecutionCtxDestroy, and hipLinkCreate and hipLinkDestroy.
!
! The context made on device 0 must report device 0. The CU-masked stream and
! the stream made on a green context must both report device 0 through
! hipGetStreamDeviceId. The green context covers all the compute units of
! device 0, from hipDeviceGetDevResource. The linker is created with no
! options and destroyed unused.
!
! These routines have no CUDA runtime counterpart, so the test is ROCm only.
!!!!!!!!!!!!!!
!
program context_stream_ext
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_int32_t), target :: cumask(1)
  type(hipDevResource) :: resource
  type(c_ptr) :: ctx = c_null_ptr
  type(c_ptr) :: stream = c_null_ptr
  type(c_ptr) :: rdesc = c_null_ptr
  type(c_ptr) :: greenctx = c_null_ptr
  type(c_ptr) :: gstream = c_null_ptr
  type(c_ptr) :: optvals = c_null_ptr
  type(c_ptr) :: linkstate = c_null_ptr
  integer(c_int) :: dev, sdev

  write(*,"(a)",advance="no") &
    "-- Running test 'hip context_stream_ext' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  ! 1. A context on device 0, made current then destroyed.
  call hipCheck(hipCtxCreate(ctx, 0, 0))
  if (.not. c_associated(ctx)) then
     write(*,*) "FAILED! hipCtxCreate returned a null context"
     call exit(1)
  end if
  dev = -1
  call hipCheck(hipCtxGetDevice(dev))
  if (dev /= 0) then
     write(*,*) "FAILED! hipCtxGetDevice after hipCtxCreate reported ", dev
     call exit(1)
  end if
  call hipCheck(hipCtxDestroy(ctx))

  ! 2. A stream on the first 32 compute units (all bits set).
  cumask = -1_c_int32_t
  call hipCheck(hipExtStreamCreateWithCUMask(stream, 1_c_int32_t, c_loc(cumask(1))))
  if (.not. c_associated(stream)) then
     write(*,*) "FAILED! hipExtStreamCreateWithCUMask returned a null stream"
     call exit(1)
  end if
  sdev = hipGetStreamDeviceId(stream)
  if (sdev /= 0) then
     write(*,*) "FAILED! hipGetStreamDeviceId on the CU-masked stream returned ", sdev
     call exit(1)
  end if
  call hipCheck(hipStreamDestroy(stream))

  ! 3. A green context over all of device 0, and a stream on it.
  call hipCheck(hipDeviceGetDevResource(0, resource, hipDevResourceTypeSm))
  call hipCheck(hipDevResourceGenerateDesc(rdesc, resource, 1))
  call hipCheck(hipGreenCtxCreate(greenctx, rdesc, 0, 0))
  if (.not. c_associated(greenctx)) then
     write(*,*) "FAILED! hipGreenCtxCreate returned a null context"
     call exit(1)
  end if
  call hipCheck(hipExecutionCtxStreamCreate(gstream, greenctx, hipStreamDefault, 0))
  if (.not. c_associated(gstream)) then
     write(*,*) "FAILED! hipExecutionCtxStreamCreate returned a null stream"
     call exit(1)
  end if
  sdev = hipGetStreamDeviceId(gstream)
  if (sdev /= 0) then
     write(*,*) "FAILED! hipGetStreamDeviceId on the green-context stream returned ", sdev
     call exit(1)
  end if
  call hipCheck(hipStreamDestroy(gstream))
  call hipCheck(hipExecutionCtxDestroy(greenctx))

  ! 4. A linker with no options.
  call hipCheck(hipLinkCreate(0, c_null_ptr, optvals, linkstate))
  if (.not. c_associated(linkstate)) then
     write(*,*) "FAILED! hipLinkCreate returned a null state"
     call exit(1)
  end if
  call hipCheck(hipLinkDestroy(linkstate))

  write(*,*) "PASSED!"

end program context_stream_ext
