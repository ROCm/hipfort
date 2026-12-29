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

! HIP graph node parameters and executable-graph updates, built from memset,
! 1-D memcpy, host, event, child-graph and memory alloc/free nodes.
!
! Graph 1: memset(dA, 1) -> memcpy dA to dC -> host node -> event record node,
! plus a root event wait node. Before instantiation the parameters are read
! back and changed on the graph: hipGraphMemsetNodeGetParams/SetParams (value
! 2), hipGraphMemcpyNodeSetParams1D (destination dB), hipGraphHostNodeGetParams/
! SetParams (counter 2), hipGraphEventRecordNodeGetEvent/SetEvent and
! hipGraphEventWaitNodeGetEvent/SetEvent. hipGraphInstantiateWithFlags
! (AutoFreeOnLaunch) must be reported by hipGraphExecGetFlags. A first
! instantiation launched before, which must write 2 to dA and dB, leave dC alone
! and count in counter 2, shows the graph-level changes took effect. The
! executable graph is then changed: hipGraphExecMemsetNodeSetParams (value 3),
! hipGraphExecMemcpyNodeSetParams1D (destination dC again),
! hipGraphExecHostNodeSetParams (counter 3), hipGraphExecEventRecordNodeSetEvent
! and hipGraphExecEventWaitNodeSetEvent. After hipGraphUpload and a launch, dA
! and dC hold 3, dB still 0, and only counter 3 was incremented.
! hipGraphNodeSetEnabled(0) on the memset node, checked by
! hipGraphNodeGetEnabled, makes a second launch copy dA, zeroed by hand, to dC.
! Graph 2: a child-graph node (hipGraphAddChildGraphNode) of a graph setting dD
! to 4; hipGraphChildGraphNodeGetGraph must give a one-node graph, and
! hipGraphExecChildGraphNodeSetParams with a graph setting dD to 5 must make the
! launch write 5.
! Graph 3, when the device supports memory pools: a hipGraphAddMemAllocNode
! followed by a hipGraphAddMemFreeNode; hipGraphMemAllocNodeGetParams and
! hipGraphMemFreeNodeGetParams must return the size and address of the
! allocation, and the graph must run.
program hip_graph_exec_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  interface
    subroutine graph_host_fn(userData) bind(c)
      use iso_c_binding
      implicit none
      type(c_ptr), value :: userData
    end subroutine
  end interface

  integer(c_int), parameter :: n = 256
  integer(c_size_t), parameter :: nbytes = 256
  integer(c_int8_t), target :: hbuf(n)
  integer(c_int), target :: counter1 = 0, counter2 = 0, counter3 = 0
  type(c_ptr) :: stream = c_null_ptr
  type(c_ptr) :: dA = c_null_ptr, dB = c_null_ptr, dC = c_null_ptr, dD = c_null_ptr
  type(c_ptr) :: ev1 = c_null_ptr, ev2 = c_null_ptr, ev3 = c_null_ptr, ev4 = c_null_ptr
  type(c_ptr) :: ev_out = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, gcheck = c_null_ptr
  type(c_ptr) :: node_set = c_null_ptr, node_cpy = c_null_ptr, node_host = c_null_ptr
  type(c_ptr) :: node_rec = c_null_ptr, node_wait = c_null_ptr
  type(c_ptr) :: child1 = c_null_ptr, child2 = c_null_ptr, parent = c_null_ptr
  type(c_ptr) :: pexec = c_null_ptr, node_child = c_null_ptr, child_node = c_null_ptr
  type(c_ptr) :: embedded = c_null_ptr
  type(c_ptr) :: galloc = c_null_ptr, aexec = c_null_ptr, errnode = c_null_ptr
  type(c_ptr) :: node_alloc = c_null_ptr, node_free = c_null_ptr
  type(c_ptr), target :: freed_ptr = c_null_ptr
  type(hipMemsetParams) :: mp, mp_out
  type(hipHostNodeParams) :: hp, hp_out
  type(hipMemAllocNodeParams) :: ap, ap_out
  integer(c_int64_t) :: flags_out
  integer(c_int) :: enabled, pools
  integer(c_size_t) :: count

  write(*,"(a)",advance="no") "-- Running test 'hip_graph_exec_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dA, nbytes))
  call hipCheck(hipMalloc(dB, nbytes))
  call hipCheck(hipMalloc(dC, nbytes))
  call hipCheck(hipMalloc(dD, nbytes))
  call hipCheck(hipMemset(dA, 0, nbytes))
  call hipCheck(hipMemset(dB, 0, nbytes))
  call hipCheck(hipMemset(dC, 0, nbytes))
  call hipCheck(hipMemset(dD, 0, nbytes))
  call hipCheck(hipEventCreate(ev1))
  call hipCheck(hipEventCreate(ev2))
  call hipCheck(hipEventCreate(ev3))
  call hipCheck(hipEventCreate(ev4))

  ! Graph 1.
  call hipCheck(hipGraphCreate(graph, 0))
  mp = memset_params(dA, 1)
  call hipCheck(hipGraphAddMemsetNode(node_set, graph, numDependencies=0_c_size_t, pMemsetParams=mp))
  call hipCheck(hipGraphAddMemcpyNode1D(node_cpy, graph, [node_set], 1_c_size_t, &
                                        dC, dA, nbytes, hipMemcpyDeviceToDevice))
  hp%fn = c_funloc(graph_host_fn)
  hp%userData = c_loc(counter1)
  call hipCheck(hipGraphAddHostNode(node_host, graph, [node_cpy], 1_c_size_t, hp))
  call hipCheck(hipGraphAddEventRecordNode(node_rec, graph, [node_host], 1_c_size_t, ev1))
  call hipCheck(hipGraphAddEventWaitNode(node_wait, graph, numDependencies=0_c_size_t, event=ev3))

  call hipCheck(hipGraphMemsetNodeGetParams(node_set, mp_out))
  if (.not. c_associated(mp_out%dst, dA) .or. mp_out%value /= 1 .or. mp_out%width /= nbytes &
      .or. mp_out%elementSize /= 1) then
     write(*,*) "FAILED! hipGraphMemsetNodeGetParams returned other parameters"
     call exit(1)
  end if
  mp = memset_params(dA, 2)
  call hipCheck(hipGraphMemsetNodeSetParams(node_set, mp))
  call hipCheck(hipGraphMemsetNodeGetParams(node_set, mp_out))
  if (mp_out%value /= 2) then
     write(*,*) "FAILED! hipGraphMemsetNodeSetParams: value ", mp_out%value, " (expected 2)"
     call exit(1)
  end if

  call hipCheck(hipGraphMemcpyNodeSetParams1D(node_cpy, dB, dA, nbytes, hipMemcpyDeviceToDevice))

  call hipCheck(hipGraphHostNodeGetParams(node_host, hp_out))
  if (.not. c_associated(hp_out%fn, c_funloc(graph_host_fn)) .or. &
      .not. c_associated(hp_out%userData, c_loc(counter1))) then
     write(*,*) "FAILED! hipGraphHostNodeGetParams returned other parameters"
     call exit(1)
  end if
  hp%userData = c_loc(counter2)
  call hipCheck(hipGraphHostNodeSetParams(node_host, hp))
  call hipCheck(hipGraphHostNodeGetParams(node_host, hp_out))
  if (.not. c_associated(hp_out%userData, c_loc(counter2))) then
     write(*,*) "FAILED! hipGraphHostNodeSetParams did not change the user data"
     call exit(1)
  end if

  call hipCheck(hipGraphEventRecordNodeGetEvent(node_rec, ev_out))
  call expect_same(ev_out, ev1, "hipGraphEventRecordNodeGetEvent")
  call hipCheck(hipGraphEventRecordNodeSetEvent(node_rec, ev2))
  call hipCheck(hipGraphEventRecordNodeGetEvent(node_rec, ev_out))
  call expect_same(ev_out, ev2, "hipGraphEventRecordNodeSetEvent")
  call hipCheck(hipGraphEventWaitNodeGetEvent(node_wait, ev_out))
  call expect_same(ev_out, ev3, "hipGraphEventWaitNodeGetEvent")
  call hipCheck(hipGraphEventWaitNodeSetEvent(node_wait, ev4))
  call hipCheck(hipGraphEventWaitNodeGetEvent(node_wait, ev_out))
  call expect_same(ev_out, ev4, "hipGraphEventWaitNodeSetEvent")

  ! The graph-level changes take effect: a first executable graph sets dA to 2,
  ! copies it to dB (not dC) and counts in counter2. dB and counter2 are then reset.
  call hipCheck(hipGraphInstantiate(gcheck, graph, errnode, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gcheck, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dB, 2, "memcpy destination set by hipGraphMemcpyNodeSetParams1D")
  call check_bytes(dC, 0, "memcpy destination replaced by hipGraphMemcpyNodeSetParams1D")
  if (counter1 /= 0 .or. counter2 /= 1 .or. counter3 /= 0) then
     write(*,*) "FAILED! host node counters ", counter1, counter2, counter3, &
                " after hipGraphHostNodeSetParams (expected 0 1 0)"
     call exit(1)
  end if
  call hipCheck(hipGraphExecDestroy(gcheck))
  call hipCheck(hipMemset(dB, 0, nbytes))
  call hipCheck(hipDeviceSynchronize())
  counter2 = 0

  call hipCheck(hipGraphInstantiateWithFlags(gexec, graph, &
                                             int(hipGraphInstantiateFlagAutoFreeOnLaunch, c_int64_t)))
  flags_out = -1
  call hipCheck(hipGraphExecGetFlags(gexec, flags_out))
  if (flags_out /= int(hipGraphInstantiateFlagAutoFreeOnLaunch, c_int64_t)) then
     write(*,*) "FAILED! hipGraphExecGetFlags returned ", flags_out
     call exit(1)
  end if

  mp = memset_params(dA, 3)
  call hipCheck(hipGraphExecMemsetNodeSetParams(gexec, node_set, mp))
  call hipCheck(hipGraphExecMemcpyNodeSetParams1D(gexec, node_cpy, dC, dA, nbytes, &
                                                  hipMemcpyDeviceToDevice))
  hp%userData = c_loc(counter3)
  call hipCheck(hipGraphExecHostNodeSetParams(gexec, node_host, hp))
  call hipCheck(hipGraphExecEventRecordNodeSetEvent(gexec, node_rec, ev1))
  call hipCheck(hipGraphExecEventWaitNodeSetEvent(gexec, node_wait, ev3))

  call hipCheck(hipGraphUpload(gexec, stream))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call hipCheck(hipEventQuery(ev1))

  call check_bytes(dA, 3, "memset node after hipGraphExecMemsetNodeSetParams")
  call check_bytes(dC, 3, "memcpy node after hipGraphExecMemcpyNodeSetParams1D")
  call check_bytes(dB, 0, "memcpy destination replaced by hipGraphExecMemcpyNodeSetParams1D")
  if (counter1 /= 0 .or. counter2 /= 0 .or. counter3 /= 1) then
     write(*,*) "FAILED! host node counters ", counter1, counter2, counter3, " (expected 0 0 1)"
     call exit(1)
  end if

  ! Disable the memset node: the copy now moves the zeros written by hand.
  enabled = -1
  call hipCheck(hipGraphNodeGetEnabled(gexec, node_set, enabled))
  if (enabled /= 1) then
     write(*,*) "FAILED! hipGraphNodeGetEnabled returned ", enabled, " (expected 1)"
     call exit(1)
  end if
  call hipCheck(hipGraphNodeSetEnabled(gexec, node_set, 0))
  call hipCheck(hipGraphNodeGetEnabled(gexec, node_set, enabled))
  if (enabled /= 0) then
     write(*,*) "FAILED! hipGraphNodeGetEnabled after disabling returned ", enabled
     call exit(1)
  end if
  call hipCheck(hipMemset(dA, 0, nbytes))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dC, 0, "launch with the memset node disabled")
  if (counter3 /= 2) then
     write(*,*) "FAILED! host node counter ", counter3, " after two launches (expected 2)"
     call exit(1)
  end if

  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))

  ! Graph 2: child graphs.
  call hipCheck(hipGraphCreate(child1, 0))
  mp = memset_params(dD, 4)
  call hipCheck(hipGraphAddMemsetNode(child_node, child1, numDependencies=0_c_size_t, pMemsetParams=mp))
  call hipCheck(hipGraphCreate(child2, 0))
  mp = memset_params(dD, 5)
  call hipCheck(hipGraphAddMemsetNode(child_node, child2, numDependencies=0_c_size_t, pMemsetParams=mp))

  call hipCheck(hipGraphCreate(parent, 0))
  call hipCheck(hipGraphAddChildGraphNode(node_child, parent, numDependencies=0_c_size_t, childGraph=child1))
  call hipCheck(hipGraphChildGraphNodeGetGraph(node_child, embedded))
  if (.not. c_associated(embedded)) then
     write(*,*) "FAILED! hipGraphChildGraphNodeGetGraph returned a null graph"
     call exit(1)
  end if
  count = 0
  call hipCheck(hipGraphGetNodes(embedded, numNodes=count))
  if (count /= 1) then
     write(*,*) "FAILED! the embedded child graph has ", count, " nodes (expected 1)"
     call exit(1)
  end if

  call hipCheck(hipGraphInstantiateWithFlags(pexec, parent, 0_c_int64_t))
  call hipCheck(hipGraphExecChildGraphNodeSetParams(pexec, node_child, child2))
  call hipCheck(hipGraphLaunch(pexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dD, 5, "child graph replaced by hipGraphExecChildGraphNodeSetParams")

  call hipCheck(hipGraphExecDestroy(pexec))
  call hipCheck(hipGraphDestroy(parent))
  call hipCheck(hipGraphDestroy(child2))
  call hipCheck(hipGraphDestroy(child1))

  ! Graph 3: graph-owned allocation, if the device has memory pools.
  pools = 0
  call hipCheck(hipDeviceGetAttribute(pools, hipDeviceAttributeMemoryPoolsSupported, 0))
  if (pools /= 0) then
     call hipCheck(hipGraphCreate(galloc, 0))
     ap%poolProps%allocType = hipMemAllocationTypePinned
     ap%poolProps%handleTypes = hipMemHandleTypeNone
     ap%poolProps%location%type = hipMemLocationTypeDevice
     ap%poolProps%location%id = 0
     ap%poolProps%win32SecurityAttributes = c_null_ptr
     ap%poolProps%maxSize = 0
     ap%poolProps%reserved = c_null_char
     ap%accessDescs = c_null_ptr
     ap%accessDescCount = 0
     ap%bytesize = nbytes
     ap%dptr = c_null_ptr
     call hipCheck(hipGraphAddMemAllocNode(node_alloc, galloc, numDependencies=0_c_size_t, pNodeParams=ap))
     if (.not. c_associated(ap%dptr)) then
        write(*,*) "FAILED! hipGraphAddMemAllocNode returned a null address"
        call exit(1)
     end if
     call hipCheck(hipGraphMemAllocNodeGetParams(node_alloc, ap_out))
     if (ap_out%bytesize /= nbytes .or. .not. c_associated(ap_out%dptr, ap%dptr)) then
        write(*,*) "FAILED! hipGraphMemAllocNodeGetParams returned other parameters"
        call exit(1)
     end if
     call hipCheck(hipGraphAddMemFreeNode(node_free, galloc, [node_alloc], 1_c_size_t, ap%dptr))
     call hipCheck(hipGraphMemFreeNodeGetParams(node_free, c_loc(freed_ptr)))
     call expect_same(freed_ptr, ap%dptr, "hipGraphMemFreeNodeGetParams")

     call hipCheck(hipGraphInstantiate(aexec, galloc, errnode, c_null_ptr, 0_c_size_t))
     call hipCheck(hipGraphLaunch(aexec, stream))
     call hipCheck(hipStreamSynchronize(stream))
     call hipCheck(hipGraphExecDestroy(aexec))
     call hipCheck(hipGraphDestroy(galloc))
  end if

  call hipCheck(hipEventDestroy(ev1))
  call hipCheck(hipEventDestroy(ev2))
  call hipCheck(hipEventDestroy(ev3))
  call hipCheck(hipEventDestroy(ev4))
  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dB))
  call hipCheck(hipFree(dC))
  call hipCheck(hipFree(dD))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  ! A 1-D byte memset of the whole buffer.
  function memset_params(dst, value) result(p)
    type(c_ptr), intent(in) :: dst
    integer, intent(in) :: value
    type(hipMemsetParams) :: p
    p%dst = dst
    p%elementSize = 1
    p%width = nbytes
    p%height = 1
    p%pitch = nbytes
    p%value = value
  end function

  subroutine expect_same(got, expected, label)
    type(c_ptr), intent(in) :: got, expected
    character(len=*), intent(in) :: label
    if (.not. c_associated(got, expected)) then
       write(*,*) "FAILED! ", label, " returned another handle"
       call exit(1)
    end if
  end subroutine

  ! Every byte of the device buffer must equal value.
  subroutine check_bytes(dptr, value, label)
    type(c_ptr), intent(in) :: dptr
    integer, intent(in) :: value
    character(len=*), intent(in) :: label
    hbuf = -1
    call hipCheck(hipMemcpy(c_loc(hbuf(1)), dptr, nbytes, hipMemcpyDeviceToHost))
    if (any(hbuf /= int(value, c_int8_t))) then
       write(*,*) "FAILED! ", label, ": found ", hbuf(1), " (expected ", value, ")"
       call exit(1)
    end if
  end subroutine

end program hip_graph_exec_variants

! Host node: increments the integer counter passed as user data.
subroutine graph_host_fn(userData) bind(c)
  use iso_c_binding
  implicit none
  type(c_ptr), value :: userData
  integer(c_int), pointer :: counter
  call c_f_pointer(userData, counter)
  counter = counter + 1
end subroutine
