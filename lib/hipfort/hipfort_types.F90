!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
! Copyright (C) 2020-2026 Advanced Micro Devices, Inc. All rights reserved.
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

module hipfort_types
  use, intrinsic :: iso_c_binding
  implicit none

  type, bind(c) :: hipDeviceArch_t
    integer(c_int32_t) :: opaque(1) = 0
  end type hipDeviceArch_t

  type, bind(c) :: hipUUID
    character(c_char) :: bytes(16) = c_null_char
  end type hipUUID

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipDeviceProp_t  ! as of cuda 13.3 (CUDART 13030); ABI-stable across 13.3 updates
    character(kind=c_char) :: name(256)
    character(kind=c_char) :: uuid(16)
    character(kind=c_char) :: luid(8)
    integer(c_int) :: luidDeviceNodeMask
    integer(c_size_t) :: totalGlobalMem
    integer(c_size_t) :: sharedMemPerBlock
    integer(c_int) :: regsPerBlock
    integer(c_int) :: warpSize
    integer(c_size_t) :: memPitch
    integer(c_int) :: maxThreadsPerBlock
    integer(c_int) :: maxThreadsDim(3)
    integer(c_int) :: maxGridSize(3)
    integer(c_size_t) :: totalConstMem
    integer(c_int) :: major
    integer(c_int) :: minor
    integer(c_size_t) :: textureAlignment
    integer(c_size_t) :: texturePitchAlignment
    integer(c_int) :: multiProcessorCount
    integer(c_int) :: integrated
    integer(c_int) :: canMapHostMemory
    integer(c_int) :: maxTexture1D
    integer(c_int) :: maxTexture1DMipmap
    integer(c_int) :: maxTexture2D(2)
    integer(c_int) :: maxTexture2DMipmap(2)
    integer(c_int) :: maxTexture2DLinear(3)
    integer(c_int) :: maxTexture2DGather(2)
    integer(c_int) :: maxTexture3D(3)
    integer(c_int) :: maxTexture3DAlt(3)
    integer(c_int) :: maxTextureCubemap
    integer(c_int) :: maxTexture1DLayered(2)
    integer(c_int) :: maxTexture2DLayered(3)
    integer(c_int) :: maxTextureCubemapLayered(2)
    integer(c_int) :: maxSurface1D
    integer(c_int) :: maxSurface2D(2)
    integer(c_int) :: maxSurface3D(3)
    integer(c_int) :: maxSurface1DLayered(2)
    integer(c_int) :: maxSurface2DLayered(3)
    integer(c_int) :: maxSurfaceCubemap
    integer(c_int) :: maxSurfaceCubemapLayered(2)
    integer(c_size_t) :: surfaceAlignment
    integer(c_int) :: concurrentKernels
    integer(c_int) :: ECCEnabled
    integer(c_int) :: pciBusID
    integer(c_int) :: pciDeviceID
    integer(c_int) :: pciDomainID
    integer(c_int) :: tccDriver
    integer(c_int) :: asyncEngineCount
    integer(c_int) :: unifiedAddressing
    integer(c_int) :: memoryBusWidth
    integer(c_int) :: l2CacheSize
    integer(c_int) :: persistingL2CacheMaxSize
    integer(c_int) :: maxThreadsPerMultiProcessor
    integer(c_int) :: streamPrioritiesSupported
    integer(c_int) :: globalL1CacheSupported
    integer(c_int) :: localL1CacheSupported
    integer(c_size_t) :: sharedMemPerMultiprocessor
    integer(c_int) :: regsPerMultiprocessor
    integer(c_int) :: managedMemory
    integer(c_int) :: isMultiGpuBoard
    integer(c_int) :: multiGpuBoardGroupID
    integer(c_int) :: hostNativeAtomicSupported
    integer(c_int) :: pageableMemoryAccess
    integer(c_int) :: concurrentManagedAccess
    integer(c_int) :: computePreemptionSupported
    integer(c_int) :: canUseHostPointerForRegisteredMem
    integer(c_int) :: cooperativeLaunch
    integer(c_size_t) :: sharedMemPerBlockOptin
    integer(c_int) :: pageableMemoryAccessUsesHostPageTables
    integer(c_int) :: directManagedMemAccessFromHost
    integer(c_int) :: maxBlocksPerMultiProcessor
    integer(c_int) :: accessPolicyMaxWindowSize
    integer(c_size_t) :: reservedSharedMemPerBlock
    integer(c_int) :: hostRegisterSupported
    integer(c_int) :: sparseCudaArraySupported
    integer(c_int) :: hostRegisterReadOnlySupported
    integer(c_int) :: timelineSemaphoreInteropSupported
    integer(c_int) :: memoryPoolsSupported
    integer(c_int) :: gpuDirectRDMASupported
    integer(c_int) :: gpuDirectRDMAFlushWritesOptions
    integer(c_int) :: gpuDirectRDMAWritesOrdering
    integer(c_int) :: memoryPoolSupportedHandleTypes
    integer(c_int) :: deferredMappingCudaArraySupported
    integer(c_int) :: ipcEventSupported
    integer(c_int) :: clusterLaunch
    integer(c_int) :: unifiedFunctionPointers
    integer(c_int) :: deviceNumaConfig
    integer(c_int) :: deviceNumaId
    integer(c_int) :: mpsEnabled
    integer(c_int) :: hostNumaId
    integer(c_int) :: gpuPciDeviceID
    integer(c_int) :: gpuPciSubsystemID
    integer(c_int) :: hostNumaMultinodeIpcSupported
    integer(c_int) :: reserved(56)
  end type hipDeviceProp_t
