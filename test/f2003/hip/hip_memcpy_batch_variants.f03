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
! HIP runtime batched copies, driver graph copies and stream extras
! (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! All copies are device to device, from buffers holding known values, and
! every destination is read back on the host:
!   - hipMemcpyBatchAsync copies two buffers in one call, with one attribute
!     (stream access order); hipMemcpy3DBatchAsync copies one buffer described
!     by pointer operands. Both must set failIdx to SIZE_MAX on success.
!   - hipDrvGraphAddMemcpyNode adds a HIP_MEMCPY3D copy to a graph;
!     hipDrvGraphMemcpyNodeGetParams must return its width and destination;
!     hipDrvGraphMemcpyNodeSetParams retargets it before instantiation and
!     hipDrvGraphExecMemcpyNodeSetParams after.
!   - hipStreamBeginCaptureToGraph captures a hipMemcpyAsync into an existing
!     graph, which hipStreamEndCapture must return.
!   - hipPointerSetAttribute sets HIP_POINTER_ATTRIBUTE_SYNC_MEMOPS on a device
!     buffer, read back with hipPointerGetAttribute.
!   - hipExtStreamGetCUMask on a stream made with a two-CU mask (one WGP on
!     RDNA) must return those two bits, and on the null stream at least one.
! The driver graph copies and the CU-mask streams are ROCm only.
!!!!!!!!!!!!!!
!
program hip_memcpy_batch_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer, parameter :: n = 64
  integer(c_size_t), parameter :: nbytes = 8 * n

  real(c_double), target :: ha(n), hb(n), hout(n)
  type(c_ptr) :: da = c_null_ptr, db = c_null_ptr
  type(c_ptr) :: dst(7)
  type(c_ptr) :: stream = c_null_ptr, mstream = c_null_ptr, ctx = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, node = c_null_ptr
  type(c_ptr) :: graph2 = c_null_ptr, gout = c_null_ptr, gexec2 = c_null_ptr
  type(c_ptr) :: dsts(2), srcs(2)
  integer(c_size_t), target :: sizes(2), idxs(1), failidx
  type(hipMemcpyAttributes) :: attrs(1)
  type(hipMemcpy3DBatchOp) :: ops(1)
  type(HIP_MEMCPY3D) :: m3, q3
  integer(c_int), target :: sync_on, sync_got
  integer(c_int32_t), target :: twocu(1)
  integer(c_int32_t), target :: mask(64)
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_memcpy_batch_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  do i = 1, n
     ha(i) = real(i, c_double)
     hb(i) = real(-2 * i, c_double)
  end do
  call hipCheck(hipMalloc(da, nbytes))
  call hipCheck(hipMalloc(db, nbytes))
  call hipCheck(hipMemcpy(da, c_loc(ha), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(db, c_loc(hb), nbytes, hipMemcpyHostToDevice))
  do i = 1, size(dst)
     call hipCheck(hipMalloc(dst(i), nbytes))
     call hipCheck(hipMemset(dst(i), 0, nbytes))
  end do
  call hipCheck(hipStreamCreate(stream))

  ! hipMemcpyBatchAsync: da -> dst(1), db -> dst(2)
  srcs = [da, db]
  dsts = [dst(1), dst(2)]
  sizes = nbytes
  attrs(1)%srcAccessOrder = hipMemcpySrcAccessOrderStream
  attrs(1)%srcLocHint%type = hipMemLocationTypeDevice
  attrs(1)%srcLocHint%id = 0
  attrs(1)%dstLocHint%type = hipMemLocationTypeDevice
  attrs(1)%dstLocHint%id = 0
  attrs(1)%flags = 0
  idxs = 0
  failidx = 0
  call hipCheck(hipMemcpyBatchAsync(dsts, srcs, c_loc(sizes), 2_c_size_t, attrs, c_loc(idxs), 1_c_size_t, &
                                    c_loc(failidx), stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_failidx("hipMemcpyBatchAsync", failidx)
  call check("hipMemcpyBatchAsync (first copy)", dst(1), ha)
  call check("hipMemcpyBatchAsync (second copy)", dst(2), hb)

  ! hipMemcpy3DBatchAsync: da -> dst(3), as pointer operands of nbytes x 1 x 1
  ops(1)%src%type = hipMemcpyOperandTypePointer
  ops(1)%src%op = 0
  ops(1)%src%op(1) = transfer(da, 0_c_int64_t)
  ops(1)%dst%type = hipMemcpyOperandTypePointer
  ops(1)%dst%op = 0
  ops(1)%dst%op(1) = transfer(dst(3), 0_c_int64_t)
  ops(1)%extent = hipExtent(nbytes, 1_c_size_t, 1_c_size_t)
  ops(1)%srcAccessOrder = hipMemcpySrcAccessOrderStream
  ops(1)%flags = 0
  failidx = 0
  call hipCheck(hipMemcpy3DBatchAsync(1_c_size_t, ops, failidx, 0_c_int64_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_failidx("hipMemcpy3DBatchAsync", failidx)
  call check("hipMemcpy3DBatchAsync", dst(3), ha)

  ! Driver graph copy node: db -> dst(4), then dst(5), then dst(6)
  call hipCheck(hipCtxGetCurrent(ctx))
  m3 = copy3d(db, dst(4))
  call hipCheck(hipGraphCreate(graph, 0))
  call hipCheck(hipDrvGraphAddMemcpyNode(node, graph, numDependencies=0_c_size_t, copyParams=m3, ctx=ctx))
  call hipCheck(hipDrvGraphMemcpyNodeGetParams(node, q3))
  if (q3%WidthInBytes /= nbytes .or. .not. c_associated(q3%dstDevice, dst(4))) then
     write(*,*) "FAILED! hipDrvGraphMemcpyNodeGetParams width ", q3%WidthInBytes, " expected ", nbytes
     call exit(1)
  end if
  m3 = copy3d(db, dst(5))
  call hipCheck(hipDrvGraphMemcpyNodeSetParams(node, m3))
  call hipCheck(hipGraphInstantiate(gexec, graph, c_null_ptr, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipDrvGraphMemcpyNodeSetParams", dst(5), hb)
  m3 = copy3d(db, dst(6))
  call hipCheck(hipDrvGraphExecMemcpyNodeSetParams(gexec, node, m3, ctx))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipDrvGraphExecMemcpyNodeSetParams", dst(6), hb)

  ! Capture into an existing graph: da -> dst(7)
  call hipCheck(hipGraphCreate(graph2, 0))
  call hipCheck(hipStreamBeginCaptureToGraph(stream, graph2, numDependencies=0_c_size_t, &
                                             mode=hipStreamCaptureModeGlobal))
  call hipCheck(hipMemcpyAsync(dst(7), da, nbytes, hipMemcpyDeviceToDevice, stream))
  call hipCheck(hipStreamEndCapture(stream, gout))
  if (.not. c_associated(gout, graph2)) then
     write(*,*) "FAILED! hipStreamEndCapture did not return the graph given to hipStreamBeginCaptureToGraph"
     call exit(1)
  end if
  call hipCheck(hipGraphInstantiate(gexec2, graph2, c_null_ptr, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec2, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipStreamBeginCaptureToGraph", dst(7), ha)

  ! HIP_POINTER_ATTRIBUTE_SYNC_MEMOPS: a bool, read back into a zeroed int
  sync_on = 1
  call hipCheck(hipPointerSetAttribute(c_loc(sync_on), HIP_POINTER_ATTRIBUTE_SYNC_MEMOPS, da))
  sync_got = 0
  call hipCheck(hipPointerGetAttribute(c_loc(sync_got), HIP_POINTER_ATTRIBUTE_SYNC_MEMOPS, da))
  if (sync_got /= 1) then
     write(*,*) "FAILED! SYNC_MEMOPS read back ", sync_got, " after setting 1"
     call exit(1)
  end if
  sync_on = 0
  call hipCheck(hipPointerSetAttribute(c_loc(sync_on), HIP_POINTER_ATTRIBUTE_SYNC_MEMOPS, da))
  sync_got = 1
  call hipCheck(hipPointerGetAttribute(c_loc(sync_got), HIP_POINTER_ATTRIBUTE_SYNC_MEMOPS, da))
  if (sync_got /= 0) then
     write(*,*) "FAILED! SYNC_MEMOPS read back ", sync_got, " after setting 0"
     call exit(1)
  end if

  ! CU masks: 64 words cover any device
  mask = 0
  call hipCheck(hipExtStreamGetCUMask(c_null_ptr, 64_c_int32_t, c_loc(mask)))
  if (sum(popcnt(mask)) <= 0) then
     write(*,*) "FAILED! hipExtStreamGetCUMask on the null stream returned no compute unit"
     call exit(1)
  end if
  twocu = 3
  call hipCheck(hipExtStreamCreateWithCUMask(mstream, 1_c_int32_t, c_loc(twocu(1))))
  mask = 0
  call hipCheck(hipExtStreamGetCUMask(mstream, 64_c_int32_t, c_loc(mask)))
  if (mask(1) /= 3 .or. sum(popcnt(mask)) /= 2) then
     write(*,*) "FAILED! hipExtStreamGetCUMask on a two-CU stream returned ", mask(1), &
                " with ", sum(popcnt(mask)), " bits set"
     call exit(1)
  end if

  call hipCheck(hipStreamDestroy(mstream))
  call hipCheck(hipGraphExecDestroy(gexec2))
  call hipCheck(hipGraphDestroy(graph2))
  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))
  call hipCheck(hipStreamDestroy(stream))
  do i = 1, size(dst)
     call hipCheck(hipFree(dst(i)))
  end do
  call hipCheck(hipFree(da))
  call hipCheck(hipFree(db))

  write(*,*) "PASSED!"

contains

  ! A linear device-to-device HIP_MEMCPY3D of nbytes
  function copy3d(src, dest) result(m)
    type(c_ptr), intent(in) :: src, dest
    type(HIP_MEMCPY3D) :: m
    m%srcXInBytes = 0
    m%srcY = 0
    m%srcZ = 0
    m%srcLOD = 0
    m%srcMemoryType = hipMemoryTypeDevice
    m%srcHost = c_null_ptr
    m%srcDevice = src
    m%srcArray = c_null_ptr
    m%srcPitch = nbytes
    m%srcHeight = 1
    m%dstXInBytes = 0
    m%dstY = 0
    m%dstZ = 0
    m%dstLOD = 0
    m%dstMemoryType = hipMemoryTypeDevice
    m%dstHost = c_null_ptr
    m%dstDevice = dest
    m%dstArray = c_null_ptr
    m%dstPitch = nbytes
    m%dstHeight = 1
    m%WidthInBytes = nbytes
    m%Height = 1
    m%Depth = 1
  end function copy3d

  subroutine check(what, buf, expected)
    character(len=*), intent(in) :: what
    type(c_ptr), intent(in) :: buf
    real(c_double), intent(in) :: expected(n)
    integer :: j
    hout = 0
    call hipCheck(hipMemcpy(c_loc(hout), buf, nbytes, hipMemcpyDeviceToHost))
    do j = 1, n
       if (hout(j) /= expected(j)) then
          write(*,*) "FAILED! ", what, ": element ", j, " = ", hout(j), " expected ", expected(j)
          call exit(1)
       end if
    end do
  end subroutine check

  ! failIdx is SIZE_MAX, -1 as a signed size_t, when every copy succeeded
  subroutine check_failidx(what, idx)
    character(len=*), intent(in) :: what
    integer(c_size_t), intent(in) :: idx
    if (idx /= -1_c_size_t) then
       write(*,*) "FAILED! ", what, " set failIdx to ", idx, " (expected SIZE_MAX)"
       call exit(1)
    end if
  end subroutine check_failidx

end program hip_memcpy_batch_variants
