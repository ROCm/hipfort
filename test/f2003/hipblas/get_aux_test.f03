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

! Checks the hipBLAS auxiliary getters:
!   hipblasGetMatrix / hipblasGetMatrixAsync copy a 3 x 2 block out of a
!   device matrix with lda = 4 into a host matrix with ldb = 3,
!   hipblasGetVector / hipblasGetVectorAsync gather with incx = 2 and scatter
!   with incy = 2,
!   hipblasGetBatchAlphaStride / hipblasGetBatchBetaStride read back what
!   hipblasSetBatchAlphaStride / hipblasSetBatchBetaStride stored (then reset
!   to 0), and hipblasStatusToString names two status values.

program get_aux_test

  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipblas
  use hipfort_hipblas_enums

  implicit none

  double precision, target :: ha(4,2), hb(3,2), hv(6), hy(6)
  integer(c_int64_t), target :: stride
  type(c_ptr) :: handle = c_null_ptr, stream = c_null_ptr
  type(c_ptr) :: da = c_null_ptr, dv = c_null_ptr
  integer(c_int) :: esize
  integer :: i, j, k

  write(*,"(a)",advance="no") "-- Running test 'get_aux_test' (Fortran 2003 interfaces) - "

  call hipblasCheck(hipblasCreate(handle))
  call hipCheck(hipStreamCreate(stream))

  esize = int(c_sizeof(ha(1,1)), c_int)
  do j = 1, 2
    do i = 1, 4
      ha(i,j) = 10*i + j
    end do
  end do
  do i = 1, 6
    hv(i) = 2*i - 1
  end do

  call hipCheck(hipMalloc(da, c_sizeof(ha)))
  call hipCheck(hipMalloc(dv, c_sizeof(hv)))
  call hipCheck(hipMemcpy(da, c_loc(ha), c_sizeof(ha), hipMemcpyHostToDevice))
  call hipCheck(hipMemcpy(dv, c_loc(hv), c_sizeof(hv), hipMemcpyHostToDevice))

  ! Leading 3 x 2 block of the 4 x 2 device matrix into a 3 x 2 host matrix
  do k = 1, 2
    hb = -1.d0
    if (k == 1) then
      call hipblasCheck(hipblasGetMatrix(3, 2, esize, da, 4, c_loc(hb), 3))
    else
      call hipblasCheck(hipblasGetMatrixAsync(3, 2, esize, da, 4, c_loc(hb), 3, stream))
      call hipCheck(hipStreamSynchronize(stream))
    end if
    do j = 1, 2
      do i = 1, 3
        if (hb(i,j) /= ha(i,j)) then
          write(*,*) "FAILED! hipblasGetMatrix form", k, ": B(", i, ",", j, ") =", hb(i,j)
          call exit(1)
        end if
      end do
    end do
  end do

  ! Gather every other device element: y(i) = v(2i-1)
  hy = -1.d0
  call hipblasCheck(hipblasGetVector(3, esize, dv, 2, c_loc(hy), 1))
  do i = 1, 3
    if (hy(i) /= hv(2*i-1)) then
      write(*,*) "FAILED! hipblasGetVector: y(", i, ") =", hy(i)
      call exit(1)
    end if
  end do
  if (any(hy(4:6) /= -1.d0)) then
    write(*,*) "FAILED! hipblasGetVector wrote past n elements"
    call exit(1)
  end if

  ! Scatter the first three device elements to every other host element
  hy = -1.d0
  call hipblasCheck(hipblasGetVectorAsync(3, esize, dv, 1, c_loc(hy), 2, stream))
  call hipCheck(hipStreamSynchronize(stream))
  do i = 1, 3
    if (hy(2*i-1) /= hv(i) .or. hy(2*i) /= -1.d0) then
      write(*,*) "FAILED! hipblasGetVectorAsync: y(", 2*i-1, ":", 2*i, ") =", hy(2*i-1), hy(2*i)
      call exit(1)
    end if
  end do

  ! Batch alpha / beta strides stored in the handle
  call hipblasCheck(hipblasSetBatchAlphaStride(handle, 3_c_int64_t))
  call hipblasCheck(hipblasSetBatchBetaStride(handle, 5_c_int64_t))
  stride = -1
  call hipblasCheck(hipblasGetBatchAlphaStride(handle, c_loc(stride)))
  if (stride /= 3) then
    write(*,*) "FAILED! hipblasGetBatchAlphaStride returned", stride, " instead of 3"
    call exit(1)
  end if
  stride = -1
  call hipblasCheck(hipblasGetBatchBetaStride(handle, c_loc(stride)))
  if (stride /= 5) then
    write(*,*) "FAILED! hipblasGetBatchBetaStride returned", stride, " instead of 5"
    call exit(1)
  end if
  call hipblasCheck(hipblasSetBatchAlphaStride(handle, 0_c_int64_t))
  call hipblasCheck(hipblasSetBatchBetaStride(handle, 0_c_int64_t))
  stride = -1
  call hipblasCheck(hipblasGetBatchAlphaStride(handle, c_loc(stride)))
  if (stride /= 0) then
    write(*,*) "FAILED! hipblasGetBatchAlphaStride returned", stride, " after the reset"
    call exit(1)
  end if
  stride = -1
  call hipblasCheck(hipblasGetBatchBetaStride(handle, c_loc(stride)))
  if (stride /= 0) then
    write(*,*) "FAILED! hipblasGetBatchBetaStride returned", stride, " after the reset"
    call exit(1)
  end if

  ! Status names
  call check_status_name(HIPBLAS_STATUS_SUCCESS, "HIPBLAS_STATUS_SUCCESS")
  call check_status_name(HIPBLAS_STATUS_INVALID_VALUE, "HIPBLAS_STATUS_INVALID_VALUE")

  call hipCheck(hipFree(da))
  call hipCheck(hipFree(dv))
  call hipCheck(hipStreamDestroy(stream))
  call hipblasCheck(hipblasDestroy(handle))

  write(*,*) "PASSED!"

contains

  subroutine check_status_name(status, expected)
    integer(c_int), intent(in) :: status
    character(len=*), intent(in) :: expected
    type(c_ptr) :: cstr
    character(kind=c_char), pointer :: chars(:)
    integer :: n

    cstr = hipblasStatusToString(status)
    if (.not. c_associated(cstr)) then
      write(*,*) "FAILED! hipblasStatusToString returned NULL for ", expected
      call exit(1)
    end if
    ! Read one character past the expected name: it must be the terminating NUL
    call c_f_pointer(cstr, chars, [len(expected)+1])
    do n = 1, len(expected)
      if (chars(n) /= expected(n:n)) then
        write(*,*) "FAILED! hipblasStatusToString does not return ", expected
        call exit(1)
      end if
    end do
    if (chars(len(expected)+1) /= c_null_char) then
      write(*,*) "FAILED! hipblasStatusToString returns a longer name than ", expected
      call exit(1)
    end if
  end subroutine check_status_name

end program get_aux_test