#else
  type, bind(c) :: hipDeviceProp_t
    character(c_char) :: name(256) = c_null_char !< Device name.
    type(hipUUID) :: uuid = hipUUID() !< UUID of a device
    character(c_char) :: luid(8) = c_null_char !< 8-byte unique identifier. Only valid on windows
    integer(c_int) :: luidDeviceNodeMask = 0 !< LUID node mask
    integer(c_size_t) :: totalGlobalMem = 0 !< Size of global memory region (in bytes).
    integer(c_size_t) :: sharedMemPerBlock = 0 !< Size of shared memory per block (in bytes).
    integer(c_int) :: regsPerBlock = 0 !< Registers per block.
    integer(c_int) :: warpSize = 0 !< Warp size.
    integer(c_size_t) :: memPitch = 0 !< Maximum pitch in bytes allowed by memory copies pitched memory
    integer(c_int) :: maxThreadsPerBlock = 0 !< Max work items per work group or workgroup max size.
    integer(c_int) :: maxThreadsDim(3) = 0 !< Max number of threads in each dimension (XYZ) of a block.
    integer(c_int) :: maxGridSize(3) = 0 !< Max grid dimensions (XYZ).
    integer(c_int) :: clockRate = 0 !< Max clock frequency of the multiProcessors in khz.
    integer(c_size_t) :: totalConstMem = 0 !< Size of shared constant memory region on the device (in bytes).
    !> Major compute capability version. This indicates the core instruction set of the GPU architecture. For example, a value
    !> of 11 would correspond to Navi III (RDNA3). See the arch feature flags for portable ways to query feature caps.
    integer(c_int) :: major = 0
    !> Minor compute capability version. This indicates a particular configuration, feature set, or variation within the group
    !> represented by the major compute capability version. For example, different models within the same major version might
    !> have varying levels of support for certain features or optimizations. See the arch feature flags for portable ways to
    !> query feature caps.
    integer(c_int) :: minor = 0
    integer(c_size_t) :: textureAlignment = 0 !< Alignment requirement for textures
    integer(c_size_t) :: texturePitchAlignment = 0 !< Pitch alignment requirement for texture references bound to
    integer(c_int) :: deviceOverlap = 0 !< Deprecated. Use asyncEngineCount instead
    !> Number of multi-processors. When the GPU works in Compute Unit (CU) mode, this value equals the number of CUs; when in
    !> Workgroup Processor (WGP) mode, this value equels half of CUs, because a single WGP contains two CUs.
    integer(c_int) :: multiProcessorCount = 0
    integer(c_int) :: kernelExecTimeoutEnabled = 0 !< Run time limit for kernels executed on the device
    integer(c_int) :: integrated = 0 !< APU vs dGPU
    integer(c_int) :: canMapHostMemory = 0 !< Check whether HIP can map host memory
    integer(c_int) :: computeMode = 0 !< Compute mode.
    integer(c_int) :: maxTexture1D = 0 !< Maximum number of elements in 1D images
    integer(c_int) :: maxTexture1DMipmap = 0 !< Maximum 1D mipmap texture size
    integer(c_int) :: maxTexture1DLinear = 0 !< Maximum size for 1D textures bound to linear memory
    integer(c_int) :: maxTexture2D(2) = 0 !< Maximum dimensions (width, height) of 2D images, in image elements
    integer(c_int) :: maxTexture2DMipmap(2) = 0 !< Maximum number of elements in 2D array mipmap of images
    integer(c_int) :: maxTexture2DLinear(3) = 0 !< Maximum 2D tex dimensions if tex are bound to pitched memory
    integer(c_int) :: maxTexture2DGather(2) = 0 !< Maximum 2D tex dimensions if gather has to be performed
    integer(c_int) :: maxTexture3D(3) = 0 !< Maximum dimensions (width, height, depth) of 3D images, in image elements
    integer(c_int) :: maxTexture3DAlt(3) = 0 !< Maximum alternate 3D texture dims
    integer(c_int) :: maxTextureCubemap = 0 !< Maximum cubemap texture dims
    integer(c_int) :: maxTexture1DLayered(2) = 0 !< Maximum number of elements in 1D array images
    integer(c_int) :: maxTexture2DLayered(3) = 0 !< Maximum number of elements in 2D array images
    integer(c_int) :: maxTextureCubemapLayered(2) = 0 !< Maximum cubemaps layered texture dims
    integer(c_int) :: maxSurface1D = 0 !< Maximum 1D surface size
    integer(c_int) :: maxSurface2D(2) = 0 !< Maximum 2D surface size
    integer(c_int) :: maxSurface3D(3) = 0 !< Maximum 3D surface size
    integer(c_int) :: maxSurface1DLayered(2) = 0 !< Maximum 1D layered surface size
    integer(c_int) :: maxSurface2DLayered(3) = 0 !< Maximum 2D layared surface size
    integer(c_int) :: maxSurfaceCubemap = 0 !< Maximum cubemap surface size
    integer(c_int) :: maxSurfaceCubemapLayered(2) = 0 !< Maximum cubemap layered surface size
    integer(c_size_t) :: surfaceAlignment = 0 !< Alignment requirement for surface
    integer(c_int) :: concurrentKernels = 0 !< Device can possibly execute multiple kernels concurrently.
    integer(c_int) :: ECCEnabled = 0 !< Device has ECC support enabled
    integer(c_int) :: pciBusID = 0 !< PCI Bus ID.
    integer(c_int) :: pciDeviceID = 0 !< PCI Device ID
    integer(c_int) :: pciDomainID = 0 !< PCI Domain ID
    integer(c_int) :: tccDriver = 0 !< 1:If device is Tesla device using TCC driver, else 0
    integer(c_int) :: asyncEngineCount = 0 !< Number of async engines
    integer(c_int) :: unifiedAddressing = 0 !< Does device and host share unified address space
    integer(c_int) :: memoryClockRate = 0 !< Max global memory clock frequency in khz.
    integer(c_int) :: memoryBusWidth = 0 !< Global memory bus width in bits.
    integer(c_int) :: l2CacheSize = 0 !< L2 cache size.
    !> Maximum L2 cache size in bytes available for persisting accesses. 0 when the device does not support L2 persistence.
    !> Applications should check this value before calling hipDeviceSetLimit with hipLimitPersistingL2CacheSize.
    integer(c_int) :: persistingL2CacheMaxSize = 0
    integer(c_int) :: maxThreadsPerMultiProcessor = 0 !< Maximum resident threads per multi-processor.
    integer(c_int) :: streamPrioritiesSupported = 0 !< Device supports stream priority
    integer(c_int) :: globalL1CacheSupported = 0 !< Indicates globals are cached in L1
    integer(c_int) :: localL1CacheSupported = 0 !< Locals are cahced in L1
    integer(c_size_t) :: sharedMemPerMultiprocessor = 0 !< Amount of shared memory available per multiprocessor.
    integer(c_int) :: regsPerMultiprocessor = 0 !< registers available per multiprocessor
    integer(c_int) :: managedMemory = 0 !< Device supports allocating managed memory on this system
    integer(c_int) :: isMultiGpuBoard = 0 !< 1 if device is on a multi-GPU board, 0 if not.
    integer(c_int) :: multiGpuBoardGroupID = 0 !< Unique identifier for a group of devices on same multiboard GPU
    integer(c_int) :: hostNativeAtomicSupported = 0 !< Link between host and device supports native atomics
    integer(c_int) :: singleToDoublePrecisionPerfRatio = 0 !< Deprecated. CUDA only.
    !> Device supports coherently accessing pageable memory without calling hipHostRegister on it
    integer(c_int) :: pageableMemoryAccess = 0
    integer(c_int) :: concurrentManagedAccess = 0 !< Device can coherently access managed memory concurrently with the CPU
    integer(c_int) :: computePreemptionSupported = 0 !< Is compute preemption supported on the device
    !> Device can access host registered memory with same address as the host
    integer(c_int) :: canUseHostPointerForRegisteredMem = 0
    integer(c_int) :: cooperativeLaunch = 0 !< HIP device supports cooperative launch
    integer(c_int) :: cooperativeMultiDeviceLaunch = 0 !< HIP device supports cooperative launch on multiple devices
    integer(c_size_t) :: sharedMemPerBlockOptin = 0 !< Per device m ax shared mem per block usable by special opt in
    integer(c_int) :: pageableMemoryAccessUsesHostPageTables = 0 !< Device accesses pageable memory via the host's page tables
    !> Host can directly access managed memory on the device without migration
    integer(c_int) :: directManagedMemAccessFromHost = 0
    integer(c_int) :: maxBlocksPerMultiProcessor = 0 !< Max number of blocks on CU
    integer(c_int) :: accessPolicyMaxWindowSize = 0 !< Max value of access policy window
    integer(c_size_t) :: reservedSharedMemPerBlock = 0 !< Shared memory reserved by driver per block
    integer(c_int) :: hostRegisterSupported = 0 !< Device supports hipHostRegister
    integer(c_int) :: sparseHipArraySupported = 0 !< Indicates if device supports sparse hip arrays
    !> Device supports using the hipHostRegisterReadOnly flag with hipHostRegistger
    integer(c_int) :: hostRegisterReadOnlySupported = 0
    integer(c_int) :: timelineSemaphoreInteropSupported = 0 !< Indicates external timeline semaphore support
    integer(c_int) :: memoryPoolsSupported = 0 !< Indicates if device supports hipMallocAsync and hipMemPool APIs
    integer(c_int) :: gpuDirectRDMASupported = 0 !< Indicates device support of RDMA APIs
    !> Bitmask to be interpreted according to hipFlushGPUDirectRDMAWritesOptions
    integer(c_int) :: gpuDirectRDMAFlushWritesOptions = 0
    integer(c_int) :: gpuDirectRDMAWritesOrdering = 0 !< value of hipGPUDirectRDMAWritesOrdering
    integer(c_int) :: memoryPoolSupportedHandleTypes = 0 !< Bitmask of handle types support with mempool based IPC
    !> Device supports deferred mapping HIP arrays and HIP mipmapped arrays
    integer(c_int) :: deferredMappingHipArraySupported = 0
    integer(c_int) :: ipcEventSupported = 0 !< Device supports IPC events
    integer(c_int) :: clusterLaunch = 0 !< Device supports cluster launch
    integer(c_int) :: unifiedFunctionPointers = 0 !< Indicates device supports unified function pointers
    integer(c_int) :: reserved(63) = 0 !< CUDA Reserved.
    integer(c_int) :: hipReserved(32) = 0 !< Reserved for adding new entries for HIP/CUDA.
    character(c_char) :: gcnArchName(256) = c_null_char !< AMD GCN Arch Name. HIP Only.
    integer(c_size_t) :: maxSharedMemoryPerMultiProcessor = 0 !< Maximum Shared Memory Per CU. HIP Only.
    !> Frequency in khz of the timer used by the device-side "clock*" instructions. New for HIP.
    integer(c_int) :: clockInstructionRate = 0
    type(hipDeviceArch_t) :: arch = hipDeviceArch_t() !< Architectural feature flags. New for HIP.
    type(c_ptr) :: hdpMemFlushCntl = c_null_ptr !< Addres of HDP_MEM_COHERENCY_FLUSH_CNTL register
    type(c_ptr) :: hdpRegFlushCntl = c_null_ptr !< Addres of HDP_REG_COHERENCY_FLUSH_CNTL register
    integer(c_int) :: cooperativeMultiDeviceUnmatchedFunc = 0 !< HIP device supports cooperative launch on multiple
    integer(c_int) :: cooperativeMultiDeviceUnmatchedGridDim = 0 !< HIP device supports cooperative launch on multiple
    integer(c_int) :: cooperativeMultiDeviceUnmatchedBlockDim = 0 !< HIP device supports cooperative launch on multiple
    integer(c_int) :: cooperativeMultiDeviceUnmatchedSharedMem = 0 !< HIP device supports cooperative launch on multiple
    integer(c_int) :: isLargeBar = 0 !< 1: if it is a large PCI bar device, else 0
    integer(c_int) :: asicRevision = 0 !< Revision of the GPU in this device
  end type hipDeviceProp_t
