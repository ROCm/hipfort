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
! HIP runtime modules and libraries loaded from memory (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/HIP/en/latest/
!
! CTest passes in HIPFORT_TEST_SYMBOL_CODE_OBJECT the code object built from
! symbol_kernel.cpp: hipfort_scale(out, factor, n) writes out(i) =
! factor * hipfort_dvar(i), and hipfort_read_managed(out, n) copies the managed
! hipfort_mvar. The test reads the file into memory and:
!   - loads it with hipModuleLoadData, hipModuleLoadDataEx and
!     hipModuleLoadFatBinary. In each module, hipModuleGetGlobal must give the
!     128 bytes of hipfort_dvar, which is filled with 1 .. 16, and the kernel
!     must scale it. The first module also checks the WithFlags occupancy
!     queries against the plain ones and launches with hipDrvLaunchKernelEx.
!   - loads it with hipLibraryLoadData. hipLibraryGetKernelCount must count 2
!     kernels, and hipLibraryEnumerateKernels must list them: hipKernelGetName
!     names each and hipKernelGetLibrary returns the library.
!     hipKernelGetParamInfo gives the offsets and sizes of the three arguments
!     of hipfort_scale (0 and 8, 8 and 8, 16 and 4). hipKernelSetAttribute sets
!     its maximum dynamic shared memory, read back by hipKernelGetAttribute.
!     hipLibraryGetGlobal and hipLibraryGetManaged give the two variables, and
!     both kernels run through hipKernelGetFunction.
! Needs managed memory, else exits 77 (skipped).
!!!!!!!!!!!!!!
!
program hip_library_data_variants
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_enums
  use hipfort_types

  implicit none

  integer, parameter :: n = 16
  integer(c_size_t), parameter :: nbytes = 8 * n
  character(len=14), target :: kscale = "hipfort_scale"//c_null_char
  character(len=21), target :: kread = "hipfort_read_managed"//c_null_char
  character(len=13), target :: gname = "hipfort_dvar"//c_null_char
  character(len=13), target :: mname = "hipfort_mvar"//c_null_char

  character(len=4096) :: copath
  integer :: pathlen, u, i, ios
  integer(c_int8_t), allocatable, target :: image(:)
  integer(c_size_t) :: imsize
  real(c_double), target :: hvar(n), hman(n), hout(n)
  real(c_double), target :: factor
  integer(c_int), target :: nn
  type(c_ptr), target :: dout = c_null_ptr
  type(c_ptr), target :: args(3), rargs(2)
  type(c_ptr) :: hmod = c_null_ptr, func = c_null_ptr
  type(c_ptr) :: lib = c_null_ptr, lib2 = c_null_ptr, ks = c_null_ptr, kr = c_null_ptr
  type(c_ptr) :: gptr = c_null_ptr, mptr = c_null_ptr, nameptr = c_null_ptr
  type(c_ptr) :: kernels(2)
  type(HIP_LAUNCH_CONFIG) :: cfg
  integer(c_size_t) :: gbytes, poff, psize
  integer(c_size_t) :: expected_off(3) = [0_c_size_t, 8_c_size_t, 16_c_size_t]
  integer(c_size_t) :: expected_size(3) = [8_c_size_t, 8_c_size_t, 4_c_size_t]
  integer(c_int) :: managed, kcount, attr
  integer(c_int) :: grid0, blk0, grid1, blk1, nb0, nb1
  logical :: seen_scale, seen_read

  write(*,"(a)",advance="no") "-- Running test 'hip_library_data_variants' (Fortran 2003 interfaces) - "

  call get_environment_variable("HIPFORT_TEST_SYMBOL_CODE_OBJECT", copath, pathlen)
  if (pathlen == 0) then
     write(*,*) "FAILED! HIPFORT_TEST_SYMBOL_CODE_OBJECT is not set"
     call exit(1)
  end if

  call hipCheck(hipSetDevice(0))
  call hipCheck(hipDeviceGetAttribute(managed, hipDeviceAttributeManagedMemory, 0))
  if (managed == 0) then
     write(*,*) "SKIPPED (no managed memory: the code object holds a managed variable)"
     stop 77
  end if

  ! The whole code object in memory
  open(newunit=u, file=copath(1:pathlen), access="stream", form="unformatted", status="old", &
       action="read", iostat=ios)
  if (ios /= 0) then
     write(*,*) "FAILED! cannot open ", copath(1:pathlen)
     call exit(1)
  end if
  inquire(unit=u, size=imsize)
  allocate(image(imsize))
  read(u) image
  close(u)

  do i = 1, n
     hvar(i) = real(i, c_double)
     hman(i) = real(10 * i, c_double)
  end do
  nn = n
  call hipCheck(hipMalloc(dout, nbytes))
  args(1) = c_loc(dout)
  args(2) = c_loc(factor)
  args(3) = c_loc(nn)

  ! hipModuleLoadData, with the occupancy queries and hipDrvLaunchKernelEx
  call hipCheck(hipModuleLoadData(hmod, c_loc(image)))
  call run_module("hipModuleLoadData", 2.0_c_double)
  call hipCheck(hipModuleOccupancyMaxPotentialBlockSize(grid0, blk0, func, 0_c_size_t, 0))
  call hipCheck(hipModuleOccupancyMaxPotentialBlockSizeWithFlags(grid1, blk1, func, 0_c_size_t, 0, &
                                                                 hipOccupancyDefault))
  if (blk1 <= 0 .or. grid1 <= 0 .or. blk1 /= blk0 .or. grid1 /= grid0) then
     write(*,*) "FAILED! hipModuleOccupancyMaxPotentialBlockSizeWithFlags gave ", grid1, blk1, &
                " expected ", grid0, blk0
     call exit(1)
  end if
  call hipCheck(hipModuleOccupancyMaxActiveBlocksPerMultiprocessor(nb0, func, blk0, 0_c_size_t))
  call hipCheck(hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags(nb1, func, blk0, 0_c_size_t, &
                                                                            hipOccupancyDefault))
  if (nb1 <= 0 .or. nb1 /= nb0) then
     write(*,*) "FAILED! hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags gave ", nb1, &
                " expected ", nb0
     call exit(1)
  end if
  factor = 3
  call hipCheck(hipMemset(dout, 0, nbytes))
  cfg%gridDimX = 1
  cfg%gridDimY = 1
  cfg%gridDimZ = 1
  cfg%blockDimX = n
  cfg%blockDimY = 1
  cfg%blockDimZ = 1
  cfg%sharedMemBytes = 0
  cfg%hStream = c_null_ptr
  cfg%attrs = c_null_ptr
  cfg%numAttrs = 0
  call hipCheck(hipDrvLaunchKernelEx(cfg, func, args, c_null_ptr))
  call hipCheck(hipDeviceSynchronize())
  call check("hipDrvLaunchKernelEx", hvar, 3.0_c_double)
  call hipCheck(hipModuleUnload(hmod))

  ! hipModuleLoadDataEx, no options
  hmod = c_null_ptr
  call hipCheck(hipModuleLoadDataEx(hmod, c_loc(image), 0, c_null_ptr))
  call run_module("hipModuleLoadDataEx", 4.0_c_double)
  call hipCheck(hipModuleUnload(hmod))

  ! hipModuleLoadFatBinary: hipcc --genco writes an offload bundle
  hmod = c_null_ptr
  call hipCheck(hipModuleLoadFatBinary(hmod, c_loc(image)))
  call run_module("hipModuleLoadFatBinary", 5.0_c_double)
  call hipCheck(hipModuleUnload(hmod))

  ! hipLibraryLoadData and the kernels it holds
  call hipCheck(hipLibraryLoadData(lib, c_loc(image), c_null_ptr, numJitOptions=0, &
                                   libraryOptions=c_null_ptr, numLibraryOptions=0))
  kcount = -1
  call hipCheck(hipLibraryGetKernelCount(kcount, lib))
  if (kcount /= 2) then
     write(*,*) "FAILED! hipLibraryGetKernelCount = ", kcount, " expected 2"
     call exit(1)
  end if
  kernels = c_null_ptr
  call hipCheck(hipLibraryEnumerateKernels(kernels, 2, lib))
  seen_scale = .false.
  seen_read = .false.
  do i = 1, 2
     call hipCheck(hipKernelGetName(nameptr, kernels(i)))
     if (cstring_is(nameptr, "hipfort_scale")) seen_scale = .true.
     if (cstring_is(nameptr, "hipfort_read_managed")) seen_read = .true.
     lib2 = c_null_ptr
     call hipCheck(hipKernelGetLibrary(lib2, kernels(i)))
     if (.not. c_associated(lib2, lib)) then
        write(*,*) "FAILED! hipKernelGetLibrary did not return the library of kernel ", i
        call exit(1)
     end if
  end do
  if (.not. (seen_scale .and. seen_read)) then
     write(*,*) "FAILED! hipKernelGetName on the enumerated kernels: hipfort_scale ", seen_scale, &
                ", hipfort_read_managed ", seen_read
     call exit(1)
  end if

  call hipCheck(hipLibraryGetKernel(ks, lib, c_loc(kscale)))
  do i = 1, 3
     poff = 99
     psize = 99
     call hipCheck(hipKernelGetParamInfo(ks, int(i - 1, c_size_t), poff, psize))
     if (poff /= expected_off(i) .or. psize /= expected_size(i)) then
        write(*,*) "FAILED! hipKernelGetParamInfo(", i - 1, ") offset ", poff, " size ", psize, &
                   " expected ", expected_off(i), expected_size(i)
        call exit(1)
     end if
  end do
  call hipCheck(hipKernelSetAttribute(HIP_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES, 512, ks, 0))
  attr = -1
  call hipCheck(hipKernelGetAttribute(attr, HIP_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES, ks, 0))
  if (attr /= 512) then
     write(*,*) "FAILED! hipKernelSetAttribute: max dynamic shared size = ", attr, " expected 512"
     call exit(1)
  end if

  ! The device global, through the library
  gbytes = 0
  call hipCheck(hipLibraryGetGlobal(gptr, gbytes, lib, c_loc(gname)))
  if (gbytes /= nbytes .or. .not. c_associated(gptr)) then
     write(*,*) "FAILED! hipLibraryGetGlobal returned ", gbytes, " bytes, expected ", nbytes
     call exit(1)
  end if
  call hipCheck(hipMemcpy(gptr, c_loc(hvar), nbytes, hipMemcpyHostToDevice))
  call hipCheck(hipKernelGetFunction(func, ks))
  factor = 6
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipModuleLaunchKernel(func, 1, 1, 1, n, 1, 1, 0, c_null_ptr, args, c_null_ptr))
  call hipCheck(hipDeviceSynchronize())
  call check("hipLibraryGetGlobal + hipKernelGetFunction", hvar, 6.0_c_double)

  ! The managed variable, through the library
  gbytes = 0
  call hipCheck(hipLibraryGetManaged(mptr, gbytes, lib, c_loc(mname)))
  if (gbytes /= nbytes .or. .not. c_associated(mptr)) then
     write(*,*) "FAILED! hipLibraryGetManaged returned ", gbytes, " bytes, expected ", nbytes
     call exit(1)
  end if
  call hipCheck(hipMemcpy(mptr, c_loc(hman), nbytes, hipMemcpyDefault))
  call hipCheck(hipLibraryGetKernel(kr, lib, c_loc(kread)))
  call hipCheck(hipKernelGetFunction(func, kr))
  rargs(1) = c_loc(dout)
  rargs(2) = c_loc(nn)
  call hipCheck(hipMemset(dout, 0, nbytes))
  call hipCheck(hipModuleLaunchKernel(func, 1, 1, 1, n, 1, 1, 0, c_null_ptr, rargs, c_null_ptr))
  call hipCheck(hipDeviceSynchronize())
  call check("hipLibraryGetManaged", hman, 1.0_c_double)

  call hipCheck(hipLibraryUnload(lib))
  call hipCheck(hipFree(dout))
  deallocate(image)

  write(*,*) "PASSED!"

