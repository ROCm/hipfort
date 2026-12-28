///////////////////////////////////////////////////////////////////////////////
// Copyright (C) 2026 Advanced Micro Devices, Inc. All rights reserved.
//
// SPDX-License-Identifier: MIT
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.
//
///////////////////////////////////////////////////////////////////////////////

// A device global and the kernels that read it, for the HIP symbol, launch and
// library tests. The names are extern "C", so the Fortran tests, the kernel
// lookups and hipKernelGetName see them unmangled.
//
// hip_symbol_variants and hip_launch_variants link this file, built for the
// GPU. hip_library_data_variants loads it as a standalone code object, built
// with HIPFORT_TEST_MANAGED, which adds a managed variable and its reader.

#include <hip/hip_runtime.h>

extern "C" {

__device__ double hipfort_dvar[16];

// out(i) = factor * hipfort_dvar(i), for i < n
__global__ void hipfort_scale(double* out, double factor, int n)
{
  int i = blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n) out[i] = factor * hipfort_dvar[i];
}

#ifdef HIPFORT_TEST_MANAGED
__managed__ double hipfort_mvar[16];

// out(i) = hipfort_mvar(i), for i < n
__global__ void hipfort_read_managed(double* out, int n)
{
  int i = blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n) out[i] = hipfort_mvar[i];
}
#endif

// The host address of hipfort_dvar: the symbol the runtime API takes
const void* hipfort_dvar_symbol(void)
{
  return reinterpret_cast<const void*>(&hipfort_dvar);
}

}