#endif

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipPointerAttribute_t  ! cudaPointerAttributes as of cuda 13.3
    integer(c_int) :: type
    integer(c_int) :: device
    type(c_ptr) :: devicePointer
    type(c_ptr) :: hostPointer
    integer(c_long) :: reserved(8)
  end type hipPointerAttribute_t
#else
  type, bind(c) :: hipPointerAttribute_t
    integer(c_int) :: type = 0
    integer(c_int) :: device = 0
    type(c_ptr) :: devicePointer = c_null_ptr
    type(c_ptr) :: hostPointer = c_null_ptr
    integer(c_int) :: isManaged = 0
    integer(c_int) :: allocationFlags = 0
  end type hipPointerAttribute_t
#endif

  type, bind(c) :: hipChannelFormatDesc
    integer(c_int) :: x = 0
    integer(c_int) :: y = 0
    integer(c_int) :: z = 0
    integer(c_int) :: w = 0
    integer(c_int) :: f = 0 !< Channel format kind
  end type hipChannelFormatDesc

  type, bind(c) :: HIP_ARRAY_DESCRIPTOR
    integer(c_size_t) :: Width = 0 !< Width of the array
    integer(c_size_t) :: Height = 0 !< Height of the array
    integer(c_int) :: Format = 0 !< Format of the array
    integer(c_int) :: NumChannels = 0 !< Number of channels of the array
  end type HIP_ARRAY_DESCRIPTOR

  type, bind(c) :: HIP_ARRAY3D_DESCRIPTOR
    integer(c_size_t) :: Width = 0 !< Width of the array
    integer(c_size_t) :: Height = 0 !< Height of the array
    integer(c_size_t) :: Depth = 0 !< Depth of the array
    integer(c_int) :: Format = 0 !< Format of the array
    integer(c_int) :: NumChannels = 0 !< Number of channels of the array
    integer(c_int) :: Flags = 0 !< Flags of the array
  end type HIP_ARRAY3D_DESCRIPTOR

  type, bind(c) :: hip_Memcpy2D
    integer(c_size_t) :: srcXInBytes = 0 !< Source width in bytes
    integer(c_size_t) :: srcY = 0 !< Source height
    integer(c_int) :: srcMemoryType = 0 !< Source memory type
    type(c_ptr) :: srcHost = c_null_ptr !< Source pointer
    type(c_ptr) :: srcDevice = c_null_ptr !< Source device
    type(c_ptr) :: srcArray = c_null_ptr !< Source array
    integer(c_size_t) :: srcPitch = 0 !< Source pitch
    integer(c_size_t) :: dstXInBytes = 0 !< Destination width in bytes
    integer(c_size_t) :: dstY = 0 !< Destination height
    integer(c_int) :: dstMemoryType = 0 !< Destination memory type
    type(c_ptr) :: dstHost = c_null_ptr !< Destination pointer
    type(c_ptr) :: dstDevice = c_null_ptr !< Destination device
    type(c_ptr) :: dstArray = c_null_ptr !< Destination array
    integer(c_size_t) :: dstPitch = 0 !< Destination pitch
    integer(c_size_t) :: WidthInBytes = 0 !< Width in bytes of the 2D memory copy
    integer(c_size_t) :: Height = 0 !< Height of the 2D memory copy
  end type hip_Memcpy2D

  type, bind(c) :: hipMipmappedArray
    type(c_ptr) :: data = c_null_ptr !< Data pointer of the mipmapped array
    type(hipChannelFormatDesc) :: desc = hipChannelFormatDesc() !< Description of the mipmapped array
    integer(c_int) :: type = 0 !< Type of the mipmapped array
    integer(c_int) :: width = 0 !< Width of the mipmapped array
    integer(c_int) :: height = 0 !< Height of the mipmapped array
    integer(c_int) :: depth = 0 !< Depth of the mipmapped array
    integer(c_int) :: min_mipmap_level = 0 !< Minimum level of the mipmapped array
    integer(c_int) :: max_mipmap_level = 0 !< Maximum level of the mipmapped array
    integer(c_int) :: flags = 0 !< Flags of the mipmapped array
    integer(c_int) :: format = 0 !< Format of the mipmapped array
    integer(c_int) :: num_channels = 0 !< Number of channels of the mipmapped array
  end type hipMipmappedArray

  type, bind(c) :: HIP_TEXTURE_DESC
    integer(c_int) :: addressMode(3) = 0 !< Address modes
    integer(c_int) :: filterMode = 0 !< Filter mode
    integer(c_int) :: flags = 0 !< Flags
    integer(c_int) :: maxAnisotropy = 0 !< Maximum anisotropy ratio
    integer(c_int) :: mipmapFilterMode = 0 !< Mipmap filter mode
    real(c_float) :: mipmapLevelBias = 0 !< Mipmap level bias
    real(c_float) :: minMipmapLevelClamp = 0 !< Mipmap minimum level clamp
    real(c_float) :: maxMipmapLevelClamp = 0 !< Mipmap maximum level clamp
    real(c_float) :: borderColor(4) = 0 !< Border Color
    integer(c_int) :: reserved(12) = 0
  end type HIP_TEXTURE_DESC

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipResourceDesc  ! cudaResourceDesc as of cuda 13.3
    integer(c_int) :: resType
    integer(c_int64_t) :: res(16)  ! 128-byte C union
    integer(c_int) :: flags
  end type hipResourceDesc