contains

  ! In the module hmod: fill hipfort_dvar through hipModuleGetGlobal, launch
  ! hipfort_scale with factor f, check the output.
  subroutine run_module(what, f)
    character(len=*), intent(in) :: what
    real(c_double), intent(in) :: f
    type(c_ptr) :: dvar
    integer(c_size_t) :: bytes
    func = c_null_ptr
    call hipCheck(hipModuleGetFunction(func, hmod, c_loc(kscale)))
    dvar = c_null_ptr
    bytes = 0
    call hipCheck(hipModuleGetGlobal(dvar, bytes, hmod, c_loc(gname)))
    if (bytes /= nbytes .or. .not. c_associated(dvar)) then
       write(*,*) "FAILED! ", what, ": hipModuleGetGlobal returned ", bytes, " bytes, expected ", nbytes
       call exit(1)
    end if
    call hipCheck(hipMemcpy(dvar, c_loc(hvar), nbytes, hipMemcpyHostToDevice))
    factor = f
    call hipCheck(hipMemset(dout, 0, nbytes))
    call hipCheck(hipModuleLaunchKernel(func, 1, 1, 1, n, 1, 1, 0, c_null_ptr, args, c_null_ptr))
    call hipCheck(hipDeviceSynchronize())
    call check(what, hvar, f)
  end subroutine run_module

  subroutine check(what, base, f)
    character(len=*), intent(in) :: what
    real(c_double), intent(in) :: base(n)
    real(c_double), intent(in) :: f
    integer :: j
    hout = 0
    call hipCheck(hipMemcpy(c_loc(hout), dout, nbytes, hipMemcpyDeviceToHost))
    do j = 1, n
       if (hout(j) /= f * base(j)) then
          write(*,*) "FAILED! ", what, ": out(", j, ") = ", hout(j), " expected ", f * base(j)
          call exit(1)
       end if
    end do
  end subroutine check

  ! Whether the C string at p is s
  logical function cstring_is(p, s)
    type(c_ptr), intent(in) :: p
    character(len=*), intent(in) :: s
    character(kind=c_char), pointer :: c(:)
    integer :: j
    cstring_is = .false.
    if (.not. c_associated(p)) return
    call c_f_pointer(p, c, [len(s) + 1])
    do j = 1, len(s)
       if (c(j) /= s(j:j)) return
    end do
    cstring_is = c(len(s) + 1) == c_null_char
  end function cstring_is

end program hip_library_data_variants
