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
! HIP runtime hipStreamUpdateCaptureDependencies
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! During a stream capture, a memset to 1 on buffer A becomes the first node.
! hipStreamUpdateCaptureDependencies with hipStreamSetCaptureDependencies and
! an empty node list then drops it from the capture dependencies, so the next
! captured memset (2 on buffer B) is a second root node: hipGraphGetRootNodes
! must count 2. Replaying the graph must leave 1 in A and 2 in B.
! hipStreamUpdateCaptureDependencies has no CUDA binding: ROCm only.
!!!!!!!!!!!!!!
!
program hip_stream_capture_deps_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  integer(c_int), parameter :: n = 256
  integer(c_int8_t), target :: hbuf(n)
  type(c_ptr) :: stream = c_null_ptr, da = c_null_ptr, db = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, errnode = c_null_ptr
  type(c_ptr) :: no_deps = c_null_ptr
  integer(c_size_t) :: nbytes, nroot

  write(*,"(a)",advance="no") "-- Running test 'hip_stream_capture_deps_variants' (Fortran 2003 interfaces) - "

  nbytes = int(n, c_size_t)

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipMalloc(da, nbytes))
  call hipCheck(hipMalloc(db, nbytes))
  call hipCheck(hipStreamCreate(stream))

  call hipCheck(hipStreamBeginCapture(stream, hipStreamCaptureModeGlobal))
  call hipCheck(hipMemsetAsync(da, 1, nbytes, stream))
  ! Zero dependencies: the address of no_deps is passed but no entry is read.
  call hipCheck(hipStreamUpdateCaptureDependencies(stream, no_deps, 0_c_size_t, &
                                                   hipStreamSetCaptureDependencies))
  call hipCheck(hipMemsetAsync(db, 2, nbytes, stream))
  call hipCheck(hipStreamEndCapture(stream, graph))

  nroot = 0
  call hipCheck(hipGraphGetRootNodes(graph, pNumRootNodes=nroot))
  if (nroot /= 2) then
    write(*,*) "FAILED! the captured graph has ", nroot, " root nodes (expected 2)"
    call exit(1)
  end if

  call hipCheck(hipGraphInstantiate(gexec, graph, errnode, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))

  hbuf = 0
  call hipCheck(hipMemcpy(c_loc(hbuf(1)), da, nbytes, hipMemcpyDeviceToHost))
  if (any(hbuf /= 1_c_int8_t)) then
    write(*,*) "FAILED! buffer A not filled with 1"
    call exit(1)
  end if
  hbuf = 0
  call hipCheck(hipMemcpy(c_loc(hbuf(1)), db, nbytes, hipMemcpyDeviceToHost))
  if (any(hbuf /= 2_c_int8_t)) then
    write(*,*) "FAILED! buffer B not filled with 2"
    call exit(1)
  end if

  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))
  call hipCheck(hipStreamDestroy(stream))
  call hipCheck(hipFree(db))
  call hipCheck(hipFree(da))

  write(*,*) "PASSED!"

end program hip_stream_capture_deps_variants