#else
  type, bind(c) :: hipResourceDesc
    integer(c_int) :: resType = 0 !< Resource type
    integer(c_int64_t) :: res(7) = 0 !< 56-byte C union: keeps the layout exact, members not individually accessible
  end type hipResourceDesc
#endif

  type, bind(c) :: HIP_RESOURCE_DESC
    integer(c_int) :: resType = 0 !< Resource type
    integer(c_int64_t) :: res(16) = 0 !< 128-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int) :: flags = 0 !< Flags (must be zero)
  end type HIP_RESOURCE_DESC

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipResourceViewDesc  ! cudaResourceViewDesc as of cuda 13.3
    integer(c_int) :: format
    integer(c_size_t) :: width
    integer(c_size_t) :: height
    integer(c_size_t) :: depth
    integer(c_int) :: firstMipmapLevel
    integer(c_int) :: lastMipmapLevel
    integer(c_int) :: firstLayer
    integer(c_int) :: lastLayer
    integer(c_int) :: reserved(16)
  end type hipResourceViewDesc
#else
  type, bind(c) :: hipResourceViewDesc
    integer(c_int) :: format = 0 !< Resource view format
    integer(c_size_t) :: width = 0 !< Width of the resource view
    integer(c_size_t) :: height = 0 !< Height of the resource view
    integer(c_size_t) :: depth = 0 !< Depth of the resource view
    integer(c_int) :: firstMipmapLevel = 0 !< First defined mipmap level
    integer(c_int) :: lastMipmapLevel = 0 !< Last defined mipmap level
    integer(c_int) :: firstLayer = 0 !< First layer index
    integer(c_int) :: lastLayer = 0 !< Last layer index
  end type hipResourceViewDesc
