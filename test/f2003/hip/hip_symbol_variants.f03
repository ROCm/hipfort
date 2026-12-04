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
! HIP runtime copies to and from a device symbol (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! symbol_kernel.cpp, linked in, defines the 16-double device global
! hipfort_dvar; hipfort_dvar_symbol returns its host address, the symbol the
! runtime takes. The test checks hipGetSymbolSize (128 bytes) and
! hipGetSymbolAddress, then copies known values to and from the symbol with
! hipMemcpyToSymbol and hipMemcpyFromSymbol, their Async forms (the upper half
! at a 64-byte offset) and the four _spt forms, reading the symbol back on the
! host each time. A graph then copies a device buffer into the symbol and the
! symbol into a second buffer (hipGraphAddMemcpyNodeToSymbol and
! hipGraphAddMemcpyNodeFromSymbol); both nodes are retargeted in the graph
! (hipGraphMemcpyNodeSetParams{To,From}Symbol) and in the instantiated graph
! (hipGraphExecMemcpyNodeSetParams{To,From}Symbol), and each run is checked.
!!!!!!!!!!!!!!
!
program hip_symbol_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums

  implicit none

  interface
     function hipfort_dvar_symbol() bind(c, name="hipfort_dvar_symbol")
       import :: c_ptr
       implicit none
       type(c_ptr) :: hipfort_dvar_symbol
     end function hipfort_dvar_symbol
  end interface

  integer, parameter :: n = 16
  integer(c_size_t), parameter :: nbytes = 8 * n, half = 8 * (n / 2)

  real(c_double), target :: h1(n), h2(n), h3(n), back(n)
  type(c_ptr) :: sym = c_null_ptr, dptr = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: dsrc = c_null_ptr, dsrc2 = c_null_ptr, dsrc3 = c_null_ptr
  type(c_ptr) :: ddst = c_null_ptr, ddst2 = c_null_ptr, ddst3 = c_null_ptr
  type(c_ptr) :: graph = c_null_ptr, gexec = c_null_ptr, gexec2 = c_null_ptr
  type(c_ptr) :: nto = c_null_ptr, nfrom = c_null_ptr
  integer(c_size_t) :: symsize
  integer :: i

  write(*,"(a)",advance="no") "-- Running test 'hip_symbol_variants' (Fortran 2003 interfaces) - "

  do i = 1, n
     h1(i) = real(i, c_double)
     h2(i) = real(100 + i, c_double)
     h3(i) = real(-i, c_double)
  end do

  call hipCheck(hipSetDevice(0))
  sym = hipfort_dvar_symbol()

  symsize = 0
  call hipCheck(hipGetSymbolSize(symsize, sym))
  if (symsize /= nbytes) then
     write(*,*) "FAILED! hipGetSymbolSize returned ", symsize, " expected ", nbytes
     call exit(1)
  end if
  call hipCheck(hipGetSymbolAddress(dptr, sym))
  if (.not. c_associated(dptr)) then
     write(*,*) "FAILED! hipGetSymbolAddress returned a null pointer"
     call exit(1)
  end if

  ! Synchronous copies; the device address of the symbol must see them too
  call hipCheck(hipMemcpyToSymbol(sym, c_loc(h1), nbytes, 0_c_size_t, hipMemcpyHostToDevice))
  back = 0
  call hipCheck(hipMemcpy(c_loc(back), dptr, nbytes, hipMemcpyDeviceToHost))
  call check("hipMemcpyToSymbol + hipGetSymbolAddress", h1)
  back = 0
  call hipCheck(hipMemcpyFromSymbol(c_loc(back), sym, nbytes, 0_c_size_t, hipMemcpyDeviceToHost))
  call check("hipMemcpyFromSymbol", h1)

  ! Asynchronous copies on a stream: the upper half only, at a byte offset
  call hipCheck(hipStreamCreate(stream))
  call hipCheck(hipMemcpyToSymbolAsync(sym, c_loc(h2(n/2 + 1)), half, half, hipMemcpyHostToDevice, stream))
  back = 0
  call hipCheck(hipMemcpyFromSymbolAsync(c_loc(back), sym, nbytes, 0_c_size_t, hipMemcpyDeviceToHost, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check("hipMemcpy{To,From}SymbolAsync", [h1(1:n/2), h2(n/2+1:n)])

  ! Per-thread default stream forms
  call hipCheck(hipMemcpyToSymbol_spt(sym, c_loc(h3), nbytes, 0_c_size_t, hipMemcpyHostToDevice))
  back = 0
  call hipCheck(hipMemcpyFromSymbol_spt(c_loc(back), sym, nbytes, 0_c_size_t, hipMemcpyDeviceToHost))
  call check("hipMemcpy{To,From}Symbol_spt", h3)
  call hipCheck(hipMemcpyToSymbolAsync_spt(sym, c_loc(h2), nbytes, 0_c_size_t, hipMemcpyHostToDevice, c_null_ptr))
  back = 0
  call hipCheck(hipMemcpyFromSymbolAsync_spt(c_loc(back), sym, nbytes, 0_c_size_t, hipMemcpyDeviceToHost, &
                                             c_null_ptr))
  call hipCheck(hipDeviceSynchronize())
  call check("hipMemcpy{To,From}SymbolAsync_spt", h2)

  ! Graph: dsrc -> symbol -> ddst
  call hipCheck(hipMalloc(dsrc, nbytes))
  call hipCheck(hipMalloc(dsrc2, nbytes))
  call hipCheck(hipMalloc(dsrc3, nbytes))
  call hipCheck(hipMalloc(ddst, nbytes))
  call hipCheck(hipMalloc(ddst2, nbytes))
  call hipCheck(hipMalloc(ddst3, nbytes))
  call hipCheck(hipMemcpy(dsrc, c_loc(h1), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dsrc2, c_loc(h3), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dsrc3, c_loc(h2), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipMemset(ddst, 0, nbytes))
  call hipCheck(hipMemset(ddst2, 0, nbytes))
  call hipCheck(hipMemset(ddst3, 0, nbytes))
  ! Clear the symbol so a node that never runs cannot pass
  back = 0
  call hipCheck(hipMemcpyToSymbol(sym, c_loc(back), nbytes, 0_c_size_t, hipMemcpyHostToDevice))

  call hipCheck(hipGraphCreate(graph, 0))
  call hipCheck(hipGraphAddMemcpyNodeToSymbol(nto, graph, numDependencies=0_c_size_t, symbol=sym, src=dsrc, &
                                              count=nbytes, offset=0_c_size_t, myKind=hipMemcpyDeviceToDevice))
  call hipCheck(hipGraphAddMemcpyNodeFromSymbol(nfrom, graph, [nto], 1_c_size_t, ddst, sym, nbytes, 0_c_size_t, &
                                                hipMemcpyDeviceToDevice))
  call hipCheck(hipGraphInstantiate(gexec, graph, c_null_ptr, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_device("hipGraphAddMemcpyNode{To,From}Symbol", ddst, h1)

  ! Retarget the nodes in the graph, then instantiate it again
  call hipCheck(hipGraphMemcpyNodeSetParamsToSymbol(nto, sym, dsrc2, nbytes, 0_c_size_t, hipMemcpyDeviceToDevice))
  call hipCheck(hipGraphMemcpyNodeSetParamsFromSymbol(nfrom, ddst2, sym, nbytes, 0_c_size_t, &
                                                      hipMemcpyDeviceToDevice))
  call hipCheck(hipGraphInstantiate(gexec2, graph, c_null_ptr, c_null_ptr, 0_c_size_t))
  call hipCheck(hipGraphLaunch(gexec2, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_device("hipGraphMemcpyNodeSetParams{To,From}Symbol", ddst2, h3)

  ! Retarget the nodes of the first instantiated graph
  call hipCheck(hipGraphExecMemcpyNodeSetParamsToSymbol(gexec, nto, sym, dsrc3, nbytes, 0_c_size_t, &
                                                        hipMemcpyDeviceToDevice))
  call hipCheck(hipGraphExecMemcpyNodeSetParamsFromSymbol(gexec, nfrom, ddst3, sym, nbytes, 0_c_size_t, &
                                                          hipMemcpyDeviceToDevice))
  call hipCheck(hipGraphLaunch(gexec, stream))
  call hipCheck(hipStreamSynchronize(stream))
  call check_device("hipGraphExecMemcpyNodeSetParams{To,From}Symbol", ddst3, h2)

  call hipCheck(hipGraphExecDestroy(gexec2))
  call hipCheck(hipGraphExecDestroy(gexec))
  call hipCheck(hipGraphDestroy(graph))
  call hipCheck(hipFree(dsrc))
  call hipCheck(hipFree(dsrc2))
  call hipCheck(hipFree(dsrc3))
  call hipCheck(hipFree(ddst))
  call hipCheck(hipFree(ddst2))
  call hipCheck(hipFree(ddst3))
  call hipCheck(hipStreamDestroy(stream))

  write(*,*) "PASSED!"

contains

  subroutine check(what, expected)
    character(len=*), intent(in) :: what
    real(c_double), intent(in) :: expected(n)
    integer :: j
    do j = 1, n
       if (back(j) /= expected(j)) then
          write(*,*) "FAILED! ", what, ": element ", j, " = ", back(j), " expected ", expected(j)
          call exit(1)
       end if
    end do
  end subroutine check

  subroutine check_device(what, buf, expected)
    character(len=*), intent(in) :: what
    type(c_ptr), intent(in) :: buf
    real(c_double), intent(in) :: expected(n)
    back = 0
    call hipCheck(hipMemcpy(c_loc(back), buf, nbytes, hipMemcpyDeviceToHost))
    call check(what, expected)
  end subroutine check_device

end program hip_symbol_variants
