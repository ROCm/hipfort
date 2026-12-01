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
! HIP runtime create and destroy routines (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! Exercises hipCreateChannelDesc, hipMemPoolCreate and hipMemPoolDestroy,
! hipGraphDebugDotPrint, hipGraphDestroyNode and hipUserObjectCreate.
!
! The channel descriptor must hold the fields it was built from. The pool must
! give the owning device read/write access. The graph gets one empty node, is
! written to a DOT file (removed afterwards), then the node is destroyed and the
! node count must drop from 1 to 0. The user object is created with one
! reference and released with hipUserObjectRelease.
!!!!!!!!!!!!!!
!
program object_create_destroy
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  ! Explicit interface for the external bind(c) destructor so c_funloc can see it.
  interface
    subroutine user_object_destroy(userData) bind(c)
      use iso_c_binding
      implicit none
      type(c_ptr), value :: userData
    end subroutine
  end interface

  character(len=*), parameter :: dotfile = "hipfort_object_create_destroy.dot"
  character(kind=c_char), target :: cpath(len(dotfile)+1)
  type(hipChannelFormatDesc) :: chdesc
  type(hipMemPoolProps) :: props
  type(hipMemLocation) :: location
  integer(kind(hipMemAccessFlagsProtNone)) :: flags
  type(c_ptr) :: pool = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr
  type(c_ptr) :: node = c_null_ptr
  type(c_ptr) :: uobj = c_null_ptr
  integer(c_size_t), target :: numnodes
  integer(c_int), target :: counter = 0
  integer(c_int) :: dotsize
  logical :: dotexists
  integer :: i

  write(*,"(a)",advance="no") &
    "-- Running test 'hip object_create_destroy' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  ! 1. A one-channel 32-bit float descriptor, returned by value.
  chdesc = hipCreateChannelDesc(32, 0, 0, 0, hipChannelFormatKindFloat)
  if (chdesc%x /= 32 .or. chdesc%y /= 0 .or. chdesc%z /= 0 .or. chdesc%w /= 0 .or. &
      chdesc%f /= hipChannelFormatKindFloat) then
     write(*,*) "FAILED! hipCreateChannelDesc returned ", chdesc%x, chdesc%y, chdesc%z, &
                chdesc%w, chdesc%f
     call exit(1)
  end if

  ! 2. An explicit pinned pool on device 0, with no export handle.
  props%allocType = hipMemAllocationTypePinned
  props%handleTypes = hipMemHandleTypeNone
  props%location%type = hipMemLocationTypeDevice
  props%location%id = 0
  props%win32SecurityAttributes = c_null_ptr
  props%maxSize = 0_c_size_t
  props%reserved = c_null_char
  call hipCheck(hipMemPoolCreate(pool, props))
  if (.not. c_associated(pool)) then
     write(*,*) "FAILED! hipMemPoolCreate returned a null pool"
     call exit(1)
  end if
  location%type = hipMemLocationTypeDevice
  location%id = 0
  flags = -1
  call hipCheck(hipMemPoolGetAccess(flags, pool, location))
  if (flags /= hipMemAccessFlagsProtReadWrite) then
     write(*,*) "FAILED! hipMemPoolGetAccess on the new pool reported ", flags
     call exit(1)
  end if
  call hipCheck(hipMemPoolDestroy(pool))

  ! 3. A graph with one empty node, printed to a DOT file.
  call hipCheck(hipGraphCreate(graph, 0))
  call hipCheck(hipGraphAddEmptyNode(node, graph, c_null_ptr, 0_c_size_t))
  if (.not. c_associated(node)) then
     write(*,*) "FAILED! hipGraphAddEmptyNode returned a null node"
     call exit(1)
  end if

  do i = 1, len(dotfile)
     cpath(i) = dotfile(i:i)
  end do
  cpath(len(dotfile)+1) = c_null_char
  call hipCheck(hipGraphDebugDotPrint(graph, c_loc(cpath(1)), hipGraphDebugDotFlagsVerbose))
  inquire(file=dotfile, exist=dotexists, size=dotsize)
  if (.not. dotexists .or. dotsize == 0) then
     write(*,*) "FAILED! hipGraphDebugDotPrint wrote no file (size ", dotsize, ")"
     call exit(1)
  end if
  open(unit=42, file=dotfile, status="old")
  close(42, status="delete")

  ! 4. Destroying the node leaves the graph empty.
  numnodes = 0
  call hipCheck(hipGraphGetNodes(graph, c_null_ptr, c_loc(numnodes)))
  if (numnodes /= 1) then
     write(*,*) "FAILED! graph node count before hipGraphDestroyNode =", numnodes
     call exit(1)
  end if
  call hipCheck(hipGraphDestroyNode(node))
  call hipCheck(hipGraphGetNodes(graph, c_null_ptr, c_loc(numnodes)))
  if (numnodes /= 0) then
     write(*,*) "FAILED! graph node count after hipGraphDestroyNode =", numnodes
     call exit(1)
  end if
  call hipCheck(hipGraphDestroy(graph))

  ! 5. A user object with one reference. The runtime may run the destructor
  ! later on its own thread, so the counter is not checked.
  call hipCheck(hipUserObjectCreate(uobj, c_loc(counter), c_funloc(user_object_destroy), &
                                    1, hipUserObjectNoDestructorSync))
  if (.not. c_associated(uobj)) then
     write(*,*) "FAILED! hipUserObjectCreate returned a null object"
     call exit(1)
  end if
  call hipCheck(hipUserObjectRelease(uobj, 1))
  call hipCheck(hipDeviceSynchronize())

  write(*,*) "PASSED!"

end program object_create_destroy

! hipHostFn_t: void (*)(void* userData)
subroutine user_object_destroy(userData) bind(c)
  use iso_c_binding
  implicit none
  type(c_ptr), value :: userData
  integer(c_int), pointer :: counter
  call c_f_pointer(userData, counter)
  counter = counter + 1
end subroutine user_object_destroy