#endif

  type, bind(c) :: HIP_RESOURCE_VIEW_DESC
    integer(c_int) :: format = 0 !< Resource view format
    integer(c_size_t) :: width = 0 !< Width of the resource view
    integer(c_size_t) :: height = 0 !< Height of the resource view
    integer(c_size_t) :: depth = 0 !< Depth of the resource view
    integer(c_int) :: firstMipmapLevel = 0 !< First defined mipmap level
    integer(c_int) :: lastMipmapLevel = 0 !< Last defined mipmap level
    integer(c_int) :: firstLayer = 0 !< First layer index
    integer(c_int) :: lastLayer = 0 !< Last layer index
    integer(c_int) :: reserved(16) = 0
  end type HIP_RESOURCE_VIEW_DESC

  type, bind(c) :: hipPitchedPtr
    type(c_ptr) :: ptr = c_null_ptr !< Pointer to the allocated memory
    integer(c_size_t) :: pitch = 0 !< Pitch in bytes
    integer(c_size_t) :: xsize = 0 !< Logical size of the first dimension of allocation in elements
    integer(c_size_t) :: ysize = 0 !< Logical size of the second dimension of allocation in elements
  end type hipPitchedPtr

  type, bind(c) :: hipExtent
    integer(c_size_t) :: width = 0
    integer(c_size_t) :: height = 0
    integer(c_size_t) :: depth = 0
  end type hipExtent

  type, bind(c) :: hipPos
    integer(c_size_t) :: x = 0 !< X coordinate
    integer(c_size_t) :: y = 0 !< Y coordinate
    integer(c_size_t) :: z = 0 !< Z coordinate
  end type hipPos

  type, bind(c) :: hipMemcpy3DParms
    type(c_ptr) :: srcArray = c_null_ptr !< Source array
    type(hipPos) :: srcPos = hipPos() !< Source position
    type(hipPitchedPtr) :: srcPtr = hipPitchedPtr() !< Source pointer
    type(c_ptr) :: dstArray = c_null_ptr !< Destination array
    type(hipPos) :: dstPos = hipPos() !< Destination position
    type(hipPitchedPtr) :: dstPtr = hipPitchedPtr() !< Destination pointer
    type(hipExtent) :: extent = hipExtent() !< Extent of 3D memory copy
    integer(c_int) :: kind = 0 !< Kind of 3D memory copy
  end type hipMemcpy3DParms

  type, bind(c) :: HIP_MEMCPY3D
    integer(c_size_t) :: srcXInBytes = 0 !< Source X in bytes
    integer(c_size_t) :: srcY = 0 !< Source Y
    integer(c_size_t) :: srcZ = 0 !< Source Z
    integer(c_size_t) :: srcLOD = 0 !< Source LOD
    integer(c_int) :: srcMemoryType = 0 !< Source memory type
    type(c_ptr) :: srcHost = c_null_ptr !< Source host pointer
    type(c_ptr) :: srcDevice = c_null_ptr !< Source device
    type(c_ptr) :: srcArray = c_null_ptr !< Source array
    integer(c_size_t) :: srcPitch = 0 !< Source pitch
    integer(c_size_t) :: srcHeight = 0 !< Source height
    integer(c_size_t) :: dstXInBytes = 0 !< Destination X in bytes
    integer(c_size_t) :: dstY = 0 !< Destination Y
    integer(c_size_t) :: dstZ = 0 !< Destination Z
    integer(c_size_t) :: dstLOD = 0 !< Destination LOD
    integer(c_int) :: dstMemoryType = 0 !< Destination memory type
    type(c_ptr) :: dstHost = c_null_ptr !< Destination host pointer
    type(c_ptr) :: dstDevice = c_null_ptr !< Destination device
    type(c_ptr) :: dstArray = c_null_ptr !< Destination array
    integer(c_size_t) :: dstPitch = 0 !< Destination pitch
    integer(c_size_t) :: dstHeight = 0 !< Destination height
    integer(c_size_t) :: WidthInBytes = 0 !< Width in bytes of 3D memory copy
    integer(c_size_t) :: Height = 0 !< Height in bytes of 3D memory copy
    integer(c_size_t) :: Depth = 0 !< Depth in bytes of 3D memory copy
  end type HIP_MEMCPY3D

  type, bind(c) :: hipMemLocation
    integer(c_int) :: type = 0 !< Specifies the location type, which describes the meaning of id
    integer(c_int) :: id = 0 !< Identifier for the provided location type @p hipMemLocationType
  end type hipMemLocation

  type, bind(c) :: hipExtMemcpyWait
    type(c_ptr) :: addr = c_null_ptr !< GPU address to poll; NULL iff compareOp is None
    integer(c_int64_t) :: value = 0 !< Reference value for comparison
    integer(c_int64_t) :: mask = 0 !< AND mask applied before comparison (0 = full 64-bit word)
    integer(c_int32_t) :: compareOp = 0 !< Comparison function; see hipExtMemcpyWaitOp
    integer(c_int32_t) :: reserved0 = 0 !< Reserved; must be 0
    integer(c_int64_t) :: reserved(4) = 0 !< Reserved; must be 0 (future use)
  end type hipExtMemcpyWait

  type, bind(c) :: hipExtMemcpySignal
    type(c_ptr) :: addr = c_null_ptr !< GPU address to signal; NULL iff signalOp is None
    integer(c_int64_t) :: data = 0 !< Data value for the atomic operation
    integer(c_int32_t) :: signalOp = 0 !< Atomic operation; see hipExtMemcpySignalOp
    integer(c_int32_t) :: reserved0 = 0 !< Reserved; must be 0
    integer(c_int64_t) :: reserved(5) = 0 !< Reserved; must be 0 (future use)
  end type hipExtMemcpySignal

  type, bind(c) :: hipMemcpyAttributes
    integer(c_int) :: srcAccessOrder = 0 !< Source access ordering to be observed for copies with this attribute.
    type(hipMemLocation) :: srcLocHint = hipMemLocation() !< Location hint for src operand.
    type(hipMemLocation) :: dstLocHint = hipMemLocation() !< Location hint for destination operand.
    integer(c_int) :: flags = 0 !< Additional Flags for copies. See hipMemcpyFlags.
  end type hipMemcpyAttributes

  type, bind(c) :: hipExtMemcpyAttributes
    integer(c_int) :: srcAccessOrder = 0 !< Source access ordering; see hipMemcpySrcAccessOrder.
    type(hipMemLocation) :: srcLocHint = hipMemLocation() !< Location hint for src operand.
    type(hipMemLocation) :: dstLocHint = hipMemLocation() !< Location hint for destination operand.
    integer(c_int) :: flags = 0 !< Op selection and hints; see hipMemcpyFlags.
    integer(c_int32_t) :: reserved(8) = 0 !< Reserved; must be 0 (future use).
  end type hipExtMemcpyAttributes

  type, bind(c) :: hipOffset3D
    integer(c_size_t) :: x = 0
    integer(c_size_t) :: y = 0
    integer(c_size_t) :: z = 0
  end type hipOffset3D

  type, bind(c) :: hipMemcpy3DOperand
    integer(c_int) :: type = 0
    integer(c_int64_t) :: op(4) = 0 !< 32-byte C union: keeps the layout exact, members not individually accessible
  end type hipMemcpy3DOperand

  type, bind(c) :: hipMemcpy3DBatchOp
    type(hipMemcpy3DOperand) :: src = hipMemcpy3DOperand()
    type(hipMemcpy3DOperand) :: dst = hipMemcpy3DOperand()
    type(hipExtent) :: extent = hipExtent()
    integer(c_int) :: srcAccessOrder = 0
    integer(c_int) :: flags = 0
  end type hipMemcpy3DBatchOp

  type, bind(c) :: hipMemcpy3DPeerParms
    type(c_ptr) :: srcArray = c_null_ptr !< Source memory address
    type(hipPos) :: srcPos = hipPos() !< Source position offset
    type(hipPitchedPtr) :: srcPtr = hipPitchedPtr() !< Pitched source memory address
    integer(c_int) :: srcDevice = 0 !< Source device
    type(c_ptr) :: dstArray = c_null_ptr !< Destination memory address
    type(hipPos) :: dstPos = hipPos() !< Destination position offset
    type(hipPitchedPtr) :: dstPtr = hipPitchedPtr() !< Pitched destination memory address
    integer(c_int) :: dstDevice = 0 !< Destination device
    type(hipExtent) :: extent = hipExtent() !< Requested memory copy size
  end type hipMemcpy3DPeerParms

  type, bind(c) :: textureReference
    integer(c_int) :: normalized = 0
    integer(c_int) :: readMode = 0
    integer(c_int) :: filterMode = 0
    integer(c_int) :: addressMode(3) = 0
    type(hipChannelFormatDesc) :: channelDesc = hipChannelFormatDesc()
    integer(c_int) :: sRGB = 0
    integer(c_int) :: maxAnisotropy = 0
    integer(c_int) :: mipmapFilterMode = 0
    real(c_float) :: mipmapLevelBias = 0
    real(c_float) :: minMipmapLevelClamp = 0
    real(c_float) :: maxMipmapLevelClamp = 0
    type(c_ptr) :: textureObject = c_null_ptr
    integer(c_int) :: numChannels = 0
    integer(c_int) :: format = 0
  end type textureReference

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipTextureDesc  ! cudaTextureDesc as of cuda 13.3
    integer(c_int) :: addressMode(3)
    integer(c_int) :: filterMode
    integer(c_int) :: readMode
    integer(c_int) :: sRGB
    real(c_float) :: borderColor(4)
    integer(c_int) :: normalizedCoords
    integer(c_int) :: maxAnisotropy
    integer(c_int) :: mipmapFilterMode
    real(c_float) :: mipmapLevelBias
    real(c_float) :: minMipmapLevelClamp
    real(c_float) :: maxMipmapLevelClamp
    integer(c_int) :: disableTrilinearOptimization
    integer(c_int) :: seamlessCubemap
  end type hipTextureDesc
#else
  type, bind(c) :: hipTextureDesc
    integer(c_int) :: addressMode(3) = 0
    integer(c_int) :: filterMode = 0
    integer(c_int) :: readMode = 0
    integer(c_int) :: sRGB = 0
    real(c_float) :: borderColor(4) = 0
    integer(c_int) :: normalizedCoords = 0
    integer(c_int) :: maxAnisotropy = 0
    integer(c_int) :: mipmapFilterMode = 0
    real(c_float) :: mipmapLevelBias = 0
    real(c_float) :: minMipmapLevelClamp = 0
    real(c_float) :: maxMipmapLevelClamp = 0
  end type hipTextureDesc
