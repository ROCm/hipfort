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
! HIP runtime kernel launches, function attributes and kernel graph nodes
! (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! symbol_kernel.cpp, linked in, defines hipfort_scale(out, factor, n), which
! writes out(i) = factor * hipfort_dvar(i). The device global holds 1 .. 16.
! The kernel is launched with hipLaunchKernel, hipLaunchKernel_spt,
! hipLaunchKernelExC, hipExtLaunchKernel (with start and stop events),
! hipLaunchCooperativeKernel_spt (when the device supports cooperative
! launches) and hipConfigureCall + hipSetupArgument + hipLaunchByPtr, each with
! its own factor, and every result is checked on the host.
!
! hipGetFuncBySymbol gives the function behind the host stub: hipKernelNameRef
! and hipKernelNameRefByPtr must both name it hipfort_scale.
! hipFuncSetCacheConfig and hipFuncSetSharedMemConfig must accept the defaults.
! hipFuncSetAttribute sets the maximum dynamic shared memory to 1024 bytes:
! hipFuncGetAttributes reads it back, and
! hipOccupancyAvailableDynamicSMemPerBlock then reports at most 1024 bytes for
! a single block (rounded down to the LDS allocation granularity, which is
! larger than 1024 bytes on some GPUs, so 0 is valid). hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags with the
! default flag must agree with hipOccupancyMaxActiveBlocksPerMultiprocessor.
!
! In a graph, hipGraphKernelNodeGetParams reads back the launch geometry of a
! kernel node, hipGraphKernelNodeSetParams changes its factor,
! hipGraphKernelNodeSetAttribute and hipGraphKernelNodeGetAttribute set and read
! the priority, and hipGraphKernelNodeCopyAttributes copies it to a second
! kernel node. Both nodes run and their outputs are checked.
!!!!!!!!!!!!!!
!
program hip_launch_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  interface
     subroutine hipfort_scale(out, factor, n) bind(c, name="hipfort_scale")
       import :: c_ptr, c_double, c_int
       implicit none
       type(c_ptr), value :: out
       real(c_double), value :: factor
       integer(c_int), value :: n
     end subroutine hipfort_scale
     function hipfort_dvar_symbol() bind(c, name="hipfort_dvar_symbol")
       import :: c_ptr
       implicit none
       type(c_ptr) :: hipfort_dvar_symbol
     end function hipfort_dvar_symbol
  end interface

  integer, parameter :: n = 16
  integer(c_size_t), parameter :: nbytes = 8 * n

  real(c_double), target :: hvar(n), hout(n)
  real(c_double), target :: factor, factor2
  integer(c_int), target :: nn
  type(c_ptr), target :: dout = c_null_ptr, dout2 = c_null_ptr
  type(c_ptr), target :: args(3), args2(3)
  type(c_ptr) :: kernel = c_null_ptr, func = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: ev_start = c_null_ptr, ev_stop = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, ka = c_null_ptr, kb = c_null_ptr
  type(c_funptr) :: kfun
  type(dim3) :: grid, block
  type(hipLaunchConfig_t) :: config
  type(hipFuncAttributes) :: fattr
  type(hipKernelNodeParams) :: kp, kq
  integer(c_int), target :: aval(16)
  integer(c_int) :: coop, nb, nb_flags
  integer(c_size_t) :: dsmem
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_launch_variants' (Fortran 2003 interfaces) - "

  call hipCheck(hipSetDevice(0))

  do i = 1, n
     hvar(i) = real(i, c_double)
  end do
  call hipCheck(hipMemcpyToSymbol(hipfort_dvar_symbol(), c_loc(hvar), nbytes, 0_c_size_t, &
                                  hipMemcpyHostToDevice))

  ! The launch API takes the host stub as a type(c_ptr). Convert through a
  ! variable (see cooperative_launch.f03).
  kfun = c_funloc(hipfort_scale)
  kernel = transfer(kfun, kernel)

  call hipCheck(hipMalloc(dout, nbytes))
  call hipCheck(hipMalloc(dout2, nbytes))
  call hipCheck(hipStreamCreate(stream))
  nn = n
  args(1) = c_loc(dout)
  args(2) = c_loc(factor)
  args(3) = c_loc(nn)
  grid = dim3(1, 1, 1)
  block = dim3(n, 1, 1)

  ! hipLaunchKernel
  factor = 2
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipLaunchKernel(kernel, grid, block, args, 0_c_size_t, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipLaunchKernel", dout, 2.0_c_double)

  ! hipLaunchKernel_spt on the per-thread default stream
  factor = 3
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipLaunchKernel_spt(kernel, grid, block, args, 0_c_size_t, c_null_ptr))
  call hipCheck(hipDeviceSynchronize())
  call check("hipLaunchKernel_spt", dout, 3.0_c_double)

  ! hipLaunchKernelExC, no launch attributes
  factor = 4
  call hipCheck(hipMemset(dout, 0, nbytes))
  config%gridDim = grid
  config%blockDim = block
  config%dynamicSmemBytes = 0
  config%stream = stream
  config%attrs = c_null_ptr
  config%numAttrs = 0
  call hipCheck(hipLaunchKernelExC(config, kernel, args))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipLaunchKernelExC", dout, 4.0_c_double)

  ! hipExtLaunchKernel, waited on through its stop event
  factor = 5
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipEventCreate(ev_start))
  call hipCheck(hipEventCreate(ev_stop))
  call hipCheck(hipExtLaunchKernel(kernel, grid, block, args, 0_c_size_t, stream, ev_start, ev_stop, 0))
  call hipCheck(hipEventSynchronize(ev_stop))
  call check("hipExtLaunchKernel", dout, 5.0_c_double)
  call hipCheck(hipEventDestroy(ev_start))
  call hipCheck(hipEventDestroy(ev_stop))

  ! hipLaunchCooperativeKernel_spt: one block is always co-resident
  call hipCheck(hipDeviceGetAttribute(coop, hipDeviceAttributeCooperativeLaunch, 0))
  if (coop /= 0) then
     factor = 6
     call hipCheck(hipMemset(dout, 0, nbytes))
     call hipCheck(hipLaunchCooperativeKernel_spt(kernel, grid, block, args, 0_c_int32_t, c_null_ptr))
     call hipCheck(hipDeviceSynchronize())
     call check("hipLaunchCooperativeKernel_spt", dout, 6.0_c_double)
  end if

  ! The legacy launch: configure, push the arguments at their offsets, launch
  factor = 7
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipConfigureCall(grid, block, 0_c_size_t, c_null_ptr))
  call hipCheck(hipSetupArgument(c_loc(dout), 8_c_size_t, 0_c_size_t))
  call hipCheck(hipSetupArgument(c_loc(factor), 8_c_size_t, 8_c_size_t))
  call hipCheck(hipSetupArgument(c_loc(nn), 4_c_size_t, 16_c_size_t))
  call hipCheck(hipLaunchByPtr(kernel))
  call hipCheck(hipDeviceSynchronize())
  call check("hipConfigureCall + hipSetupArgument + hipLaunchByPtr", dout, 7.0_c_double)

  ! The function behind the stub, and its name
  call hipCheck(hipGetFuncBySymbol(func, kernel))
  if (.not. c_associated(func)) then
     write(*,*) "FAILED! hipGetFuncBySymbol returned a null function"
     call exit(1)
  end if
  call check_name("hipKernelNameRef", hipKernelNameRef(func))
  call check_name("hipKernelNameRefByPtr", hipKernelNameRefByPtr(kernel, stream))

  ! Function attributes
  call hipCheck(hipFuncSetCacheConfig(kernel, hipFuncCachePreferNone))
  call hipCheck(hipFuncSetSharedMemConfig(kernel, hipSharedMemBankSizeDefault))
  call hipCheck(hipFuncSetAttribute(kernel, hipFuncAttributeMaxDynamicSharedMemorySize, 1024))
  call hipCheck(hipFuncGetAttributes(fattr, kernel))
  if (fattr%maxDynamicSharedSizeBytes /= 1024) then
     write(*,*) "FAILED! hipFuncGetAttributes max dynamic shared size = ", fattr%maxDynamicSharedSizeBytes, &
                " expected 1024"
     call exit(1)
  end if
  if (fattr%maxThreadsPerBlock < n) then
     write(*,*) "FAILED! hipFuncGetAttributes max threads per block = ", fattr%maxThreadsPerBlock
     call exit(1)
  end if

  ! Occupancy: the result is capped by the 1024 dynamic bytes the attribute
  ! allows, then rounded down to the LDS allocation granularity of the GPU.
  dsmem = huge(dsmem)
  call hipCheck(hipOccupancyAvailableDynamicSMemPerBlock(dsmem, c_funloc(hipfort_scale), 1, 64))
  if (dsmem > 1024) then
     write(*,*) "FAILED! hipOccupancyAvailableDynamicSMemPerBlock returned ", dsmem, " expected at most 1024"
     call exit(1)
  end if
  nb = 0
  nb_flags = 0
  call hipCheck(hipOccupancyMaxActiveBlocksPerMultiprocessor(nb, c_funloc(hipfort_scale), 64, 0_c_size_t))
  call hipCheck(hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags(nb_flags, c_funloc(hipfort_scale), 64, &
                                                                      0_c_size_t, hipOccupancyDefault))
  if (nb_flags <= 0 .or. nb_flags /= nb) then
     write(*,*) "FAILED! hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags returned ", nb_flags, &
                " expected ", nb
     call exit(1)
  end if

  ! Kernel graph nodes
  factor = 8
  factor2 = 9
  args2(1) = c_loc(dout2)
  args2(2) = c_loc(factor2)
  args2(3) = c_loc(nn)
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipMemset(dout2, 0, nbytes))
  call hipCheck(hipGraphCreate(graph, 0))
  kp%func = kernel
  kp%gridDim = grid
  kp%blockDim = block
  kp%sharedMemBytes = 0
  kp%kernelParams = c_loc(args2(1))
  kp%extra = c_null_ptr
  call hipCheck(hipGraphAddKernelNode(ka, graph, numDependencies=0_c_size_t, pNodeParams=kp))
  call hipCheck(hipGraphAddKernelNode(kb, graph, numDependencies=0_c_size_t, pNodeParams=kp))

  call hipCheck(hipGraphKernelNodeGetParams(ka, kq))
  if (kq%gridDim%x /= 1 .or. kq%blockDim%x /= n .or. kq%blockDim%y /= 1 .or. kq%sharedMemBytes /= 0) then
     write(*,*) "FAILED! hipGraphKernelNodeGetParams grid ", kq%gridDim%x, " block ", kq%blockDim%x, &
                kq%blockDim%y, " shared ", kq%sharedMemBytes
     call exit(1)
  end if
  ! Node a now writes factor * var to dout, node b keeps factor2 * var in dout2
  kp%kernelParams = c_loc(args(1))
  call hipCheck(hipGraphKernelNodeSetParams(ka, kp))

  ! Priority: set on node a, read back, default on node b, then copied to it
  aval = 0
  aval(1) = -1
  call hipCheck(hipGraphKernelNodeSetAttribute(ka, hipLaunchAttributePriority, c_loc(aval)))
  aval = 99
  call hipCheck(hipGraphKernelNodeGetAttribute(ka, hipLaunchAttributePriority, c_loc(aval)))
  if (aval(1) /= -1) then
     write(*,*) "FAILED! hipGraphKernelNodeGetAttribute priority = ", aval(1), " expected -1"
     call exit(1)
  end if
  aval = 99
  call hipCheck(hipGraphKernelNodeGetAttribute(kb, hipLaunchAttributePriority, c_loc(aval)))
  if (aval(1) /= 0) then
     write(*,*) "FAILED! default kernel node priority = ", aval(1), " expected 0"
     call exit(1)
  end if
  call hipCheck(hipGraphKernelNodeCopyAttributes(ka, kb))
  aval = 99
  call hipCheck(hipGraphKernelNodeGetAttribute(kb, hipLaunchAttributePriority, c_loc(aval)))
  if (aval(1) /= -1) then
     write(*,*) "FAILED! hipGraphKernelNodeCopyAttributes left priority ", aval(1), " expected -1"
     call exit(1)
  end if

  call hipCheck(hipGraphInstantiate(gexec, graph, c_null_ptr, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipGraphKernelNodeSetParams", dout, 8.0_c_double)
  call check("hipGraphAddKernelNode", dout2, 9.0_c_double)

  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))
  call hipCheck(hipStreamDestroy(stream))
  call hipCheck(hipFree(dout))
  call hipCheck(hipFree(dout2))

  write(*,*) "PASSED!"

