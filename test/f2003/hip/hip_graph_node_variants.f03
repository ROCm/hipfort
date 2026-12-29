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

! HIP graph topology queries, cloning, generic node parameters, executable
! graph update, user objects and the driver-style memset and free nodes.
!
! Graph 1 has memset nodes n1 and n2 (roots), a memcpy n3 after n1 and an empty
! node n4 after n2 and n3. hipGraphGetRootNodes must give {n1, n2},
! hipGraphGetEdges the 3 edges, hipGraphNodeGetDependencies(n4) {n2, n3} and
! hipGraphNodeGetDependentNodes(n1) {n3}. After hipGraphRemoveDependencies of
! n2 -> n4 there are 2 edges and n4 depends on n3 only. hipGraphClone gives a
! 4-node graph in which hipGraphNodeFindInClone finds a copy of n3.
! Graph 2: a memset node made by hipGraphAddNode from a hipGraphNodeParams,
! changed by hipGraphNodeSetParams (value 7), instantiated by
! hipGraphInstantiateWithParams with the upload flag (result must be success),
! writes 7; after hipGraphExecNodeSetParams (value 8) it writes 8.
! Graph 3: a memset node changed on the graph after instantiation
! (hipGraphMemsetNodeSetParams, value 10) is pushed to the executable graph by
! hipGraphExecUpdate, which must report success; the launch writes 10.
! Graph 4: a 3-D memcpy node: hipGraphMemcpyNodeGetParams returns the creation
! parameters, hipGraphMemcpyNodeSetParams changes the source on the graph and
! hipGraphExecMemcpyNodeSetParams on the executable graph; the launch copies
! the last source.
! Graph 5: hipDrvGraphAddMemsetNode (value 30), then
! hipDrvGraphExecMemsetNodeSetParams (value 31): the launch writes 31.
! A user object (hipUserObjectCreate) is retained by hipUserObjectRetain and by
! a graph (hipGraphRetainUserObject), released by hipGraphReleaseUserObject and
! hipUserObjectRelease: its destructor must not run while a reference is left.
! With hipUserObjectNoDestructorSync nothing tells when the destructor runs after
! the last release (CUDA defers it to an internal thread), so only "at most
! once" is checked there, as in object_create_destroy.
! When the device has memory pools, a graph allocation is freed by a node made
! with hipDrvGraphAddMemFreeNode, and the graph must run.
program hip_graph_node_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  interface
    subroutine user_object_destroy(userData) bind(c)
      use iso_c_binding
      implicit none
      type(c_ptr), value :: userData
    end subroutine
  end interface

  integer(c_int), parameter :: n = 256
  integer(c_size_t), parameter :: nbytes = 256
  integer(c_int8_t), target :: hbuf(n)
  integer(c_int), target :: destroyed = 0
  type(c_ptr) :: stream = c_null_ptr
  type(c_ptr) :: dA = c_null_ptr, dB = c_null_ptr, dC = c_null_ptr, dD = c_null_ptr
  type(c_ptr) :: s1 = c_null_ptr, s2 = c_null_ptr, s3 = c_null_ptr, dF = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gclone = c_null_ptr, gexec = c_null_ptr
  type(c_ptr) :: errnode = c_null_ptr
  type(c_ptr) :: n1 = c_null_ptr, n2 = c_null_ptr, n3 = c_null_ptr, n4 = c_null_ptr
  type(c_ptr) :: n3c = c_null_ptr, node = c_null_ptr, node2 = c_null_ptr
  type(c_ptr) :: deps(2), list(8), from(8), to(8)
  type(c_ptr) :: uobj = c_null_ptr
  type(hipMemsetParams) :: mp
  type(hipGraphNodeParams) :: np
  type(hipGraphInstantiateParams) :: ip
  type(hipMemcpy3DParms) :: cp, cp_out
  type(hipMemAllocNodeParams) :: ap
  integer(kind(hipGraphExecUpdateSuccess)) :: update_result
  integer(c_size_t) :: count
  integer(c_int) :: pools

  write(*,"(a)",advance="no") "-- Running test 'hip_graph_node_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMalloc(dA, nbytes))
  call hipCheck(hipMalloc(dB, nbytes))
  call hipCheck(hipMalloc(dC, nbytes))
  call hipCheck(hipMalloc(dD, nbytes))
  call hipCheck(hipMalloc(s1, nbytes))
  call hipCheck(hipMalloc(s2, nbytes))
  call hipCheck(hipMalloc(s3, nbytes))
  call hipCheck(hipMalloc(dF, nbytes))
  call hipCheck(hipMemset(s1, 21, nbytes))
  call hipCheck(hipMemset(s2, 22, nbytes))
  call hipCheck(hipMemset(s3, 23, nbytes))
  call hipCheck(hipMemset(dF, 0, nbytes))
  call hipCheck(hipDeviceSynchronize())

  ! Graph 1: topology.
  call hipCheck(hipGraphCreate(graph, 0))
  mp = memset_params(dA, 1)
  call hipCheck(hipGraphAddMemsetNode(n1, graph, numDependencies=0_c_size_t, pMemsetParams=mp))
  mp = memset_params(dB, 2)
  call hipCheck(hipGraphAddMemsetNode(n2, graph, numDependencies=0_c_size_t, pMemsetParams=mp))
  call hipCheck(hipGraphAddMemcpyNode1D(n3, graph, [n1], 1_c_size_t, dC, dA, nbytes, &
                                        hipMemcpyDeviceToDevice))
  deps(1) = n2
  deps(2) = n3
  call hipCheck(hipGraphAddEmptyNode(n4, graph, deps, 2_c_size_t))

  count = size(list, kind=c_size_t)
  call hipCheck(hipGraphGetRootNodes(graph, list, count))
  if (count /= 2 .or. .not. (has(list, count, n1) .and. has(list, count, n2))) then
     write(*,*) "FAILED! hipGraphGetRootNodes: ", count, " roots (expected n1 and n2)"
     call exit(1)
  end if

  count = size(from, kind=c_size_t)
  call hipCheck(hipGraphGetEdges(graph, from, to, count))
  if (count /= 3 .or. .not. (has_edge(n1, n3) .and. has_edge(n2, n4) .and. has_edge(n3, n4))) then
     write(*,*) "FAILED! hipGraphGetEdges: ", count, " edges (expected n1->n3, n2->n4, n3->n4)"
     call exit(1)
  end if

  count = size(list, kind=c_size_t)
  call hipCheck(hipGraphNodeGetDependencies(n4, list, count))
  if (count /= 2 .or. .not. (has(list, count, n2) .and. has(list, count, n3))) then
     write(*,*) "FAILED! hipGraphNodeGetDependencies: ", count, " dependencies (expected n2 and n3)"
     call exit(1)
  end if

  count = size(list, kind=c_size_t)
  call hipCheck(hipGraphNodeGetDependentNodes(n1, list, count))
  if (count /= 1 .or. .not. has(list, count, n3)) then
     write(*,*) "FAILED! hipGraphNodeGetDependentNodes: ", count, " dependents (expected n3)"
     call exit(1)
  end if

  call hipCheck(hipGraphRemoveDependencies(graph, [n2], [n4], 1_c_size_t))
  count = size(from, kind=c_size_t)
  call hipCheck(hipGraphGetEdges(graph, from, to, count))
  if (count /= 2 .or. has_edge(n2, n4)) then
     write(*,*) "FAILED! hipGraphRemoveDependencies: ", count, " edges left (expected 2)"
     call exit(1)
  end if
  count = size(list, kind=c_size_t)
  call hipCheck(hipGraphNodeGetDependencies(n4, list, count))
  if (count /= 1 .or. .not. has(list, count, n3)) then
     write(*,*) "FAILED! after hipGraphRemoveDependencies n4 has ", count, " dependencies"
     call exit(1)
  end if

  call hipCheck(hipGraphClone(gclone, graph))
  count = 0
  call hipCheck(hipGraphGetNodes(gclone, numNodes=count))
  if (count /= 4) then
     write(*,*) "FAILED! hipGraphClone: ", count, " nodes (expected 4)"
     call exit(1)
  end if
  call hipCheck(hipGraphNodeFindInClone(n3c, n3, gclone))
  if (.not. c_associated(n3c) .or. c_associated(n3c, n3)) then
     write(*,*) "FAILED! hipGraphNodeFindInClone did not return a node of the clone"
     call exit(1)
  end if
  call hipCheck(hipGraphDestroy(gclone))
  call hipCheck(hipGraphDestroy(graph))

  ! Graph 2: generic node parameters.
  call hipCheck(hipGraphCreate(graph, 0))
  call hipCheck(hipGraphAddNode(node, graph, numDependencies=0_c_size_t, nodeParams=memset_node_params(dD, 6)))
  call hipCheck(hipGraphNodeSetParams(node, memset_node_params(dD, 7)))
  ip%errNode_out = c_null_ptr
  ip%flags = int(hipGraphInstantiateFlagUpload, c_int64_t)
  ip%result_out = -1
  ip%uploadStream = stream
  call hipCheck(hipGraphInstantiateWithParams(gexec, graph, ip))
  if (ip%result_out /= hipGraphInstantiateSuccess) then
     write(*,*) "FAILED! hipGraphInstantiateWithParams result ", ip%result_out
     call exit(1)
  end if
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dD, 7, "hipGraphAddNode + hipGraphNodeSetParams")
  call hipCheck(hipGraphExecNodeSetParams(gexec, node, memset_node_params(dD, 8)))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dD, 8, "hipGraphExecNodeSetParams")
  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))

  ! Graph 3: update of an executable graph from its graph.
  call hipCheck(hipGraphCreate(graph, 0))
  mp = memset_params(dD, 9)
  call hipCheck(hipGraphAddMemsetNode(node, graph, numDependencies=0_c_size_t, pMemsetParams=mp))
  call hipCheck(hipGraphInstantiate(gexec, graph, errnode, c_null_ptr, 0_c_size_t))
  mp = memset_params(dD, 10)
  call hipCheck(hipGraphMemsetNodeSetParams(node, mp))
  update_result = -1
  call hipCheck(hipGraphExecUpdate(gexec, graph, errnode, update_result))
  if (update_result /= hipGraphExecUpdateSuccess) then
     write(*,*) "FAILED! hipGraphExecUpdate result ", update_result
     call exit(1)
  end if
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dD, 10, "hipGraphExecUpdate")
  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))

  ! Graph 4: 3-D memcpy node parameters.
  call hipCheck(hipGraphCreate(graph, 0))
  cp = copy_params(s1, dF)
  call hipCheck(hipGraphAddMemcpyNode(node, graph, numDependencies=0_c_size_t, pCopyParams=cp))
  call hipCheck(hipGraphMemcpyNodeGetParams(node, cp_out))
  if (.not. c_associated(cp_out%srcPtr%ptr, s1) .or. .not. c_associated(cp_out%dstPtr%ptr, dF) &
      .or. cp_out%extent%width /= nbytes .or. cp_out%kind /= hipMemcpyDeviceToDevice) then
     write(*,*) "FAILED! hipGraphMemcpyNodeGetParams returned other parameters"
     call exit(1)
  end if
  cp = copy_params(s2, dF)
  call hipCheck(hipGraphMemcpyNodeSetParams(node, cp))
  call hipCheck(hipGraphMemcpyNodeGetParams(node, cp_out))
  if (.not. c_associated(cp_out%srcPtr%ptr, s2)) then
     write(*,*) "FAILED! hipGraphMemcpyNodeSetParams did not change the source"
     call exit(1)
  end if
  call hipCheck(hipGraphInstantiate(gexec, graph, errnode, c_null_ptr, 0_c_size_t))
  cp = copy_params(s3, dF)
  call hipCheck(hipGraphExecMemcpyNodeSetParams(gexec, node, cp))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dF, 23, "hipGraphExecMemcpyNodeSetParams")
  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))

  ! Graph 5: driver-style memset node.
  call hipCheck(hipGraphCreate(graph, 0))
  mp = memset_params(dD, 30)
  call hipCheck(hipDrvGraphAddMemsetNode(node, graph, numDependencies=0_c_size_t, memsetParams=mp, ctx=c_null_ptr))
  call hipCheck(hipGraphInstantiate(gexec, graph, errnode, c_null_ptr, 0_c_size_t))
  mp = memset_params(dD, 31)
  call hipCheck(hipDrvGraphExecMemsetNodeSetParams(gexec, node, mp, c_null_ptr))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_bytes(dD, 31, "hipDrvGraphExecMemsetNodeSetParams")
  call hipCheck(hipGraphExecDestroy(gexec))

  ! User object: 1 reference at creation, +1, +1 for the graph, -1, -2.
  call hipCheck(hipUserObjectCreate(uobj, c_loc(destroyed), c_funloc(user_object_destroy), 1, &
                                    hipUserObjectNoDestructorSync))
  call hipCheck(hipUserObjectRetain(uobj, 1))
  call hipCheck(hipGraphRetainUserObject(graph, uobj, 1, 0))
  call hipCheck(hipGraphReleaseUserObject(graph, uobj, 1))
  if (destroyed /= 0) then
     write(*,*) "FAILED! the user object was destroyed while still referenced"
     call exit(1)
  end if
  call hipCheck(hipUserObjectRelease(uobj, 2))
  call hipCheck(hipDeviceSynchronize())
  if (destroyed > 1) then
     write(*,*) "FAILED! the user object destructor ran ", destroyed, " times (expected at most 1)"
     call exit(1)
  end if
  call hipCheck(hipGraphDestroy(graph))

  ! Graph allocation freed by a driver-style free node.
  pools = 0
  call hipCheck(hipDeviceGetAttribute(pools, hipDeviceAttributeMemoryPoolsSupported, 0))
  if (pools /= 0) then
     call hipCheck(hipGraphCreate(graph, 0))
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
     call hipCheck(hipGraphAddMemAllocNode(node, graph, numDependencies=0_c_size_t, pNodeParams=ap))
     call hipCheck(hipDrvGraphAddMemFreeNode(node2, graph, [node], 1_c_size_t, ap%dptr))
     count = 0
     call hipCheck(hipGraphGetNodes(graph, numNodes=count))
     if (count /= 2) then
        write(*,*) "FAILED! allocation graph has ", count, " nodes (expected 2)"
        call exit(1)
     end if
     call hipCheck(hipGraphInstantiate(gexec, graph, errnode, c_null_ptr, 0_c_size_t))
     call hipCheck(hipGraphLaunch(gexec, stream))
     call hipCheck(hipStreamSynchronize(stream))
     call hipCheck(hipGraphExecDestroy(gexec))
     call hipCheck(hipGraphDestroy(graph))
  end if

  call hipCheck(hipFree(dA))
  call hipCheck(hipFree(dB))
  call hipCheck(hipFree(dC))
  call hipCheck(hipFree(dD))
  call hipCheck(hipFree(s1))
  call hipCheck(hipFree(s2))
  call hipCheck(hipFree(s3))
  call hipCheck(hipFree(dF))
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

  ! The same memset as a generic node: hipMemsetParams is the union member.
  function memset_node_params(dst, value) result(p)
    type(c_ptr), intent(in) :: dst
    integer, intent(in) :: value
    type(hipGraphNodeParams) :: p
    p%type = hipGraphNodeTypeMemset
    p%reserved0 = 0
    p%anonymous_union = 0
    p%anonymous_union(1:6) = transfer(memset_params(dst, value), 0_c_int64_t, 6)
    p%reserved2 = 0
  end function

  ! A device-to-device copy of the whole buffer as a 1 x 1 3-D copy.
  function copy_params(src, dst) result(p)
    type(c_ptr), intent(in) :: src, dst
    type(hipMemcpy3DParms) :: p
    p%srcArray = c_null_ptr
    p%srcPos = hipPos(0, 0, 0)
    p%srcPtr = hipPitchedPtr(src, nbytes, nbytes, 1)
    p%dstArray = c_null_ptr
    p%dstPos = hipPos(0, 0, 0)
    p%dstPtr = hipPitchedPtr(dst, nbytes, nbytes, 1)
    p%extent = hipExtent(nbytes, 1, 1)
    p%kind = hipMemcpyDeviceToDevice
  end function

  logical function has(nodes, nnodes, target_node)
    type(c_ptr), intent(in) :: nodes(:)
    integer(c_size_t), intent(in) :: nnodes
    type(c_ptr), intent(in) :: target_node
    integer :: k
    has = .false.
    do k = 1, int(nnodes)
       if (c_associated(nodes(k), target_node)) has = .true.
    end do
  end function

  logical function has_edge(a, b)
    type(c_ptr), intent(in) :: a, b
    integer :: k
    has_edge = .false.
    do k = 1, int(count)
       if (c_associated(from(k), a) .and. c_associated(to(k), b)) has_edge = .true.
    end do
  end function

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

end program hip_graph_node_variants

! User object destructor: increments the integer counter passed as user data.
subroutine user_object_destroy(userData) bind(c)
  use iso_c_binding
  implicit none
  type(c_ptr), value :: userData
  integer(c_int), pointer :: counter
  call c_f_pointer(userData, counter)
  counter = counter + 1
end subroutine