#endif

  type, bind(c) :: surfaceReference
    type(c_ptr) :: surfaceObject = c_null_ptr
  end type surfaceReference

  type, bind(c) :: hipDevSmResource
    integer(c_int) :: smCount = 0
    integer(c_int) :: minSmPartitionSize = 0
    integer(c_int) :: smCoscheduledAlignment = 0
    integer(c_int) :: flags = 0
  end type hipDevSmResource

  type, bind(c) :: hipDevWorkqueueConfigResource
    integer(c_int) :: device = 0
    integer(c_int) :: wqConcurrencyLimit = 0
    integer(c_int) :: sharingScope = 0
  end type hipDevWorkqueueConfigResource

  type, bind(c) :: hipDevWorkqueueResource
    character(c_char) :: reserved(40) = c_null_char
  end type hipDevWorkqueueResource

  type, bind(c) :: hipDevResource
    integer(c_int) :: type = 0
    character(c_char) :: internal_padding(92) = c_null_char
    !> 40-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int32_t) :: anonymous_union(10) = 0
    type(c_ptr) :: nextResource = c_null_ptr
  end type hipDevResource

  type, bind(c) :: hipDevSmResourceGroupParams
    integer(c_int) :: smCount = 0
    integer(c_int) :: coscheduledSmCount = 0
    integer(c_int) :: preferredCoscheduledSmCount = 0
    integer(c_int) :: flags = 0
    integer(c_int) :: reserved(12) = 0
  end type hipDevSmResourceGroupParams

  type, bind(c) :: hipIpcMemHandle_t
    character(c_char) :: reserved(64) = c_null_char
  end type hipIpcMemHandle_t

  type, bind(c) :: hipIpcEventHandle_t
    character(c_char) :: reserved(64) = c_null_char
  end type hipIpcEventHandle_t

  type, bind(c) :: hipMemFabricHandle_t
    character(c_char) :: data(64) = c_null_char
  end type hipMemFabricHandle_t

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipFuncAttributes  ! cudaFuncAttributes as of cuda 13.3
    integer(c_size_t) :: sharedSizeBytes
    integer(c_size_t) :: constSizeBytes
    integer(c_size_t) :: localSizeBytes
    integer(c_int) :: maxThreadsPerBlock
    integer(c_int) :: numRegs
    integer(c_int) :: ptxVersion
    integer(c_int) :: binaryVersion
    integer(c_int) :: cacheModeCA
    integer(c_int) :: maxDynamicSharedSizeBytes
    integer(c_int) :: preferredShmemCarveout
    integer(c_int) :: clusterDimMustBeSet
    integer(c_int) :: requiredClusterWidth
    integer(c_int) :: requiredClusterHeight
    integer(c_int) :: requiredClusterDepth
    integer(c_int) :: clusterSchedulingPolicyPreference
    integer(c_int) :: nonPortableClusterSizeAllowed
    integer(c_int) :: deviceNodeUpdateStatus
    integer(c_int) :: reserved1
    integer(c_int) :: reserved(14)
  end type hipFuncAttributes
#else
  type, bind(c) :: hipFuncAttributes
    integer(c_int) :: binaryVersion = 0
    integer(c_int) :: cacheModeCA = 0
    integer(c_size_t) :: constSizeBytes = 0
    integer(c_size_t) :: localSizeBytes = 0
    integer(c_int) :: maxDynamicSharedSizeBytes = 0
    integer(c_int) :: maxThreadsPerBlock = 0
    integer(c_int) :: numRegs = 0
    integer(c_int) :: preferredShmemCarveout = 0
    integer(c_int) :: ptxVersion = 0
    integer(c_size_t) :: sharedSizeBytes = 0
  end type hipFuncAttributes
#endif

  type, bind(c) :: hipBatchMemOpNodeParams
    type(c_ptr) :: ctx = c_null_ptr
    integer(c_int) :: count = 0
    type(c_ptr) :: paramArray = c_null_ptr
    integer(c_int) :: flags = 0
  end type hipBatchMemOpNodeParams

  type, bind(c) :: hipMemAccessDesc
    type(hipMemLocation) :: location = hipMemLocation() !< Location on which the accessibility has to change
    integer(c_int) :: flags = 0 !< Accessibility flags to set
  end type hipMemAccessDesc

  type, bind(c) :: hipMemPoolProps
    integer(c_int) :: allocType = 0 !< Allocation type. Currently must be specified as @p hipMemAllocationTypePinned
    integer(c_int) :: handleTypes = 0 !< Handle types that will be supported by allocations from the pool
    type(hipMemLocation) :: location = hipMemLocation() !< Location where allocations should reside
    !> Windows-specific LPSECURITYATTRIBUTES required when @p hipMemHandleTypeWin32 is specified
    type(c_ptr) :: win32SecurityAttributes = c_null_ptr
    integer(c_size_t) :: maxSize = 0 !< Maximum pool size. When set to 0, defaults to a system dependent value
    character(c_char) :: reserved(56) = c_null_char !< Reserved for future use, must be 0
  end type hipMemPoolProps

  type, bind(c) :: hipMemPoolPtrExportData
    character(c_char) :: reserved(64) = c_null_char
  end type hipMemPoolPtrExportData

  type, bind(c) :: dim3
    integer(c_int32_t) :: x = 1 !< x
    integer(c_int32_t) :: y = 1 !< y
    integer(c_int32_t) :: z = 1 !< z
  end type dim3

  type, bind(c) :: hipLaunchParams
    type(c_ptr) :: func = c_null_ptr !< Device function symbol
    type(dim3) :: gridDim = dim3() !< Grid dimensions
    type(dim3) :: blockDim = dim3() !< Block dimensions
    type(c_ptr) :: args = c_null_ptr !< Arguments
    integer(c_size_t) :: sharedMem = 0 !< Shared memory
    type(c_ptr) :: stream = c_null_ptr !< Stream identifier
  end type hipLaunchParams

  type, bind(c) :: hipFunctionLaunchParams
    type(c_ptr) :: function = c_null_ptr !< Kernel to launch
    integer(c_int) :: gridDimX = 0 !< Width(X) of grid in blocks
    integer(c_int) :: gridDimY = 0 !< Height(Y) of grid in blocks
    integer(c_int) :: gridDimZ = 0 !< Depth(Z) of grid in blocks
    integer(c_int) :: blockDimX = 0 !< X dimension of each thread block
    integer(c_int) :: blockDimY = 0 !< Y dimension of each thread block
    integer(c_int) :: blockDimZ = 0 !< Z dimension of each thread block
    integer(c_int) :: sharedMemBytes = 0 !< Shared memory
    type(c_ptr) :: hStream = c_null_ptr !< Stream identifier
    type(c_ptr) :: kernelParams = c_null_ptr !< Kernel parameters
  end type hipFunctionLaunchParams

  type, bind(c) :: hipExternalMemoryHandleDesc
    integer(c_int) :: type = 0
    integer(c_int64_t) :: handle(2) = 0 !< 16-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int64_t) :: size = 0
    integer(c_int) :: flags = 0
    integer(c_int) :: reserved(16) = 0
  end type hipExternalMemoryHandleDesc

  type, bind(c) :: hipExternalMemoryBufferDesc
    integer(c_int64_t) :: offset = 0
    integer(c_int64_t) :: size = 0
    integer(c_int) :: flags = 0
    integer(c_int) :: reserved(16) = 0
  end type hipExternalMemoryBufferDesc

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipExternalMemoryMipmappedArrayDesc  ! cudaExternalMemoryMipmappedArrayDesc as of cuda 13.3
    integer(c_int64_t) :: offset
    type(hipChannelFormatDesc) :: formatDesc
    type(hipExtent) :: extent
    integer(c_int) :: flags
    integer(c_int) :: numLevels
    integer(c_int) :: reserved(16)
  end type hipExternalMemoryMipmappedArrayDesc
