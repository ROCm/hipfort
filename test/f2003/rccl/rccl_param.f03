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
! RCCL runtime parameter access (Fortran 2003 interfaces)
! see: https://rocm.docs.amd.com/projects/rccl/en/latest/
!
! Binds handles with ncclParamBind to three published RCCL parameters:
! NCCL_DEBUG_TIMESTAMP_LEVELS (a uint32_t), NCCL_DEBUG_SUBSYS (a uint64_t) and
! NCCL_DEBUG_TIMESTAMP_FORMAT (a string), whatever their values are. Then:
! - ncclParamGetU32 and ncclParamGetU64 must agree with the raw bytes that
!   ncclParamGet copies (4 and 8 bytes);
! - the typed getters of the other sizes and signs (ncclParamGetI8, I16, I32,
!   I64, U8, U16) must refuse the uint32_t parameter with ncclInvalidArgument;
! - ncclParamGetStr, ncclParamGet (the null terminated bytes) and the key-based
!   ncclParamGetParameter must return the same string;
! - ncclParamGetAllParameterKeys must list NCCL_DEBUG_SUBSYS.
! Needs no GPU.
!!!!!!!!!!!!!!
!
program rccl_param
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_rccl
  use hipfort_rccl_enums
  use hipfort_rccl_types

  implicit none

  integer, parameter :: maxlen = 256
  character(kind=c_char, len=64), target :: key_levels, key_subsys, key_format
  character(kind=c_char), target :: raw(maxlen)
  character(len=maxlen) :: str_get, str_raw, str_param
  integer :: len_get, len_raw, len_param
  type(c_ptr) :: h_levels = c_null_ptr, h_subsys = c_null_ptr, h_format = c_null_ptr
  type(c_ptr) :: p_str = c_null_ptr, p_table = c_null_ptr
  type(c_ptr), pointer :: keys(:)
  integer(c_int32_t), target :: u32, raw32
  integer(c_int64_t), target :: u64, raw64
  integer(c_int8_t) :: i8
  integer(c_int16_t) :: i16
  integer(c_int32_t) :: i32
  integer(c_int64_t) :: i64
  integer(c_int) :: rlen, vlen, nkeys
  character(len=maxlen) :: key
  integer :: i, klen
  logical :: found

  write(*,"(a)",advance="no") "-- Running test 'rccl_param' (Fortran 2003 interfaces) - "

  key_levels = "NCCL_DEBUG_TIMESTAMP_LEVELS" // c_null_char
  key_subsys = "NCCL_DEBUG_SUBSYS" // c_null_char
  key_format = "NCCL_DEBUG_TIMESTAMP_FORMAT" // c_null_char
  call ncclCheck(ncclParamBind(h_levels, c_loc(key_levels)))
  call ncclCheck(ncclParamBind(h_subsys, c_loc(key_subsys)))
  call ncclCheck(ncclParamBind(h_format, c_loc(key_format)))
  if (.not. (c_associated(h_levels) .and. c_associated(h_subsys) .and. c_associated(h_format))) &
     call fail("ncclParamBind returned a NULL handle")

  ! uint32_t: typed and raw reads agree.
  u32 = -1
  raw32 = 0
  call ncclCheck(ncclParamGetU32(h_levels, u32))
  call ncclCheck(ncclParamGet(h_levels, c_loc(raw32), 4_c_int, rlen))
  if (rlen /= 4 .or. raw32 /= u32) then
     write(*,*) "FAILED! NCCL_DEBUG_TIMESTAMP_LEVELS: ncclParamGetU32 ", u32, ", ncclParamGet ", raw32, &
                " (", rlen, " bytes)"
     call exit(1)
  end if

  ! uint64_t: typed and raw reads agree.
  u64 = -1
  raw64 = 0
  call ncclCheck(ncclParamGetU64(h_subsys, u64))
  call ncclCheck(ncclParamGet(h_subsys, c_loc(raw64), 8_c_int, rlen))
  if (rlen /= 8 .or. raw64 /= u64) then
     write(*,*) "FAILED! NCCL_DEBUG_SUBSYS: ncclParamGetU64 ", u64, ", ncclParamGet ", raw64, &
                " (", rlen, " bytes)"
     call exit(1)
  end if

  ! A getter of another type is refused.
  if (ncclParamGetI8(h_levels, i8) /= ncclInvalidArgument) call fail("ncclParamGetI8 read a uint32_t")
  if (ncclParamGetI16(h_levels, i16) /= ncclInvalidArgument) call fail("ncclParamGetI16 read a uint32_t")
  if (ncclParamGetI32(h_levels, i32) /= ncclInvalidArgument) call fail("ncclParamGetI32 read a uint32_t")
  if (ncclParamGetI64(h_levels, i64) /= ncclInvalidArgument) call fail("ncclParamGetI64 read a uint32_t")
  if (ncclParamGetU8(h_levels, i8) /= ncclInvalidArgument) call fail("ncclParamGetU8 read a uint32_t")
  if (ncclParamGetU16(h_levels, i16) /= ncclInvalidArgument) call fail("ncclParamGetU16 read a uint32_t")

  ! A string, three ways.
  call ncclCheck(ncclParamGetStr(h_format, p_str))
  call to_fortran(p_str, str_get, len_get)
  raw = c_null_char
  call ncclCheck(ncclParamGet(h_format, c_loc(raw), int(maxlen, c_int), rlen))
  call to_fortran(c_loc(raw), str_raw, len_raw)
  p_str = c_null_ptr
  call ncclCheck(ncclParamGetParameter(c_loc(key_format), p_str, vlen))
  call to_fortran(p_str, str_param, len_param)
  if (rlen /= len_raw + 1 .or. vlen /= len_param .or. len_get /= len_raw .or. len_get /= len_param &
      .or. str_get(1:len_get) /= str_raw(1:len_raw) .or. str_get(1:len_get) /= str_param(1:len_param)) then
     write(*,*) "FAILED! NCCL_DEBUG_TIMESTAMP_FORMAT: ncclParamGetStr '", str_get(1:len_get), &
                "', ncclParamGet '", str_raw(1:len_raw), "', ncclParamGetParameter '", str_param(1:len_param), "'"
     call exit(1)
  end if

  ! The published keys include NCCL_DEBUG_SUBSYS.
  nkeys = 0
  call ncclCheck(ncclParamGetAllParameterKeys(p_table, nkeys))
  if (nkeys < 1 .or. .not. c_associated(p_table)) call fail("ncclParamGetAllParameterKeys returned no key")
  call c_f_pointer(p_table, keys, [nkeys])
  found = .false.
  do i = 1, nkeys
     call to_fortran(keys(i), key, klen)
     if (key(1:klen) == "NCCL_DEBUG_SUBSYS") found = .true.
  end do
  if (.not. found) call fail("ncclParamGetAllParameterKeys does not list NCCL_DEBUG_SUBSYS")

  write(*,*) "PASSED!"

contains

  subroutine fail(msg)
    character(len=*), intent(in) :: msg
    write(*,*) "FAILED! ", msg
    call exit(1)
  end subroutine fail

  ! Copies a null terminated C string (at most maxlen characters) into s.
  subroutine to_fortran(p, s, n)
    type(c_ptr), intent(in) :: p
    character(len=*), intent(out) :: s
    integer, intent(out) :: n
    character(kind=c_char), pointer :: c(:)
    s = ""
    n = 0
    if (.not. c_associated(p)) call fail("NULL string")
    call c_f_pointer(p, c, [maxlen])
    do while (n < maxlen)
       if (c(n+1) == c_null_char) exit
       n = n + 1
       s(n:n) = c(n)
    end do
  end subroutine to_fortran

end program rccl_param
