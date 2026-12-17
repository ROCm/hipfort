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

program hipfft_c2c_3d_z
  use iso_c_binding
  use hipfort
  use hipfort_check
  use hipfort_hipfft

  implicit none

  integer(c_int), parameter :: Nx = 4, Ny = 4, Nz = 8
  integer(c_int), parameter :: Ntot = Nx * Ny * Nz

  complex(8), allocatable, target, dimension(:) :: hx, hx_input
  complex(8), pointer, dimension(:) :: dx => null()
  type(c_ptr) :: plan = c_null_ptr
  integer(c_int) :: direction
  integer :: i
  double precision :: error
  double precision, parameter :: error_max = 1.0d-8
  ! Harmonic (kx,ky,kz) for the forward check. The three indices differ, so a
  ! plan made with any two dimensions swapped puts the peak in another bin.
  integer, parameter :: kx = 1, ky = 2, kz = 3
  double precision, parameter :: two_pi = 2.0d0 * acos(-1.0d0)
  complex(8), allocatable, dimension(:) :: hh
  complex(8) :: expected
  integer :: ix, iy, iz, pos

  write(*,"(a)",advance="no") "-- Running test 'hipFFT C2C 3D double (z)' (Fortran 2008 interfaces) - "

  allocate(hx(Ntot))
  allocate(hx_input(Ntot))
  do i = 1, Ntot
     hx(i) = cmplx(dble(i), dble(Ntot - i), kind=8)
  end do
  hx_input(:) = hx(:)

  call hipCheck(hipMalloc(dx, source=hx))

  ! In-place 3D C2C plan over a Fortran Nx x Ny x Nz volume (x fastest). hipFFT
  ! takes the dimensions in C order, slowest first: (Nz, Ny, Nx). The direction
  ! is supplied at exec time rather than at plan creation.
  call hipfftCheck(hipfftPlan3d(plan, Nz, Ny, Nx, HIPFFT_Z2Z))

  ! Forward check on the harmonic exp(2*pi*i*(kx*ix/Nx + ky*iy/Ny + kz*iz/Nz)):
  ! the result is Ntot in bin (kx,ky,kz) and zero elsewhere, which checks the
  ! dimension order.
  allocate(hh(Ntot))
  do iz = 0, Nz - 1
     do iy = 0, Ny - 1
        do ix = 0, Nx - 1
           hh(ix + (iy + iz * Ny) * Nx + 1) = exp(cmplx(0.0d0, two_pi * (dble(kx * ix) / Nx &
                + dble(ky * iy) / Ny + dble(kz * iz) / Nz), kind=8))
        end do
     end do
  end do
  call hipCheck(hipMemcpy(dx, hh, hipMemcpyHostToDevice))
  direction = HIPFFT_FORWARD
  call hipfftCheck(hipfftExecZ2Z(plan, dx, dx, direction))
  call hipCheck(hipDeviceSynchronize())
  call hipCheck(hipMemcpy(hh, dx, hipMemcpyDeviceToHost))
  do iz = 0, Nz - 1
     do iy = 0, Ny - 1
        do ix = 0, Nx - 1
           pos = ix + (iy + iz * Ny) * Nx + 1
           expected = (0.0d0, 0.0d0)
           if (ix == kx .and. iy == ky .and. iz == kz) expected = cmplx(dble(Ntot), 0.0d0, kind=8)
           if (abs(hh(pos) - expected) > error_max * Ntot) then
              write(*,*) "FAILED! forward bin (", ix, ",", iy, ",", iz, ") = ", hh(pos), " expected ", expected
              STOP 1
           end if
        end do
     end do
  end do
  deallocate(hh)

  ! Round trip on a non-symmetric input.
  call hipCheck(hipMemcpy(dx, hx, hipMemcpyHostToDevice))

  direction = HIPFFT_FORWARD
  call hipfftCheck(hipfftExecZ2Z(plan, dx, dx, direction))
  call hipCheck(hipDeviceSynchronize())

  direction = HIPFFT_BACKWARD
  call hipfftCheck(hipfftExecZ2Z(plan, dx, dx, direction))
  call hipCheck(hipDeviceSynchronize())

  call hipfftCheck(hipfftDestroy(plan))

  call hipCheck(hipMemcpy(hx, dx, hipMemcpyDeviceToHost))
  call hipCheck(hipFree(dx))

  ! hipFFT is unnormalized, so forward+inverse yields Ntot times the original input.
  do i = 1, Ntot
     error = abs(hx(i) - Ntot * hx_input(i))
     if (error > error_max * Ntot) then
        write(*,*) "FAILED! i=", i, " error=", error, " got=", hx(i), " expected=", Ntot * hx_input(i)
        STOP 1
     end if
  end do

  deallocate(hx)
  deallocate(hx_input)

  write(*,*) "PASSED!"

end program hipfft_c2c_3d_z