#else
  type, bind(c) :: hipExternalMemoryMipmappedArrayDesc
    integer(c_int64_t) :: offset = 0
    type(hipChannelFormatDesc) :: formatDesc = hipChannelFormatDesc()
    type(hipExtent) :: extent = hipExtent()
    integer(c_int) :: flags = 0
    integer(c_int) :: numLevels = 0
  end type hipExternalMemoryMipmappedArrayDesc
#endif

  type, bind(c) :: hipExternalSemaphoreHandleDesc
    integer(c_int) :: type = 0
    integer(c_int64_t) :: handle(2) = 0 !< 16-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int) :: flags = 0
    integer(c_int) :: reserved(16) = 0
  end type hipExternalSemaphoreHandleDesc

  type, bind(c) :: hipExternalSemaphoreSignalParams
    integer(c_int64_t) :: params(9) = 0 !< 72-byte unnamed C struct: keeps the layout exact, fields not individually accessible
    integer(c_int) :: flags = 0
    integer(c_int) :: reserved(16) = 0
  end type hipExternalSemaphoreSignalParams

  type, bind(c) :: hipExternalSemaphoreWaitParams
    integer(c_int64_t) :: params(9) = 0 !< 72-byte unnamed C struct: keeps the layout exact, fields not individually accessible
    integer(c_int) :: flags = 0
    integer(c_int) :: reserved(16) = 0
  end type hipExternalSemaphoreWaitParams

  type, bind(c) :: hipHostNodeParams
    type(c_funptr) :: fn = c_null_funptr
    type(c_ptr) :: userData = c_null_ptr
  end type hipHostNodeParams

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipKernelNodeParams  ! cudaKernelNodeParams as of cuda 13.3
    type(c_ptr) :: func
    type(dim3) :: gridDim
    type(dim3) :: blockDim
    integer(c_int) :: sharedMemBytes
    type(c_ptr) :: kernelParams
    type(c_ptr) :: extra
  end type hipKernelNodeParams
#else
  type, bind(c) :: hipKernelNodeParams
    type(dim3) :: blockDim = dim3()
    type(c_ptr) :: extra = c_null_ptr
    type(c_ptr) :: func = c_null_ptr
    type(dim3) :: gridDim = dim3()
    type(c_ptr) :: kernelParams = c_null_ptr
    integer(c_int) :: sharedMemBytes = 0
  end type hipKernelNodeParams
#endif

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipMemsetParams  ! cudaMemsetParams as of cuda 13.3
    type(c_ptr) :: dst
    integer(c_size_t) :: pitch
    integer(c_int) :: value
    integer(c_int) :: elementSize
    integer(c_size_t) :: width
    integer(c_size_t) :: height
  end type hipMemsetParams
#else
  type, bind(c) :: hipMemsetParams
    type(c_ptr) :: dst = c_null_ptr
    integer(c_int) :: elementSize = 0
    integer(c_size_t) :: height = 0
    integer(c_size_t) :: pitch = 0
    integer(c_int) :: value = 0
    integer(c_size_t) :: width = 0
  end type hipMemsetParams
#endif

  type, bind(c) :: hipMemAllocNodeParams
    type(hipMemPoolProps) :: poolProps = hipMemPoolProps() !< Pool properties, which contain where the location should reside
    type(c_ptr) :: accessDescs = c_null_ptr !< The number of memory access descriptors.
    integer(c_size_t) :: accessDescCount = 0 !< The number of access descriptors. Must not be bigger than the number of GPUs
    integer(c_size_t) :: bytesize = 0 !< The size of the requested allocation in bytes
    type(c_ptr) :: dptr = c_null_ptr !< Returned device address of the allocation
  end type hipMemAllocNodeParams

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipAccessPolicyWindow  ! cudaAccessPolicyWindow as of cuda 13.3
    type(c_ptr) :: base_ptr
    integer(c_size_t) :: num_bytes
    real(c_float) :: hitRatio
    integer(c_int) :: hitProp
    integer(c_int) :: missProp
  end type hipAccessPolicyWindow
#else
  type, bind(c) :: hipAccessPolicyWindow
    type(c_ptr) :: base_ptr = c_null_ptr !< Starting address of the access policy window
    integer(c_int) :: hitProp = 0 !< hipAccessProperty set for hit
    real(c_float) :: hitRatio = 0 !< hitRatio specifies percentage of lines assigned hitProp
    integer(c_int) :: missProp = 0 !< hipAccessProperty set for miss
    integer(c_size_t) :: num_bytes = 0 !< Size in bytes of the window policy.
  end type hipAccessPolicyWindow
#endif

  type, bind(c) :: hipLaunchMemSyncDomainMap
    character(c_char) :: default_ = c_null_char !< The default domain ID to use for designated kernels
    character(c_char) :: remote = c_null_char !< The remote domain ID to use for designated kernels
  end type hipLaunchMemSyncDomainMap

  type, bind(c) :: hipExtDynDataPrefetchRegion
    type(c_ptr) :: address = c_null_ptr !< Base address (must be cache-line aligned)
    integer(c_size_t) :: stride = 0 !< Stride between row starts in bytes
    integer(c_size_t) :: width = 0 !< Width of each row in bytes (must be a multiple of cache line size)
    integer(c_size_t) :: height = 0 !< Number of rows to prefetch
  end type hipExtDynDataPrefetchRegion

  type, bind(c) :: hipExtDynDataPrefetchConfig
    integer(c_int) :: numRegions = 0 !< Number of valid regions (1-max)
    integer(c_int) :: temporal = 0 !< Cache retention policy for prefetched data
    type(hipExtDynDataPrefetchRegion) :: regions(2) = hipExtDynDataPrefetchRegion() !< Prefetch regions
  end type hipExtDynDataPrefetchConfig

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipGraphInstantiateParams  ! cudaGraphInstantiateParams as of cuda 13.3
    integer(c_int64_t) :: flags
    type(c_ptr) :: uploadStream
    type(c_ptr) :: errNode_out
    integer(c_int) :: result_out
  end type hipGraphInstantiateParams
#else
  type, bind(c) :: hipGraphInstantiateParams
    type(c_ptr) :: errNode_out = c_null_ptr !< The node which caused instantiation to fail, if any
    integer(c_int64_t) :: flags = 0 !< Instantiation flags
    integer(c_int) :: result_out = 0 !< Whether instantiation was successful. If it failed, the reason why
    type(c_ptr) :: uploadStream = c_null_ptr !< Upload stream
  end type hipGraphInstantiateParams