contains

  subroutine check(what, buf, f)
    character(len=*), intent(in) :: what
    type(c_ptr), intent(in) :: buf
    real(c_double), intent(in) :: f
    integer :: j
    hout = 0
    call hipCheck(hipMemcpy(c_loc(hout), buf, nbytes, hipMemcpyDeviceToHost))
    do j = 1, n
       if (hout(j) /= f * hvar(j)) then
          write(*,*) "FAILED! ", what, ": out(", j, ") = ", hout(j), " expected ", f * hvar(j)
          call exit(1)
       end if
    end do
  end subroutine check

  ! The C string at p must read hipfort_scale
  subroutine check_name(what, p)
    character(len=*), intent(in) :: what
    type(c_ptr), intent(in) :: p
    character(len=*), parameter :: expected = "hipfort_scale"
    character(kind=c_char), pointer :: s(:)
    integer :: j
    if (.not. c_associated(p)) then
       write(*,*) "FAILED! ", what, " returned a null name"
       call exit(1)
    end if
    call c_f_pointer(p, s, [len(expected) + 1])
    do j = 1, len(expected)
       if (s(j) /= expected(j:j)) then
          write(*,*) "FAILED! ", what, " does not return ", expected
          call exit(1)
       end if
    end do
    if (s(len(expected) + 1) /= c_null_char) then
       write(*,*) "FAILED! ", what, " returns a longer name than ", expected
       call exit(1)
    end if
  end subroutine check_name

end program hip_launch_variants
