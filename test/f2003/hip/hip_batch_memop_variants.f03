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
! HIP runtime batched stream memory operations (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Needs hipDeviceAttributeCanUseStreamWaitValue, else exits 77 (skipped).
! The 8-byte signal buffer comes from hipExtMallocWithFlags
! (hipMallocSignalMemory), as in hip_stream_value_variants.
! hipStreamBatchMemOpParams is a 48-byte C union with no Fortran type: each
! operation is built as six 64-bit words (operation, address, value, flags,
! alias, padding).
! hipStreamBatchMemOp runs a 32-bit write of 5 and a wait for 5 in one batch:
! the buffer must hold 5. A graph batch memory operation node
! (hipGraphAddBatchMemOpNode) writes 9; hipGraphBatchMemOpNodeGetParams must
! return the one operation with that value; hipGraphBatchMemOpNodeSetParams
! makes it write 11 before instantiation, and
! hipGraphExecBatchMemOpNodeSetParams 13 after. Each run is checked.
! hipExtMallocWithFlags is ROCm only.
!!!!!!!!!!!!!!
!
program hip_batch_memop_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer(c_int) :: can_wait = 0
  integer(c_int64_t), target :: ops(6, 2), op9(6), op11(6), op13(6)
  integer(c_int64_t), pointer :: got(:)
  type(hipBatchMemOpNodeParams) :: np, nq
  type(c_ptr) :: stream = c_null_ptr, sig = c_null_ptr, ctx = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, node = c_null_ptr

  write(*,"(a)",advance="no") "-- Running test 'hip_batch_memop_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipDeviceGetAttribute(can_wait, hipDeviceAttributeCanUseStreamWaitValue, 0))
  if (can_wait == 0) then
    write(*,*) "SKIPPED (device cannot use stream wait value operations)"
    stop 77
  end if

  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipExtMallocWithFlags(sig, 8_c_size_t, hipMallocSignalMemory))
  call hipCheck(hipStreamWriteValue64(stream, sig, 0_c_int64_t, 0))

  ! A write of 5 then a wait for 5, in one batch
  ops(:, 1) = memop(hipStreamMemOpWriteValue32, 5, 0)
  ops(:, 2) = memop(hipStreamMemOpWaitValue32, 5, hipStreamWaitValueEq)
  call hipCheck(hipStreamBatchMemOp(stream, 2, c_loc(ops), 0))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipStreamBatchMemOp", 5)

  ! The same as a graph node
  call hipCheck(hipCtxGetCurrent(ctx))
  op9 = memop(hipStreamMemOpWriteValue32, 9, 0)
  op11 = memop(hipStreamMemOpWriteValue32, 11, 0)
  op13 = memop(hipStreamMemOpWriteValue32, 13, 0)
  np%ctx = ctx
  np%count = 1
  np%paramArray = c_loc(op9)
  np%flags = 0
  call hipCheck(hipGraphCreate(graph, 0))
  call hipCheck(hipGraphAddBatchMemOpNode(node, graph, numDependencies=0_c_size_t, nodeParams=np))

  nq%count = 0
  nq%paramArray = c_null_ptr
  call hipCheck(hipGraphBatchMemOpNodeGetParams(node, nq))
  if (nq%count /= 1 .or. nq%flags /= 0 .or. .not. c_associated(nq%paramArray)) then
     write(*,*) "FAILED! hipGraphBatchMemOpNodeGetParams count ", nq%count, " flags ", nq%flags
     call exit(1)
  end if
  call c_f_pointer(nq%paramArray, got, [6])
  if (got(1) /= int(hipStreamMemOpWriteValue32, c_int64_t) .or. got(3) /= 9) then
     write(*,*) "FAILED! hipGraphBatchMemOpNodeGetParams operation ", got(1), " value ", got(3)
     call exit(1)
  end if

  np%paramArray = c_loc(op11)
  call hipCheck(hipGraphBatchMemOpNodeSetParams(node, np))
  call hipCheck(hipGraphInstantiate(gexec, graph, c_null_ptr, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipGraphBatchMemOpNodeSetParams", 11)

  np%paramArray = c_loc(op13)
  call hipCheck(hipGraphExecBatchMemOpNodeSetParams(gexec, node, np))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipGraphExecBatchMemOpNodeSetParams", 13)

  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))
  call hipCheck(hipFree(sig))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  ! One hipStreamBatchMemOpParams on sig: operation, address, value, flags
  function memop(operation, value, flags) result(w)
    integer(c_int), intent(in) :: operation, value, flags
    integer(c_int64_t) :: w(6)
    w = 0
    w(1) = int(operation, c_int64_t)
    w(2) = transfer(sig, 0_c_int64_t)
    w(3) = int(value, c_int64_t)
    w(4) = int(flags, c_int64_t)
  end function memop

  subroutine check(what, expected)
    character(len=*), intent(in) :: what
    integer, intent(in) :: expected
    integer(c_int64_t), target :: hval
    hval = -1
    call hipCheck(hipMemcpy(c_loc(hval), sig, 8_c_size_t, hipMemcpyDeviceToHost))
    if (hval /= int(expected, c_int64_t)) then
      write(*,*) "FAILED! ", what, " left ", hval, " (expected ", expected, ")"
      call exit(1)
    end if
  end subroutine check

end program hip_batch_memop_variants