#endif

  type, bind(c) :: hipMemAllocationProp
    integer(c_int) :: type = 0 !< Memory allocation type
    integer(c_int) :: requestedHandleType = 0 !< C union; also spelled requestedHandleTypes
    type(hipMemLocation) :: location = hipMemLocation() !< Memory location
    type(c_ptr) :: win32HandleMetaData = c_null_ptr !< Metadata for Win32 handles
    !> 4-byte unnamed C struct: keeps the layout exact, fields not individually accessible
    integer(c_int16_t) :: allocFlags(2) = 0
  end type hipMemAllocationProp

  type, bind(c) :: hipExternalSemaphoreSignalNodeParams
    type(c_ptr) :: extSemArray = c_null_ptr
    type(c_ptr) :: paramsArray = c_null_ptr
    integer(c_int) :: numExtSems = 0
  end type hipExternalSemaphoreSignalNodeParams

  type, bind(c) :: hipExternalSemaphoreWaitNodeParams
    type(c_ptr) :: extSemArray = c_null_ptr
    type(c_ptr) :: paramsArray = c_null_ptr
    integer(c_int) :: numExtSems = 0
  end type hipExternalSemaphoreWaitNodeParams

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipArrayMapInfo  ! CUarrayMapInfo as of cuda 13.3
    integer(c_int) :: resourceType
    integer(c_int64_t) :: resource(1)  ! 8-byte C union (CUmipmappedArray or CUarray)
    integer(c_int) :: subresourceType
    integer(c_int64_t) :: subresource(4)  ! 32-byte C union
    integer(c_int) :: memOperationType
    integer(c_int) :: memHandleType
    type(c_ptr) :: memHandle
    integer(c_int64_t) :: offset
    integer(c_int) :: deviceBitMask
    integer(c_int) :: flags
    integer(c_int) :: reserved(2)
  end type hipArrayMapInfo
#else
  type, bind(c) :: hipArrayMapInfo
    integer(c_int) :: resourceType = 0 !< Resource type
    integer(c_int64_t) :: resource(8) = 0 !< 64-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int) :: subresourceType = 0 !< Sparse subresource type
    integer(c_int64_t) :: subresource(4) = 0 !< 32-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int) :: memOperationType = 0 !< Memory operation type
    integer(c_int) :: memHandleType = 0 !< Memory handle type
    type(c_ptr) :: memHandle = c_null_ptr
    integer(c_int64_t) :: offset = 0 !< Offset within the memory
    integer(c_int) :: deviceBitMask = 0 !< Device ordinal bit mask
    integer(c_int) :: flags = 0 !< flags for future use, must be zero now.
    integer(c_int) :: reserved(2) = 0 !< Reserved for future use, must be zero now.
  end type hipArrayMapInfo
#endif

  type, bind(c) :: hipMemcpyNodeParams
    integer(c_int) :: flags = 0 !< Must be zero.
    integer(c_int) :: reserved(3) = 0 !< Must be zero.
    type(hipMemcpy3DParms) :: copyParams = hipMemcpy3DParms() !< Params set for the memory copy.
  end type hipMemcpyNodeParams

  type, bind(c) :: hipChildGraphNodeParams
    !> Either the child graph to clone into the node, or a handle to the graph possesed by the node used during query
    type(c_ptr) :: graph = c_null_ptr
  end type hipChildGraphNodeParams

  type, bind(c) :: hipEventWaitNodeParams
    type(c_ptr) :: event = c_null_ptr !< Event to wait on
  end type hipEventWaitNodeParams

  type, bind(c) :: hipEventRecordNodeParams
    type(c_ptr) :: event = c_null_ptr !< The event to be recorded when node executes
  end type hipEventRecordNodeParams

  type, bind(c) :: hipMemFreeNodeParams
    type(c_ptr) :: dptr = c_null_ptr !< the pointer to be freed
  end type hipMemFreeNodeParams

  type, bind(c) :: hipGraphNodeParams
    integer(c_int) :: type = 0
    integer(c_int) :: reserved0(3) = 0
    !> 232-byte C union: keeps the layout exact, members not individually accessible
    integer(c_int64_t) :: anonymous_union(29) = 0
    integer(c_int64_t) :: reserved2 = 0
  end type hipGraphNodeParams

#ifdef USE_CUDA_NAMES
  type,bind(c) :: hipGraphEdgeData  ! cudaGraphEdgeData as of cuda 13.3
    character(c_char) :: from_port
    character(c_char) :: to_port
    character(c_char) :: type
    character(c_char) :: reserved(5)
  end type hipGraphEdgeData
#else
  type, bind(c) :: hipGraphEdgeData
    !> This indicates when the dependency is triggered from the upstream node on the edge. The meaning is specfic to the node
    !> type. A value of 0 in all cases means full completion of the upstream node, with memory visibility to the downstream
    !> node or portion thereof (indicated by to_port). Only kernel nodes define non-zero ports. A kernel node can use the
    !> following output port types: hipGraphKernelNodePortDefault, hipGraphKernelNodePortProgrammatic, or
    !> hipGraphKernelNodePortLaunchCompletion.
    character(c_char) :: from_port = c_null_char
    character(c_char) :: reserved(5) = c_null_char !< These bytes are unused and must be zeroed
    character(c_char) :: to_port = c_null_char !< Currently no node types define non-zero ports. This field must be set to zero.
    character(c_char) :: type = c_null_char !< This should be populated with a value from hipGraphDependencyType
  end type hipGraphEdgeData
#endif

  type, bind(c) :: hipLaunchAttribute
    integer(c_int) :: id = 0 !< Identifier of the launch attribute
    character(c_char) :: pad(4) = c_null_char !< Padding to align the structure to 8 bytes
    integer(c_int64_t) :: anonymous_union(8) = 0 !< 64-byte C union: keeps the layout exact, members not individually accessible
  end type hipLaunchAttribute

  type, bind(c) :: hipLaunchConfig_t
    type(dim3) :: gridDim = dim3() !< Grid dimensions
    type(dim3) :: blockDim = dim3() !< Block dimensions
    integer(c_size_t) :: dynamicSmemBytes = 0 !< Dynamic shared-memory size per thread block
    type(c_ptr) :: stream = c_null_ptr !< Stream identifier
    type(c_ptr) :: attrs = c_null_ptr !< Attributes list
    integer(c_int) :: numAttrs = 0 !< Number of attributes
  end type hipLaunchConfig_t

  type, bind(c) :: HIP_LAUNCH_CONFIG
    integer(c_int) :: gridDimX = 0 !< Grid width in blocks
    integer(c_int) :: gridDimY = 0 !< Grid height in blocks
    integer(c_int) :: gridDimZ = 0 !< Grid depth in blocks
    integer(c_int) :: blockDimX = 0 !< Thread block dimension in X
    integer(c_int) :: blockDimY = 0 !< Thread block dimension in Y
    integer(c_int) :: blockDimZ = 0 !< Thread block dimension in Z
    integer(c_int) :: sharedMemBytes = 0 !< Dynamic shared-memory size in bytes per block
    type(c_ptr) :: hStream = c_null_ptr !< HIP stream identifier
    type(c_ptr) :: attrs = c_null_ptr !< Attribute list
    integer(c_int) :: numAttrs = 0 !< Number of attributes
  end type HIP_LAUNCH_CONFIG

  type, bind(c) :: hipArrayMemoryRequirements
    integer(c_size_t) :: alignment = 0
    integer(c_size_t) :: size = 0
  end type hipArrayMemoryRequirements

  type, bind(c) :: hipArraySparseProperties
    !> 12-byte unnamed C struct: keeps the layout exact, fields not individually accessible
    integer(c_int32_t) :: tileExtent(3) = 0
    integer(c_int) :: miptailFirstLevel = 0 !< First mip level at which the mip tail begins
    integer(c_int64_t) :: miptailSize = 0 !< Total size of the mip tail
    integer(c_int) :: flags = 0 !< Zero or `hipArraySparsePropertiesSingleMipTail`
    integer(c_int) :: reserved(4) = 0 !< Reserved for future use, must be zero now
  end type hipArraySparseProperties

end module hipfort_types
