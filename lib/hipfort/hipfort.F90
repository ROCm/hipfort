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

module hipfort
#ifdef USE_CUDA_NAMES
  use hipfort_cuda_errors
#endif
  use hipfort_enums
  use hipfort_types
  use hipfort_hipmalloc
  use hipfort_hipmemcpy
  use hipfort_hiphostregister
  use hipfort_auxiliary
  implicit none

  interface hipCreateChannelDesc
#ifdef USE_CUDA_NAMES
    function hipCreateChannelDesc_(x,y,z,w,f) bind(c, name="cudaCreateChannelDesc")
#else
    function hipCreateChannelDesc_(x,y,z,w,f) bind(c, name="hipCreateChannelDesc")
#endif
      import
      implicit none
      type(hipChannelFormatDesc) :: hipCreateChannelDesc_
      integer(c_int),value :: x
      integer(c_int),value :: y
      integer(c_int),value :: z
      integer(c_int),value :: w
      integer(c_int),value :: f
    end function
  end interface

  !> @ingroup Driver
  !>
  !>
  !>
  !>
  !>
  !>  @brief Explicitly initializes the HIP runtime.
  !>
  !>  @param [in] flags  Initialization flag, should be zero.
  !>
  !>  Most HIP APIs implicitly initialize the HIP runtime.
  !>  This API provides control over the timing of the initialization.
  !>
  !>  @note Applications that use fork() should not initialize the HIP runtime
  !>  before the fork when the child process will continue executing HIP code
  !>  without an immediate exec(). Instead, the parent and child processes should
  !>  initialize HIP independently after fork(). Inheriting HIP runtime state
  !>  across fork() may lead to undefined behavior or initialization failures.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipInit
#ifdef USE_CUDA_NAMES
    function hipInit_(flags) bind(c, name="cuInit")
#else
    function hipInit_(flags) bind(c, name="hipInit")
#endif
      import
      implicit none
      integer(c_int) :: hipInit_
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Returns the approximate HIP driver version.
  !>
  !>  @param [out] driverVersion driver version
  !>
  !>  HIP driver version shows up in the format:
  !>  HIP_VERSION_MAJOR * 10000000 + HIP_VERSION_MINOR * 100000 + HIP_VERSION_PATCH.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning The HIP driver version does not correspond to an exact CUDA driver revision.
  !>  On AMD platform, the API returns the HIP driver version, while on NVIDIA platform, it calls
  !>  the corresponding CUDA runtime API and returns the CUDA driver version.
  !>  There is no mapping/correlation between HIP driver version and CUDA driver version.
  !>
  !>  @see hipRuntimeGetVersion
  interface hipDriverGetVersion
#ifdef USE_CUDA_NAMES
    function hipDriverGetVersion_(driverVersion) bind(c, name="cudaDriverGetVersion")
#else
    function hipDriverGetVersion_(driverVersion) bind(c, name="hipDriverGetVersion")
#endif
      import
      implicit none
      integer(c_int) :: hipDriverGetVersion_
      type(c_ptr),value :: driverVersion
    end function

    module procedure hipDriverGetVersion_typed
  end interface

  !>  @brief Returns the approximate HIP Runtime version.
  !>
  !>  @param [out] runtimeVersion HIP runtime version
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning The version definition of HIP runtime is different from CUDA.
  !>  On AMD platform, the function returns HIP runtime version,
  !>  while on NVIDIA platform, it returns CUDA runtime version.
  !>  And there is no mapping/correlation between HIP version and CUDA version.
  !>
  !>  @see hipDriverGetVersion
  interface hipRuntimeGetVersion
#ifdef USE_CUDA_NAMES
    function hipRuntimeGetVersion_(runtimeVersion) bind(c, name="cudaRuntimeGetVersion")
#else
    function hipRuntimeGetVersion_(runtimeVersion) bind(c, name="hipRuntimeGetVersion")
#endif
      import
      implicit none
      integer(c_int) :: hipRuntimeGetVersion_
      type(c_ptr),value :: runtimeVersion
    end function

    module procedure hipRuntimeGetVersion_typed
  end interface

  !>  @brief Returns a handle to a compute device
  !>  @param [out] device Handle of device
  !>  @param [in] ordinal Device ordinal
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceGet
#ifdef USE_CUDA_NAMES
    function hipDeviceGet_(device,ordinal) bind(c, name="cuDeviceGet")
#else
    function hipDeviceGet_(device,ordinal) bind(c, name="hipDeviceGet")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGet_
      type(c_ptr),value :: device
      integer(c_int),value :: ordinal
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipDeviceGet_typed
#endif
  end interface

  !>  @brief Returns the compute capability of the device
  !>  @param [out] major Major compute capability version number
  !>  @param [out] minor Minor compute capability version number
  !>  @param [in] device Device ordinal
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceComputeCapability
#ifdef USE_CUDA_NAMES
    function hipDeviceComputeCapability_(major,minor,device) &
        bind(c, name="cuDeviceComputeCapability")
#else
    function hipDeviceComputeCapability_(major,minor,device) &
        bind(c, name="hipDeviceComputeCapability")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceComputeCapability_
      type(c_ptr),value :: major
      type(c_ptr),value :: minor
      integer(c_int),value :: device
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipDeviceComputeCapability_typed
#endif
  end interface

  !>  @brief Returns an identifer string for the device.
  !>  @param [out] name String of the device name
  !>  @param [in] len Maximum length of string to store in device name
  !>  @param [in] device Device ordinal
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceGetName
#ifdef USE_CUDA_NAMES
    function hipDeviceGetName_(name,len,device) bind(c, name="cuDeviceGetName")
#else
    function hipDeviceGetName_(name,len,device) bind(c, name="hipDeviceGetName")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetName_
      type(c_ptr),value :: name
      integer(c_int),value :: len
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Returns an UUID for the device.[BETA]
  !>  @param [out] uuid UUID for the device
  !>  @param [in] device device ordinal
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`,
  !>  `hipErrorNotInitialized`,
  !>  `hipErrorDeinitialized`
  interface hipDeviceGetUuid
#ifdef USE_CUDA_NAMES
    function hipDeviceGetUuid_(uuid,device) bind(c, name="cuDeviceGetUuid_v2")
#else
    function hipDeviceGetUuid_(uuid,device) bind(c, name="hipDeviceGetUuid")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetUuid_
      type(hipUUID) :: uuid
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Returns an LUID and device node mask for the device.
  !>  @param [out] luid Returned 8-byte locally unique identifier for the device
  !>  @param [out] deviceNodeMask Returned device node mask
  !>  @param [in] device Device ordinal
  !>
  !>  Returns identifying information (@p luid and @p deviceNodeMask) that allows the device to be
  !>  matched with graphics APIs. The LUID is only valid on Windows; on other platforms this
  !>  function
  !>  returns `hipErrorNotSupported` and does not modify @p luid or @p deviceNodeMask.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`,
  !>  `hipErrorNotInitialized`,
  !>  `hipErrorDeinitialized`, `hipErrorNotSupported`
  interface hipDeviceGetLuid
#ifdef USE_CUDA_NAMES
    function hipDeviceGetLuid_(luid,deviceNodeMask,device) bind(c, name="cuDeviceGetLuid")
#else
    function hipDeviceGetLuid_(luid,deviceNodeMask,device) bind(c, name="hipDeviceGetLuid")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetLuid_
      type(c_ptr),value :: luid
      type(c_ptr),value :: deviceNodeMask
      integer(c_int),value :: device
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipDeviceGetLuid_typed
#endif
  end interface

  !>  @brief Returns a value for attribute of link between two devices
  !>  @param [out] value Pointer of the value for the attrubute
  !>  @param [in] attr enum of hipDeviceP2PAttr to query
  !>  @param [in] srcDevice The source device of the link
  !>  @param [in] dstDevice The destination device of the link
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceGetP2PAttribute
#ifdef USE_CUDA_NAMES
    function hipDeviceGetP2PAttribute_(myValue,attr,srcDevice,dstDevice) &
        bind(c, name="cudaDeviceGetP2PAttribute")
#else
    function hipDeviceGetP2PAttribute_(myValue,attr,srcDevice,dstDevice) &
        bind(c, name="hipDeviceGetP2PAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetP2PAttribute_
      type(c_ptr),value :: myValue
      integer(c_int),value :: attr
      integer(c_int),value :: srcDevice
      integer(c_int),value :: dstDevice
    end function

    module procedure hipDeviceGetP2PAttribute_typed
  end interface

  !>  @brief Returns a PCI Bus Id string for the device, overloaded to take int device ID.
  !>  @param [out] pciBusId The string of PCI Bus Id format for the device
  !>  @param [in] len Maximum length of string
  !>  @param [in] device The device ordinal
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceGetPCIBusId
#ifdef USE_CUDA_NAMES
    function hipDeviceGetPCIBusId_(pciBusId,len,device) bind(c, name="cudaDeviceGetPCIBusId")
#else
    function hipDeviceGetPCIBusId_(pciBusId,len,device) bind(c, name="hipDeviceGetPCIBusId")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetPCIBusId_
      type(c_ptr),value :: pciBusId
      integer(c_int),value :: len
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Returns a handle to a compute device.
  !>  @param [out] device The handle of the device
  !>  @param [in] pciBusId The string of PCI Bus Id for the device
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipDeviceGetByPCIBusId
#ifdef USE_CUDA_NAMES
    function hipDeviceGetByPCIBusId_(device,pciBusId) bind(c, name="cudaDeviceGetByPCIBusId")
#else
    function hipDeviceGetByPCIBusId_(device,pciBusId) bind(c, name="hipDeviceGetByPCIBusId")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetByPCIBusId_
      type(c_ptr),value :: device
      type(c_ptr),value :: pciBusId
    end function

    module procedure hipDeviceGetByPCIBusId_typed
  end interface

  !>  @brief Returns the total amount of memory on the device.
  !>  @param [out] bytes The size of memory in bytes, on the device
  !>  @param [in] device The ordinal of the device
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceTotalMem
#ifdef USE_CUDA_NAMES
    function hipDeviceTotalMem_(bytes,device) bind(c, name="cuDeviceTotalMem_v2")
#else
    function hipDeviceTotalMem_(bytes,device) bind(c, name="hipDeviceTotalMem")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceTotalMem_
      type(c_ptr),value :: bytes
      integer(c_int),value :: device
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipDeviceTotalMem_typed
#endif
  end interface

  !> @ingroup Device
  !>
  !>
  !>
  !>
  !>
  !>  @brief Waits on all active streams on current device
  !>
  !>  When this command is invoked, the host thread gets blocked until all the commands associated
  !>  with streams associated with the device. HIP does not support multiple blocking modes (yet!).
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipSetDevice, hipDeviceReset
  interface hipDeviceSynchronize
#ifdef USE_CUDA_NAMES
    function hipDeviceSynchronize_() bind(c, name="cudaDeviceSynchronize")
#else
    function hipDeviceSynchronize_() bind(c, name="hipDeviceSynchronize")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceSynchronize_
    end function
  end interface

  !>  @brief The state of current device is discarded and updated to a fresh state.
  !>
  !>  Calling this function deletes all streams created, memory allocated, kernels running, events
  !>  created. Make sure that no other thread is using the device or streams, memory, kernels,
  !>  events
  !>  associated with the current device.
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipDeviceSynchronize
  interface hipDeviceReset
#ifdef USE_CUDA_NAMES
    function hipDeviceReset_() bind(c, name="cudaDeviceReset")
#else
    function hipDeviceReset_() bind(c, name="hipDeviceReset")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceReset_
    end function
  end interface

  !>  @brief Set default device to be used for subsequent hip API calls from this thread.
  !>
  !>  @param[in] deviceId - Valid device in range 0...`hipGetDeviceCount()`.
  !>
  !>  Sets @p device as the default device for the calling host thread.  Valid device id's are 0...
  !>  (`hipGetDeviceCount()`-1).
  !>
  !>  Many HIP APIs implicitly use the "default device" :
  !>
  !>  - Any device memory subsequently allocated from this host thread (using hipMalloc) will be
  !>  allocated on device.
  !>  - Any streams or events created from this host thread will be associated with device.
  !>  - Any kernels launched from this host thread (using hipLaunchKernel) will be executed on
  !>  device
  !>  (unless a specific stream is specified, in which case the device associated with that stream
  !>  will
  !>  be used).
  !>
  !>  This function may be called from any host thread. Multiple host threads may use the same
  !>  device.
  !>  This function does no synchronization with the previous or new device, and has very little
  !>  runtime overhead. Applications can use hipSetDevice to quickly switch the default device
  !>  before
  !>  making a HIP runtime call which uses the default device.
  !>
  !>  The default device is stored in thread-local-storage for each thread.
  !>  Thread-pool implementations may inherit the default device of the previous thread.  A good
  !>  practice is to always call hipSetDevice at the start of HIP coding sequency to establish a
  !>  known
  !>  standard device.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorNoDevice`
  !>
  !>  @see `hipGetDevice`, `hipGetDeviceCount`
  interface hipSetDevice
#ifdef USE_CUDA_NAMES
    function hipSetDevice_(deviceId) bind(c, name="cudaSetDevice")
#else
    function hipSetDevice_(deviceId) bind(c, name="hipSetDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipSetDevice_
      integer(c_int),value :: deviceId
    end function
  end interface

  !>  @brief Set a list of devices that can be used.
  !>
  !>  @param[in] device_arr - List of devices to try
  !>  @param[in] len - Number of devices in specified list
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>  @see `hipGetDevice`, `hipGetDeviceCount`, `hipSetDevice`, hipGetDeviceProperties,
  !>  `hipSetDeviceFlags`, hipChooseDevice
  interface hipSetValidDevices
#ifdef USE_CUDA_NAMES
    function hipSetValidDevices_(device_arr,len) bind(c, name="cudaSetValidDevices")
#else
    function hipSetValidDevices_(device_arr,len) bind(c, name="hipSetValidDevices")
#endif
      import
      implicit none
      integer(c_int) :: hipSetValidDevices_
      type(c_ptr),value :: device_arr
      integer(c_int),value :: len
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipSetValidDevices_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipSetValidDevices_rank_0,&
      hipSetValidDevices_rank_1
#endif
#endif
  end interface

  !>  @brief Return the default device id for the calling host thread.
  !>
  !>  @param [out] deviceId *device is written with the default device
  !>
  !>  HIP maintains an default device for each thread using thread-local-storage.
  !>  This device is used implicitly for HIP runtime APIs called by this thread.
  !>  hipGetDevice returns in * @p device the default device for the calling host thread.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>  @see hipSetDevice, hipGetDevicesizeBytes
  interface hipGetDevice
#ifdef USE_CUDA_NAMES
    function hipGetDevice_(deviceId) bind(c, name="cudaGetDevice")
#else
    function hipGetDevice_(deviceId) bind(c, name="hipGetDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipGetDevice_
      type(c_ptr),value :: deviceId
    end function

    module procedure hipGetDevice_typed
  end interface

  !>  @brief Return number of compute-capable devices.
  !>
  !>  @param [out] count Returns number of compute-capable devices.
  !>
  !>  @returns `hipSuccess`, `hipErrorNoDevice`
  !>
  !>
  !>  Returns in @p *count the number of devices that have ability to run compute commands. If there
  !>  are no such devices, then `hipGetDeviceCount` will return `hipErrorNoDevice`. If 1 or more
  !>  devices can be found, then hipGetDeviceCount returns `hipSuccess`.
  interface hipGetDeviceCount
#ifdef USE_CUDA_NAMES
    function hipGetDeviceCount_(count) bind(c, name="cudaGetDeviceCount")
#else
    function hipGetDeviceCount_(count) bind(c, name="hipGetDeviceCount")
#endif
      import
      implicit none
      integer(c_int) :: hipGetDeviceCount_
      type(c_ptr),value :: count
    end function

    module procedure hipGetDeviceCount_typed
  end interface

  !>  @brief Query for a specific device attribute.
  !>
  !>  @param [out] pi pointer to value to return
  !>  @param [in] attr attribute to query
  !>  @param [in] deviceId which device to query for information
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipDeviceGetAttribute
#ifdef USE_CUDA_NAMES
    function hipDeviceGetAttribute_(pi,attr,deviceId) bind(c, name="cudaDeviceGetAttribute")
#else
    function hipDeviceGetAttribute_(pi,attr,deviceId) bind(c, name="hipDeviceGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetAttribute_
      type(c_ptr),value :: pi
      integer(c_int),value :: attr
      integer(c_int),value :: deviceId
    end function

    module procedure hipDeviceGetAttribute_typed
  end interface

  !>  @brief Blocks until remote writes are visible to the specified scope
  !>
  !>  Blocks until GPUDirect RDMA writes to the target device, issued by a third-party device
  !>  such as an RDMA-capable NIC, are visible to the specified scope. This is a host-ordered
  !>  visibility barrier on inbound remote writes; it does not synchronize with any stream or
  !>  kernel.
  !>
  !>  If @p scope is at or within the scope reported by
  !>  `hipDeviceAttributeGPUDirectRDMAWritesOrdering`, the writes are already ordered by the
  !>  hardware and the call is a no-op.
  !>
  !>  Support is reported by `hipDeviceAttributeGPUDirectRDMAFlushWritesOptions`. The call
  !>  returns `hipErrorNotSupported` when that bitmask does not contain
  !>  `hipFlushGPUDirectRDMAWritesOptionHost`.
  !>
  !>  @param [in] target The target of the operation, see `hipFlushGPUDirectRDMAWritesTarget`
  !>  @param [in] scope  The scope of the operation, see `hipFlushGPUDirectRDMAWritesScope`
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipDeviceFlushGPUDirectRDMAWrites
#ifdef USE_CUDA_NAMES
    function hipDeviceFlushGPUDirectRDMAWrites_(target,scope) &
        bind(c, name="cudaDeviceFlushGPUDirectRDMAWrites")
#else
    function hipDeviceFlushGPUDirectRDMAWrites_(target,scope) &
        bind(c, name="hipDeviceFlushGPUDirectRDMAWrites")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceFlushGPUDirectRDMAWrites_
      integer(c_int),value :: target
      integer(c_int),value :: scope
    end function
  end interface

  !>  @brief Returns whether the device supports an execution affinity type, and the
  !>  device's CU-masking granularity.
  !>
  !>  For `hipExecAffinityTypeCUCount`, @p pi is always set to 1.
  !>
  !>  For `hipExtExecAffinityTypeGranularityCU` and `hipExtExecAffinityTypeGranularityWGP`,
  !>  @p pi reports the granularity the runtime will actually apply to a CU mask on this
  !>  device, so exactly one of the two is reported as supported and the other as
  !>  unsupported. This is an effective runtime property rather than a fixed hardware one:
  !>  WGP granularity is used on gfx10 through gfx12.4 and is controlled by the
  !>  GPU_ENABLE_WGP_MODE environment variable, which defaults to 1. Setting
  !>  GPU_ENABLE_WGP_MODE=0 makes those devices report CU granularity instead. gfx9 and
  !>  gfx12.5 and later always report CU granularity, regardless of that variable.
  !>
  !>  @param [out] pi   Set to 1 if @p type is supported, 0 otherwise.
  !>  @param [in]  type The `hipExecAffinityType` to query.
  !>  @param [in]  dev  The device ordinal to query.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`
  interface hipDeviceGetExecAffinitySupport
#ifdef USE_CUDA_NAMES
    function hipDeviceGetExecAffinitySupport_(pi,myType,dev) &
        bind(c, name="cuDeviceGetExecAffinitySupport")
#else
    function hipDeviceGetExecAffinitySupport_(pi,myType,dev) &
        bind(c, name="hipDeviceGetExecAffinitySupport")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetExecAffinitySupport_
      type(c_ptr),value :: pi
      integer(c_int),value :: myType
      integer(c_int),value :: dev
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipDeviceGetExecAffinitySupport_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipDeviceGetExecAffinitySupport_rank_0,&
      hipDeviceGetExecAffinitySupport_rank_1
#endif
#endif
  end interface

  !>  @brief Returns the default memory pool of the specified device
  !>
  !>  @param [out] mem_pool Default memory pool to return
  !>  @param [in] device    Device index for query the default memory pool
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @see hipDeviceGetDefaultMemPool, hipMallocAsync, hipMemPoolTrimTo, hipMemPoolGetAttribute,
  !>  hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipDeviceGetDefaultMemPool
#ifdef USE_CUDA_NAMES
    function hipDeviceGetDefaultMemPool_(mem_pool,device) &
        bind(c, name="cudaDeviceGetDefaultMemPool")
#else
    function hipDeviceGetDefaultMemPool_(mem_pool,device) bind(c, name="hipDeviceGetDefaultMemPool")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetDefaultMemPool_
      type(c_ptr) :: mem_pool
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Sets the current memory pool of a device
  !>
  !>  The memory pool must be local to the specified device.
  !>  @p hipMallocAsync allocates from the current mempool of the provided stream's device.
  !>  By default, a device's current memory pool is its default memory pool.
  !>
  !>  @note Use @p hipMallocFromPoolAsync for asynchronous memory allocations from a device
  !>  different than the one the stream runs on.
  !>
  !>  @param [in] device   Device index for the update
  !>  @param [in] mem_pool Memory pool for update as the current on the specified device
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`, `hipErrorNotSupported`
  !>
  !>  @see hipDeviceGetDefaultMemPool, hipMallocAsync, hipMemPoolTrimTo, hipMemPoolGetAttribute,
  !>  hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipDeviceSetMemPool
#ifdef USE_CUDA_NAMES
    function hipDeviceSetMemPool_(device,mem_pool) bind(c, name="cudaDeviceSetMemPool")
#else
    function hipDeviceSetMemPool_(device,mem_pool) bind(c, name="hipDeviceSetMemPool")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceSetMemPool_
      integer(c_int),value :: device
      type(c_ptr),value :: mem_pool
    end function
  end interface

  !>  @brief Gets the current memory pool for the specified device
  !>
  !>  Returns the last pool provided to @p hipDeviceSetMemPool for this device
  !>  or the device's default memory pool if @p hipDeviceSetMemPool has never been called.
  !>  By default the current mempool is the default mempool for a device,
  !>  otherwise the returned pool must have been set with @p hipDeviceSetMemPool.
  !>
  !>  @param [out] mem_pool Current memory pool on the specified device
  !>  @param [in] device    Device index to query the current memory pool
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @see hipDeviceGetDefaultMemPool, hipMallocAsync, hipMemPoolTrimTo, hipMemPoolGetAttribute,
  !>  hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipDeviceGetMemPool
#ifdef USE_CUDA_NAMES
    function hipDeviceGetMemPool_(mem_pool,device) bind(c, name="cudaDeviceGetMemPool")
#else
    function hipDeviceGetMemPool_(mem_pool,device) bind(c, name="hipDeviceGetMemPool")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetMemPool_
      type(c_ptr) :: mem_pool
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Gets the maximum width for 1D linear textures on the specified device
  !>
  !>  This function queries the maximum width, in elements, of 1D linear textures that can be
  !>  allocated
  !>  on the specified device. The maximum width depends on the texture element size and the
  !>  hardware
  !>  limitations of the device.
  !>
  !>  @param [out] max_width Maximum width, in elements, of 1D linear textures that the device can
  !>  support
  !>  @param [in] desc       Requested channel format
  !>  @param [in] device     Device index to query for maximum 1D texture width
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`
  !>
  !>  @see hipDeviceGetAttribute, hipMalloc, hipTexRefSetAddressMode
  interface hipDeviceGetTexture1DLinearMaxWidth
#ifdef USE_CUDA_NAMES
    function hipDeviceGetTexture1DLinearMaxWidth_(max_width,desc,device) &
        bind(c, name="cudaDeviceGetTexture1DLinearMaxWidth")
#else
    function hipDeviceGetTexture1DLinearMaxWidth_(max_width,desc,device) &
        bind(c, name="hipDeviceGetTexture1DLinearMaxWidth")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetTexture1DLinearMaxWidth_
      type(c_ptr),value :: max_width
      type(hipChannelFormatDesc) :: desc
      integer(c_int),value :: device
    end function

    module procedure hipDeviceGetTexture1DLinearMaxWidth_typed
  end interface

  !>  @brief Set L1/Shared cache partition.
  !>
  !>  @param [in] cacheConfig Cache configuration
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
  !>
  !>  Note: On AMD devices with a configurable LDS carveout, this is a hint used for kernels without
  !>  a
  !>  per-function preference. It is ignored on devices whose carveout is fixed.
  interface hipDeviceSetCacheConfig
#ifdef USE_CUDA_NAMES
    function hipDeviceSetCacheConfig_(cacheConfig) bind(c, name="cudaDeviceSetCacheConfig")
#else
    function hipDeviceSetCacheConfig_(cacheConfig) bind(c, name="hipDeviceSetCacheConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceSetCacheConfig_
      integer(c_int),value :: cacheConfig
    end function
  end interface

  !>  @brief Get Cache configuration for a specific Device
  !>
  !>  @param [out] cacheConfig Pointer of cache configuration
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
  !>  Note: Returns the value set by hipDeviceSetCacheConfig() on AMD devices with a configurable
  !>  LDS
  !>  carveout, and hipFuncCachePreferNone on devices whose carveout is fixed.
  interface hipDeviceGetCacheConfig
#ifdef USE_CUDA_NAMES
    function hipDeviceGetCacheConfig_(cacheConfig) bind(c, name="cudaDeviceGetCacheConfig")
#else
    function hipDeviceGetCacheConfig_(cacheConfig) bind(c, name="hipDeviceGetCacheConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetCacheConfig_
      type(c_ptr),value :: cacheConfig
    end function

    module procedure hipDeviceGetCacheConfig_typed
  end interface

  !>  @brief Gets resource limits of current device
  !>
  !>  The function queries the size of limit value, as required by the input enum value hipLimit_t,
  !>  which can be either `hipLimitStackSize`, `hipLimitMallocHeapSize`, or
  !>  `hipLimitPersistingL2CacheSize`. Any other input as default, the function will return
  !>  `hipErrorUnsupportedLimit`.
  !>
  !>  @param [out] pValue Returns the size of the limit in bytes
  !>  @param [in]  limit The limit to query
  !>
  !>  @returns `hipSuccess`, `hipErrorUnsupportedLimit`, `hipErrorInvalidValue`
  interface hipDeviceGetLimit
#ifdef USE_CUDA_NAMES
    function hipDeviceGetLimit_(pValue,limit) bind(c, name="cudaDeviceGetLimit")
#else
    function hipDeviceGetLimit_(pValue,limit) bind(c, name="hipDeviceGetLimit")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetLimit_
      type(c_ptr),value :: pValue
      integer(c_int),value :: limit
    end function

    module procedure hipDeviceGetLimit_typed
  end interface

  !>  @brief Sets resource limits of current device.
  !>
  !>  As the input enum limit,
  !>  `hipLimitStackSize` sets the limit value of the stack size on the current GPU device, per
  !>  thread.
  !>  The limit size can get via hipDeviceGetLimit. The size is in units of 256 dwords, up to the
  !>  limit
  !>  (128K - 16).
  !>
  !>  `hipLimitMallocHeapSize` sets the limit value of the heap used by the malloc()/free()
  !>  calls. For limit size, use the `hipDeviceGetLimit` API.
  !>
  !>  `hipLimitPersistingL2CacheSize` sets the persisting L2 cache size in bytes for the current
  !>  device.
  !>  The value must not exceed hipDeviceProp_t::persistingL2CacheMaxSize. Applications should
  !>  verify
  !>  that persistingL2CacheMaxSize is greater than 0 before using this limit.
  !>
  !>  Any other input as default, the funtion will return hipErrorUnsupportedLimit.
  !>
  !>  @param [in] limit Enum of hipLimit_t to set
  !>  @param [in] value The size of limit value in bytes
  !>
  !>  @returns `hipSuccess`, `hipErrorUnsupportedLimit`, `hipErrorInvalidValue`
  interface hipDeviceSetLimit
#ifdef USE_CUDA_NAMES
    function hipDeviceSetLimit_(limit,myValue) bind(c, name="cudaDeviceSetLimit")
#else
    function hipDeviceSetLimit_(limit,myValue) bind(c, name="hipDeviceSetLimit")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceSetLimit_
      integer(c_int),value :: limit
      integer(c_size_t),value :: myValue
    end function
  end interface

  !>  @brief Returns bank width of shared memory for current device
  !>
  !>  @param [out] pConfig The pointer of the bank width for shared memory
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  !>
  !>  Note: AMD devices and some Nvidia GPUS do not support shared cache banking, and the hint is
  !>  ignored on those architectures.
  interface hipDeviceGetSharedMemConfig
#ifdef USE_CUDA_NAMES
    function hipDeviceGetSharedMemConfig_(pConfig) bind(c, name="cudaDeviceGetSharedMemConfig")
#else
    function hipDeviceGetSharedMemConfig_(pConfig) bind(c, name="hipDeviceGetSharedMemConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetSharedMemConfig_
      type(c_ptr),value :: pConfig
    end function

    module procedure hipDeviceGetSharedMemConfig_typed
  end interface

  !>  @brief Gets the flags set for current device
  !>
  !>  @param [out] flags Pointer of the flags
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipGetDeviceFlags
#ifdef USE_CUDA_NAMES
    function hipGetDeviceFlags_(flags) bind(c, name="cudaGetDeviceFlags")
#else
    function hipGetDeviceFlags_(flags) bind(c, name="hipGetDeviceFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipGetDeviceFlags_
      type(c_ptr),value :: flags
    end function

    module procedure hipGetDeviceFlags_typed
  end interface

  !>  @brief The bank width of shared memory on current device is set
  !>
  !>  @param [in] config Configuration for the bank width of shared memory
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  !>
  !>  Note: AMD devices and some Nvidia GPUS do not support shared cache banking, and the hint is
  !>  ignored on those architectures.
  interface hipDeviceSetSharedMemConfig
#ifdef USE_CUDA_NAMES
    function hipDeviceSetSharedMemConfig_(config) bind(c, name="cudaDeviceSetSharedMemConfig")
#else
    function hipDeviceSetSharedMemConfig_(config) bind(c, name="hipDeviceSetSharedMemConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceSetSharedMemConfig_
      integer(c_int),value :: config
    end function
  end interface

  !>  @brief The current device behavior is changed according to the flags passed.
  !>
  !>  @param [in] flags Flag to set on the current device
  !>
  !>  The schedule flags impact how HIP waits for the completion of a command running on a device.
  !>
  !>  `hipDeviceScheduleSpin`         : HIP runtime will actively spin in the thread which submitted
  !>  the work until the command completes.  This offers the lowest latency, but will consume a CPU
  !>  core and may increase power.
  !>
  !>  `hipDeviceScheduleYield`        : The HIP runtime will yield the CPU to system so that other
  !>  tasks can use it. This may increase latency to detect the completion but will consume less
  !>  power and is friendlier to other tasks in the system.
  !>
  !>  `hipDeviceScheduleBlockingSync` : On ROCm platform, this is a synonym for
  !>  hipDeviceScheduleYield.
  !>
  !>  `hipDeviceScheduleAuto`         : This is the default value if the input 'flags' is zero.
  !>  Uses a heuristic to select between Spin and Yield modes. If the number of HIP contexts is
  !>  greater than the number of logical processors in the system, uses Spin scheduling, otherwise
  !>  uses Yield scheduling.
  !>
  !>  `hipDeviceMapHost` : Allows mapping host memory. On ROCm, this is always allowed and
  !>  the flag is ignored.
  !>
  !>  `hipDeviceLmemResizeToMax`      : This flag is silently ignored on ROCm.
  !>
  !>  @returns `hipSuccess`, `hipErrorNoDevice`, `hipErrorInvalidDevice`,
  !>  `hipErrorSetOnActiveProcess`
  interface hipSetDeviceFlags
#ifdef USE_CUDA_NAMES
    function hipSetDeviceFlags_(flags) bind(c, name="cudaSetDeviceFlags")
#else
    function hipSetDeviceFlags_(flags) bind(c, name="hipSetDeviceFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipSetDeviceFlags_
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Device which matches hipDeviceProp_t is returned
  !>
  !>  @param [out] device Pointer of the device
  !>  @param [in]  prop Pointer of the properties
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipChooseDeviceR0600
#ifdef USE_CUDA_NAMES
    function hipChooseDeviceR0600_(device,prop) bind(c, name="cudaChooseDevice")
#else
    function hipChooseDeviceR0600_(device,prop) bind(c, name="hipChooseDeviceR0600")
#endif
      import
      implicit none
      integer(c_int) :: hipChooseDeviceR0600_
      type(c_ptr),value :: device
      type(hipDeviceProp_t) :: prop
    end function

    module procedure hipChooseDeviceR0600_typed
  end interface

  !>  @brief Initialize the specified device to be used for GPU executions.
  !>
  !>  @param [in] device       Ordinal of the device to initialize.
  !>  @param [in] deviceFlags  Scheduling/context flags to apply to the device. Uses the same values
  !>                           as hipSetDeviceFlags (e.g. `hipDeviceScheduleSpin`,
  !>                           `hipDeviceScheduleYield`, `hipDeviceScheduleBlockingSync`,
  !>                           `hipDeviceScheduleAuto`). Only honored when @p flags is
  !>                           `hipInitDeviceFlagsAreValid`.
  !>  @param [in] flags        Must be either 0 or `hipInitDeviceFlagsAreValid`. When
  !>                           `hipInitDeviceFlagsAreValid`, @p deviceFlags are applied to the
  !>                           device;
  !>                           when 0, @p deviceFlags are ignored.
  !>
  !>  Initializes the runtime state for the requested device. Unlike hipSetDevice, this API
  !>  does NOT make the device current for the calling thread. On the ROCm platform the primary
  !>  context of every device is created eagerly during runtime initialization, so this call mainly
  !>  validates the device, applies the requested flags, and ensures the device's default stream is
  !>  created.
  !>
  !>  @returns `hipSuccess`, `hipErrorNoDevice`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>  @see hipSetDevice, hipSetDeviceFlags
  interface hipInitDevice
#ifdef USE_CUDA_NAMES
    function hipInitDevice_(device,deviceFlags,flags) bind(c, name="cudaInitDevice")
#else
    function hipInitDevice_(device,deviceFlags,flags) bind(c, name="hipInitDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipInitDevice_
      integer(c_int),value :: device
      integer(c_int),value :: deviceFlags
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Returns the link type and hop count between two devices
  !>
  !>  @param [in] device1 Ordinal for device1
  !>  @param [in] device2 Ordinal for device2
  !>  @param [out] linktype Returns the link type (See hsa_amd_link_info_type_t) between the two
  !>  devices
  !>  @param [out] hopcount Returns the hop count between the two devices
  !>
  !>  Queries and returns the HSA link type and the hop count between the two specified devices.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipExtGetLinkTypeAndHopCount
    function hipExtGetLinkTypeAndHopCount_(device1,device2,linktype,hopcount) &
        bind(c, name="hipExtGetLinkTypeAndHopCount")
      import
      implicit none
      integer(c_int) :: hipExtGetLinkTypeAndHopCount_
      integer(c_int),value :: device1
      integer(c_int),value :: device2
      type(c_ptr),value :: linktype
      type(c_ptr),value :: hopcount
    end function

    module procedure hipExtGetLinkTypeAndHopCount_typed
  end interface
#endif

  !>  @brief Gets an interprocess memory handle for an existing device memory
  !>           allocation
  !>
  !>  Takes a pointer to the base of an existing device memory allocation created
  !>  with hipMalloc and exports it for use in another process. This is a
  !>  lightweight operation and may be called multiple times on an allocation
  !>  without adverse effects.
  !>
  !>  If a region of memory is freed with hipFree and a subsequent call
  !>  to hipMalloc returns memory with the same device address,
  !>  hipIpcGetMemHandle will return a unique handle for the
  !>  new memory.
  !>
  !>  @param handle - Pointer to user allocated hipIpcMemHandle to return
  !>                     the handle in.
  !>  @param devPtr - Base pointer to previously allocated device memory
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidHandle`, `hipErrorOutOfMemory`, `hipErrorMapFailed`
  !>
  !>  @note This IPC memory related feature API on Windows may behave differently from Linux.
  interface hipIpcGetMemHandle
#ifdef USE_CUDA_NAMES
    function hipIpcGetMemHandle_(handle,devPtr) bind(c, name="cudaIpcGetMemHandle")
#else
    function hipIpcGetMemHandle_(handle,devPtr) bind(c, name="hipIpcGetMemHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipIpcGetMemHandle_
      type(hipIpcMemHandle_t) :: handle
      type(c_ptr),value :: devPtr
    end function
  end interface

  !>  @brief Opens an interprocess memory handle exported from another process
  !>           and returns a device pointer usable in the local process.
  !>
  !>  Maps memory exported from another process with hipIpcGetMemHandle into
  !>  the current device address space. For contexts on different devices
  !>  hipIpcOpenMemHandle can attempt to enable peer access between the
  !>  devices as if the user called hipDeviceEnablePeerAccess. This behavior is
  !>  controlled by the hipIpcMemLazyEnablePeerAccess flag.
  !>  hipDeviceCanAccessPeer can determine if a mapping is possible.
  !>
  !>  Contexts that may open hipIpcMemHandles are restricted in the following way.
  !>  hipIpcMemHandles from each device in a given process may only be opened
  !>  by one context per device per other process.
  !>
  !>  Memory returned from hipIpcOpenMemHandle must be freed with
  !>  hipIpcCloseMemHandle.
  !>
  !>  Calling hipFree on an exported memory region before calling
  !>  hipIpcCloseMemHandle in the importing context will result in undefined
  !>  behavior.
  !>
  !>  @param devPtr - Returned device pointer
  !>  @param handle - hipIpcMemHandle to open
  !>  @param flags - Flags for this operation. Must be specified as hipIpcMemLazyEnablePeerAccess
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`,
  !>   `hipErrorInvalidDevicePointer`
  !>
  !>  @note During multiple processes, using the same memory handle opened by the current context,
  !>  there is no guarantee that the same device poiter will be returned in @p *devPtr.
  !>  This is diffrent from CUDA.
  !>  @note This IPC memory related feature API on Windows may behave differently from Linux.
  interface hipIpcOpenMemHandle
#ifdef USE_CUDA_NAMES
    function hipIpcOpenMemHandle_(devPtr,handle,flags) bind(c, name="cudaIpcOpenMemHandle")
#else
    function hipIpcOpenMemHandle_(devPtr,handle,flags) bind(c, name="hipIpcOpenMemHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipIpcOpenMemHandle_
      type(c_ptr) :: devPtr
      type(hipIpcMemHandle_t),value :: handle
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Close memory mapped with hipIpcOpenMemHandle
  !>
  !>  Unmaps memory returnd by hipIpcOpenMemHandle. The original allocation
  !>  in the exporting process as well as imported mappings in other processes
  !>  will be unaffected.
  !>
  !>  Any resources used to enable peer access will be freed if this is the
  !>  last mapping using them.
  !>
  !>  @param devPtr - Device pointer returned by hipIpcOpenMemHandle
  !>
  !>  @returns `hipSuccess`, `hipErrorMapFailed`, `hipErrorInvalidHandle`
  !>
  !>  @note This IPC memory related feature API on Windows may behave differently from Linux.
  interface hipIpcCloseMemHandle
#ifdef USE_CUDA_NAMES
    function hipIpcCloseMemHandle_(devPtr) bind(c, name="cudaIpcCloseMemHandle")
#else
    function hipIpcCloseMemHandle_(devPtr) bind(c, name="hipIpcCloseMemHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipIpcCloseMemHandle_
      type(c_ptr),value :: devPtr
    end function
  end interface

  !>  @brief Gets an opaque interprocess handle for an event.
  !>
  !>  This opaque handle may be copied into other processes and opened with hipIpcOpenEventHandle.
  !>  Then hipEventRecord, hipEventSynchronize, hipStreamWaitEvent and hipEventQuery may be used in
  !>  either process. Operations on the imported event after the exported event has been freed with
  !>  hipEventDestroy will result in undefined behavior.
  !>
  !>  @param[out] handle - Pointer to hipIpcEventHandle to return the opaque event handle
  !>  @param[in] event - Event allocated with hipEventInterprocess and hipEventDisableTiming flags
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidConfiguration`, `hipErrorInvalidValue`
  !>
  !>  @note This IPC event related feature API is currently applicable on Linux.
  interface hipIpcGetEventHandle
#ifdef USE_CUDA_NAMES
    function hipIpcGetEventHandle_(handle,event) bind(c, name="cudaIpcGetEventHandle")
#else
    function hipIpcGetEventHandle_(handle,event) bind(c, name="hipIpcGetEventHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipIpcGetEventHandle_
      type(hipIpcEventHandle_t) :: handle
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Opens an interprocess event handles.
  !>
  !>  Opens an interprocess event handle exported from another process with hipIpcGetEventHandle.
  !>  The
  !>  returned hipEvent_t behaves like a locally created event with the hipEventDisableTiming flag
  !>  specified. This event need be freed with hipEventDestroy. Operations on the imported event
  !>  after
  !>  the exported event has been freed with hipEventDestroy will result in undefined behavior. If
  !>  the
  !>  function is called within the same process where handle is returned by hipIpcGetEventHandle,
  !>  it
  !>  will return hipErrorInvalidContext.
  !>
  !>  @param[out] event - Pointer to hipEvent_t to return the event
  !>  @param[in] handle - The opaque interprocess handle to open
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`
  !>
  !>  @note This IPC event related feature API is currently applicable on Linux.
  interface hipIpcOpenEventHandle
#ifdef USE_CUDA_NAMES
    function hipIpcOpenEventHandle_(event,handle) bind(c, name="cudaIpcOpenEventHandle")
#else
    function hipIpcOpenEventHandle_(event,handle) bind(c, name="hipIpcOpenEventHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipIpcOpenEventHandle_
      type(c_ptr) :: event
      type(hipIpcEventHandle_t),value :: handle
    end function
  end interface

  !> @ingroup Execution
  !>
  !>
  !>
  !>
  !>
  !>
  !>  @brief Set attribute for a specific function
  !>
  !>  @param [in] func Pointer of the function
  !>  @param [in] attr Attribute to set
  !>  @param [in] value Value to set
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDeviceFunction`, `hipErrorInvalidValue`
  !>
  !>  Note: AMD devices and some Nvidia GPUS do not support shared cache banking, and the hint is
  !>  ignored on those architectures.
  interface hipFuncSetAttribute
#ifdef USE_CUDA_NAMES
    function hipFuncSetAttribute_(func,attr,myValue) bind(c, name="cudaFuncSetAttribute")
#else
    function hipFuncSetAttribute_(func,attr,myValue) bind(c, name="hipFuncSetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipFuncSetAttribute_
      type(c_ptr),value :: func
      integer(c_int),value :: attr
      integer(c_int),value :: myValue
    end function
  end interface

  !>  @brief Set attribute for a specific kernel
  !>
  !>  @param [in] attrib Attribute to set
  !>  @param [in] value Value to set
  !>  @param [in] kernel Kernel to set attribute for
  !>  @param [in] dev Device kernel execute on
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`,
  !>  `hipErrorInvalidDevice`, `hipErrorInvalidDeviceFunction`, `hipErrorMissingConfiguration`
  !>  Note: AMD devices and some Nvidia GPUS do not support reconfigurable cache. This hint is
  !>  ignored
  !>  on those architectures.
  interface hipKernelSetAttribute
#ifdef USE_CUDA_NAMES
    function hipKernelSetAttribute_(attrib,myValue,kernel,dev) bind(c, name="cuKernelSetAttribute")
#else
    function hipKernelSetAttribute_(attrib,myValue,kernel,dev) bind(c, name="hipKernelSetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelSetAttribute_
      integer(c_int),value :: attrib
      integer(c_int),value :: myValue
      type(c_ptr),value :: kernel
      integer(c_int),value :: dev
    end function
  end interface

  !>  @brief Set a device-wide attribute for a kernel on a specific device.
  !>
  !>  Sets @p attr for @p kernel on @p device without requiring @p device to be
  !>  current. Supported attributes are `hipFuncAttributeMaxDynamicSharedMemorySize`,
  !>  `hipFuncAttributePreferredSharedMemoryCarveout`,
  !>  `hipFuncAttributeRequiredClusterWidth`,
  !>  `hipFuncAttributeRequiredClusterHeight`,
  !>  `hipFuncAttributeRequiredClusterDepth`,
  !>  `hipFuncAttributeNonPortableClusterSizeAllowed`, and
  !>  `hipFuncAttributeClusterSchedulingPolicyPreference`.
  !>
  !>  Attributes set with `hipFuncSetAttribute` override values set by this function
  !>  for the corresponding device, regardless of call order.
  !>
  !>  @note On AMD devices, non-portable cluster size and cluster scheduling policy
  !>  are stored for readback but may not affect dispatch.
  !>
  !>  @param [in] kernel Kernel to set the attribute for
  !>  @param [in] attr Attribute to set
  !>  @param [in] value Value to set
  !>  @param [in] device Device ordinal on which to set the attribute
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidResourceHandle`, `hipErrorInvalidValue`,
  !>  `hipErrorInvalidDevice`, `hipErrorInvalidDeviceFunction`
  interface hipKernelSetAttributeForDevice
#ifdef USE_CUDA_NAMES
    function hipKernelSetAttributeForDevice_(kernel,attr,myValue,device) &
        bind(c, name="cudaKernelSetAttributeForDevice")
#else
    function hipKernelSetAttributeForDevice_(kernel,attr,myValue,device) &
        bind(c, name="hipKernelSetAttributeForDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelSetAttributeForDevice_
      type(c_ptr),value :: kernel
      integer(c_int),value :: attr
      integer(c_int),value :: myValue
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Function will be extracted for specific kernel
  !>
  !>  @param [out] pFunc  Pointer to function handle for the kernel
  !>  @param [in] kernel  kernel to get handle for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotFound`
  interface hipKernelGetFunction
#ifdef USE_CUDA_NAMES
    function hipKernelGetFunction_(pFunc,kernel) bind(c, name="cuKernelGetFunction")
#else
    function hipKernelGetFunction_(pFunc,kernel) bind(c, name="hipKernelGetFunction")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelGetFunction_
      type(c_ptr) :: pFunc
      type(c_ptr),value :: kernel
    end function
  end interface

  !>  @brief Sets the preferred carveout setting for the specific kernel on a device
  !>
  !>  On devices that allow setting a L1/shared memory split, this function allows to specify a
  !>  preference:
  !>  - hipFuncCachePreferNone no preference for shared memory or L1 (default)
  !>  - hipFuncCachePreferShared prefer larger shared memory and smaller L1 cache
  !>  - hipFuncCachePreferL1 prefer larger L1 cache and smaller shared memory
  !>  - hipFuncCachePreferEqual prefer equal size L1 cache and shared memory
  !>  This is only a hint and the underlying driver might not honor the setting. Additionally,
  !>  a call to hipFuncSetCacheConfig(), referring to the same symbol and device, would override the
  !>  value passed here, regardless of the relative execution order between the calls.
  !>
  !>  hipKernelSetAttributeForDevice() can also be used to set a L1/shared memory split preference,
  !>  in a more fine grained fashion. All AMD devices that support setting the carveout support this
  !>  function too.
  !>
  !>  As not all Nvidia devices allow setting a fine grained (numeric percentage) carveout
  !>  value, when having a mixture of devices, where some support and others do not support numeric
  !>  carveouts, hipKernelSetCacheConfig could be use to establish a baseline.
  !>
  !>  The call does nothing on devices whose carveout is fixed.
  !>
  !>  @param [in] kernel  The kernel whose carveout will be specified
  !>  @param [in] config  The enumeration specifying the L1/shared memory split
  !>  @param [in] device  The device where change the carveout for the specific kernel
  !>
  !>  @returns `hipErrorInvalidResourceHandle`, `hipErrorInvalidDevice`,
  !>  `hipErrorInvalidDeviceFunction`,
  !>  `hipErrorMissingConfiguration`, `hipErrorInvalidValue`
  !>
  !>  @see hipKernelSetAttributeForDevice
  interface hipKernelSetCacheConfig
#ifdef USE_CUDA_NAMES
    function hipKernelSetCacheConfig_(kernel,config,device) bind(c, name="cuKernelSetCacheConfig")
#else
    function hipKernelSetCacheConfig_(kernel,config,device) bind(c, name="hipKernelSetCacheConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelSetCacheConfig_
      type(c_ptr),value :: kernel
      integer(c_int),value :: config
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Set Cache configuration for a specific function
  !>
  !>  @param [in] func Pointer of the function.
  !>  @param [in] config Configuration to set.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`
  !>  Note: AMD devices and some Nvidia GPUS do not support reconfigurable cache. This hint is
  !>  ignored
  !>  on those architectures.
  interface hipFuncSetCacheConfig
#ifdef USE_CUDA_NAMES
    function hipFuncSetCacheConfig_(func,config) bind(c, name="cudaFuncSetCacheConfig")
#else
    function hipFuncSetCacheConfig_(func,config) bind(c, name="hipFuncSetCacheConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipFuncSetCacheConfig_
      type(c_ptr),value :: func
      integer(c_int),value :: config
    end function
  end interface

  !>  @brief Set shared memory configuation for a specific function
  !>
  !>  @param [in] func Pointer of the function
  !>  @param [in] config Configuration
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDeviceFunction`, `hipErrorInvalidValue`
  !>
  !>  Note: AMD devices and some Nvidia GPUS do not support shared cache banking, and the hint is
  !>  ignored on those architectures.
  interface hipFuncSetSharedMemConfig
#ifdef USE_CUDA_NAMES
    function hipFuncSetSharedMemConfig_(func,config) bind(c, name="cudaFuncSetSharedMemConfig")
#else
    function hipFuncSetSharedMemConfig_(func,config) bind(c, name="hipFuncSetSharedMemConfig")
#endif
      import
      implicit none
      integer(c_int) :: hipFuncSetSharedMemConfig_
      type(c_ptr),value :: func
      integer(c_int),value :: config
    end function
  end interface

  !> @ingroup Error
  !>
  !>
  !>
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>  @brief Return last error returned by any HIP runtime API call and resets the stored error code
  !>  to
  !>  `hipSuccess`
  !>
  !>  @returns return code from last HIP called from the active host thread
  !>
  !>  Returns the last error that has been returned by any of the runtime calls in the same host
  !>  thread, and then resets the saved error to `hipSuccess`.
  !>
  !>  @see hipGetErrorString, hipGetLastError, hipPeakAtLastError, hipError_t
  interface hipGetLastError
#ifdef USE_CUDA_NAMES
    function hipGetLastError_() bind(c, name="cudaGetLastError")
#else
    function hipGetLastError_() bind(c, name="hipGetLastError")
#endif
      import
      implicit none
      integer(c_int) :: hipGetLastError_
    end function
  end interface

  !>  @brief Return last error returned by any HIP runtime API call and resets the stored error code
  !>  to
  !>  `hipSuccess`
  !>
  !>  @returns return code from last HIP called from the active host thread
  !>
  !>  Returns the last error that has been returned by any of the runtime calls in the same host
  !>  thread, and then resets the saved error to `hipSuccess`.
  !>
  !>  @see hipGetErrorString, hipGetLastError, hipPeakAtLastError, hipError_t
#ifndef USE_CUDA_NAMES
  interface hipExtGetLastError
    function hipExtGetLastError_() bind(c, name="hipExtGetLastError")
      import
      implicit none
      integer(c_int) :: hipExtGetLastError_
    end function
  end interface
#endif

  !>  @brief Return last error returned by any HIP runtime API call.
  !>
  !>  @returns `hipSuccess`
  !>
  !>  Returns the last error that has been returned by any of the runtime calls in the same host
  !>  thread. Unlike hipGetLastError, this function does not reset the saved error code.
  !>
  !>  @see hipGetErrorString, hipGetLastError, hipPeakAtLastError, hipError_t
  interface hipPeekAtLastError
#ifdef USE_CUDA_NAMES
    function hipPeekAtLastError_() bind(c, name="cudaPeekAtLastError")
#else
    function hipPeekAtLastError_() bind(c, name="hipPeekAtLastError")
#endif
      import
      implicit none
      integer(c_int) :: hipPeekAtLastError_
    end function
  end interface

  !>  @brief Return hip error as text string form.
  !>
  !>  @param hip_error - Error code to convert to name.
  !>  @returns const char pointer to the NULL-terminated error name
  !>
  !>  @see hipGetErrorString, hipGetLastError, hipPeakAtLastError, hipError_t
  interface hipGetErrorName
#ifdef USE_CUDA_NAMES
    function hipGetErrorName_(hip_error) bind(c, name="cudaGetErrorName")
#else
    function hipGetErrorName_(hip_error) bind(c, name="hipGetErrorName")
#endif
      import
      implicit none
      type(c_ptr) :: hipGetErrorName_
      integer(c_int),value :: hip_error
    end function
  end interface

  !>  @brief Return handy text string message to explain the error which occurred
  !>
  !>  @param hipError - Error code to convert to string.
  !>  @returns const char pointer to the NULL-terminated error string
  !>
  !>  @see hipGetErrorName, hipGetLastError, hipPeakAtLastError, hipError_t
  interface hipGetErrorString
#ifdef USE_CUDA_NAMES
    function hipGetErrorString_(hipError) bind(c, name="cudaGetErrorString")
#else
    function hipGetErrorString_(hipError) bind(c, name="hipGetErrorString")
#endif
      import
      implicit none
      type(c_ptr) :: hipGetErrorString_
      integer(c_int),value :: hipError
    end function
  end interface

  !>  @brief Return hip error as text string form.
  !>
  !>  @param [in] hipError Error code to convert to string.
  !>  @param [out] errorString char pointer to the NULL-terminated error string
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipGetErrorName, hipGetLastError, hipPeakAtLastError, hipError_t
#ifndef USE_CUDA_NAMES
  interface hipDrvGetErrorName
    function hipDrvGetErrorName_(hipError,errorString) bind(c, name="hipDrvGetErrorName")
      import
      implicit none
      integer(c_int) :: hipDrvGetErrorName_
      integer(c_int),value :: hipError
      type(c_ptr) :: errorString
    end function
  end interface
#endif

  !>  @brief Return handy text string message to explain the error which occurred
  !>
  !>  @param [in] hipError Error code to convert to string.
  !>  @param [out] errorString char pointer to the NULL-terminated error string
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipGetErrorName, hipGetLastError, hipPeakAtLastError, hipError_t
#ifndef USE_CUDA_NAMES
  interface hipDrvGetErrorString
    function hipDrvGetErrorString_(hipError,errorString) bind(c, name="hipDrvGetErrorString")
      import
      implicit none
      integer(c_int) :: hipDrvGetErrorString_
      integer(c_int),value :: hipError
      type(c_ptr) :: errorString
    end function
  end interface
#endif

  !>  @brief Creates an asynchronous stream.
  !>
  !>  @param[out] stream - Valid pointer to hipStream_t.  This function writes the memory with the
  !>  newly created stream.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Creates a new asynchronous stream with its associated current device. The @p stream returns an
  !>  opaque handle that can be used to reference the newly created stream in subsequent hipStream*
  !>  commands. The stream is allocated on the heap and will remain allocated even if the handle
  !>  goes
  !>  out-of-scope. To release the memory used by the stream, the application must call
  !>  hipStreamDestroy.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipStreamCreateWithFlags, hipStreamCreateWithPriority, hipStreamSynchronize,
  !>  hipStreamWaitEvent, hipStreamDestroy
  interface hipStreamCreate
#ifdef USE_CUDA_NAMES
    function hipStreamCreate_(stream) bind(c, name="cudaStreamCreate")
#else
    function hipStreamCreate_(stream) bind(c, name="hipStreamCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamCreate_
      type(c_ptr) :: stream
    end function
  end interface

  !>  @brief Creates an asynchronous stream with flag.
  !>
  !>  @param[out] stream - Pointer to new stream
  !>  @param[in] flags - Parameters to control stream creation
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Creates a new asynchronous stream with its associated current device. @p stream returns an
  !>  opaque handle that can be used to reference the newly created stream in subsequent hipStream*
  !>  commands. The stream is allocated on the heap and will remain allocated even if the handle
  !>  goes out-of-scope. To release the memory used by the stream, application must call
  !>  hipStreamDestroy.
  !>
  !>  The @p flags parameter controls behavior of the stream. The valid values are
  !>  `hipStreamDefault`
  !>  and `hipStreamNonBlocking`.
  !>
  !>  @see hipStreamCreate, hipStreamCreateWithPriority, hipStreamSynchronize, hipStreamWaitEvent,
  !>  hipStreamDestroy.
  interface hipStreamCreateWithFlags
#ifdef USE_CUDA_NAMES
    function hipStreamCreateWithFlags_(stream,flags) bind(c, name="cudaStreamCreateWithFlags")
#else
    function hipStreamCreateWithFlags_(stream,flags) bind(c, name="hipStreamCreateWithFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamCreateWithFlags_
      type(c_ptr) :: stream
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Creates an asynchronous stream with the specified priority.
  !>
  !>  @param[out] stream - Pointer to new stream
  !>  @param[in] flags - Parameters to control stream creation
  !>  @param[in] priority - Priority of the stream. Lower numbers represent higher priorities.
  !>  Stream priority is disabled at this time.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Creates a new asynchronous stream with the specified priority, with its associated current
  !>  device.
  !>  @p stream returns an opaque handle that can be used to reference the newly created stream in
  !>  subsequent hipStream* commands. The stream is allocated on the heap and will remain allocated
  !>  even if the handle goes out-of-scope. To release the memory used by the stream, application
  !>  must
  !>  call hipStreamDestroy.
  !>
  !>  The @p flags parameter controls behavior of the stream. The valid values are
  !>  `hipStreamDefault`
  !>  and `hipStreamNonBlocking`.
  !>
  !>  @warning Stream priority is currently disabled to avoid queue-priority-related
  !>  issues in KFD.
  !>
  !>  @see hipStreamCreate, hipStreamSynchronize, hipStreamWaitEvent, hipStreamDestroy
  interface hipStreamCreateWithPriority
#ifdef USE_CUDA_NAMES
    function hipStreamCreateWithPriority_(stream,flags,priority) &
        bind(c, name="cudaStreamCreateWithPriority")
#else
    function hipStreamCreateWithPriority_(stream,flags,priority) &
        bind(c, name="hipStreamCreateWithPriority")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamCreateWithPriority_
      type(c_ptr) :: stream
      integer(c_int),value :: flags
      integer(c_int),value :: priority
    end function
  end interface

  !>  @brief Returns numerical values that correspond to the least and greatest stream priority.
  !>
  !>  @param[in, out] leastPriority - Pointer in which a value corresponding to least priority
  !>  is returned.
  !>  @param[in, out] greatestPriority - Pointer in which a value corresponding to
  !>  greatest priority. Stream priority is disabled at this time.
  !>  @returns `hipSuccess`
  !>
  !>  Returns in *leastPriority and *greatestPriority the numerical values that correspond to the
  !>  least and greatest stream priority respectively. Stream priorities follow a convention where
  !>  lower numbers imply greater priorities. The range of meaningful stream priorities is given by
  !>  [*leastPriority,*greatestPriority]. If the user attempts to create a stream with a priority
  !>  value that is outside the meaningful range as specified by this API, the priority is
  !>  automatically clamped to within the valid range.
  !>
  !>  @warning Stream priority is currently disabled to avoid queue-priority-related
  !>  issues in KFD.
  interface hipDeviceGetStreamPriorityRange
#ifdef USE_CUDA_NAMES
    function hipDeviceGetStreamPriorityRange_(leastPriority,greatestPriority) &
        bind(c, name="cudaDeviceGetStreamPriorityRange")
#else
    function hipDeviceGetStreamPriorityRange_(leastPriority,greatestPriority) &
        bind(c, name="hipDeviceGetStreamPriorityRange")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetStreamPriorityRange_
      type(c_ptr),value :: leastPriority
      type(c_ptr),value :: greatestPriority
    end function

    module procedure hipDeviceGetStreamPriorityRange_typed
  end interface

  !>  @brief Destroys the specified stream.
  !>
  !>  @param[in] stream - Stream identifier
  !>  @returns `hipSuccess` `hipErrorInvalidHandle`
  !>
  !>  Destroys the specified stream.
  !>
  !>  If commands are still executing on the specified stream, some may complete execution before
  !>  the
  !>  queue is deleted.
  !>
  !>  The queue may be destroyed while some commands are still inflight, or may wait for all
  !>  commands
  !>  queued to the stream before destroying it.
  !>
  !>  @see hipStreamCreate, hipStreamCreateWithFlags, hipStreamCreateWithPriority, hipStreamQuery,
  !>  hipStreamWaitEvent, hipStreamSynchronize
  interface hipStreamDestroy
#ifdef USE_CUDA_NAMES
    function hipStreamDestroy_(stream) bind(c, name="cudaStreamDestroy")
#else
    function hipStreamDestroy_(stream) bind(c, name="hipStreamDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamDestroy_
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Returns `hipSuccess` if all of the operations in the specified @p stream have
  !>  completed, or
  !>  `hipErrorNotReady` if not.
  !>
  !>  @param[in] stream - Stream to query
  !>
  !>  @returns `hipSuccess`, `hipErrorNotReady`, `hipErrorInvalidHandle`
  !>
  !>  This is thread-safe and returns a snapshot of the current state of the queue. However, if
  !>  other
  !>  host threads are sending work to the stream, the status may change immediately after the
  !>  function
  !>  is called.  It is typically used for debug.
  !>
  !>  @see hipStreamCreate, hipStreamCreateWithFlags, hipStreamCreateWithPriority,
  !>  hipStreamWaitEvent,
  !>  hipStreamSynchronize, hipStreamDestroy
  interface hipStreamQuery
#ifdef USE_CUDA_NAMES
    function hipStreamQuery_(stream) bind(c, name="cudaStreamQuery")
#else
    function hipStreamQuery_(stream) bind(c, name="hipStreamQuery")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamQuery_
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Waits for all commands in the stream to complete.
  !>
  !>  @param[in] stream - Stream identifier.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidHandle`
  !>
  !>  This command is host-synchronous : the host will block until all operations on the specified
  !>  stream with its associated device are completed. On multiple device systems, the @p stream is
  !>  associated with its device, no need to call hipSetDevice before this API.
  !>
  !>  This command follows standard null-stream semantics. Specifying the null stream will cause the
  !>  command to wait for other streams on the same device to complete all pending operations.
  !>
  !>  This command honors the `hipDeviceScheduleBlockingSync` flag, which controls whether the wait
  !>  is
  !>  active or blocking.
  !>
  !>  @see hipStreamCreate, hipStreamCreateWithFlags, hipStreamCreateWithPriority,
  !>  hipStreamWaitEvent,
  !>  hipStreamDestroy
  interface hipStreamSynchronize
#ifdef USE_CUDA_NAMES
    function hipStreamSynchronize_(stream) bind(c, name="cudaStreamSynchronize")
#else
    function hipStreamSynchronize_(stream) bind(c, name="hipStreamSynchronize")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamSynchronize_
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Makes the specified compute stream wait for the specified event
  !>
  !>  @param[in] stream - Stream to make wait
  !>  @param[in] event - Event to wait on
  !>  @param[in] flags - Parameters to control the operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidHandle`, `hipErrorInvalidValue`,
  !>  `hipErrorStreamCaptureInvalidated`, `hipErrorStreamCaptureMerge`,
  !>  `hipErrorStreamCaptureIsolation`
  !>
  !>  This function inserts a wait operation into the specified stream.
  !>  All future work submitted to @p stream will wait until @p event reports completion before
  !>  beginning execution.
  !>
  !>  The wait captures the state of @p event at the time of this call. A subsequent
  !>  hipEventRecord() on the same event does not modify or extend a wait already enqueued:
  !>  the pending wait still completes when the work of the earlier record completes.
  !>
  !>  @p event may have been recorded on a different device than @p stream. The synchronization
  !>  is enforced on the GPU without blocking the host.
  !>
  !>  This function uses standard default stream semantics. When @p stream is the legacy default
  !>  stream (@p hipStreamLegacy, or NULL when the per-thread default stream is not enabled), the
  !>  wait is inserted after all prior work on every blocking stream of the same device has been
  !>  observed, and all subsequent work on those blocking streams waits for the wait to complete.
  !>  When @p stream is the per-thread default stream (@p hipStreamPerThread, or NULL or
  !>  @p hipStreamLegacy when the per-thread default stream is enabled), the wait applies only
  !>  to that per-thread stream. It still synchronizes bidirectionally with the legacy default
  !>  stream, but does not synchronize with other user-created blocking streams on the device.
  !>
  !>  Flags include:
  !>    hipEventWaitDefault: Default event creation flag.
  !>    hipEventWaitExternal: Wait is captured in the graph as an external event node when
  !>                            performing stream capture
  !>
  !>  @see hipStreamCreate, hipStreamCreateWithFlags, hipStreamCreateWithPriority,
  !>  hipStreamSynchronize, hipStreamDestroy
  interface hipStreamWaitEvent
#ifdef USE_CUDA_NAMES
    function hipStreamWaitEvent_(stream,event,flags) bind(c, name="cudaStreamWaitEvent")
#else
    function hipStreamWaitEvent_(stream,event,flags) bind(c, name="hipStreamWaitEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamWaitEvent_
      type(c_ptr),value :: stream
      type(c_ptr),value :: event
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Returns flags associated with this stream.
  !>
  !>  @param[in] stream - Stream to be queried
  !>  @param[in,out] flags - Pointer to an unsigned integer in which the stream's flags are returned
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`.
  !>
  !>  @see hipStreamCreateWithFlags
  interface hipStreamGetFlags
#ifdef USE_CUDA_NAMES
    function hipStreamGetFlags_(stream,flags) bind(c, name="cudaStreamGetFlags")
#else
    function hipStreamGetFlags_(stream,flags) bind(c, name="hipStreamGetFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetFlags_
      type(c_ptr),value :: stream
      type(c_ptr),value :: flags
    end function

    module procedure hipStreamGetFlags_typed
  end interface

  !>  @brief Queries the Id of a stream.
  !>
  !>  @param[in] stream - Stream to be queried
  !>  @param[in,out] streamId - Pointer to an unsigned long long in which the stream's id is
  !>  returned
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`.
  !>
  !>  @see hipStreamCreateWithFlags, hipStreamGetFlags, hipStreamCreateWithPriority,
  !>  hipStreamGetPriority
  interface hipStreamGetId
#ifdef USE_CUDA_NAMES
    function hipStreamGetId_(stream,streamId) bind(c, name="cudaStreamGetId")
#else
    function hipStreamGetId_(stream,streamId) bind(c, name="hipStreamGetId")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetId_
      type(c_ptr),value :: stream
      type(c_ptr),value :: streamId
    end function

    module procedure hipStreamGetId_typed
  end interface

  !>  @brief Queries the priority of a stream.
  !>
  !>  @param[in] stream - Stream to be queried
  !>  @param[in,out] priority - Pointer to an unsigned integer in which the stream's priority is
  !>  returned
  !>
  !>  @warning Stream priority is currently disabled by default to avoid queue-priority-related
  !>  issues in KFD.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`.
  !>
  !>  @see hipStreamCreateWithPriority
  interface hipStreamGetPriority
#ifdef USE_CUDA_NAMES
    function hipStreamGetPriority_(stream,priority) bind(c, name="cudaStreamGetPriority")
#else
    function hipStreamGetPriority_(stream,priority) bind(c, name="hipStreamGetPriority")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetPriority_
      type(c_ptr),value :: stream
      type(c_ptr),value :: priority
    end function

    module procedure hipStreamGetPriority_typed
  end interface

  !>  @brief Gets the device associated with the stream.
  !>
  !>  @param[in] stream - Stream to be queried
  !>  @param[out] device - Device associated with the stream
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorContextIsDestroyed`,
  !>  `hipErrorInvalidHandle`,
  !>  `hipErrorNotInitialized`, `hipErrorDeinitialized`, `hipErrorInvalidContext`
  !>
  !>  @see hipStreamCreate, hipStreamDestroy, hipDeviceGetStreamPriorityRange
  interface hipStreamGetDevice
#ifdef USE_CUDA_NAMES
    function hipStreamGetDevice_(stream,device) bind(c, name="cudaStreamGetDevice")
#else
    function hipStreamGetDevice_(stream,device) bind(c, name="hipStreamGetDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetDevice_
      type(c_ptr),value :: stream
      type(c_ptr),value :: device
    end function

    module procedure hipStreamGetDevice_typed
  end interface

  !>  @brief Creates an asynchronous stream with the specified CU mask.
  !>
  !>  @param[out] stream - Pointer to new stream
  !>  @param[in] cuMaskSize - Size of CU mask bit array passed in.
  !>  @param[in] cuMask - Bit-vector representing the CU mask. Each active bit represents using one
  !>  CU.
  !>  The first 32 bits represent the first 32 CUs, and so on. If its size is greater than physical
  !>  CU number (i.e., multiProcessorCount member of hipDeviceProp_t), the extra elements are
  !>  ignored.
  !>  It is user's responsibility to make sure the input is meaningful.
  !>  @returns `hipSuccess`, `hipErrorInvalidHandle`, `hipErrorInvalidValue`
  !>
  !>  Creates  a new asynchronous stream with the specified CU mask.  @p stream returns an opaque
  !>  handle that can be used to reference the newly created stream in subsequent hipStream*
  !>  commands.
  !>  The stream is allocated on the heap and will remain allocated even if the handle goes
  !>  out-of-scope. To release the memory used by the stream, application must call
  !>  hipStreamDestroy.
  !>
  !>  @see hipStreamCreate, hipStreamSynchronize, hipStreamWaitEvent, hipStreamDestroy
#ifndef USE_CUDA_NAMES
  interface hipExtStreamCreateWithCUMask
    function hipExtStreamCreateWithCUMask_(stream,cuMaskSize,cuMask) &
        bind(c, name="hipExtStreamCreateWithCUMask")
      import
      implicit none
      integer(c_int) :: hipExtStreamCreateWithCUMask_
      type(c_ptr) :: stream
      integer(c_int32_t),value :: cuMaskSize
      type(c_ptr),value :: cuMask
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipExtStreamCreateWithCUMask_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipExtStreamCreateWithCUMask_rank_0,&
      hipExtStreamCreateWithCUMask_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Gets CU mask associated with an asynchronous stream
  !>
  !>  @param[in] stream - Stream to be queried
  !>  @param[in] cuMaskSize - Number of the block of memories (uint32_t *) allocated by user
  !>  @param[out] cuMask - Pointer to a pre-allocated block of memories (uint32_t *) in which
  !>  the stream's CU mask is returned. The CU mask is returned in a chunck of 32 bits where
  !>  each active bit represents one active CU.
  !>  @returns `hipSuccess`, `hipErrorInvalidHandle`, `hipErrorInvalidValue`
  !>
  !>  @see hipStreamCreate, hipStreamSynchronize, hipStreamWaitEvent, hipStreamDestroy
#ifndef USE_CUDA_NAMES
  interface hipExtStreamGetCUMask
    function hipExtStreamGetCUMask_(stream,cuMaskSize,cuMask) bind(c, name="hipExtStreamGetCUMask")
      import
      implicit none
      integer(c_int) :: hipExtStreamGetCUMask_
      type(c_ptr),value :: stream
      integer(c_int32_t),value :: cuMaskSize
      type(c_ptr),value :: cuMask
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipExtStreamGetCUMask_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipExtStreamGetCUMask_rank_0,&
      hipExtStreamGetCUMask_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Adds a callback to be called on the host after all currently enqueued items in the
  !>  stream
  !>  have completed.  For each hipStreamAddCallback call, a callback will be executed exactly once.
  !>  The callback will block later work in the stream until it is finished.
  !>
  !>  @param[in] stream - Stream to add callback to
  !>  @param[in] callback - The function to call once preceding stream operations are complete
  !>  @param[in] userData - User specified data to be passed to the callback function
  !>  @param[in] flags - Reserved for future use, must be 0
  !>  @returns `hipSuccess`, `hipErrorInvalidHandle`, `hipErrorNotSupported`
  !>
  !>  @see hipStreamCreate, hipStreamCreateWithFlags, hipStreamQuery, hipStreamSynchronize,
  !>  hipStreamWaitEvent, hipStreamDestroy, hipStreamCreateWithPriority
  interface hipStreamAddCallback
#ifdef USE_CUDA_NAMES
    function hipStreamAddCallback_(stream,callback,userData,flags) &
        bind(c, name="cudaStreamAddCallback")
#else
    function hipStreamAddCallback_(stream,callback,userData,flags) &
        bind(c, name="hipStreamAddCallback")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamAddCallback_
      type(c_ptr),value :: stream
      type(c_funptr),value :: callback
      type(c_ptr),value :: userData
      integer(c_int),value :: flags
    end function
  end interface

  !> @brief Sets stream attribute. Updated attribute is applied to work submitted to the stream.
  !>  @param[in] stream - Stream to set attributes to
  !>  @param[in] attr - Attribute ID for the attribute to set
  !>  @param[in] myValue - Attribute value for the attribute to set
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`
  interface hipStreamSetAttribute
#ifdef USE_CUDA_NAMES
    function hipStreamSetAttribute_(stream,attr,myValue) bind(c, name="cudaStreamSetAttribute")
#else
    function hipStreamSetAttribute_(stream,attr,myValue) bind(c, name="hipStreamSetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamSetAttribute_
      type(c_ptr),value :: stream
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !> @brief queries stream attribute.
  !>  @param[in] stream - Stream to get attributes from
  !>  @param[in] attr - Attribute ID for the attribute to query
  !>  @param[out] value_out - Attribute value output
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`
  interface hipStreamGetAttribute
#ifdef USE_CUDA_NAMES
    function hipStreamGetAttribute_(stream,attr,value_out) bind(c, name="cudaStreamGetAttribute")
#else
    function hipStreamGetAttribute_(stream,attr,value_out) bind(c, name="hipStreamGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetAttribute_
      type(c_ptr),value :: stream
      integer(c_int),value :: attr
      type(c_ptr),value :: value_out
    end function
  end interface

  !> @brief Copies attributes from source stream to destination stream.
  !>  @param[in] dst - Destination stream
  !>  @param[in] src - Source stream
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipStreamCopyAttributes
#ifdef USE_CUDA_NAMES
    function hipStreamCopyAttributes_(dst,src) bind(c, name="cudaStreamCopyAttributes")
#else
    function hipStreamCopyAttributes_(dst,src) bind(c, name="hipStreamCopyAttributes")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamCopyAttributes_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
    end function
  end interface

  !>  @brief Enqueues a wait command to the stream.[BETA]
  !>
  !>  @param [in] stream - Stream identifier
  !>  @param [in] ptr    - Pointer to memory object allocated using `hipMallocSignalMemory` flag
  !>  @param [in] value  - Value to be used in compare operation
  !>  @param [in] flags - Defines the compare operation, supported values are
  !>  `hipStreamWaitValueGte`
  !>  `hipStreamWaitValueEq`, `hipStreamWaitValueAnd` and `hipStreamWaitValueNor`
  !>  @param [in] mask   - Mask to be applied on value at memory before it is compared with value,
  !>  default value is set to enable every bit
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Enqueues a wait command to the stream, all operations enqueued on this stream after this, will
  !>  not execute until the defined wait condition is true.
  !>
  !>  `hipStreamWaitValueGte`: waits until *ptr&mask >= value
  !>
  !>  `hipStreamWaitValueEq` : waits until *ptr&mask == value
  !>
  !>  `hipStreamWaitValueAnd`: waits until ((*ptr&mask) & value) != 0
  !>
  !>  `hipStreamWaitValueNor`: waits until ~((*ptr&mask) | (value&mask)) != 0
  !>
  !>  @note when using `hipStreamWaitValueNor`, mask is applied on both 'value' and '*ptr'.
  !>
  !>  @note Support for `hipStreamWaitValue32` can be queried using 'hipDeviceGetAttribute()' and
  !>  'hipDeviceAttributeCanUseStreamWaitValue' flag.
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  !>
  !>  @see hipExtMallocWithFlags, hipFree, hipStreamWaitValue64, hipStreamWriteValue64,
  !>  hipStreamWriteValue32, hipDeviceGetAttribute
  interface hipStreamWaitValue32
#ifdef USE_CUDA_NAMES
    function hipStreamWaitValue32_(stream,ptr,myValue,flags,mask) &
        bind(c, name="cuStreamWaitValue32_v2")
#else
    function hipStreamWaitValue32_(stream,ptr,myValue,flags,mask) &
        bind(c, name="hipStreamWaitValue32")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamWaitValue32_
      type(c_ptr),value :: stream
      type(c_ptr),value :: ptr
      integer(c_int32_t),value :: myValue
      integer(c_int),value :: flags
      integer(c_int32_t),value :: mask
    end function
  end interface

  !>  @brief Enqueues a wait command to the stream.[BETA]
  !>
  !>  @param [in] stream - Stream identifier
  !>  @param [in] ptr    - Pointer to memory object allocated using 'hipMallocSignalMemory' flag
  !>  @param [in] value  - Value to be used in compare operation
  !>  @param [in] flags - Defines the compare operation, supported values are
  !>  `hipStreamWaitValueGte`
  !>  `hipStreamWaitValueEq`, `hipStreamWaitValueAnd` and `hipStreamWaitValueNor`.
  !>  @param [in] mask   - Mask to be applied on value at memory before it is compared with value
  !>  default value is set to enable every bit
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Enqueues a wait command to the stream, all operations enqueued on this stream after this, will
  !>  not execute until the defined wait condition is true.
  !>
  !>  `hipStreamWaitValueGte`: waits until *ptr&mask >= value
  !>
  !>  `hipStreamWaitValueEq` : waits until *ptr&mask == value
  !>
  !>  `hipStreamWaitValueAnd`: waits until ((*ptr&mask) & value) != 0
  !>
  !>  `hipStreamWaitValueNor`: waits until ~((*ptr&mask) | (value&mask)) != 0
  !>
  !>  @note when using `hipStreamWaitValueNor`, mask is applied on both 'value' and '*ptr'.
  !>
  !>  @note Support for hipStreamWaitValue64 can be queried using 'hipDeviceGetAttribute()' and
  !>  'hipDeviceAttributeCanUseStreamWaitValue' flag.
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  !>
  !>  @see hipExtMallocWithFlags, hipFree, hipStreamWaitValue32, hipStreamWriteValue64,
  !>  hipStreamWriteValue32, hipDeviceGetAttribute
  interface hipStreamWaitValue64
#ifdef USE_CUDA_NAMES
    function hipStreamWaitValue64_(stream,ptr,myValue,flags,mask) &
        bind(c, name="cuStreamWaitValue64_v2")
#else
    function hipStreamWaitValue64_(stream,ptr,myValue,flags,mask) &
        bind(c, name="hipStreamWaitValue64")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamWaitValue64_
      type(c_ptr),value :: stream
      type(c_ptr),value :: ptr
      integer(c_int64_t),value :: myValue
      integer(c_int),value :: flags
      integer(c_int64_t),value :: mask
    end function
  end interface

  !>  @brief Enqueues a write command to the stream.[BETA]
  !>
  !>  @param [in] stream - Stream identifier
  !>  @param [in] ptr    - Pointer to a GPU accessible memory object
  !>  @param [in] value  - Value to be written
  !>  @param [in] flags  - reserved, ignored for now, will be used in future releases
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Enqueues a write command to the stream, write operation is performed after all earlier
  !>  commands
  !>  on this stream have completed the execution.
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  !>
  !>  @see hipExtMallocWithFlags, hipFree, hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64
  interface hipStreamWriteValue32
#ifdef USE_CUDA_NAMES
    function hipStreamWriteValue32_(stream,ptr,myValue,flags) &
        bind(c, name="cuStreamWriteValue32_v2")
#else
    function hipStreamWriteValue32_(stream,ptr,myValue,flags) bind(c, name="hipStreamWriteValue32")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamWriteValue32_
      type(c_ptr),value :: stream
      type(c_ptr),value :: ptr
      integer(c_int32_t),value :: myValue
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Enqueues a write command to the stream.[BETA]
  !>
  !>  @param [in] stream - Stream identifier
  !>  @param [in] ptr    - Pointer to a GPU accessible memory object
  !>  @param [in] value  - Value to be written
  !>  @param [in] flags  - reserved, ignored for now, will be used in future releases
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Enqueues a write command to the stream, write operation is performed after all earlier
  !>  commands
  !>  on this stream have completed the execution.
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  !>
  !>  @see hipExtMallocWithFlags, hipFree, hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64
  interface hipStreamWriteValue64
#ifdef USE_CUDA_NAMES
    function hipStreamWriteValue64_(stream,ptr,myValue,flags) &
        bind(c, name="cuStreamWriteValue64_v2")
#else
    function hipStreamWriteValue64_(stream,ptr,myValue,flags) bind(c, name="hipStreamWriteValue64")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamWriteValue64_
      type(c_ptr),value :: stream
      type(c_ptr),value :: ptr
      integer(c_int64_t),value :: myValue
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Enqueues an array of stream memory operations in the stream.[BETA]
  !>
  !>  @param [in] stream      - Stream identifier
  !>  @param [in] count       - The number of operations in the array. Must be less than 256
  !>  @param [in] paramArray  - The types and parameters of the individual operations.
  !>  @param [in] flags       - Reserved for future expansion; must be 0.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Batch operations to synchronize the stream via memory operations.
  !>
  !>  @warning This API is marked as beta, meaning, while this is feature complete,
  !>  it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64. hipStreamWriteValue64
  interface hipStreamBatchMemOp
#ifdef USE_CUDA_NAMES
    function hipStreamBatchMemOp_(stream,count,paramArray,flags) &
        bind(c, name="cuStreamBatchMemOp_v2")
#else
    function hipStreamBatchMemOp_(stream,count,paramArray,flags) bind(c, name="hipStreamBatchMemOp")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamBatchMemOp_
      type(c_ptr),value :: stream
      integer(c_int),value :: count
      type(c_ptr),value :: paramArray
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Creates a batch memory operation node and adds it to a graph.[BETA]
  !>
  !>  @param [out] phGraphNode     - Returns the newly created node
  !>  @param [in] hGraph           - Graph to which to add the node
  !>  @param [in] dependencies     -  Dependencies of the node
  !>  @param [in] numDependencies  - Number of dependencies
  !>  @param [in] nodeParams       - Parameters for the node
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is marked as beta, meaning, while this is feature complete,
  !>  it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64. hipStreamWriteValue64, hipStreamBatchMemOp
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddBatchMemOpNode_(phGraphNode,hGraph,dependencies,numDependencies, &
        nodeParams) &
        bind(c, name="cuGraphAddBatchMemOpNode")
#else
    function hipGraphAddBatchMemOpNode_(phGraphNode,hGraph,dependencies,numDependencies, &
        nodeParams) &
        bind(c, name="hipGraphAddBatchMemOpNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddBatchMemOpNode_
      type(c_ptr) :: phGraphNode
      type(c_ptr),value :: hGraph
      type(c_ptr),value :: dependencies
      integer(c_size_t),value :: numDependencies
      type(hipBatchMemOpNodeParams) :: nodeParams
    end function
  end interface

  interface hipGraphAddBatchMemOpNode

    module procedure hipGraphAddBatchMemOpNode_opt
  end interface

  !>  @brief Returns a batch mem op node's parameters.[BETA]
  !>
  !>  @param [in] hNode           - Node to get the parameters for
  !>  @param [in] nodeParams_out  - Pointer to return the parameters
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Returns the parameters of batch mem op node hNode in nodeParams_out.
  !>  The paramArray returned in nodeParams_out is owned by the node.
  !>  This memory remains valid until the node is destroyed or its parameters are modified,
  !>  and should not be modified directly.
  !>
  !>  @warning This API is marked as beta, meaning, while this is feature complete,
  !>  it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64. hipStreamWriteValue64. hipGraphBatchMemOpNodeSetParams
  interface hipGraphBatchMemOpNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphBatchMemOpNodeGetParams_(hNode,nodeParams_out) &
        bind(c, name="cuGraphBatchMemOpNodeGetParams")
#else
    function hipGraphBatchMemOpNodeGetParams_(hNode,nodeParams_out) &
        bind(c, name="hipGraphBatchMemOpNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphBatchMemOpNodeGetParams_
      type(c_ptr),value :: hNode
      type(hipBatchMemOpNodeParams) :: nodeParams_out
    end function
  end interface

  !>  @brief Sets the batch mem op node's parameters.[BETA]
  !>
  !>  @param [in] hNode       - Node to set the parameters for
  !>  @param [in] nodeParams  - Parameters to copy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Sets the parameters of batch mem op node hNode to nodeParams.
  !>
  !>  @warning This API is marked as beta, meaning, while this is feature complete,
  !>  it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64. hipStreamWriteValue64, hipGraphBatchMemOpNodeGetParams
  interface hipGraphBatchMemOpNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphBatchMemOpNodeSetParams_(hNode,nodeParams) &
        bind(c, name="cuGraphBatchMemOpNodeSetParams")
#else
    function hipGraphBatchMemOpNodeSetParams_(hNode,nodeParams) &
        bind(c, name="hipGraphBatchMemOpNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphBatchMemOpNodeSetParams_
      type(c_ptr),value :: hNode
      type(hipBatchMemOpNodeParams) :: nodeParams
    end function
  end interface

  !>  @brief Sets the parameters for a batch mem op node in the given graphExec.[BETA]
  !>
  !>  @param [in] hGraphExec  - The executable graph in which to set the specified node
  !>  @param [in] hNode - Batch mem op node from the graph from which graphExec was instantiated
  !>  @param [in] nodeParams  - Updated Parameters to set
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Sets the parameters of a batch mem op node in an executable graph hGraphExec.
  !>  The node is identified by the corresponding node hNode in the non-executable graph,
  !>  from which the executable graph was instantiated.
  !>
  !>  @warning This API is marked as beta, meaning, while this is feature complete,
  !>  it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipStreamWriteValue32, hipStreamWaitValue32,
  !>  hipStreamWaitValue64. hipStreamWriteValue64, hipStreamBatchMemOp
  interface hipGraphExecBatchMemOpNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecBatchMemOpNodeSetParams_(hGraphExec,hNode,nodeParams) &
        bind(c, name="cuGraphExecBatchMemOpNodeSetParams")
#else
    function hipGraphExecBatchMemOpNodeSetParams_(hGraphExec,hNode,nodeParams) &
        bind(c, name="hipGraphExecBatchMemOpNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecBatchMemOpNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(hipBatchMemOpNodeParams) :: nodeParams
    end function
  end interface

  !> @ingroup Event
  !>
  !>
  !>
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>  @brief Create an event with the specified flags
  !>
  !>  @param[out] event - Returns the newly created event.
  !>  @param[in] flags - Flags to control event behavior.  Valid values are `hipEventDefault`,
  !>  `hipEventBlockingSync`, `hipEventDisableTiming`, `hipEventInterprocess`
  !>  `hipEventDefault` : Default flag.  The event will use active synchronization and will support
  !>  timing. Blocking synchronization provides lowest possible latency at the expense of dedicating
  !>  a
  !>  CPU to poll on the event.
  !>  `hipEventBlockingSync` : The event will use blocking synchronization : if hipEventSynchronize
  !>  is
  !>  called on this event, the thread will block until the event completes. This can increase
  !>  latency
  !>  for the synchroniation but can result in lower power and more resources for other CPU threads.
  !>  `hipEventDisableTiming` : Disable recording of timing information. Events created with this
  !>  flag
  !>  would not record profiling data and provide best performance if used for synchronization.
  !>  `hipEventInterprocess` : The event can be used as an interprocess event. hipEventDisableTiming
  !>  flag also must be set when hipEventInterprocess flag is set.
  !>  `hipEventDisableSystemFence` : Disable acquire and release system scope fence. This may
  !>  improve performance but device memory may not be visible to the host and other devices
  !>  if this flag is set.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`,
  !>  `hipErrorLaunchFailure`, `hipErrorOutOfMemory`
  !>
  !>  @see hipEventCreate, hipEventSynchronize, hipEventDestroy, hipEventElapsedTime
  interface hipEventCreateWithFlags
#ifdef USE_CUDA_NAMES
    function hipEventCreateWithFlags_(event,flags) bind(c, name="cudaEventCreateWithFlags")
#else
    function hipEventCreateWithFlags_(event,flags) bind(c, name="hipEventCreateWithFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipEventCreateWithFlags_
      type(c_ptr) :: event
      integer(c_int),value :: flags
    end function
  end interface

  !>   Create an event
  !>
  !>  @param[out] event - Returns the newly created event.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`,
  !>  `hipErrorLaunchFailure`, `hipErrorOutOfMemory`
  !>
  !>  @see hipEventCreateWithFlags, hipEventRecord, hipEventQuery, hipEventSynchronize,
  !>  hipEventDestroy, hipEventElapsedTime
  interface hipEventCreate
#ifdef USE_CUDA_NAMES
    function hipEventCreate_(event) bind(c, name="cudaEventCreate")
#else
    function hipEventCreate_(event) bind(c, name="hipEventCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipEventCreate_
      type(c_ptr) :: event
    end function
  end interface

  !>  @brief Record an event in the specified stream.
  !>
  !>  @param[in] event - event to record.
  !>  @param[in] stream - stream in which to record event.
  !>  @param[in] flags - parameter for operations
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`,
  !>  `hipErrorInvalidHandle`, `hipErrorLaunchFailure`
  !>
  !>  hipEventQuery() or hipEventSynchronize() must be used to determine when the event
  !>  transitions from "recording" (after hipEventRecord() is called) to "recorded"
  !>  (when timestamps are set, if requested).
  !>
  !>  Events which are recorded in a non-NULL stream will transition to
  !>  from recording to "recorded" state when they reach the head of
  !>  the specified stream, after all previous
  !>  commands in that stream have completed executing.
  !>
  !>  Flags include:
  !>    hipEventRecordDefault: Default event creation flag.
  !>    hipEventRecordExternal: Event is captured in the graph as an external event node when
  !>                            performing stream capture
  !>
  !>  This function can be called multiple times on the same event and will overwrite the previously
  !>  captured state. The event then refers to the new record. Any hipStreamWaitEvent() calls
  !>  enqueued after this call will wait on the new record. Calls to hipStreamWaitEvent() that were
  !>  already enqueued before this call are not affected and will complete when the earlier record
  !>  completes.
  !>
  !>  If this function is called on an event whose previous record has not yet completed, the new
  !>  record replaces the previous one. Timing data from hipEventElapsedTime() may be undefined if
  !>  the previous record has not completed when this function is called.
  !>
  !>  @note: If this function is not called before use hipEventQuery() or hipEventSynchronize(),
  !>  `hipSuccess` is returned, meaning no pending event in the stream.
  !>
  !>  @see hipEventCreate, hipEventCreateWithFlags, hipEventQuery, hipEventSynchronize,
  !>  hipEventDestroy, hipEventElapsedTime
  interface hipEventRecordWithFlags
#ifdef USE_CUDA_NAMES
    function hipEventRecordWithFlags_(event,stream,flags) bind(c, name="cudaEventRecordWithFlags")
#else
    function hipEventRecordWithFlags_(event,stream,flags) bind(c, name="hipEventRecordWithFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipEventRecordWithFlags_
      type(c_ptr),value :: event
      type(c_ptr),value :: stream
      integer(c_int),value :: flags
    end function
  end interface

  interface hipEventRecord
#ifdef USE_CUDA_NAMES
    function hipEventRecord_(event,stream) bind(c, name="cudaEventRecord")
#else
    function hipEventRecord_(event,stream) bind(c, name="hipEventRecord")
#endif
      import
      implicit none
      integer(c_int) :: hipEventRecord_
      type(c_ptr),value :: event
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Destroy the specified event.
  !>
  !>   @param[in] event - Event to destroy.
  !>   @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`,
  !>  `hipErrorLaunchFailure`
  !>
  !>   @p hipEventDestroy returns immediately. An event may be destroyed before it is complete
  !>  (i.e., before all work preceding the last hipEventRecord() has finished). Associated resources
  !>  are automatically released asynchronously at completion. Any hipStreamWaitEvent() waits that
  !>  were already enqueued on other streams or devices before the event is destroyed will still
  !>  complete correctly when the recorded work finishes; destroying the event does not break or
  !>  cancel those pending waits.
  !>
  !>  @see hipEventCreate, hipEventCreateWithFlags, hipEventQuery, hipEventSynchronize,
  !>  hipEventRecord, hipEventElapsedTime
  !>
  !>  @returns `hipSuccess`
  interface hipEventDestroy
#ifdef USE_CUDA_NAMES
    function hipEventDestroy_(event) bind(c, name="cudaEventDestroy")
#else
    function hipEventDestroy_(event) bind(c, name="hipEventDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipEventDestroy_
      type(c_ptr),value :: event
    end function
  end interface

  !>   @brief Wait for an event to complete.
  !>
  !>   This function will block until the event is ready, waiting for all previous work in the
  !>   stream
  !>  specified when event was recorded with hipEventRecord().
  !>
  !>   If hipEventRecord() has not been called on @p event, this function returns `hipSuccess` when
  !>   no
  !>   event is captured.
  !>
  !>
  !>   @param[in] event - Event on which to wait.
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`,
  !>  `hipErrorInvalidHandle`, `hipErrorLaunchFailure`
  !>
  !>   @see hipEventCreate, hipEventCreateWithFlags, hipEventQuery, hipEventDestroy, hipEventRecord,
  !>  hipEventElapsedTime
  interface hipEventSynchronize
#ifdef USE_CUDA_NAMES
    function hipEventSynchronize_(event) bind(c, name="cudaEventSynchronize")
#else
    function hipEventSynchronize_(event) bind(c, name="hipEventSynchronize")
#endif
      import
      implicit none
      integer(c_int) :: hipEventSynchronize_
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Return the elapsed time between two events.
  !>
  !>  @param[out] ms - : Return time between start and stop in ms.
  !>  @param[in] start - : Start event.
  !>  @param[in] myStop - : Stop event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotReady`, `hipErrorInvalidHandle`,
  !>  `hipErrorNotInitialized`, `hipErrorLaunchFailure`
  !>
  !>  Computes the elapsed time between two events. Time is computed in ms, with
  !>  a resolution of approximately 1 us.
  !>
  !>  Events which are recorded in a NULL stream will block until all commands
  !>  on all other streams complete execution, and then record the timestamp.
  !>
  !>  Events which are recorded in a non-NULL stream will record their timestamp
  !>  when they reach the head of the specified stream, after all previous
  !>  commands in that stream have completed executing.  Thus the time that
  !>  the event recorded may be significantly after the host calls hipEventRecord().
  !>
  !>  If hipEventRecord() has not been called on either event, then `hipErrorInvalidHandle` is
  !>  returned. If hipEventRecord() has been called on both events, but the timestamp has not yet
  !>  been
  !>  recorded on one or both events (that is, hipEventQuery() would return `hipErrorNotReady` on at
  !>  least one of the events), then `hipErrorNotReady` is returned.
  !>
  !>  @see hipEventCreate, hipEventCreateWithFlags, hipEventQuery, hipEventDestroy, hipEventRecord,
  !>  hipEventSynchronize
  interface hipEventElapsedTime
#ifdef USE_CUDA_NAMES
    function hipEventElapsedTime_(ms,start,myStop) bind(c, name="cudaEventElapsedTime")
#else
    function hipEventElapsedTime_(ms,start,myStop) bind(c, name="hipEventElapsedTime")
#endif
      import
      implicit none
      integer(c_int) :: hipEventElapsedTime_
      type(c_ptr),value :: ms
      type(c_ptr),value :: start
      type(c_ptr),value :: myStop
    end function

    module procedure hipEventElapsedTime_typed
  end interface

  !>  @brief Query event status
  !>
  !>  @param[in] event - Event to query.
  !>  @returns `hipSuccess`, `hipErrorNotReady`, `hipErrorInvalidHandle`, `hipErrorInvalidValue`,
  !>  `hipErrorNotInitialized`, `hipErrorLaunchFailure`
  !>
  !>  Query the status of the specified event.  This function will return `hipSuccess` if all
  !>  commands in the appropriate stream (specified to hipEventRecord()) have completed.  If any
  !>  execution has not completed, then `hipErrorNotReady` is returned.
  !>
  !>  @note This API returns `hipSuccess`, if hipEventRecord() is not called before this API.
  !>
  !>  @see hipEventCreate, hipEventCreateWithFlags, hipEventRecord, hipEventDestroy,
  !>  hipEventSynchronize, hipEventElapsedTime
  interface hipEventQuery
#ifdef USE_CUDA_NAMES
    function hipEventQuery_(event) bind(c, name="cudaEventQuery")
#else
    function hipEventQuery_(event) bind(c, name="hipEventQuery")
#endif
      import
      implicit none
      integer(c_int) :: hipEventQuery_
      type(c_ptr),value :: event
    end function
  end interface

  !>   @brief Sets information on the specified pointer.[BETA]
  !>
  !>   @param [in]      value     Sets pointer attribute value
  !>   @param [in]      attribute  Attribute to set
  !>   @param [in]      ptr      Pointer to set attributes for
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @warning This API is marked as Beta. While this feature is complete, it can
  !>            change and might have outstanding issues.
  interface hipPointerSetAttribute
#ifdef USE_CUDA_NAMES
    function hipPointerSetAttribute_(myValue,attribute,ptr) bind(c, name="cuPointerSetAttribute")
#else
    function hipPointerSetAttribute_(myValue,attribute,ptr) bind(c, name="hipPointerSetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipPointerSetAttribute_
      type(c_ptr),value :: myValue
      integer(c_int),value :: attribute
      type(c_ptr),value :: ptr
    end function
  end interface

  !>   @brief Returns attributes for the specified pointer
  !>
  !>   @param [out]  attributes  attributes for the specified pointer
  !>   @param [in]   ptr         pointer to get attributes for
  !>
  !>   The output parameter 'attributes' has a member named 'type' that describes what memory the
  !>   pointer is associated with, such as device memory, host memory, managed memory, and others.
  !>   Otherwise, the API cannot handle the pointer and returns `hipErrorInvalidValue`.
  !>
  !>   @note  The unrecognized memory type is unsupported to keep the HIP functionality backward
  !>   compatibility due to `hipMemoryType` enum values.
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @note  The current behavior of this HIP API corresponds to the CUDA API before version 11.0.
  !>
  !>   @see hipPointerGetAttribute
  interface hipPointerGetAttributes
#ifdef USE_CUDA_NAMES
    function hipPointerGetAttributes_(attributes,ptr) bind(c, name="cudaPointerGetAttributes")
#else
    function hipPointerGetAttributes_(attributes,ptr) bind(c, name="hipPointerGetAttributes")
#endif
      import
      implicit none
      integer(c_int) :: hipPointerGetAttributes_
      type(hipPointerAttribute_t) :: attributes
      type(c_ptr),value :: ptr
    end function
  end interface

  !>   @brief Returns information about the specified pointer.[BETA]
  !>
  !>   @param [in, out] data     Returned pointer attribute value
  !>   @param [in]      attribute  Attribute to query for
  !>   @param [in]      ptr      Pointer to get attributes for
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @warning This API is marked as Beta. While this feature is complete, it can
  !>            change and might have outstanding issues.
  !>
  !>   @see hipPointerGetAttributes
  interface hipPointerGetAttribute
#ifdef USE_CUDA_NAMES
    function hipPointerGetAttribute_(myData,attribute,ptr) bind(c, name="cuPointerGetAttribute")
#else
    function hipPointerGetAttribute_(myData,attribute,ptr) bind(c, name="hipPointerGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipPointerGetAttribute_
      type(c_ptr),value :: myData
      integer(c_int),value :: attribute
      type(c_ptr),value :: ptr
    end function
  end interface

  !>   @brief Returns information about the specified pointer.[BETA]
  !>
  !>   @param [in]  numAttributes   number of attributes to query for
  !>   @param [in]  attributes      attributes to query for
  !>   @param [in, out] data        a two-dimensional containing pointers to memory locations
  !>                                where the result of each attribute query will be written to
  !>   @param [in]  ptr             pointer to get attributes for
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @warning This API is marked as Beta. While this feature is complete, it can
  !>            change and might have outstanding issues.
  !>
  !>   @see hipPointerGetAttribute
#ifndef USE_CUDA_NAMES
  interface hipDrvPointerGetAttributes
    function hipDrvPointerGetAttributes_(numAttributes,attributes,myData,ptr) &
        bind(c, name="hipDrvPointerGetAttributes")
      import
      implicit none
      integer(c_int) :: hipDrvPointerGetAttributes_
      integer(c_int),value :: numAttributes
      type(c_ptr),value :: attributes
      type(c_ptr) :: myData(*)
      type(c_ptr),value :: ptr
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipDrvPointerGetAttributes_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipDrvPointerGetAttributes_rank_0,&
      hipDrvPointerGetAttributes_rank_1
#endif
#endif
  end interface
#endif

  !> @ingroup External
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>   @brief Imports an external semaphore.
  !>
  !>   @param[out] extSem_out - External semaphores to be waited on
  !>   @param[in] semHandleDesc - Semaphore import handle descriptor
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @note  This API is currently not supported on Linux.
  interface hipImportExternalSemaphore
#ifdef USE_CUDA_NAMES
    function hipImportExternalSemaphore_(extSem_out,semHandleDesc) &
        bind(c, name="cudaImportExternalSemaphore")
#else
    function hipImportExternalSemaphore_(extSem_out,semHandleDesc) &
        bind(c, name="hipImportExternalSemaphore")
#endif
      import
      implicit none
      integer(c_int) :: hipImportExternalSemaphore_
      type(c_ptr) :: extSem_out
      type(hipExternalSemaphoreHandleDesc) :: semHandleDesc
    end function
  end interface

  !>   @brief Signals a set of external semaphore objects.
  !>
  !>   @param[in] extSemArray - External semaphores to be waited on
  !>   @param[in] paramsArray - Array of semaphore parameters
  !>   @param[in] numExtSems - Number of semaphores to wait on
  !>   @param[in] stream - Stream to enqueue the wait operations in
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @note  This API is currently not supported on Linux.
  interface hipSignalExternalSemaphoresAsync
#ifdef USE_CUDA_NAMES
    function hipSignalExternalSemaphoresAsync_(extSemArray,paramsArray,numExtSems,stream) &
        bind(c, name="cudaSignalExternalSemaphoresAsync")
#else
    function hipSignalExternalSemaphoresAsync_(extSemArray,paramsArray,numExtSems,stream) &
        bind(c, name="hipSignalExternalSemaphoresAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipSignalExternalSemaphoresAsync_
      type(c_ptr) :: extSemArray(*)
      type(hipExternalSemaphoreSignalParams) :: paramsArray(*)
      integer(c_int),value :: numExtSems
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Waits on a set of external semaphore objects
  !>
  !>   @param[in] extSemArray - External semaphores to be waited on
  !>   @param[in] paramsArray - Array of semaphore parameters
  !>   @param[in] numExtSems - Number of semaphores to wait on
  !>   @param[in] stream - Stream to enqueue the wait operations in
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @note  This API is currently not supported on Linux.
  interface hipWaitExternalSemaphoresAsync
#ifdef USE_CUDA_NAMES
    function hipWaitExternalSemaphoresAsync_(extSemArray,paramsArray,numExtSems,stream) &
        bind(c, name="cudaWaitExternalSemaphoresAsync")
#else
    function hipWaitExternalSemaphoresAsync_(extSemArray,paramsArray,numExtSems,stream) &
        bind(c, name="hipWaitExternalSemaphoresAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipWaitExternalSemaphoresAsync_
      type(c_ptr) :: extSemArray(*)
      type(hipExternalSemaphoreWaitParams) :: paramsArray(*)
      integer(c_int),value :: numExtSems
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Destroys an external semaphore object and releases any references to the underlying
  !>  resource. Any outstanding signals or waits must have completed before the semaphore is
  !>  destroyed.
  !>
  !>   @param[in] extSem - handle to an external memory object
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  !>
  !>   @note  This API is currently not supported on Linux.
  interface hipDestroyExternalSemaphore
#ifdef USE_CUDA_NAMES
    function hipDestroyExternalSemaphore_(extSem) bind(c, name="cudaDestroyExternalSemaphore")
#else
    function hipDestroyExternalSemaphore_(extSem) bind(c, name="hipDestroyExternalSemaphore")
#endif
      import
      implicit none
      integer(c_int) :: hipDestroyExternalSemaphore_
      type(c_ptr),value :: extSem
    end function
  end interface

  !>   @brief Imports an external memory object.
  !>
  !>   @param[out] extMem_out - Returned handle to an external memory object
  !>   @param[in] memHandleDesc - Memory import handle descriptor
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipImportExternalMemory
#ifdef USE_CUDA_NAMES
    function hipImportExternalMemory_(extMem_out,memHandleDesc) &
        bind(c, name="cudaImportExternalMemory")
#else
    function hipImportExternalMemory_(extMem_out,memHandleDesc) &
        bind(c, name="hipImportExternalMemory")
#endif
      import
      implicit none
      integer(c_int) :: hipImportExternalMemory_
      type(c_ptr) :: extMem_out
      type(hipExternalMemoryHandleDesc) :: memHandleDesc
    end function
  end interface

  !>   @brief Maps a buffer onto an imported memory object.
  !>
  !>   @param[out] devPtr - Returned device pointer to buffer
  !>   @param[in] extMem - Handle to external memory object
  !>   @param[in] bufferDesc - Buffer descriptor
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipExternalMemoryGetMappedBuffer
#ifdef USE_CUDA_NAMES
    function hipExternalMemoryGetMappedBuffer_(devPtr,extMem,bufferDesc) &
        bind(c, name="cudaExternalMemoryGetMappedBuffer")
#else
    function hipExternalMemoryGetMappedBuffer_(devPtr,extMem,bufferDesc) &
        bind(c, name="hipExternalMemoryGetMappedBuffer")
#endif
      import
      implicit none
      integer(c_int) :: hipExternalMemoryGetMappedBuffer_
      type(c_ptr) :: devPtr
      type(c_ptr),value :: extMem
      type(hipExternalMemoryBufferDesc) :: bufferDesc
    end function
  end interface

  !>   @brief Destroys an external memory object.
  !>
  !>   @param[in] extMem - External memory object to be destroyed
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipDestroyExternalMemory
#ifdef USE_CUDA_NAMES
    function hipDestroyExternalMemory_(extMem) bind(c, name="cudaDestroyExternalMemory")
#else
    function hipDestroyExternalMemory_(extMem) bind(c, name="hipDestroyExternalMemory")
#endif
      import
      implicit none
      integer(c_int) :: hipDestroyExternalMemory_
      type(c_ptr),value :: extMem
    end function
  end interface

  !>   @brief Maps a mipmapped array onto an external memory object.
  !>
  !>   @param[out] mipmap - mipmapped array to return
  !>   @param[in] extMem - external memory object handle
  !>   @param[in] mipmapDesc - external mipmapped array descriptor
  !>
  !>   Returned mipmapped array must be freed using hipFreeMipmappedArray.
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`
  !>
  !>   @see hipImportExternalMemory, hipDestroyExternalMemory, hipExternalMemoryGetMappedBuffer,
  !>  hipFreeMipmappedArray
  interface hipExternalMemoryGetMappedMipmappedArray
#ifdef USE_CUDA_NAMES
    function hipExternalMemoryGetMappedMipmappedArray_(mipmap,extMem,mipmapDesc) &
        bind(c, name="cudaExternalMemoryGetMappedMipmappedArray")
#else
    function hipExternalMemoryGetMappedMipmappedArray_(mipmap,extMem,mipmapDesc) &
        bind(c, name="hipExternalMemoryGetMappedMipmappedArray")
#endif
      import
      implicit none
      integer(c_int) :: hipExternalMemoryGetMappedMipmappedArray_
      type(c_ptr) :: mipmap
      type(c_ptr),value :: extMem
      type(hipExternalMemoryMipmappedArrayDesc) :: mipmapDesc
    end function
  end interface

  !>   @brief Allocate memory on the default accelerator
  !>
  !>   @param[out] ptr - Pointer to the allocated memory
  !>   @param[in] sizeBytes - Requested memory size
  !>   @param[in] flags - Type of memory allocation
  !>
  !>   If requested memory size is 0, no memory is allocated, *ptr returns nullptr, and `hipSuccess`
  !>   is returned.
  !>
  !>   The memory allocation flag should be either `hipDeviceMallocDefault`,
  !>   `hipDeviceMallocFinegrained`, `hipDeviceMallocUncached`, or `hipMallocSignalMemory`.
  !>   If the flag is any other value, the API returns `hipErrorInvalidValue`.
  !>
  !>   @returns `hipSuccess`, `hipErrorOutOfMemory`, `hipErrorInvalidValue` (bad context, null *ptr)
  !>
  !>   @see hipMallocPitch, hipFree, hipMallocArray, hipFreeArray, hipMalloc3D, hipMalloc3DArray,
  !>  hipHostFree, hiHostMalloc
#ifndef USE_CUDA_NAMES
  interface hipExtMallocWithFlags
    function hipExtMallocWithFlags_(ptr,sizeBytes,flags) bind(c, name="hipExtMallocWithFlags")
      import
      implicit none
      integer(c_int) :: hipExtMallocWithFlags_
      type(c_ptr) :: ptr
      integer(c_size_t),value :: sizeBytes
      integer(c_int),value :: flags
    end function
  end interface
#endif

  !>   @brief Allocate pinned host memory [Deprecated]
  !>
  !>   @param[out] ptr - Pointer to the allocated host pinned memory
  !>   @param[in] mySize - Requested memory size
  !>
  !>   If size is 0, no memory is allocated, *ptr returns nullptr, and hipSuccess is returned.
  !>
  !>   @returns `hipSuccess`, `hipErrorOutOfMemory`
  !>
  !>   @warning  This API is deprecated, use hipHostMalloc() instead
  interface hipMallocHost
#ifdef USE_CUDA_NAMES
    function hipMallocHost_(ptr,mySize) bind(c, name="cudaMallocHost")
#else
    function hipMallocHost_(ptr,mySize) bind(c, name="hipMallocHost")
#endif
      import
      implicit none
      integer(c_int) :: hipMallocHost_
      type(c_ptr) :: ptr
      integer(c_size_t),value :: mySize
    end function
  end interface

  !>   @brief Allocate pinned host memory [Deprecated]
  !>
  !>   @param[out] ptr - Pointer to the allocated host pinned memory
  !>   @param[in] mySize - Requested memory size
  !>
  !>   If size is 0, no memory is allocated, *ptr returns nullptr, and hipSuccess is returned.
  !>
  !>   @returns `hipSuccess`, `hipErrorOutOfMemory`
  !>
  !>   @warning  This API is deprecated, use hipHostMalloc() instead
  interface hipMemAllocHost
#ifdef USE_CUDA_NAMES
    function hipMemAllocHost_(ptr,mySize) bind(c, name="cuMemAllocHost_v2")
#else
    function hipMemAllocHost_(ptr,mySize) bind(c, name="hipMemAllocHost")
#endif
      import
      implicit none
      integer(c_int) :: hipMemAllocHost_
      type(c_ptr) :: ptr
      integer(c_size_t),value :: mySize
    end function
  end interface

  !>  @brief Prefetches memory to the specified destination device using HIP.
  !>
  !>  @param [in] dev_ptr  pointer to be prefetched
  !>  @param [in] count    size in bytes for prefetching
  !>  @param [in] device   destination device to prefetch to
  !>  @param [in] stream   stream to enqueue prefetch operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
#ifndef USE_CUDA_NAMES
  interface hipMemPrefetchAsync
    function hipMemPrefetchAsync_(dev_ptr,count,device,stream) bind(c, name="hipMemPrefetchAsync")
      import
      implicit none
      integer(c_int) :: hipMemPrefetchAsync_
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: count
      integer(c_int),value :: device
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>  @brief Prefetches memory to the specified destination device using HIP.
  !>
  !>  @param [in] dev_ptr    pointer to be prefetched
  !>  @param [in] count      size in bytes for prefetching
  !>  @param [in] location   destination location to prefetch to
  !>  @param [in] flags      flags for future use, must be zero now.
  !>  @param [in] stream     stream to enqueue prefetch operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemPrefetchAsync_v2
#ifdef USE_CUDA_NAMES
    function hipMemPrefetchAsync_v2_(dev_ptr,count,location,flags,stream) &
        bind(c, name="cuMemPrefetchAsync_v2")
#else
    function hipMemPrefetchAsync_v2_(dev_ptr,count,location,flags,stream) &
        bind(c, name="hipMemPrefetchAsync_v2")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPrefetchAsync_v2_
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: count
      type(hipMemLocation),value :: location
      integer(c_int),value :: flags
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Prefetches a batch of memory ranges to the specified locations using HIP.
  !>
  !>  @param [in] dev_ptrs      pointers to the memory ranges to prefetch
  !>  @param [in] sizes      sizes in bytes of the memory ranges to prefetch
  !>  @param [in] count      number of memory ranges to prefetch
  !>  @param [in] prefetch_locs   locations to prefetch the memory ranges to
  !>  @param [in] prefetch_loc_idxs  indices of the memory ranges to prefetch
  !>  @param [in] num_prefetch_locs  number of locations to prefetch
  !>  @param [in] flags      flags for future use, must be zero now.
  !>  @param [in] stream    stream to enqueue the prefetch operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemPrefetchBatchAsync
#ifdef USE_CUDA_NAMES
    function hipMemPrefetchBatchAsync_(dev_ptrs,sizes,count,prefetch_locs,prefetch_loc_idxs, &
        num_prefetch_locs,flags,stream) &
        bind(c, name="cudaMemPrefetchBatchAsync")
#else
    function hipMemPrefetchBatchAsync_(dev_ptrs,sizes,count,prefetch_locs,prefetch_loc_idxs, &
        num_prefetch_locs,flags,stream) &
        bind(c, name="hipMemPrefetchBatchAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPrefetchBatchAsync_
      type(c_ptr) :: dev_ptrs(*)
      type(c_ptr),value :: sizes
      integer(c_size_t),value :: count
      type(hipMemLocation) :: prefetch_locs(*)
      type(c_ptr),value :: prefetch_loc_idxs
      integer(c_size_t),value :: num_prefetch_locs
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipMemPrefetchBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipMemPrefetchBatchAsync_rank_0,&
      hipMemPrefetchBatchAsync_rank_1
#endif
#endif
  end interface

  !>  @brief Discards a batch of memory ranges asynchronously.
  !>
  !>  @param [in] dev_ptrs      pointers to the memory ranges to discard
  !>  @param [in] sizes         sizes in bytes of the memory ranges to discard
  !>  @param [in] count         number of memory ranges to discard
  !>  @param [in] flags         flags for future use, must be zero now.
  !>  @param [in] stream        stream to enqueue the discard operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning Reading from a discarded range without first writing or prefetching
  !>           to it will return an indeterminate value.
  !>  @warning Concurrent reads, writes, or prefetches to discarded ranges result
  !>           in undefined behavior.
  !>
  !>  @note All memory ranges must be managed memory allocated via hipMallocManaged
  !>        or system-allocated memory (if device supports pageable memory access).
  !>  @note This API is implemented on Linux and requires XNACK to be enabled.
  !>  @note This API is marked as beta, meaning, while this is feature complete,
  !>        it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipMemPrefetchBatchAsync, hipMallocManaged
  interface hipMemDiscardBatchAsync
#ifdef USE_CUDA_NAMES
    function hipMemDiscardBatchAsync_(dev_ptrs,sizes,count,flags,stream) &
        bind(c, name="cudaMemDiscardBatchAsync")
#else
    function hipMemDiscardBatchAsync_(dev_ptrs,sizes,count,flags,stream) &
        bind(c, name="hipMemDiscardBatchAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemDiscardBatchAsync_
      type(c_ptr) :: dev_ptrs(*)
      type(c_ptr),value :: sizes
      integer(c_size_t),value :: count
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipMemDiscardBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipMemDiscardBatchAsync_rank_0,&
      hipMemDiscardBatchAsync_rank_1
#endif
#endif
  end interface

  !>  @brief Discards a batch of memory ranges asynchronously (driver API variant).
  !>
  !>  @param [in] dptrs    pointers to the memory ranges to discard
  !>  @param [in] sizes    sizes in bytes of the memory ranges to discard
  !>  @param [in] count    number of memory ranges to discard
  !>  @param [in] flags    flags for future use, must be zero now.
  !>  @param [in] stream   stream to enqueue the discard operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning Reading from a discarded range without first writing or prefetching
  !>           to it will return an indeterminate value.
  !>
  !>  @note This is the driver API variant that uses hipDeviceptr_t instead of void*.
  !>        Both hipMemDiscardBatchAsync and hipDrvMemDiscardBatchAsync use the same
  !>        internal implementation.
  !>
  !>  @see hipMemDiscardBatchAsync, hipMemPrefetchBatchAsync, hipMallocManaged
#ifndef USE_CUDA_NAMES
  interface hipDrvMemDiscardBatchAsync
    function hipDrvMemDiscardBatchAsync_(dptrs,sizes,count,flags,stream) &
        bind(c, name="hipDrvMemDiscardBatchAsync")
      import
      implicit none
      integer(c_int) :: hipDrvMemDiscardBatchAsync_
      type(c_ptr) :: dptrs(*)
      type(c_ptr),value :: sizes
      integer(c_size_t),value :: count
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipDrvMemDiscardBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipDrvMemDiscardBatchAsync_rank_0,&
      hipDrvMemDiscardBatchAsync_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Discards and prefetches a batch of memory ranges asynchronously.
  !>
  !>  @param [in] dptrs              pointers to the memory ranges
  !>  @param [in] sizes              sizes in bytes of the memory ranges
  !>  @param [in] count              number of memory ranges
  !>  @param [in] prefetchLocs       array of target locations for prefetching
  !>  @param [in] prefetchLocIdxs    indices mapping each range to a prefetch location
  !>  @param [in] numPrefetchLocs    number of unique prefetch locations
  !>  @param [in] flags              flags for future use, must be zero now.
  !>  @param [in] stream             stream to enqueue the operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  Semantically equivalent to calling @p hipMemDiscardBatchAsync followed by
  !>  @p hipMemPrefetchBatchAsync, but combines both operations into a single
  !>  command submission for reduced overhead.
  !>
  !>  @warning Reading from a discarded range without first writing or prefetching
  !>           to it will return an indeterminate value.
  !>
  !>  @note All memory ranges must be managed memory allocated via hipMallocManaged
  !>        or system-allocated memory (if device supports pageable memory access).
  !>  @note This API is implemented on Linux and requires XNACK to be enabled.
  !>  @note This API is marked as beta, meaning, while this is feature complete,
  !>        it is still open to changes and may have outstanding issues.
  !>
  !>  @see hipMemDiscardBatchAsync, hipMemPrefetchBatchAsync, hipMallocManaged
  interface hipMemDiscardAndPrefetchBatchAsync
#ifdef USE_CUDA_NAMES
    function hipMemDiscardAndPrefetchBatchAsync_(dptrs,sizes,count,prefetchLocs,prefetchLocIdxs, &
        numPrefetchLocs,flags,stream) &
        bind(c, name="cudaMemDiscardAndPrefetchBatchAsync")
#else
    function hipMemDiscardAndPrefetchBatchAsync_(dptrs,sizes,count,prefetchLocs,prefetchLocIdxs, &
        numPrefetchLocs,flags,stream) &
        bind(c, name="hipMemDiscardAndPrefetchBatchAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemDiscardAndPrefetchBatchAsync_
      type(c_ptr) :: dptrs(*)
      type(c_ptr),value :: sizes
      integer(c_size_t),value :: count
      type(hipMemLocation) :: prefetchLocs(*)
      type(c_ptr),value :: prefetchLocIdxs
      integer(c_size_t),value :: numPrefetchLocs
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipMemDiscardAndPrefetchBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipMemDiscardAndPrefetchBatchAsync_rank_0,&
      hipMemDiscardAndPrefetchBatchAsync_rank_1
#endif
#endif
  end interface

  !>  @brief Discards and prefetches a batch of memory ranges asynchronously (driver API variant).
  !>
  !>  @param [in] dptrs              pointers to the memory ranges
  !>  @param [in] sizes              sizes in bytes of the memory ranges
  !>  @param [in] count              number of memory ranges
  !>  @param [in] prefetchLocs       array of target locations for prefetching
  !>  @param [in] prefetchLocIdxs    indices mapping each range to a prefetch location
  !>  @param [in] numPrefetchLocs    number of unique prefetch locations
  !>  @param [in] flags              flags for future use, must be zero now.
  !>  @param [in] stream             stream to enqueue the operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @note This is the driver API variant that uses hipDeviceptr_t instead of void*.
  !>
  !>  @see hipMemDiscardAndPrefetchBatchAsync, hipMemDiscardBatchAsync, hipMemPrefetchBatchAsync
#ifndef USE_CUDA_NAMES
  interface hipDrvMemDiscardAndPrefetchBatchAsync
    function hipDrvMemDiscardAndPrefetchBatchAsync_(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream) &
        bind(c, name="hipDrvMemDiscardAndPrefetchBatchAsync")
      import
      implicit none
      integer(c_int) :: hipDrvMemDiscardAndPrefetchBatchAsync_
      type(c_ptr) :: dptrs(*)
      type(c_ptr),value :: sizes
      integer(c_size_t),value :: count
      type(hipMemLocation) :: prefetchLocs(*)
      type(c_ptr),value :: prefetchLocIdxs
      integer(c_size_t),value :: numPrefetchLocs
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipDrvMemDiscardAndPrefetchBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipDrvMemDiscardAndPrefetchBatchAsync_rank_0,&
      hipDrvMemDiscardAndPrefetchBatchAsync_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Advise about the usage of a given memory range to HIP.
  !>
  !>  @param [in] dev_ptr    pointer to memory to set the advice for
  !>  @param [in] count      size in bytes of the memory range, it should be CPU page size alligned.
  !>  @param [in] advice     advice to be applied for the specified memory range
  !>  @param [in] location   location to apply the advice for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  This HIP API advises about the usage to be applied on unified memory allocation in the
  !>  range starting from the pointer address devPtr, with the size of count bytes.
  !>  The memory range must refer to managed memory allocated via the API hipMallocManaged, and the
  !>  range will be handled with proper round down and round up respectively in the driver to
  !>  be aligned to CPU page size, the same way as corresponding CUDA API behaves in CUDA version
  !>  8.0
  !>  and afterwards.
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemAdvise_v2
#ifdef USE_CUDA_NAMES
    function hipMemAdvise_v2_(dev_ptr,count,advice,location) bind(c, name="cuMemAdvise_v2")
#else
    function hipMemAdvise_v2_(dev_ptr,count,advice,location) bind(c, name="hipMemAdvise_v2")
#endif
      import
      implicit none
      integer(c_int) :: hipMemAdvise_v2_
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: count
      integer(c_int),value :: advice
      type(hipMemLocation),value :: location
    end function
  end interface

  !>  @brief Advise about the usage of a given memory range to HIP.
  !>
  !>  @param [in] dev_ptr  pointer to memory to set the advice for
  !>  @param [in] count    size in bytes of the memory range, it should be CPU page size alligned.
  !>  @param [in] advice   advice to be applied for the specified memory range
  !>  @param [in] device   device to apply the advice for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  This HIP API advises about the usage to be applied on unified memory allocation in the
  !>  range starting from the pointer address devPtr, with the size of count bytes.
  !>  The memory range must refer to managed memory allocated via the API hipMallocManaged, and the
  !>  range will be handled with proper round down and round up respectively in the driver to
  !>  be aligned to CPU page size, the same way as corresponding CUDA API behaves in CUDA version
  !>  8.0
  !>  and afterwards.
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
#ifndef USE_CUDA_NAMES
  interface hipMemAdvise
    function hipMemAdvise_(dev_ptr,count,advice,device) bind(c, name="hipMemAdvise")
      import
      implicit none
      integer(c_int) :: hipMemAdvise_
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: count
      integer(c_int),value :: advice
      integer(c_int),value :: device
    end function
  end interface
#endif

  !>  @brief Query an attribute of a given memory range in HIP.
  !>
  !>  @param [in,out] data   a pointer to a memory location where the result of each
  !>                         attribute query will be written to
  !>  @param [in] data_size  the size of data
  !>  @param [in] attribute  the attribute to query
  !>  @param [in] dev_ptr    start of the range to query
  !>  @param [in] count      size of the range to query
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemRangeGetAttribute
#ifdef USE_CUDA_NAMES
    function hipMemRangeGetAttribute_(myData,data_size,attribute,dev_ptr,count) &
        bind(c, name="cudaMemRangeGetAttribute")
#else
    function hipMemRangeGetAttribute_(myData,data_size,attribute,dev_ptr,count) &
        bind(c, name="hipMemRangeGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipMemRangeGetAttribute_
      type(c_ptr),value :: myData
      integer(c_size_t),value :: data_size
      integer(c_int),value :: attribute
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: count
    end function
  end interface

  !>  @brief Query attributes of a given memory range in HIP.
  !>
  !>  @param [in,out] data     a two-dimensional array containing pointers to memory locations
  !>                           where the result of each attribute query will be written to
  !>  @param [in] data_sizes   an array, containing the sizes of each result
  !>  @param [in] attributes   the attribute to query
  !>  @param [in] num_attributes  an array of attributes to query (numAttributes and the number
  !>                           of attributes in this array should match)
  !>  @param [in] dev_ptr      start of the range to query
  !>  @param [in] count        size of the range to query
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemRangeGetAttributes
#ifdef USE_CUDA_NAMES
    function hipMemRangeGetAttributes_(myData,data_sizes,attributes,num_attributes,dev_ptr,count) &
        bind(c, name="cudaMemRangeGetAttributes")
#else
    function hipMemRangeGetAttributes_(myData,data_sizes,attributes,num_attributes,dev_ptr,count) &
        bind(c, name="hipMemRangeGetAttributes")
#endif
      import
      implicit none
      integer(c_int) :: hipMemRangeGetAttributes_
      type(c_ptr) :: myData(*)
      type(c_ptr),value :: data_sizes
      type(c_ptr),value :: attributes
      integer(c_size_t),value :: num_attributes
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: count
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipMemRangeGetAttributes_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipMemRangeGetAttributes_rank_0,&
      hipMemRangeGetAttributes_rank_1
#endif
#endif
  end interface

  !>  @brief Attach memory to a stream asynchronously in HIP.
  !>
  !>  @param [in] stream     - stream in which to enqueue the attach operation
  !>  @param [in] dev_ptr    - pointer to memory (must be a pointer to managed memory or
  !>                           to a valid host-accessible region of system-allocated memory)
  !>  @param [in] length     - length of memory (defaults to zero)
  !>  @param [in] flags      - must be one of hipMemAttachGlobal, hipMemAttachHost or
  !>                           hipMemAttachSingle (defaults to hipMemAttachSingle)
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is under development. Currently it is a no-operation (NOP)
  !>           function on AMD GPUs and returns `hipSuccess`.
  interface hipStreamAttachMemAsync
#ifdef USE_CUDA_NAMES
    function hipStreamAttachMemAsync_(stream,dev_ptr,length,flags) &
        bind(c, name="cudaStreamAttachMemAsync")
#else
    function hipStreamAttachMemAsync_(stream,dev_ptr,length,flags) &
        bind(c, name="hipStreamAttachMemAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamAttachMemAsync_
      type(c_ptr),value :: stream
      type(c_ptr),value :: dev_ptr
      integer(c_size_t),value :: length
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Allocates memory with stream ordered semantics
  !>
  !>  Inserts a memory allocation operation into @p stream.
  !>  A pointer to the allocated memory is returned immediately in *dptr.
  !>  The allocation must not be accessed until the allocation operation completes.
  !>  The allocation comes from the memory pool associated with the stream's device.
  !>
  !>  @note The default memory pool of a device contains device memory from that device.
  !>  @note Basic stream ordering allows future work submitted into the same stream to use the
  !>   allocation. Stream query, stream synchronize, and HIP events can be used to guarantee that
  !>   the allocation operation completes before work submitted in a separate stream runs.
  !>  @note During stream capture, this function results in the creation of an allocation node.
  !>   In this case, the allocation is owned by the graph instead of the memory pool. The memory
  !>   pool's properties are used to set the node's creation parameters.
  !>
  !>  @param [out] dev_ptr  Returned device pointer of memory allocation
  !>  @param [in] size      Number of bytes to allocate
  !>  @param [in] stream    The stream establishing the stream ordering contract and
  !>                        the memory pool to allocate from
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`, `hipErrorOutOfMemory`
  !>
  !>  @see hipMallocFromPoolAsync, hipFreeAsync, hipMemPoolTrimTo, hipMemPoolGetAttribute,
  !>  hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMallocAsync
#ifdef USE_CUDA_NAMES
    function hipMallocAsync_(dev_ptr,mySize,stream) bind(c, name="cudaMallocAsync")
#else
    function hipMallocAsync_(dev_ptr,mySize,stream) bind(c, name="hipMallocAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMallocAsync_
      type(c_ptr) :: dev_ptr
      integer(c_size_t),value :: mySize
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Frees memory with stream ordered semantics
  !>
  !>  Inserts a free operation into @p stream.
  !>  The allocation must not be used after stream execution reaches the free.
  !>  After this API returns, accessing the memory from any subsequent work launched on the GPU
  !>  or querying its pointer attributes results in undefined behavior.
  !>
  !>  @note During stream capture, this function results in the creation of a free node and
  !>  must therefore be passed the address of a graph allocation.
  !>
  !>  @param [in] dev_ptr Pointer to device memory to free
  !>  @param [in] stream The stream, where the destruciton will occur according to the execution
  !>  order
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipMemPoolTrimTo, hipMemPoolGetAttribute,
  !>  hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipFreeAsync
#ifdef USE_CUDA_NAMES
    function hipFreeAsync_(dev_ptr,stream) bind(c, name="cudaFreeAsync")
#else
    function hipFreeAsync_(dev_ptr,stream) bind(c, name="hipFreeAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipFreeAsync_
      type(c_ptr),value :: dev_ptr
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Releases freed memory back to the OS
  !>
  !>  Releases memory back to the OS until the pool contains fewer than @p min_bytes_to_keep
  !>  reserved bytes, or there is no more memory that the allocator can safely release.
  !>  The allocator cannot release OS allocations that back outstanding asynchronous allocations.
  !>  The OS allocations may happen at different granularity from the user allocations.
  !>
  !>  @note Allocations that have not been freed count as outstanding.
  !>  @note Allocations that have been asynchronously freed but whose completion has
  !>  not been observed on the host (eg. by a synchronize) can count as outstanding.
  !>
  !>  @param[in] mem_pool - The memory pool to trim allocations
  !>  @param[in] min_bytes_to_hold - If the pool has less than min_bytes_to_hold reserved,
  !>  then the TrimTo operation is a no-op.  Otherwise the memory pool will contain
  !>  at least min_bytes_to_hold bytes reserved after the operation.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute,
  !>  hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolTrimTo
#ifdef USE_CUDA_NAMES
    function hipMemPoolTrimTo_(mem_pool,min_bytes_to_hold) bind(c, name="cudaMemPoolTrimTo")
#else
    function hipMemPoolTrimTo_(mem_pool,min_bytes_to_hold) bind(c, name="hipMemPoolTrimTo")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolTrimTo_
      type(c_ptr),value :: mem_pool
      integer(c_size_t),value :: min_bytes_to_hold
    end function
  end interface

  !>  @brief Sets attributes of a memory pool
  !>
  !>  Supported attributes are:
  !>  - @p hipMemPoolAttrReleaseThreshold: (value type = cuuint64_t)
  !>                                   Amount of reserved memory in bytes to hold onto before trying
  !>                                   to release memory back to the OS. When more than the release
  !>                                   threshold bytes of memory are held by the memory pool, the
  !>                                   allocator will try to release memory back to the OS on the
  !>                                   next call to stream, event or context synchronize. (default
  !>                                   0)
  !>  - @p hipMemPoolReuseFollowEventDependencies: (value type = int)
  !>                                   Allow @p hipMallocAsync to use memory asynchronously freed
  !>                                   in another stream as long as a stream ordering dependency
  !>                                   of the allocating stream on the free action exists.
  !>                                   HIP events and null stream interactions can create the
  !>                                   required
  !>                                   stream ordered dependencies. (default enabled)
  !>  - @p hipMemPoolReuseAllowOpportunistic: (value type = int)
  !>                                   Allow reuse of already completed frees when there is no
  !>  dependency between the free and allocation. (default enabled)
  !>  - @p hipMemPoolReuseAllowInternalDependencies: (value type = int)
  !>                                   Allow @p hipMallocAsync to insert new stream dependencies
  !>                                   in order to establish the stream ordering required to reuse
  !>                                   a piece of memory released by @p hipFreeAsync (default
  !>                                   enabled).
  !>
  !>  @param [in] mem_pool The memory pool to modify
  !>  @param [in] attr     The attribute to modify
  !>  @param [in] value    Pointer to the value to assign
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute,
  !>  hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolSetAttribute
#ifdef USE_CUDA_NAMES
    function hipMemPoolSetAttribute_(mem_pool,attr,myValue) bind(c, name="cudaMemPoolSetAttribute")
#else
    function hipMemPoolSetAttribute_(mem_pool,attr,myValue) bind(c, name="hipMemPoolSetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolSetAttribute_
      type(c_ptr),value :: mem_pool
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !>  @brief Gets attributes of a memory pool
  !>
  !>  Supported attributes are:
  !>  - @p hipMemPoolAttrReleaseThreshold: (value type = cuuint64_t)
  !>                                   Amount of reserved memory in bytes to hold onto before trying
  !>                                   to release memory back to the OS. When more than the release
  !>                                   threshold bytes of memory are held by the memory pool, the
  !>                                   allocator will try to release memory back to the OS on the
  !>                                   next call to stream, event or context synchronize. (default
  !>                                   0)
  !>  - @p hipMemPoolReuseFollowEventDependencies: (value type = int)
  !>                                   Allow @p hipMallocAsync to use memory asynchronously freed
  !>                                   in another stream as long as a stream ordering dependency
  !>                                   of the allocating stream on the free action exists.
  !>                                   HIP events and null stream interactions can create the
  !>                                   required
  !>                                   stream ordered dependencies. (default enabled)
  !>  - @p hipMemPoolReuseAllowOpportunistic: (value type = int)
  !>                                   Allow reuse of already completed frees when there is no
  !>  dependency between the free and allocation. (default enabled)
  !>  - @p hipMemPoolReuseAllowInternalDependencies: (value type = int)
  !>                                   Allow @p hipMallocAsync to insert new stream dependencies
  !>                                   in order to establish the stream ordering required to reuse
  !>                                   a piece of memory released by @p hipFreeAsync (default
  !>                                   enabled).
  !>
  !>  @param [in] mem_pool The memory pool to get attributes of
  !>  @param [in] attr     The attribute to get
  !>  @param [in] value    Retrieved value
  !>
  !>  @returns  `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync,
  !>  hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess,
  !>  hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolGetAttribute
#ifdef USE_CUDA_NAMES
    function hipMemPoolGetAttribute_(mem_pool,attr,myValue) bind(c, name="cudaMemPoolGetAttribute")
#else
    function hipMemPoolGetAttribute_(mem_pool,attr,myValue) bind(c, name="hipMemPoolGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolGetAttribute_
      type(c_ptr),value :: mem_pool
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !>  @brief Controls visibility of the specified pool between devices
  !>
  !>  @param [in] mem_pool   Memory pool for acccess change
  !>  @param [in] desc_list  Array of access descriptors. Each descriptor instructs the access to
  !>  enable for a single gpu
  !>  @param [in] count  Number of descriptors in the map array.
  !>
  !>  @returns  `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute,
  !>  hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolSetAccess
#ifdef USE_CUDA_NAMES
    function hipMemPoolSetAccess_(mem_pool,desc_list,count) bind(c, name="cudaMemPoolSetAccess")
#else
    function hipMemPoolSetAccess_(mem_pool,desc_list,count) bind(c, name="hipMemPoolSetAccess")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolSetAccess_
      type(c_ptr),value :: mem_pool
      type(hipMemAccessDesc) :: desc_list(*)
      integer(c_size_t),value :: count
    end function
  end interface

  !>  @brief Returns the accessibility of a pool from a device
  !>
  !>  Returns the accessibility of the pool's memory from the specified location.
  !>
  !>  @param [out] flags    Accessibility of the memory pool from the specified location/device
  !>  @param [in] mem_pool   Memory pool being queried
  !>  @param [in] location  Location/device for memory pool access
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute,
  !>  hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolGetAccess
#ifdef USE_CUDA_NAMES
    function hipMemPoolGetAccess_(flags,mem_pool,location) bind(c, name="cudaMemPoolGetAccess")
#else
    function hipMemPoolGetAccess_(flags,mem_pool,location) bind(c, name="hipMemPoolGetAccess")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolGetAccess_
      type(c_ptr),value :: flags
      type(c_ptr),value :: mem_pool
      type(hipMemLocation) :: location
    end function

    module procedure hipMemPoolGetAccess_typed
  end interface

  !>  @brief Creates a memory pool
  !>
  !>  Creates a HIP memory pool and returns the handle in @p mem_pool. The @p pool_props determines
  !>  the properties of the pool such as the backing device and IPC capabilities.
  !>
  !>  By default, the memory pool will be accessible from the device it is allocated on.
  !>
  !>  @param [out] mem_pool    Contains createed memory pool
  !>  @param [in] pool_props   Memory pool properties
  !>
  !>  @note Specifying hipMemHandleTypeNone creates a memory pool that will not support IPC.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute,
  !>  hipMemPoolDestroy, hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAttribute,
  !>  hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolCreate
#ifdef USE_CUDA_NAMES
    function hipMemPoolCreate_(mem_pool,pool_props) bind(c, name="cudaMemPoolCreate")
#else
    function hipMemPoolCreate_(mem_pool,pool_props) bind(c, name="hipMemPoolCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolCreate_
      type(c_ptr) :: mem_pool
      type(hipMemPoolProps) :: pool_props
    end function
  end interface

  !>  @brief Destroys the specified memory pool
  !>
  !>  If any pointers obtained from this pool haven't been freed or
  !>  the pool has free operations that haven't completed
  !>  when @p hipMemPoolDestroy is invoked, the function will return immediately and the
  !>  resources associated with the pool will be released automatically
  !>  once there are no more outstanding allocations.
  !>
  !>  Destroying the current mempool of a device sets the default mempool of
  !>  that device as the current mempool for that device.
  !>
  !>  @param [in] mem_pool Memory pool for destruction
  !>
  !>  @note A device's default memory pool cannot be destroyed.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipMallocFromPoolAsync, hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute,
  !>  hipMemPoolCreate hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAttribute,
  !>  hipMemPoolSetAccess, hipMemPoolGetAccess
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolDestroy
#ifdef USE_CUDA_NAMES
    function hipMemPoolDestroy_(mem_pool) bind(c, name="cudaMemPoolDestroy")
#else
    function hipMemPoolDestroy_(mem_pool) bind(c, name="hipMemPoolDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolDestroy_
      type(c_ptr),value :: mem_pool
    end function
  end interface

  !>  @brief Allocates memory from a specified pool with stream ordered semantics.
  !>
  !>  Inserts an allocation operation into @p stream.
  !>  A pointer to the allocated memory is returned immediately in @p dev_ptr.
  !>  The allocation must not be accessed until the allocation operation completes.
  !>  The allocation comes from the specified memory pool.
  !>
  !>  @note The specified memory pool may be from a device different than that of the specified @p
  !>  stream.
  !>
  !>  Basic stream ordering allows future work submitted into the same stream to use the allocation.
  !>  Stream query, stream synchronize, and HIP events can be used to guarantee that the allocation
  !>  operation completes before work submitted in a separate stream runs.
  !>
  !>  @note During stream capture, this function results in the creation of an allocation node. In
  !>  this
  !>  case, the allocation is owned by the graph instead of the memory pool. The memory pool's
  !>  properties are used to set the node's creation parameters.
  !>
  !>  @param [out] dev_ptr Returned device pointer
  !>  @param [in] size     Number of bytes to allocate
  !>  @param [in] mem_pool The pool to allocate from
  !>  @param [in] stream   The stream establishing the stream ordering semantic
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`, `hipErrorOutOfMemory`
  !>
  !>  @see hipMallocAsync, hipFreeAsync, hipMemPoolGetAttribute, hipMemPoolCreate
  !>  hipMemPoolTrimTo, hipDeviceSetMemPool, hipMemPoolSetAttribute, hipMemPoolSetAccess,
  !>  hipMemPoolGetAccess,
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMallocFromPoolAsync
#ifdef USE_CUDA_NAMES
    function hipMallocFromPoolAsync_(dev_ptr,mySize,mem_pool,stream) &
        bind(c, name="cudaMallocFromPoolAsync")
#else
    function hipMallocFromPoolAsync_(dev_ptr,mySize,mem_pool,stream) &
        bind(c, name="hipMallocFromPoolAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMallocFromPoolAsync_
      type(c_ptr) :: dev_ptr
      integer(c_size_t),value :: mySize
      type(c_ptr),value :: mem_pool
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Exports a memory pool to the requested handle type.
  !>
  !>  Given an IPC capable mempool, create an OS handle to share the pool with another process.
  !>  A recipient process can convert the shareable handle into a mempool with @p
  !>  hipMemPoolImportFromShareableHandle. Individual pointers can then be shared with the @p
  !>  hipMemPoolExportPointer and @p hipMemPoolImportPointer APIs. The implementation of what the
  !>  shareable handle is and how it can be transferred is defined by the requested handle type.
  !>
  !>  @note To create an IPC capable mempool, create a mempool with a @p hipMemAllocationHandleType
  !>  other than @p hipMemHandleTypeNone.
  !>
  !>  @param [out] shared_handle Pointer to the location in which to store the requested handle
  !>  @param [in] mem_pool       Pool to export
  !>  @param [in] handle_type    The type of handle to create
  !>  @param [in] flags          Must be 0
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorOutOfMemory`
  !>
  !>  @see hipMemPoolImportFromShareableHandle
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolExportToShareableHandle
#ifdef USE_CUDA_NAMES
    function hipMemPoolExportToShareableHandle_(shared_handle,mem_pool,handle_type,flags) &
        bind(c, name="cudaMemPoolExportToShareableHandle")
#else
    function hipMemPoolExportToShareableHandle_(shared_handle,mem_pool,handle_type,flags) &
        bind(c, name="hipMemPoolExportToShareableHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolExportToShareableHandle_
      type(c_ptr),value :: shared_handle
      type(c_ptr),value :: mem_pool
      integer(c_int),value :: handle_type
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Imports a memory pool from a shared handle.
  !>
  !>  Specific allocations can be imported from the imported pool with @p hipMemPoolImportPointer.
  !>
  !>  @note Imported memory pools do not support creating new allocations.
  !>  As such imported memory pools may not be used in @p hipDeviceSetMemPool
  !>  or @p hipMallocFromPoolAsync calls.
  !>
  !>  @param [out] mem_pool     Returned memory pool
  !>  @param [in] shared_handle OS handle of the pool to open
  !>  @param [in] handle_type   The type of handle being imported
  !>  @param [in] flags         Must be 0
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorOutOfMemory`
  !>
  !>  @see hipMemPoolExportToShareableHandle
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolImportFromShareableHandle
#ifdef USE_CUDA_NAMES
    function hipMemPoolImportFromShareableHandle_(mem_pool,shared_handle,handle_type,flags) &
        bind(c, name="cudaMemPoolImportFromShareableHandle")
#else
    function hipMemPoolImportFromShareableHandle_(mem_pool,shared_handle,handle_type,flags) &
        bind(c, name="hipMemPoolImportFromShareableHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolImportFromShareableHandle_
      type(c_ptr) :: mem_pool
      type(c_ptr),value :: shared_handle
      integer(c_int),value :: handle_type
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Export data to share a memory pool allocation between processes.
  !>
  !>  Constructs @p export_data for sharing a specific allocation from an already shared memory
  !>  pool.
  !>  The recipient process can import the allocation with the @p hipMemPoolImportPointer api.
  !>  The data is not a handle and may be shared through any IPC mechanism.
  !>
  !>  @param[out] export_data - Returned export data
  !>  @param[in] dev_ptr - Pointer to memory being exported
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorOutOfMemory`
  !>
  !>  @see hipMemPoolImportPointer
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolExportPointer
#ifdef USE_CUDA_NAMES
    function hipMemPoolExportPointer_(export_data,dev_ptr) bind(c, name="cudaMemPoolExportPointer")
#else
    function hipMemPoolExportPointer_(export_data,dev_ptr) bind(c, name="hipMemPoolExportPointer")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolExportPointer_
      type(hipMemPoolPtrExportData) :: export_data
      type(c_ptr),value :: dev_ptr
    end function
  end interface

  !>  @brief Import a memory pool allocation from another process.
  !>
  !>  Returns in @p dev_ptr a pointer to the imported memory.
  !>  The imported memory must not be accessed before the allocation operation completes
  !>  in the exporting process. The imported memory must be freed from all importing processes
  !>  before
  !>  being freed in the exporting process. The pointer may be freed with @p hipFree
  !>  or @p hipFreeAsync. If @p hipFreeAsync is used, the free must be completed
  !>  on the importing process before the free operation on the exporting process.
  !>
  !>  @note The @p hipFreeAsync api may be used in the exporting process before
  !>  the @p hipFreeAsync operation completes in its stream as long as the
  !>  @p hipFreeAsync in the exporting process specifies a stream with
  !>  a stream dependency on the importing process's @p hipFreeAsync.
  !>
  !>  @param [out] dev_ptr     Pointer to imported memory
  !>  @param [in] mem_pool     Memory pool from which to import a pointer
  !>  @param [in] export_data  Data specifying the memory to import
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`, `hipErrorOutOfMemory`
  !>
  !>  @see hipMemPoolExportPointer
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
  interface hipMemPoolImportPointer
#ifdef USE_CUDA_NAMES
    function hipMemPoolImportPointer_(dev_ptr,mem_pool,export_data) &
        bind(c, name="cudaMemPoolImportPointer")
#else
    function hipMemPoolImportPointer_(dev_ptr,mem_pool,export_data) &
        bind(c, name="hipMemPoolImportPointer")
#endif
      import
      implicit none
      integer(c_int) :: hipMemPoolImportPointer_
      type(c_ptr) :: dev_ptr
      type(c_ptr),value :: mem_pool
      type(hipMemPoolPtrExportData) :: export_data
    end function
  end interface

  !>  @brief Sets memory pool for memory location and allocation type.
  !>  @param [in] location location type to set the memory pool, currently only
  !>  hipMemLocationTypeDevice is supported
  !>  @param [in] type allocation type for which to set the default memory pool,
  !>  currently only hipMemAllocationTypePinned & hipMemAllocationTypeManaged are supported
  !>  @param [in] pool memory pool to set
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemSetMemPool
#ifdef USE_CUDA_NAMES
    function hipMemSetMemPool_(location,myType,pool) bind(c, name="cudaMemSetMemPool")
#else
    function hipMemSetMemPool_(location,myType,pool) bind(c, name="hipMemSetMemPool")
#endif
      import
      implicit none
      integer(c_int) :: hipMemSetMemPool_
      type(hipMemLocation) :: location
      integer(c_int),value :: myType
      type(c_ptr),value :: pool
    end function
  end interface

  !>  @brief Retrieves memory pool for a given memory location and allocation type.
  !>  @param [out] pool returns memory pool to retrieve.
  !>  @param [in] location location type to get the memory pool, currently only
  !>  hipMemLocationTypeDevice is supported
  !>  @param [in] type allocation type for which to get the default memory pool,
  !>  currently only hipMemAllocationTypePinned & hipMemAllocationTypeManaged are supported
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemGetMemPool
#ifdef USE_CUDA_NAMES
    function hipMemGetMemPool_(pool,location,myType) bind(c, name="cudaMemGetMemPool")
#else
    function hipMemGetMemPool_(pool,location,myType) bind(c, name="hipMemGetMemPool")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetMemPool_
      type(c_ptr) :: pool
      type(hipMemLocation) :: location
      integer(c_int),value :: myType
    end function
  end interface

  !>  @brief Returns the default memory pool for a given location and allocation type
  !>
  !>  @param [out] memPool Returned memory pool
  !>  @param [in] location location type for which to get the default memory pool,
  !>  currently only hipMemLocationTypeDevice is supported
  !>  @param [in] type allocation type for which to get the default memory pool,
  !>  currently only hipMemAllocationTypePinned & hipMemAllocationTypeManaged are supported
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemGetDefaultMemPool
#ifdef USE_CUDA_NAMES
    function hipMemGetDefaultMemPool_(memPool,location,myType) &
        bind(c, name="cudaMemGetDefaultMemPool")
#else
    function hipMemGetDefaultMemPool_(memPool,location,myType) &
        bind(c, name="hipMemGetDefaultMemPool")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetDefaultMemPool_
      type(c_ptr) :: memPool
      type(hipMemLocation) :: location
      integer(c_int),value :: myType
    end function
  end interface

  !>   @brief Allocate device accessible page locked host memory
  !>
  !>   @param[out] ptr - Pointer to the allocated host pinned memory
  !>   @param[in] mySize - Requested memory size in bytes
  !>   @param[in] flags - Type of host memory allocation see below
  !>
  !>   If size is 0, no memory is allocated, *ptr returns nullptr, and hipSuccess is returned.
  !>
  !>   Flags:
  !>   - `hipHostAllocDefault`   Default pinned memory allocation on the host.
  !>   - `hipHostAllocPortable`  Memory is considered allocated by all contexts.
  !>   - `hipHostAllocMapped`    Map the allocation into the address space for the current device.
  !>   - `hipHostAllocWriteCombined`  Allocates the memory as write-combined.
  !>   - `hipHostAllocUncached`  Allocate the host memory on extended fine grained access system
  !>                            memory pool
  !>
  !>   @return `hipSuccess`, `hipErrorOutOfMemory`, `hipErrorInvalidValue`
  interface hipHostAlloc
#ifdef USE_CUDA_NAMES
    function hipHostAlloc_(ptr,mySize,flags) bind(c, name="cudaHostAlloc")
#else
    function hipHostAlloc_(ptr,mySize,flags) bind(c, name="hipHostAlloc")
#endif
      import
      implicit none
      integer(c_int) :: hipHostAlloc_
      type(c_ptr) :: ptr
      integer(c_size_t),value :: mySize
      integer(c_int),value :: flags
    end function
  end interface

  !>   Allocates at least width (in bytes) * height bytes of linear memory
  !>   Padding may occur to ensure alighnment requirements are met for the given row
  !>   The change in width size due to padding will be returned in *pitch.
  !>   Currently the alignment is set to 128 bytes
  !>
  !>   @param[out] ptr - Pointer to the allocated device memory
  !>   @param[out] pitch - Pitch for allocation (in bytes)
  !>   @param[in] width - Requested pitched allocation width (in bytes)
  !>   @param[in] height - Requested pitched allocation height
  !>
  !>   If size is 0, no memory is allocated, *ptr returns nullptr, and hipSuccess is returned.
  !>
  !>   @returns Error code
  !>
  !>   @see hipMalloc, hipFree, hipMallocArray, hipFreeArray, hipHostFree, hipMalloc3D,
  !>  hipMalloc3DArray, hipHostMalloc
  interface hipMallocPitch
#ifdef USE_CUDA_NAMES
    function hipMallocPitch_(ptr,pitch,width,height) bind(c, name="cudaMallocPitch")
#else
    function hipMallocPitch_(ptr,pitch,width,height) bind(c, name="hipMallocPitch")
#endif
      import
      implicit none
      integer(c_int) :: hipMallocPitch_
      type(c_ptr) :: ptr
      type(c_ptr),value :: pitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
    end function

    module procedure hipMallocPitch_typed
  end interface

  !>   Allocates at least width (in bytes) * height bytes of linear memory
  !>   Padding may occur to ensure alighnment requirements are met for the given row
  !>   The change in width size due to padding will be returned in *pitch.
  !>   Currently the alignment is set to 128 bytes
  !>
  !>   @param[out] dptr - Pointer to the allocated device memory
  !>   @param[out] pitch - Pitch for allocation (in bytes)
  !>   @param[in] widthInBytes - Requested pitched allocation width (in bytes)
  !>   @param[in] height - Requested pitched allocation height
  !>   @param[in] elementSizeBytes - The size of element bytes, should be 4, 8 or 16
  !>
  !>   If size is 0, no memory is allocated, *ptr returns nullptr, and hipSuccess is returned.
  !>   The intended usage of pitch is as a separate parameter of the allocation, used to compute
  !>  addresses within the 2D array. Given the row and column of an array element of type T, the
  !>  address is computed as: T* pElement = (T*)((char*)BaseAddress + Row * Pitch) + Column;
  !>
  !>   @returns Error code
  !>
  !>   @see hipMalloc, hipFree, hipMallocArray, hipFreeArray, hipHostFree, hipMalloc3D,
  !>  hipMalloc3DArray, hipHostMalloc
  interface hipMemAllocPitch
#ifdef USE_CUDA_NAMES
    function hipMemAllocPitch_(dptr,pitch,widthInBytes,height,elementSizeBytes) &
        bind(c, name="cuMemAllocPitch_v2")
#else
    function hipMemAllocPitch_(dptr,pitch,widthInBytes,height,elementSizeBytes) &
        bind(c, name="hipMemAllocPitch")
#endif
      import
      implicit none
      integer(c_int) :: hipMemAllocPitch_
      type(c_ptr) :: dptr
      type(c_ptr),value :: pitch
      integer(c_size_t),value :: widthInBytes
      integer(c_size_t),value :: height
      integer(c_int),value :: elementSizeBytes
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipMemAllocPitch_typed
#endif
  end interface

  !>   @brief Frees page-locked memory
  !>   This API performs an implicit hipDeviceSynchronize() call.
  !>   If pointer is NULL, the hip runtime is initialized and hipSuccess is returned.
  !>
  !>   @param[in] ptr - Pointer to memory to be freed
  !>   @returns `hipSuccess`,
  !>           `hipErrorInvalidValue` (if pointer is invalid, including device pointers allocated
  !>   with hipMalloc)
  interface hipFreeHost
#ifdef USE_CUDA_NAMES
    function hipFreeHost_(ptr) bind(c, name="cudaFreeHost")
#else
    function hipFreeHost_(ptr) bind(c, name="hipFreeHost")
#endif
      import
      implicit none
      integer(c_int) :: hipFreeHost_
      type(c_ptr),value :: ptr
    end function
  end interface

  !>   @brief Memory copy on the stream.
  !>   It allows single or multiple devices to do memory copy on single or multiple streams.
  !>   The operation is akin to hipMemcpyAsync + hipStreamSynchronize.
  !>   Since it is a sync API, it is not allowed during graph capture.
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>   @param[in] myKind - Kind of transfer
  !>   @param[in] stream - Valid stream
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorUnknown`,
  !>   `hipErrorContextIsDestroyed`
  !>
  !>   @see hipMemcpy, hipStreamCreate, hipStreamSynchronize, hipStreamDestroy, hipSetDevice,
  !>  hipLaunchKernelGGL
#ifndef USE_CUDA_NAMES
  interface hipMemcpyWithStream
    function hipMemcpyWithStream_(dst,src,sizeBytes,myKind,stream) &
        bind(c, name="hipMemcpyWithStream")
      import
      implicit none
      integer(c_int) :: hipMemcpyWithStream_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>   @brief Copy data from Host to Device
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyHtoD
#ifdef USE_CUDA_NAMES
    function hipMemcpyHtoD_(dst,src,sizeBytes) bind(c, name="cuMemcpyHtoD_v2")
#else
    function hipMemcpyHtoD_(dst,src,sizeBytes) bind(c, name="hipMemcpyHtoD")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyHtoD_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
    end function
  end interface

  !>   @brief Copy data from Device to Host
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyDtoH
#ifdef USE_CUDA_NAMES
    function hipMemcpyDtoH_(dst,src,sizeBytes) bind(c, name="cuMemcpyDtoH_v2")
#else
    function hipMemcpyDtoH_(dst,src,sizeBytes) bind(c, name="hipMemcpyDtoH")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyDtoH_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
    end function
  end interface

  !>   @brief Copy data from Device to Device
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyDtoD
#ifdef USE_CUDA_NAMES
    function hipMemcpyDtoD_(dst,src,sizeBytes) bind(c, name="cuMemcpyDtoD_v2")
#else
    function hipMemcpyDtoD_(dst,src,sizeBytes) bind(c, name="hipMemcpyDtoD")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyDtoD_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
    end function
  end interface

  !>   @brief Copies from one 1D array to device memory.
  !>
  !>   @param[out] dstDevice - Destination device pointer
  !>   @param[in] srcArray - Source array
  !>   @param[in] srcOffset - Offset in bytes of source array
  !>   @param[in] ByteCount - Size of memory copy in bytes
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyAtoD
#ifdef USE_CUDA_NAMES
    function hipMemcpyAtoD_(dstDevice,srcArray,srcOffset,ByteCount) bind(c, name="cuMemcpyAtoD_v2")
#else
    function hipMemcpyAtoD_(dstDevice,srcArray,srcOffset,ByteCount) bind(c, name="hipMemcpyAtoD")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyAtoD_
      type(c_ptr),value :: dstDevice
      type(c_ptr),value :: srcArray
      integer(c_size_t),value :: srcOffset
      integer(c_size_t),value :: ByteCount
    end function
  end interface

  !>   @brief Copies from device memory to a 1D array.
  !>
  !>   @param[out] dstArray - Destination array
  !>   @param[in] dstOffset - Offset in bytes of destination array
  !>   @param[in] srcDevice - Source device pointer
  !>   @param[in] ByteCount - Size of memory copy in bytes
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyDtoA
#ifdef USE_CUDA_NAMES
    function hipMemcpyDtoA_(dstArray,dstOffset,srcDevice,ByteCount) bind(c, name="cuMemcpyDtoA_v2")
#else
    function hipMemcpyDtoA_(dstArray,dstOffset,srcDevice,ByteCount) bind(c, name="hipMemcpyDtoA")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyDtoA_
      type(c_ptr),value :: dstArray
      integer(c_size_t),value :: dstOffset
      type(c_ptr),value :: srcDevice
      integer(c_size_t),value :: ByteCount
    end function
  end interface

  !>   @brief Copies from one 1D array to another.
  !>
  !>   @param[out] dstArray - Destination array
  !>   @param[in] dstOffset - Offset in bytes of destination array
  !>   @param[in] srcArray - Source array
  !>   @param[in] srcOffset - Offset in bytes of source array
  !>   @param[in] ByteCount - Size of memory copy in bytes
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyAtoA
#ifdef USE_CUDA_NAMES
    function hipMemcpyAtoA_(dstArray,dstOffset,srcArray,srcOffset,ByteCount) &
        bind(c, name="cuMemcpyAtoA_v2")
#else
    function hipMemcpyAtoA_(dstArray,dstOffset,srcArray,srcOffset,ByteCount) &
        bind(c, name="hipMemcpyAtoA")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyAtoA_
      type(c_ptr),value :: dstArray
      integer(c_size_t),value :: dstOffset
      type(c_ptr),value :: srcArray
      integer(c_size_t),value :: srcOffset
      integer(c_size_t),value :: ByteCount
    end function
  end interface

  !>   @brief Copy data from Host to Device asynchronously
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>   @param[in] stream - Stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyHtoDAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyHtoDAsync_(dst,src,sizeBytes,stream) bind(c, name="cuMemcpyHtoDAsync_v2")
#else
    function hipMemcpyHtoDAsync_(dst,src,sizeBytes,stream) bind(c, name="hipMemcpyHtoDAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyHtoDAsync_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Copy data from Device to Host asynchronously
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>   @param[in] stream - Stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyDtoHAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyDtoHAsync_(dst,src,sizeBytes,stream) bind(c, name="cuMemcpyDtoHAsync_v2")
#else
    function hipMemcpyDtoHAsync_(dst,src,sizeBytes,stream) bind(c, name="hipMemcpyDtoHAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyDtoHAsync_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Copy data from Device to Device asynchronously
  !>
  !>   @param[out] dst - Data being copy to
  !>   @param[in] src - Data being copy from
  !>   @param[in] sizeBytes - Data size in bytes
  !>   @param[in] stream - Stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyDtoDAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyDtoDAsync_(dst,src,sizeBytes,stream) bind(c, name="cuMemcpyDtoDAsync_v2")
#else
    function hipMemcpyDtoDAsync_(dst,src,sizeBytes,stream) bind(c, name="hipMemcpyDtoDAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyDtoDAsync_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Copies from one 1D array to host memory.
  !>
  !>   @param[out] dstHost - Destination pointer
  !>   @param[in] srcArray - Source array
  !>   @param[in] srcOffset - Offset in bytes of source array
  !>   @param[in] ByteCount - Size of memory copy in bytes
  !>   @param[in] stream - Stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyAtoHAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyAtoHAsync_(dstHost,srcArray,srcOffset,ByteCount,stream) &
        bind(c, name="cuMemcpyAtoHAsync_v2")
#else
    function hipMemcpyAtoHAsync_(dstHost,srcArray,srcOffset,ByteCount,stream) &
        bind(c, name="hipMemcpyAtoHAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyAtoHAsync_
      type(c_ptr),value :: dstHost
      type(c_ptr),value :: srcArray
      integer(c_size_t),value :: srcOffset
      integer(c_size_t),value :: ByteCount
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Copies from host memory to a 1D array.
  !>
  !>   @param[out] dstArray - Destination array
  !>   @param[in] dstOffset - Offset in bytes of destination array
  !>   @param[in] srcHost - Source host pointer
  !>   @param[in] ByteCount - Size of memory copy in bytes
  !>   @param[in] stream - Stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>   `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc, hipMemAllocHost,
  !>  hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned, hipMemcpyAtoA,
  !>  hipMemcpyAtoD, hipMemcpyAtoH, hipMemcpyAtoHAsync, hipMemcpyDtoA, hipMemcpyDtoD,
  !>  hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync, hipMemcpyHtoA, hipMemcpyHtoAAsync,
  !>  hipMemcpyHtoDAsync, hipMemFree, hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo,
  !>  hipMemHostAlloc, hipMemHostGetDevicePointer
  interface hipMemcpyHtoAAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyHtoAAsync_(dstArray,dstOffset,srcHost,ByteCount,stream) &
        bind(c, name="cuMemcpyHtoAAsync_v2")
#else
    function hipMemcpyHtoAAsync_(dstArray,dstOffset,srcHost,ByteCount,stream) &
        bind(c, name="hipMemcpyHtoAAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyHtoAAsync_
      type(c_ptr),value :: dstArray
      integer(c_size_t),value :: dstOffset
      type(c_ptr),value :: srcHost
      integer(c_size_t),value :: ByteCount
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Returns a global pointer from a module.
  !>   @ingroup Module
  !>
  !>   Returns in *dptr and *bytes the pointer and size of the global of name name located in module
  !>  hmod. If no variable of that name exists, it returns hipErrorNotFound. A registered
  !>  `__device__` global that the compiler dropped from the loaded code object is also reported as
  !>  hipErrorNotFound (the runtime no longer aborts). Both parameters dptr and bytes are optional.
  !>  If one of them is NULL, it is ignored and hipSuccess is returned.
  !>
  !>   @param[out] dptr - Returns global device pointer
  !>   @param[out] bytes - Returns global size in bytes
  !>   @param[in] hmod - Module to retrieve global from
  !>   @param[in] name - Name of global to retrieve
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotFound`, `hipErrorInvalidContext`
  interface
#ifdef USE_CUDA_NAMES
    function hipModuleGetGlobal_(dptr,bytes,hmod,name) bind(c, name="cuModuleGetGlobal_v2")
#else
    function hipModuleGetGlobal_(dptr,bytes,hmod,name) bind(c, name="hipModuleGetGlobal")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleGetGlobal_
      type(c_ptr),value :: dptr
      type(c_ptr),value :: bytes
      type(c_ptr),value :: hmod
      type(c_ptr),value :: name
    end function
  end interface

  interface hipModuleGetGlobal

#ifdef USE_CUDA_NAMES
    module procedure hipModuleGetGlobal_opt
#else
    module procedure &
      hipModuleGetGlobal_opt,&
      hipModuleGetGlobal_typed
#endif
  end interface

  !>   @brief Gets device pointer associated with symbol on the device.
  !>
  !>   @param[out] devPtr - pointer to the device associated the symbole
  !>   @param[in] symbol - pointer to the symbole of the device
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidSymbol`
  interface hipGetSymbolAddress
#ifdef USE_CUDA_NAMES
    function hipGetSymbolAddress_(devPtr,symbol) bind(c, name="cudaGetSymbolAddress")
#else
    function hipGetSymbolAddress_(devPtr,symbol) bind(c, name="hipGetSymbolAddress")
#endif
      import
      implicit none
      integer(c_int) :: hipGetSymbolAddress_
      type(c_ptr) :: devPtr
      type(c_ptr),value :: symbol
    end function
  end interface

  !>   @brief Gets the size of the given symbol on the device.
  !>
  !>   @param[in] symbol - pointer to the device symbole
  !>   @param[out] mySize - pointer to the size
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGetSymbolSize
#ifdef USE_CUDA_NAMES
    function hipGetSymbolSize_(mySize,symbol) bind(c, name="cudaGetSymbolSize")
#else
    function hipGetSymbolSize_(mySize,symbol) bind(c, name="hipGetSymbolSize")
#endif
      import
      implicit none
      integer(c_int) :: hipGetSymbolSize_
      type(c_ptr),value :: mySize
      type(c_ptr),value :: symbol
    end function

    module procedure hipGetSymbolSize_typed
  end interface

  !>  @brief Gets the pointer of requested HIP driver function.
  !>
  !>  @param[in] symbol - The Symbol name of the driver function to request.
  !>  @param[out] pfn - Output pointer to the requested driver function.
  !>  @param[in] hipVersion - The HIP version for the requested driver function symbol.
  !>  HIP version is defined as 100*version_major + version_minor. For example, in HIP 6.1, the
  !>  hipversion is 601, for the symbol function "hipGetDeviceProperties", the specified hipVersion
  !>  601
  !>  is greater or equal to the version 600, the symbol function will be handle properly as backend
  !>  compatible function.
  !>
  !>  @param[in] flags - Currently only default flag is suppported.
  !>  @param[out] symbolStatus - Optional enumeration for returned status of searching for symbol
  !>  driver
  !>  function based on the input hipVersion.
  !>
  !>  Returns hipSuccess if the returned pfn is addressed to the pointer of found driver function.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`.
  interface hipGetProcAddress
#ifdef USE_CUDA_NAMES
    function hipGetProcAddress_(symbol,pfn,hipVersion,flags,symbolStatus) &
        bind(c, name="cuGetProcAddress_v2")
#else
    function hipGetProcAddress_(symbol,pfn,hipVersion,flags,symbolStatus) &
        bind(c, name="hipGetProcAddress")
#endif
      import
      implicit none
      integer(c_int) :: hipGetProcAddress_
      type(c_ptr),value :: symbol
      type(c_ptr) :: pfn
      integer(c_int),value :: hipVersion
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: symbolStatus
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipGetProcAddress_typed
#endif
  end interface

  !>   @brief Copies data to the given symbol on the device.
  !>  Symbol HIP APIs allow a kernel to define a device-side data symbol which can be accessed on
  !>  the host side. The symbol can be in __constant or device space.
  !>  Note that the symbol name needs to be encased in the HIP_SYMBOL macro.
  !>  This also applies to hipMemcpyFromSymbol, hipGetSymbolAddress, and hipGetSymbolSize.
  !>  For detailed usage, see the
  !>  <a
  !>  href="https://rocm.docs.amd.com/projects/HIP/en/latest/how-to/hip_porting_guide.html#memcpytosymbol">memcpyToSymbol
  !>  example</a> in the HIP Porting Guide.
  !>
  !>
  !>   @param[out] symbol - pointer to the device symbole
  !>   @param[in] src - pointer to the source address
  !>   @param[in] sizeBytes - size in bytes to copy
  !>   @param[in] offset - offset in bytes from start of symbole
  !>   @param[in] myKind - type of memory transfer
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemcpyToSymbol
#ifdef USE_CUDA_NAMES
    function hipMemcpyToSymbol_(symbol,src,sizeBytes,offset,myKind) &
        bind(c, name="cudaMemcpyToSymbol")
#else
    function hipMemcpyToSymbol_(symbol,src,sizeBytes,offset,myKind) &
        bind(c, name="hipMemcpyToSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyToSymbol_
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data to the given symbol on the device asynchronously.
  !>
  !>   @param[out] symbol - pointer to the device symbole
  !>   @param[in] src - pointer to the source address
  !>   @param[in] sizeBytes - size in bytes to copy
  !>   @param[in] offset - offset in bytes from start of symbole
  !>   @param[in] myKind - type of memory transfer
  !>   @param[in] stream - stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemcpyToSymbolAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyToSymbolAsync_(symbol,src,sizeBytes,offset,myKind,stream) &
        bind(c, name="cudaMemcpyToSymbolAsync")
#else
    function hipMemcpyToSymbolAsync_(symbol,src,sizeBytes,offset,myKind,stream) &
        bind(c, name="hipMemcpyToSymbolAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyToSymbolAsync_
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Copies data from the given symbol on the device.
  !>
  !>   @param[out] dst - Returns pointer to destinition memory address
  !>   @param[in] symbol - Pointer to the symbole address on the device
  !>   @param[in] sizeBytes - Size in bytes to copy
  !>   @param[in] offset - Offset in bytes from the start of symbole
  !>   @param[in] myKind - Type of memory transfer
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemcpyFromSymbol
#ifdef USE_CUDA_NAMES
    function hipMemcpyFromSymbol_(dst,symbol,sizeBytes,offset,myKind) &
        bind(c, name="cudaMemcpyFromSymbol")
#else
    function hipMemcpyFromSymbol_(dst,symbol,sizeBytes,offset,myKind) &
        bind(c, name="hipMemcpyFromSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyFromSymbol_
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data from the given symbol on the device asynchronously.
  !>
  !>   @param[out] dst - Returns pointer to destinition memory address
  !>   @param[in] symbol - pointer to the symbole address on the device
  !>   @param[in] sizeBytes - size in bytes to copy
  !>   @param[in] offset - offset in bytes from the start of symbole
  !>   @param[in] myKind - type of memory transfer
  !>   @param[in] stream - stream identifier
  !>
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemcpyFromSymbolAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyFromSymbolAsync_(dst,symbol,sizeBytes,offset,myKind,stream) &
        bind(c, name="cudaMemcpyFromSymbolAsync")
#else
    function hipMemcpyFromSymbolAsync_(dst,symbol,sizeBytes,offset,myKind,stream) &
        bind(c, name="hipMemcpyFromSymbolAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyFromSymbolAsync_
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills the first sizeBytes bytes of the memory area pointed to by dest with the
  !>   constant
  !>  byte value value.
  !>
  !>   @param[out] dst - Data being filled
  !>   @param[in] myValue - Value to be set
  !>   @param[in] sizeBytes - Data size in bytes
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  interface hipMemset
#ifdef USE_CUDA_NAMES
    function hipMemset_(dst,myValue,sizeBytes) bind(c, name="cudaMemset")
#else
    function hipMemset_(dst,myValue,sizeBytes) bind(c, name="hipMemset")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset_
      type(c_ptr),value :: dst
      integer(c_int),value :: myValue
      integer(c_size_t),value :: sizeBytes
    end function
  end interface

  !>   @brief Fills the first sizeBytes bytes of the memory area pointed to by dest with the
  !>   constant
  !>  byte value value.
  !>
  !>   @param[out] dest - Data ptr to be filled
  !>   @param[in] myValue - Value to be set
  !>   @param[in] count - Number of values to be set
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  interface hipMemsetD8
#ifdef USE_CUDA_NAMES
    function hipMemsetD8_(dest,myValue,count) bind(c, name="cuMemsetD8_v2")
#else
    function hipMemsetD8_(dest,myValue,count) bind(c, name="hipMemsetD8")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD8_
      type(c_ptr),value :: dest
      character(c_char),value :: myValue
      integer(c_size_t),value :: count
    end function
  end interface

  !>   @brief Fills the first sizeBytes bytes of the memory area pointed to by dest with the
  !>   constant
  !>  byte value value.
  !>
  !>  hipMemsetD8Async() is asynchronous with respect to the host, so the call may return before the
  !>  memset is complete. The operation can optionally be associated to a stream by passing a
  !>  non-zero
  !>  stream argument. If stream is non-zero, the operation may overlap with operations in other
  !>  streams.
  !>
  !>   @param[out] dest - Data ptr to be filled
  !>   @param[in] myValue - Constant value to be set
  !>   @param[in] count - Number of values to be set
  !>   @param[in] stream - Stream identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  interface hipMemsetD8Async
#ifdef USE_CUDA_NAMES
    function hipMemsetD8Async_(dest,myValue,count,stream) bind(c, name="cuMemsetD8Async")
#else
    function hipMemsetD8Async_(dest,myValue,count,stream) bind(c, name="hipMemsetD8Async")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD8Async_
      type(c_ptr),value :: dest
      character(c_char),value :: myValue
      integer(c_size_t),value :: count
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills the first sizeBytes bytes of the memory area pointed to by dest with the
  !>   constant
  !>  short value value.
  !>
  !>   @param[out] dest - Data ptr to be filled
  !>   @param[in] myValue - Constant value to be set
  !>   @param[in] count - Number of values to be set
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  interface hipMemsetD16
#ifdef USE_CUDA_NAMES
    function hipMemsetD16_(dest,myValue,count) bind(c, name="cuMemsetD16_v2")
#else
    function hipMemsetD16_(dest,myValue,count) bind(c, name="hipMemsetD16")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD16_
      type(c_ptr),value :: dest
      integer(c_short),value :: myValue
      integer(c_size_t),value :: count
    end function
  end interface

  !>   @brief Fills the first sizeBytes bytes of the memory area pointed to by dest with the
  !>   constant
  !>  short value value.
  !>
  !>  hipMemsetD16Async() is asynchronous with respect to the host, so the call may return before
  !>  the
  !>  memset is complete. The operation can optionally be associated to a stream by passing a
  !>  non-zero
  !>  stream argument. If stream is non-zero, the operation may overlap with operations in other
  !>  streams.
  !>
  !>   @param[out] dest - Data ptr to be filled
  !>   @param[in] myValue - Constant value to be set
  !>   @param[in] count - Number of values to be set
  !>   @param[in] stream - Stream identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  interface hipMemsetD16Async
#ifdef USE_CUDA_NAMES
    function hipMemsetD16Async_(dest,myValue,count,stream) bind(c, name="cuMemsetD16Async")
#else
    function hipMemsetD16Async_(dest,myValue,count,stream) bind(c, name="hipMemsetD16Async")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD16Async_
      type(c_ptr),value :: dest
      integer(c_short),value :: myValue
      integer(c_size_t),value :: count
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills the memory area pointed to by dest with the constant integer
  !>  value for specified number of times.
  !>
  !>   @param[out] dest - Data being filled
  !>   @param[in] myValue - Constant value to be set
  !>   @param[in] count - Number of values to be set
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  interface hipMemsetD32
#ifdef USE_CUDA_NAMES
    function hipMemsetD32_(dest,myValue,count) bind(c, name="cuMemsetD32_v2")
#else
    function hipMemsetD32_(dest,myValue,count) bind(c, name="hipMemsetD32")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD32_
      type(c_ptr),value :: dest
      integer(c_int),value :: myValue
      integer(c_size_t),value :: count
    end function
  end interface

  !>   @brief Fills the first sizeBytes bytes of the memory area pointed to by dev with the constant
  !>  byte value value.
  !>
  !>  hipMemsetAsync() is asynchronous with respect to the host, so the call may return before the
  !>  memset is complete. The operation can optionally be associated to a stream by passing a
  !>  non-zero
  !>  stream argument. If stream is non-zero, the operation may overlap with operations in other
  !>  streams.
  !>
  !>   @param[out] dst - Pointer to device memory
  !>   @param[in] myValue - Value to set for each byte of specified memory
  !>   @param[in] sizeBytes - Size in bytes to set
  !>   @param[in] stream - Stream identifier
  !>   @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetAsync
#ifdef USE_CUDA_NAMES
    function hipMemsetAsync_(dst,myValue,sizeBytes,stream) bind(c, name="cudaMemsetAsync")
#else
    function hipMemsetAsync_(dst,myValue,sizeBytes,stream) bind(c, name="hipMemsetAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetAsync_
      type(c_ptr),value :: dst
      integer(c_int),value :: myValue
      integer(c_size_t),value :: sizeBytes
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills the memory area pointed to by dev with the constant integer
  !>  value for specified number of times.
  !>
  !>   hipMemsetD32Async() is asynchronous with respect to the host, so the call may return before
  !>   the
  !>  memset is complete. The operation can optionally be associated to a stream by passing a
  !>  non-zero
  !>  stream argument. If stream is non-zero, the operation may overlap with operations in other
  !>  streams.
  !>
  !>   @param[out] dst - Pointer to device memory
  !>   @param[in] myValue - Value to set for each byte of specified memory
  !>   @param[in] count - Number of values to be set
  !>   @param[in] stream - Stream identifier
  !>   @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD32Async
#ifdef USE_CUDA_NAMES
    function hipMemsetD32Async_(dst,myValue,count,stream) bind(c, name="cuMemsetD32Async")
#else
    function hipMemsetD32Async_(dst,myValue,count,stream) bind(c, name="hipMemsetD32Async")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD32Async_
      type(c_ptr),value :: dst
      integer(c_int),value :: myValue
      integer(c_size_t),value :: count
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills the memory area pointed to by dst with the constant value.
  !>
  !>   @param[out] dst - Pointer to 2D device memory
  !>   @param[in] pitch - Pitch size in bytes of 2D device memory, unused if height equals 1
  !>   @param[in] myValue - Constant value to set for each byte of specified memory
  !>   @param[in] width - Width size in bytes in 2D memory
  !>   @param[in] height - Height size in bytes in 2D memory
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemset2D
#ifdef USE_CUDA_NAMES
    function hipMemset2D_(dst,pitch,myValue,width,height) bind(c, name="cudaMemset2D")
#else
    function hipMemset2D_(dst,pitch,myValue,width,height) bind(c, name="hipMemset2D")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset2D_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: pitch
      integer(c_int),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
    end function
  end interface

  !>   @brief Fills asynchronously the memory area pointed to by dst with the constant value.
  !>
  !>   @param[in] dst - Pointer to 2D device memory
  !>   @param[in] pitch - Pitch size in bytes of 2D device memory, unused if height equals 1
  !>   @param[in] myValue - Value to set for each byte of specified memory
  !>   @param[in] width - Width size in bytes in 2D memory
  !>   @param[in] height - Height size in bytes in 2D memory
  !>   @param[in] stream - Stream identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemset2DAsync
#ifdef USE_CUDA_NAMES
    function hipMemset2DAsync_(dst,pitch,myValue,width,height,stream) &
        bind(c, name="cudaMemset2DAsync")
#else
    function hipMemset2DAsync_(dst,pitch,myValue,width,height,stream) &
        bind(c, name="hipMemset2DAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset2DAsync_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: pitch
      integer(c_int),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills synchronously the memory area pointed to by pitchedDevPtr with the constant
  !>   value.
  !>
  !>   @param[in] pitchedDevPtr - Pointer to pitched device memory
  !>   @param[in] myValue - Value to set for each byte of specified memory
  !>   @param[in] extent - Size parameters for width field in bytes in device memory
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemset3D
#ifdef USE_CUDA_NAMES
    function hipMemset3D_(pitchedDevPtr,myValue,extent) bind(c, name="cudaMemset3D")
#else
    function hipMemset3D_(pitchedDevPtr,myValue,extent) bind(c, name="hipMemset3D")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset3D_
      type(hipPitchedPtr),value :: pitchedDevPtr
      integer(c_int),value :: myValue
      type(hipExtent),value :: extent
    end function
  end interface

  !>   @brief Fills asynchronously the memory area pointed to by pitchedDevPtr with the constant
  !>   value.
  !>
  !>   @param[in] pitchedDevPtr - Pointer to pitched device memory
  !>   @param[in] myValue - Value to set for each byte of specified memory
  !>   @param[in] extent - Size parameters for width field in bytes in device memory
  !>   @param[in] stream - Stream identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemset3DAsync
#ifdef USE_CUDA_NAMES
    function hipMemset3DAsync_(pitchedDevPtr,myValue,extent,stream) &
        bind(c, name="cudaMemset3DAsync")
#else
    function hipMemset3DAsync_(pitchedDevPtr,myValue,extent,stream) bind(c, name="hipMemset3DAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset3DAsync_
      type(hipPitchedPtr),value :: pitchedDevPtr
      integer(c_int),value :: myValue
      type(hipExtent),value :: extent
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills 2D memory range of 'width' 8-bit values synchronously to the specified char
  !>   value.
  !>  Height specifies numbers of rows to set and dstPitch speicifies the number of bytes between
  !>  each
  !>  row.
  !>   @param[in] dst - Pointer to device memory
  !>   @param[in] dstPitch - Pitch of dst device pointer
  !>   @param[in] myValue - value to set
  !>   @param[in] width - Width of row
  !>   @param[in] height - Number of rows
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD2D8
#ifdef USE_CUDA_NAMES
    function hipMemsetD2D8_(dst,dstPitch,myValue,width,height) bind(c, name="cuMemsetD2D8_v2")
#else
    function hipMemsetD2D8_(dst,dstPitch,myValue,width,height) bind(c, name="hipMemsetD2D8")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD2D8_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dstPitch
      character(c_char),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
    end function
  end interface

  !>   @brief Fills 2D memory range of 'width' 8-bit values asynchronously to the specified char
  !>   value.
  !>  Height specifies numbers of rows to set and dstPitch speicifies the number of bytes between
  !>  each
  !>  row.
  !>   @param[in] dst - Pointer to device memory
  !>   @param[in] dstPitch - Pitch of dst device pointer
  !>   @param[in] myValue - value to set
  !>   @param[in] width - Width of row
  !>   @param[in] height - Number of rows
  !>   @param[in] stream - Stream Identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD2D8Async
#ifdef USE_CUDA_NAMES
    function hipMemsetD2D8Async_(dst,dstPitch,myValue,width,height,stream) &
        bind(c, name="cuMemsetD2D8Async")
#else
    function hipMemsetD2D8Async_(dst,dstPitch,myValue,width,height,stream) &
        bind(c, name="hipMemsetD2D8Async")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD2D8Async_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dstPitch
      character(c_char),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills 2D memory range of 'width' 16-bit values synchronously to the specified short
  !>  value. Height specifies numbers of rows to set and dstPitch speicifies the number of bytes
  !>  between each row.
  !>   @param[in] dst - Pointer to device memory
  !>   @param[in] dstPitch - Pitch of dst device pointer
  !>   @param[in] myValue - value to set
  !>   @param[in] width - Width of row
  !>   @param[in] height - Number of rows
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD2D16
#ifdef USE_CUDA_NAMES
    function hipMemsetD2D16_(dst,dstPitch,myValue,width,height) bind(c, name="cuMemsetD2D16_v2")
#else
    function hipMemsetD2D16_(dst,dstPitch,myValue,width,height) bind(c, name="hipMemsetD2D16")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD2D16_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dstPitch
      integer(c_short),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
    end function
  end interface

  !>   @brief Fills 2D memory range of 'width' 16-bit values asynchronously to the specified short
  !>  value. Height specifies numbers of rows to set and dstPitch speicifies the number of bytes
  !>  between each row.
  !>   @param[in] dst - Pointer to device memory
  !>   @param[in] dstPitch - Pitch of dst device pointer
  !>   @param[in] myValue - value to set
  !>   @param[in] width - Width of row
  !>   @param[in] height - Number of rows
  !>   @param[in] stream - Stream Identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD2D16Async
#ifdef USE_CUDA_NAMES
    function hipMemsetD2D16Async_(dst,dstPitch,myValue,width,height,stream) &
        bind(c, name="cuMemsetD2D16Async")
#else
    function hipMemsetD2D16Async_(dst,dstPitch,myValue,width,height,stream) &
        bind(c, name="hipMemsetD2D16Async")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD2D16Async_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dstPitch
      integer(c_short),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Fills 2D memory range of 'width' 32-bit values synchronously to the specified int
  !>   value.
  !>  Height specifies numbers of rows to set and dstPitch speicifies the number of bytes between
  !>  each
  !>  row.
  !>   @param[in] dst - Pointer to device memory
  !>   @param[in] dstPitch - Pitch of dst device pointer
  !>   @param[in] myValue - value to set
  !>   @param[in] width - Width of row
  !>   @param[in] height - Number of rows
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD2D32
#ifdef USE_CUDA_NAMES
    function hipMemsetD2D32_(dst,dstPitch,myValue,width,height) bind(c, name="cuMemsetD2D32_v2")
#else
    function hipMemsetD2D32_(dst,dstPitch,myValue,width,height) bind(c, name="hipMemsetD2D32")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD2D32_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dstPitch
      integer(c_int),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
    end function
  end interface

  !>   @brief Fills 2D memory range of 'width' 32-bit values asynchronously to the specified int
  !>  value. Height specifies numbers of rows to set and dstPitch speicifies the number of bytes
  !>  between each row.
  !>   @param[in] dst - Pointer to device memory
  !>   @param[in] dstPitch - Pitch of dst device pointer
  !>   @param[in] myValue - value to set
  !>   @param[in] width - Width of row
  !>   @param[in] height - Number of rows
  !>   @param[in] stream - Stream Identifier
  !>   @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipMemsetD2D32Async
#ifdef USE_CUDA_NAMES
    function hipMemsetD2D32Async_(dst,dstPitch,myValue,width,height,stream) &
        bind(c, name="cuMemsetD2D32Async")
#else
    function hipMemsetD2D32Async_(dst,dstPitch,myValue,width,height,stream) &
        bind(c, name="hipMemsetD2D32Async")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetD2D32Async_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dstPitch
      integer(c_int),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Query memory info.
  !>
  !>  On ROCM, this function gets the actual free memory left on the current device, so supports
  !>  the cases while running multi-workload (such as multiple processes, multiple threads, and
  !>  multiple GPUs).
  !>
  !>  @warning On Windows, the free memory only accounts for memory allocated by this process and
  !>  may
  !>  be optimistic.
  !>
  !>  @param[out] free - Returns free memory on the current device in bytes
  !>  @param[out] total - Returns total allocatable memory on the current device in bytes
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`
  interface hipMemGetInfo
#ifdef USE_CUDA_NAMES
    function hipMemGetInfo_(free,total) bind(c, name="cudaMemGetInfo")
#else
    function hipMemGetInfo_(free,total) bind(c, name="hipMemGetInfo")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetInfo_
      type(c_ptr),value :: free
      type(c_ptr),value :: total
    end function

    module procedure hipMemGetInfo_typed
  end interface

  !>  @brief Get allocated memory size via memory pointer.
  !>
  !>  This function gets the allocated shared virtual memory size from memory pointer.
  !>
  !>  @param[in] ptr - Pointer to allocated memory
  !>  @param[out] mySize - Returns the allocated memory size in bytes
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipMemPtrGetInfo
    function hipMemPtrGetInfo_(ptr,mySize) bind(c, name="hipMemPtrGetInfo")
      import
      implicit none
      integer(c_int) :: hipMemPtrGetInfo_
      type(c_ptr),value :: ptr
      type(c_ptr),value :: mySize
    end function

    module procedure hipMemPtrGetInfo_typed
  end interface
#endif

  !>   @brief Allocate an array on the device.
  !>
  !>   @param[out] array - Pointer to allocated array in device memory
  !>   @param[in] desc - Requested channel format
  !>   @param[in] width - Requested array allocation width
  !>   @param[in] height - Requested array allocation height
  !>   @param[in] flags - Requested properties of allocated array
  !>   @returns     `hipSuccess`, `hipErrorOutOfMemory`
  !>
  !>   @see hipMalloc, hipMallocPitch, hipFree, hipFreeArray, hipHostMalloc, hipHostFree
  interface hipMallocArray
#ifdef USE_CUDA_NAMES
    function hipMallocArray_(array,desc,width,height,flags) bind(c, name="cudaMallocArray")
#else
    function hipMallocArray_(array,desc,width,height,flags) bind(c, name="hipMallocArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMallocArray_
      type(c_ptr) :: array
      type(hipChannelFormatDesc) :: desc
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: flags
    end function
  end interface

  !>   @brief Create an array memory pointer on the device.
  !>
  !>   @param[out] pHandle - Pointer to the array memory
  !>   @param[in] pAllocateArray - Requested array desciptor
  !>
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>   @see hipMallocArray, hipArrayDestroy, hipFreeArray
  interface hipArrayCreate
#ifdef USE_CUDA_NAMES
    function hipArrayCreate_(pHandle,pAllocateArray) bind(c, name="cuArrayCreate_v2")
#else
    function hipArrayCreate_(pHandle,pAllocateArray) bind(c, name="hipArrayCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipArrayCreate_
      type(c_ptr) :: pHandle
      type(HIP_ARRAY_DESCRIPTOR) :: pAllocateArray
    end function
  end interface

  !>   @brief Destroy an array memory pointer on the device.
  !>
  !>   @param[in] array - Pointer to the array memory
  !>
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>   @see hipArrayCreate, hipArrayDestroy, hipFreeArray
  interface hipArrayDestroy
#ifdef USE_CUDA_NAMES
    function hipArrayDestroy_(array) bind(c, name="cuArrayDestroy")
#else
    function hipArrayDestroy_(array) bind(c, name="hipArrayDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipArrayDestroy_
      type(c_ptr),value :: array
    end function
  end interface

  !>   @brief Create a 3D array memory pointer on the device.
  !>
  !>   @param[out] array - Pointer to the 3D array memory
  !>   @param[in] pAllocateArray - Requested array desciptor
  !>
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>   @see hipMallocArray, hipArrayDestroy, hipFreeArray
  interface hipArray3DCreate
#ifdef USE_CUDA_NAMES
    function hipArray3DCreate_(array,pAllocateArray) bind(c, name="cuArray3DCreate_v2")
#else
    function hipArray3DCreate_(array,pAllocateArray) bind(c, name="hipArray3DCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipArray3DCreate_
      type(c_ptr) :: array
      type(HIP_ARRAY3D_DESCRIPTOR) :: pAllocateArray
    end function
  end interface

  !>   @brief Create a 3D memory pointer on the device.
  !>
  !>   @param[out] pitchedDevPtr - Pointer to the 3D memory
  !>   @param[in] extent - Requested extent
  !>
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>   @see hipMallocPitch, hipMemGetInfo, hipFree
  interface hipMalloc3D
#ifdef USE_CUDA_NAMES
    function hipMalloc3D_(pitchedDevPtr,extent) bind(c, name="cudaMalloc3D")
#else
    function hipMalloc3D_(pitchedDevPtr,extent) bind(c, name="hipMalloc3D")
#endif
      import
      implicit none
      integer(c_int) :: hipMalloc3D_
      type(hipPitchedPtr) :: pitchedDevPtr
      type(hipExtent),value :: extent
    end function
  end interface

  !>   @brief Frees an array on the device.
  !>
  !>   @param[in] array - Pointer to array to free
  !>   @returns    `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotInitialized`
  !>
  !>   @see hipMalloc, hipMallocPitch, hipFree, hipMallocArray, hipHostMalloc, hipHostFree
  interface hipFreeArray
#ifdef USE_CUDA_NAMES
    function hipFreeArray_(array) bind(c, name="cudaFreeArray")
#else
    function hipFreeArray_(array) bind(c, name="hipFreeArray")
#endif
      import
      implicit none
      integer(c_int) :: hipFreeArray_
      type(c_ptr),value :: array
    end function
  end interface

  !>   @brief Allocate an array on the device.
  !>
  !>   @param[out] array - Pointer to allocated array in device memory
  !>   @param[in] desc - Requested channel format
  !>   @param[in] extent - Requested array allocation width, height and depth
  !>   @param[in] flags - Requested properties of allocated array
  !>   @returns     `hipSuccess`, `hipErrorOutOfMemory`
  !>
  !>   @see hipMalloc, hipMallocPitch, hipFree, hipFreeArray, hipHostMalloc, hipHostFree
  interface hipMalloc3DArray
#ifdef USE_CUDA_NAMES
    function hipMalloc3DArray_(array,desc,extent,flags) bind(c, name="cudaMalloc3DArray")
#else
    function hipMalloc3DArray_(array,desc,extent,flags) bind(c, name="hipMalloc3DArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMalloc3DArray_
      type(c_ptr) :: array
      type(hipChannelFormatDesc) :: desc
      type(hipExtent),value :: extent
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Gets info about the specified array
  !>
  !>  @param[out] desc - Returned array type
  !>  @param[out] extent - Returned array shape. 2D arrays will have depth of zero
  !>  @param[out] flags - Returned array flags
  !>  @param[in] array - The HIP array to get info for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue` `hipErrorInvalidHandle`
  !>
  !>  @see hipArrayGetDescriptor, hipArray3DGetDescriptor
  interface hipArrayGetInfo
#ifdef USE_CUDA_NAMES
    function hipArrayGetInfo_(desc,extent,flags,array) bind(c, name="cudaArrayGetInfo")
#else
    function hipArrayGetInfo_(desc,extent,flags,array) bind(c, name="hipArrayGetInfo")
#endif
      import
      implicit none
      integer(c_int) :: hipArrayGetInfo_
      type(hipChannelFormatDesc) :: desc
      type(hipExtent) :: extent
      type(c_ptr),value :: flags
      type(c_ptr),value :: array
    end function

    module procedure hipArrayGetInfo_typed
  end interface

  !>  @brief Gets a 1D or 2D array descriptor
  !>
  !>  @param[out] pArrayDescriptor - Returned array descriptor
  !>  @param[in] array - Array to get descriptor of
  !>
  !>  @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>  `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue` `hipErrorInvalidHandle`
  !>
  !>  @see hipArray3DCreate, hipArray3DGetDescriptor, hipArrayCreate, hipArrayDestroy, hipMemAlloc,
  !>  hipMemAllocHost, hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned,
  !>  hipMemcpy3D, hipMemcpy3DAsync, hipMemcpyAtoA, hipMemcpyAtoD, hipMemcpyAtoH,
  !>  hipMemcpyAtoHAsync,
  !>  hipMemcpyDtoA, hipMemcpyDtoD, hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync,
  !>  hipMemcpyHtoA, hipMemcpyHtoAAsync, hipMemcpyHtoD, hipMemcpyHtoDAsync, hipMemFree,
  !>  hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo, hipMemHostAlloc,
  !>  hipMemHostGetDevicePointer, hipMemsetD8, hipMemsetD16, hipMemsetD32, hipArrayGetInfo
  interface hipArrayGetDescriptor
#ifdef USE_CUDA_NAMES
    function hipArrayGetDescriptor_(pArrayDescriptor,array) bind(c, name="cuArrayGetDescriptor_v2")
#else
    function hipArrayGetDescriptor_(pArrayDescriptor,array) bind(c, name="hipArrayGetDescriptor")
#endif
      import
      implicit none
      integer(c_int) :: hipArrayGetDescriptor_
      type(HIP_ARRAY_DESCRIPTOR) :: pArrayDescriptor
      type(c_ptr),value :: array
    end function
  end interface

  !>  @brief Gets a 3D array descriptor
  !>
  !>  @param[out] pArrayDescriptor - Returned 3D array descriptor
  !>  @param[in] array - 3D array to get descriptor of
  !>
  !>  @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>  `hipErrorInvalidContext`,
  !>  `hipErrorInvalidValue` `hipErrorInvalidHandle`, `hipErrorContextIsDestroyed`
  !>
  !>  @see hipArray3DCreate, hipArrayCreate, hipArrayDestroy, hipArrayGetDescriptor, hipMemAlloc,
  !>  hipMemAllocHost, hipMemAllocPitch, hipMemcpy2D, hipMemcpy2DAsync, hipMemcpy2DUnaligned,
  !>  hipMemcpy3D, hipMemcpy3DAsync, hipMemcpyAtoA, hipMemcpyAtoD, hipMemcpyAtoH,
  !>  hipMemcpyAtoHAsync,
  !>  hipMemcpyDtoA, hipMemcpyDtoD, hipMemcpyDtoDAsync, hipMemcpyDtoH, hipMemcpyDtoHAsync,
  !>  hipMemcpyHtoA, hipMemcpyHtoAAsync, hipMemcpyHtoD, hipMemcpyHtoDAsync, hipMemFree,
  !>  hipMemFreeHost, hipMemGetAddressRange, hipMemGetInfo, hipMemHostAlloc,
  !>  hipMemHostGetDevicePointer, hipMemsetD8, hipMemsetD16, hipMemsetD32, hipArrayGetInfo
  interface hipArray3DGetDescriptor
#ifdef USE_CUDA_NAMES
    function hipArray3DGetDescriptor_(pArrayDescriptor,array) &
        bind(c, name="cuArray3DGetDescriptor_v2")
#else
    function hipArray3DGetDescriptor_(pArrayDescriptor,array) &
        bind(c, name="hipArray3DGetDescriptor")
#endif
      import
      implicit none
      integer(c_int) :: hipArray3DGetDescriptor_
      type(HIP_ARRAY3D_DESCRIPTOR) :: pArrayDescriptor
      type(c_ptr),value :: array
    end function
  end interface

  !>  @brief Gets a HIP array plane from a multiplanar HIP array.
  !>
  !>  @note HIP does not implement multiplanar arrays. On AMD devices no array a caller can create
  !>  has planes, so well-formed calls always report `hipErrorNotSupported`. On NVIDIA devices the
  !>  call forwards to cuArrayGetPlane, which succeeds for an array created as multiplanar through
  !>  the CUDA driver API.
  !>
  !>  @param[out] pPlaneArray - pointer to the returned HIP array that represents a single format
  !>  plane of the input HIP array hArray
  !>  @param[in] hArray - multiplanar HIP array
  !>  @param[in] planeIdx - index of the array plane
  !>
  !>  @returns `hipErrorInvalidValue` if @p pPlaneArray is nullptr, `hipErrorInvalidHandle` if
  !>  @p hArray is not a valid array. Otherwise `hipErrorNotSupported` on AMD devices, or on NVIDIA
  !>  devices `hipSuccess` and the requested plane for a multiplanar array.
  !>
  !>  @see hipArrayCreate, hipArray3DCreate, hipArrayDestroy
  interface hipArrayGetPlane
#ifdef USE_CUDA_NAMES
    function hipArrayGetPlane_(pPlaneArray,hArray,planeIdx) bind(c, name="cudaArrayGetPlane")
#else
    function hipArrayGetPlane_(pPlaneArray,hArray,planeIdx) bind(c, name="hipArrayGetPlane")
#endif
      import
      implicit none
      integer(c_int) :: hipArrayGetPlane_
      type(c_ptr) :: pPlaneArray
      type(c_ptr),value :: hArray
      integer(c_int),value :: planeIdx
    end function
  end interface

  !>   @brief Copies memory for 2D arrays.
  !>   @param[in] pCopy - Parameters for the memory copy
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>   `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2D, hipMemcpyToArray, hipMemcpy2DToArray, hipMemcpyFromArray,
  !>  hipMemcpyToSymbol, hipMemcpyAsync
#ifndef USE_CUDA_NAMES
  interface hipMemcpyParam2D
    function hipMemcpyParam2D_(pCopy) bind(c, name="hipMemcpyParam2D")
      import
      implicit none
      integer(c_int) :: hipMemcpyParam2D_
      type(hip_Memcpy2D) :: pCopy
    end function
  end interface
#endif

  !>   @brief Copies memory for 2D arrays.
  !>   @param[in] pCopy - Parameters for the memory copy
  !>   @param[in] stream - Stream to use
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2D, hipMemcpyToArray, hipMemcpy2DToArray, hipMemcpyFromArray,
  !>  hipMemcpyToSymbol, hipMemcpyAsync
#ifndef USE_CUDA_NAMES
  interface hipMemcpyParam2DAsync
    function hipMemcpyParam2DAsync_(pCopy,stream) bind(c, name="hipMemcpyParam2DAsync")
      import
      implicit none
      integer(c_int) :: hipMemcpyParam2DAsync_
      type(hip_Memcpy2D) :: pCopy
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>   @brief Copies data between host and device.
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] wOffset - Destination starting X offset
  !>   @param[in] hOffset - Destination starting Y offset
  !>   @param[in] src - Source memory address
  !>   @param[in] spitch - Pitch of source memory
  !>   @param[in] width - Width of matrix transfer (columns in bytes)
  !>   @param[in] height - Height of matrix transfer (rows)
  !>   @param[in] myKind - Type of transfer
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpyToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy2DToArray
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DToArray_(dst,wOffset,hOffset,src,spitch,width,height,myKind) &
        bind(c, name="cudaMemcpy2DToArray")
#else
    function hipMemcpy2DToArray_(dst,wOffset,hOffset,src,spitch,width,height,myKind) &
        bind(c, name="hipMemcpy2DToArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DToArray_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      type(c_ptr),value :: src
      integer(c_size_t),value :: spitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] wOffset - Destination starting X offset
  !>   @param[in] hOffset - Destination starting Y offset
  !>   @param[in] src - Source memory address
  !>   @param[in] spitch - Pitch of source memory
  !>   @param[in] width - Width of matrix transfer (columns in bytes)
  !>   @param[in] height - Height of matrix transfer (rows)
  !>   @param[in] myKind - Type of transfer
  !>   @param[in] stream - Accelerator view which the copy is being enqueued
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpyToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy2DToArrayAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DToArrayAsync_(dst,wOffset,hOffset,src,spitch,width,height,myKind,stream) &
        bind(c, name="cudaMemcpy2DToArrayAsync")
#else
    function hipMemcpy2DToArrayAsync_(dst,wOffset,hOffset,src,spitch,width,height,myKind,stream) &
        bind(c, name="hipMemcpy2DToArrayAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DToArrayAsync_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      type(c_ptr),value :: src
      integer(c_size_t),value :: spitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] wOffsetDst - Destination starting X offset
  !>   @param[in] hOffsetDst - Destination starting Y offset
  !>   @param[in] src - Source memory address
  !>   @param[in] wOffsetSrc - Source starting X offset
  !>   @param[in] hOffsetSrc - Source starting Y offset (columns in bytes)
  !>   @param[in] width - Width of matrix transfer (columns in bytes)
  !>   @param[in] height - Height of matrix transfer (rows)
  !>   @param[in] myKind - Type of transfer
  !>
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpyToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy2DArrayToArray
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DArrayToArray_(dst,wOffsetDst,hOffsetDst,src,wOffsetSrc,hOffsetSrc,width, &
        height,myKind) &
        bind(c, name="cudaMemcpy2DArrayToArray")
#else
    function hipMemcpy2DArrayToArray_(dst,wOffsetDst,hOffsetDst,src,wOffsetSrc,hOffsetSrc,width, &
        height,myKind) &
        bind(c, name="hipMemcpy2DArrayToArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DArrayToArray_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: wOffsetDst
      integer(c_size_t),value :: hOffsetDst
      type(c_ptr),value :: src
      integer(c_size_t),value :: wOffsetSrc
      integer(c_size_t),value :: hOffsetSrc
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data between host and device [Deprecated]
  !>
  !>   @ingroup MemoryD
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] wOffset - Destination starting X offset
  !>   @param[in] hOffset - Destination starting Y offset
  !>   @param[in] src - Source memory address
  !>   @param[in] count - size in bytes to copy
  !>   @param[in] myKind - Type of transfer
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>   hipMemcpyAsync
  !>   @warning  This API is deprecated.
  interface hipMemcpyToArray
#ifdef USE_CUDA_NAMES
    function hipMemcpyToArray_(dst,wOffset,hOffset,src,count,myKind) &
        bind(c, name="cudaMemcpyToArray")
#else
    function hipMemcpyToArray_(dst,wOffset,hOffset,src,count,myKind) &
        bind(c, name="hipMemcpyToArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyToArray_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data between host and device [Deprecated]
  !>
  !>   @ingroup MemoryD
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] srcArray - Source memory address
  !>   @param[in] wOffset - Source starting X offset
  !>   @param[in] hOffset - Source starting Y offset
  !>   @param[in] count - Size in bytes to copy
  !>   @param[in] myKind - Type of transfer
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  !>  @warning  This API is deprecated.
  interface hipMemcpyFromArray
#ifdef USE_CUDA_NAMES
    function hipMemcpyFromArray_(dst,srcArray,wOffset,hOffset,count,myKind) &
        bind(c, name="cudaMemcpyFromArray")
#else
    function hipMemcpyFromArray_(dst,srcArray,wOffset,hOffset,count,myKind) &
        bind(c, name="hipMemcpyFromArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyFromArray_
      type(c_ptr),value :: dst
      type(c_ptr),value :: srcArray
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      integer(c_size_t),value :: count
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] dpitch - Pitch of destination memory
  !>   @param[in] src - Source memory address
  !>   @param[in] wOffset - Source starting X offset
  !>   @param[in] hOffset - Source starting Y offset
  !>   @param[in] width - Width of matrix transfer (columns in bytes)
  !>   @param[in] height - Height of matrix transfer (rows)
  !>   @param[in] myKind - Type of transfer
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy2DFromArray
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DFromArray_(dst,dpitch,src,wOffset,hOffset,width,height,myKind) &
        bind(c, name="cudaMemcpy2DFromArray")
#else
    function hipMemcpy2DFromArray_(dst,dpitch,src,wOffset,hOffset,width,height,myKind) &
        bind(c, name="hipMemcpy2DFromArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DFromArray_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dpitch
      type(c_ptr),value :: src
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
    end function
  end interface

  !>   @brief Copies data between host and device asynchronously.
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] dpitch - Pitch of destination memory
  !>   @param[in] src - Source memory address
  !>   @param[in] wOffset - Source starting X offset
  !>   @param[in] hOffset - Source starting Y offset
  !>   @param[in] width - Width of matrix transfer (columns in bytes)
  !>   @param[in] height - Height of matrix transfer (rows)
  !>   @param[in] myKind - Type of transfer
  !>   @param[in] stream - Accelerator view which the copy is being enqueued
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy2DFromArrayAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DFromArrayAsync_(dst,dpitch,src,wOffset,hOffset,width,height,myKind,stream) &
        bind(c, name="cudaMemcpy2DFromArrayAsync")
#else
    function hipMemcpy2DFromArrayAsync_(dst,dpitch,src,wOffset,hOffset,width,height,myKind,stream) &
        bind(c, name="hipMemcpy2DFromArrayAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DFromArrayAsync_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dpitch
      type(c_ptr),value :: src
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[out] dst - Destination memory address
  !>   @param[in] srcArray - Source array
  !>   @param[in] srcOffset - Offset in bytes of source array
  !>   @param[in] count - Size of memory copy in bytes
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpyAtoH
#ifdef USE_CUDA_NAMES
    function hipMemcpyAtoH_(dst,srcArray,srcOffset,count) bind(c, name="cuMemcpyAtoH_v2")
#else
    function hipMemcpyAtoH_(dst,srcArray,srcOffset,count) bind(c, name="hipMemcpyAtoH")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyAtoH_
      type(c_ptr),value :: dst
      type(c_ptr),value :: srcArray
      integer(c_size_t),value :: srcOffset
      integer(c_size_t),value :: count
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[out] dstArray - Destination memory address
  !>   @param[in] dstOffset - Offset in bytes of destination array
  !>   @param[in] srcHost - Source host pointer
  !>   @param[in] count - Size of memory copy in bytes
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpyHtoA
#ifdef USE_CUDA_NAMES
    function hipMemcpyHtoA_(dstArray,dstOffset,srcHost,count) bind(c, name="cuMemcpyHtoA_v2")
#else
    function hipMemcpyHtoA_(dstArray,dstOffset,srcHost,count) bind(c, name="hipMemcpyHtoA")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyHtoA_
      type(c_ptr),value :: dstArray
      integer(c_size_t),value :: dstOffset
      type(c_ptr),value :: srcHost
      integer(c_size_t),value :: count
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[in] p - 3D memory copy parameters
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy3D
#ifdef USE_CUDA_NAMES
    function hipMemcpy3D_(p) bind(c, name="cudaMemcpy3D")
#else
    function hipMemcpy3D_(p) bind(c, name="hipMemcpy3D")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3D_
      type(hipMemcpy3DParms) :: p
    end function
  end interface

  !>   @brief Copies data between host and device asynchronously.
  !>
  !>   @param[in] p - 3D memory copy parameters
  !>   @param[in] stream - Stream to use
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>  `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
  interface hipMemcpy3DAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpy3DAsync_(p,stream) bind(c, name="cudaMemcpy3DAsync")
#else
    function hipMemcpy3DAsync_(p,stream) bind(c, name="hipMemcpy3DAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3DAsync_
      type(hipMemcpy3DParms) :: p
      type(c_ptr),value :: stream
    end function
  end interface

  !>   @brief Copies data between host and device.
  !>
  !>   @param[in] pCopy - 3D memory copy parameters
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>   `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
#ifndef USE_CUDA_NAMES
  interface hipDrvMemcpy3D
    function hipDrvMemcpy3D_(pCopy) bind(c, name="hipDrvMemcpy3D")
      import
      implicit none
      integer(c_int) :: hipDrvMemcpy3D_
      type(HIP_MEMCPY3D) :: pCopy
    end function
  end interface
#endif

  !>   @brief Copies data between host and device asynchronously.
  !>
  !>   @param[in] pCopy - 3D memory copy parameters
  !>   @param[in] stream - Stream to use
  !>   @returns     `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidPitchValue`,
  !>   `hipErrorInvalidDevicePointer`, `hipErrorInvalidMemcpyDirection`
  !>
  !>   @see hipMemcpy, hipMemcpy2DToArray, hipMemcpy2D, hipMemcpyFromArray, hipMemcpyToSymbol,
  !>  hipMemcpyAsync
#ifndef USE_CUDA_NAMES
  interface hipDrvMemcpy3DAsync
    function hipDrvMemcpy3DAsync_(pCopy,stream) bind(c, name="hipDrvMemcpy3DAsync")
      import
      implicit none
      integer(c_int) :: hipDrvMemcpy3DAsync_
      type(HIP_MEMCPY3D) :: pCopy
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>  @brief Get information on memory allocations.
  !>
  !>  @param [out] pbase - BAse pointer address
  !>  @param [out] psize - Size of allocation
  !>  @param [in]  dptr- Device Pointer
  !>
  !>  @returns `hipSuccess`, `hipErrorNotFound`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  interface hipMemGetAddressRange
#ifdef USE_CUDA_NAMES
    function hipMemGetAddressRange_(pbase,psize,dptr) bind(c, name="cuMemGetAddressRange_v2")
#else
    function hipMemGetAddressRange_(pbase,psize,dptr) bind(c, name="hipMemGetAddressRange")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetAddressRange_
      type(c_ptr) :: pbase
      type(c_ptr),value :: psize
      type(c_ptr),value :: dptr
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipMemGetAddressRange_typed
#endif
  end interface

  !>  @brief Perform Batch of 1D copies
  !>
  !>  @param [out] dsts  - Array of destination pointers
  !>  @param [in] srcs      - Array of source pointers.
  !>  @param [in] sizes     - Array of sizes for memcpy operations
  !>  @param [in] count     - Size of dsts, srcs and sizes arrays
  !>  @param [in] attrs     - Array of memcpy attributes (not supported)
  !>  @param [in] attrsIdxs - Array of indices to map attrs to copies (not supported)
  !>  @param [in] numAttrs  - Size of attrs and attrsIdxs arrays (not supported)
  !>  @param [in] failIdx   - Pointer to a location to return failure index inside the batch
  !>  @param [in] stream    - stream used to enqueue operations in.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipMemcpyBatchAsync
    function hipMemcpyBatchAsync_(dsts,srcs,sizes,count,attrs,attrsIdxs,numAttrs,failIdx,stream) &
        bind(c, name="hipMemcpyBatchAsync")
      import
      implicit none
      integer(c_int) :: hipMemcpyBatchAsync_
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      type(c_ptr),value :: sizes
      integer(c_size_t),value :: count
      type(hipMemcpyAttributes) :: attrs(*)
      type(c_ptr),value :: attrsIdxs
      integer(c_size_t),value :: numAttrs
      type(c_ptr),value :: failIdx
      type(c_ptr),value :: stream
    end function

    module procedure hipMemcpyBatchAsync_typed

#ifdef USE_ASSUMED_RANK
    module procedure hipMemcpyBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipMemcpyBatchAsync_rank_0,&
      hipMemcpyBatchAsync_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Perform Batch of 1D copies with extended operation support.[BETA]
  !>
  !>  Extended hipMemcpyBatchAsync. The operation and hints for each copy are selected
  !>  through attrs[i].flags (hipMemcpyFlags). Not supported during stream capture.
  !>
  !>  @param [in] dsts        - Array of destination pointers.
  !>  @param [in] srcs        - Array of source pointers.
  !>  @param [in] sizes       - Bytes copied from srcs[i] to dsts[i].
  !>  @param [in] sizesDst    - Swap entries: bytes copied from dsts[i] to srcs[i],
  !>                             0 < sizesDst[i] <= sizes[i]. Must be 0 for non-swap entries.
  !>                             NULL = symmetric.
  !>  @param [in] waits       - Reserved for future use. Must be NULL.
  !>  @param [in] signals     - Reserved for future use. Must be NULL.
  !>  @param [in] count       - Number of copy operations.
  !>  @param [in] attrs       - Array of hipExtMemcpyAttributes.
  !>  @param [in] attrsIdxs   - Array mapping attributes to copy index ranges.
  !>  @param [in] numAttrs    - Number of entries in attrs/attrsIdxs.
  !>  @param [in] stream      - Stream to execute on.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`,
  !>           `hipErrorInvalidResourceHandle`, `hipErrorStreamCaptureUnsupported`
  !>
  !>  @warning This API is marked as Beta. While this feature is complete, it can
  !>           change and might have outstanding issues.
#ifndef USE_CUDA_NAMES
  interface
    function hipExtMemcpyBatchAsync_(dsts,srcs,sizes,sizesDst,waits,signals,count,attrs,attrsIdxs, &
        numAttrs,stream) &
        bind(c, name="hipExtMemcpyBatchAsync")
      import
      implicit none
      integer(c_int) :: hipExtMemcpyBatchAsync_
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      type(c_ptr),value :: sizes
      type(c_ptr),value :: sizesDst
      type(c_ptr),value :: waits
      type(c_ptr),value :: signals
      integer(c_size_t),value :: count
      type(hipExtMemcpyAttributes) :: attrs(*)
      type(c_ptr),value :: attrsIdxs
      integer(c_size_t),value :: numAttrs
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipExtMemcpyBatchAsync

    module procedure hipExtMemcpyBatchAsync_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipExtMemcpyBatchAsync_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipExtMemcpyBatchAsync_rank_0,&
      hipExtMemcpyBatchAsync_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Perform Batch of 3D copies
  !>
  !>  @param [in] numOps  - Total number of memcpy operations.
  !>  @param [in] opList  - Array of size numOps containing the actual memcpy operations.
  !>  @param [in] failIdx - Pointer to a location to return the index of the copy where a failure
  !>                      - was encountered.
  !>  @param [in] flags   - Flags for future use, must be zero now.
  !>  @param [in] stream  - The stream to enqueue the operations in.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipMemcpy3DBatchAsync
    function hipMemcpy3DBatchAsync_(numOps,opList,failIdx,flags,stream) &
        bind(c, name="hipMemcpy3DBatchAsync")
      import
      implicit none
      integer(c_int) :: hipMemcpy3DBatchAsync_
      integer(c_size_t),value :: numOps
      type(hipMemcpy3DBatchOp) :: opList(*)
      type(c_ptr),value :: failIdx
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function

    module procedure hipMemcpy3DBatchAsync_typed
  end interface
#endif

  !>  @brief Performs asynchronous memory copy operation with the specified attributes.
  !>
  !>  Performs asynchronous memory copy operation where @p dst and @p src are the destination
  !>  and source pointers respectively. @p size specifies the number of bytes to copy. @p attr
  !>  specifies the attributes for the copy and @p stream specifies the stream to enqueue the
  !>  operation in.
  !>
  !>  The @p srcLocHint and @p dstLocHint members of @p attr are ignored when the pointers are not
  !>  managed memory or memory allocated outside HIP.
  !>
  !>  @param [out] dst   - Destination memory address. Must not be NULL.
  !>  @param [in] src    - Source memory address. Must not be NULL.
  !>  @param [in] size   - Number of bytes to copy. Must be nonzero.
  !>  @param [in] attr   - Pointer to hipMemcpyAttributes structure. Must not be NULL.
  !>  @param [in] stream - Stream for the asynchronous operation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`,
  !>  `hipErrorNotSupported`
  !>
  !>  @see hipMemcpy, hipMemcpyAsync, hipMemcpyBatchAsync, hipMemcpy3DWithAttributesAsync
  interface hipMemcpyWithAttributesAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyWithAttributesAsync_(dst,src,mySize,attr,stream) &
        bind(c, name="cudaMemcpyWithAttributesAsync")
#else
    function hipMemcpyWithAttributesAsync_(dst,src,mySize,attr,stream) &
        bind(c, name="hipMemcpyWithAttributesAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyWithAttributesAsync_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: mySize
      type(hipMemcpyAttributes) :: attr
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Performs 3D memory copy with attributes asynchronously.
  !>
  !>  Performs the copy operation specified in @p op. @p flags specifies the flags for the copy
  !>  and @p stream specifies the stream to enqueue the operation in.
  !>
  !>  @param [in] op     - Pointer to hipMemcpy3DBatchOp structure containing copy parameters.
  !>                       Must not be NULL. The width, height and depth components of
  !>                       @p op->extent must not be 0.
  !>  @param [in] flags  - Operation flags. Reserved for future use, must be zero now.
  !>  @param [in] stream - Stream for asynchronous execution
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`,
  !>  `hipErrorNotSupported`
  !>
  !>  @see hipMemcpy3DBatchAsync, hipMemcpyWithAttributesAsync
  interface hipMemcpy3DWithAttributesAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpy3DWithAttributesAsync_(op,flags,stream) &
        bind(c, name="cudaMemcpy3DWithAttributesAsync")
#else
    function hipMemcpy3DWithAttributesAsync_(op,flags,stream) &
        bind(c, name="hipMemcpy3DWithAttributesAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3DWithAttributesAsync_
      type(hipMemcpy3DBatchOp) :: op
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Performs 3D memory copies between devices
  !>  This API is asynchronous with respect to host
  !>
  !>  @param [in] p  - Parameters for memory copy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, hipErrorInvalidDevice
  interface hipMemcpy3DPeer
#ifdef USE_CUDA_NAMES
    function hipMemcpy3DPeer_(p) bind(c, name="cudaMemcpy3DPeer")
#else
    function hipMemcpy3DPeer_(p) bind(c, name="hipMemcpy3DPeer")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3DPeer_
      type(hipMemcpy3DPeerParms) :: p
    end function
  end interface

  !>  @brief Performs 3D memory copies between devices asynchronously
  !>
  !>  @param [in] p  - Parameters for memory copy
  !>  @param [in] stream - Stream to enqueue operation in.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, hipErrorInvalidDevice
  interface hipMemcpy3DPeerAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpy3DPeerAsync_(p,stream) bind(c, name="cudaMemcpy3DPeerAsync")
#else
    function hipMemcpy3DPeerAsync_(p,stream) bind(c, name="hipMemcpy3DPeerAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3DPeerAsync_
      type(hipMemcpy3DPeerParms) :: p
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Returns the memory requirements of a HIP mipmapped array.
  !>
  !>  @param[out] memoryRequirements - Pointer to hipArrayMemoryRequirements
  !>  @param[in] mipmap - HIP mipmapped array to get the memory requirements of
  !>  @param[in] device - Device to get the memory requirements for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  Returns the memory requirements of a HIP mipmapped array in memoryRequirements.
  !>
  !>  The returned value in hipArrayMemoryRequirements::size represents the total size of the HIP
  !>  mipmapped array. The returned value in hipArrayMemoryRequirements::alignment represents the
  !>  alignment necessary for mapping the HIP mipmapped array.
#ifndef USE_CUDA_NAMES
  interface hipMipmappedArrayGetMemoryRequirements
    function hipMipmappedArrayGetMemoryRequirements_(memoryRequirements,mipmap,device) &
        bind(c, name="hipMipmappedArrayGetMemoryRequirements")
      import
      implicit none
      integer(c_int) :: hipMipmappedArrayGetMemoryRequirements_
      type(hipArrayMemoryRequirements) :: memoryRequirements
      type(c_ptr),value :: mipmap
      integer(c_int),value :: device
    end function
  end interface
#endif

  !>  @brief Returns the layout properties of a sparse HIP array.
  !>
  !>  @param [out] sparseProperties - Pointer to hipArraySparseProperties
  !>  @param [in] array - HIP array to get the sparse properties of
  !>
  !>  @returns `hipErrorInvalidValue`, `hipErrorInvalidHandle`, `hipErrorNotSupported`
  !>
  !>  @note Sparse HIP arrays are not currently supported on AMD devices;
  !>  This function always reports `hipErrorNotSupported` for well-formed arguments.
  interface hipArrayGetSparseProperties
#ifdef USE_CUDA_NAMES
    function hipArrayGetSparseProperties_(sparseProperties,array) &
        bind(c, name="cudaArrayGetSparseProperties")
#else
    function hipArrayGetSparseProperties_(sparseProperties,array) &
        bind(c, name="hipArrayGetSparseProperties")
#endif
      import
      implicit none
      integer(c_int) :: hipArrayGetSparseProperties_
      type(hipArraySparseProperties) :: sparseProperties
      type(c_ptr),value :: array
    end function
  end interface

  !>  @brief Returns the memory requirements of a HIP array.
  !>
  !>  @param[out] memoryRequirements - Pointer to hipArrayMemoryRequirements
  !>  @param[in] array - HIP array to get the memory requirements of
  !>  @param[in] device - Device to get the memory requirements for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`,
  !>  `hipErrorInvalidDevice`,
  !>  `hipErrorNotSupported`
  !>
  !>  Returns the memory requirements of a HIP array in memoryRequirements.
  !>
  !>  The returned value in hipArrayMemoryRequirements::size represents the total size of the HIP
  !>  array. The returned value in hipArrayMemoryRequirements::alignment represents the alignment
  !>  necessary for mapping the HIP array.
  !>
  !>  A mipmap level array obtained with hipMipmappedArrayGetLevel or hipGetMipmappedArrayLevel owns
  !>  no memory of its own, so `hipErrorInvalidValue` is returned for it. Use
  !>  hipMipmappedArrayGetMemoryRequirements on the mipmapped array it belongs to instead.
  !>
  !>  @note Unlike CUDA, HIP has no deferred-mapping array flag, so this query is accepted for any
  !>  other HIP array. The values describe the memory backing the array on the device it was created
  !>  on.
#ifndef USE_CUDA_NAMES
  interface hipArrayGetMemoryRequirements
    function hipArrayGetMemoryRequirements_(memoryRequirements,array,device) &
        bind(c, name="hipArrayGetMemoryRequirements")
      import
      implicit none
      integer(c_int) :: hipArrayGetMemoryRequirements_
      type(hipArrayMemoryRequirements) :: memoryRequirements
      type(c_ptr),value :: array
      integer(c_int),value :: device
    end function
  end interface
#endif

  !> @ingroup PeerToPeer
  !>
  !>
  !>
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>  @brief Determines if a device can access a peer device's memory.
  !>
  !>  @param [out] canAccessPeer - Returns the peer access capability (0 or 1)
  !>  @param [in] deviceId - The device accessing the peer device memory.
  !>  @param [in] peerDeviceId - Peer device where memory is physically located
  !>
  !>  The value of @p canAccessPeer,
  !>
  !>  Returns "1" if the specified @p deviceId is capable of directly accessing memory physically
  !>  located on @p peerDeviceId,
  !>
  !>  Returns "0" if the specified @p deviceId is not capable of directly accessing memory
  !>  physically
  !>  located on @p peerDeviceId.
  !>
  !>  Returns "0" if @p deviceId == @p peerDeviceId, both are valid devices,
  !>  however, a device is not a peer of itself.
  !>
  !>  Returns `hipErrorInvalidDevice` if deviceId or peerDeviceId are not valid devices
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceCanAccessPeer
#ifdef USE_CUDA_NAMES
    function hipDeviceCanAccessPeer_(canAccessPeer,deviceId,peerDeviceId) &
        bind(c, name="cudaDeviceCanAccessPeer")
#else
    function hipDeviceCanAccessPeer_(canAccessPeer,deviceId,peerDeviceId) &
        bind(c, name="hipDeviceCanAccessPeer")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceCanAccessPeer_
      type(c_ptr),value :: canAccessPeer
      integer(c_int),value :: deviceId
      integer(c_int),value :: peerDeviceId
    end function

    module procedure hipDeviceCanAccessPeer_typed
  end interface

  !>  @brief Enables direct access to memory allocations on a peer device.
  !>
  !>  When this API is successful, all memory allocations on peer device will be mapped into the
  !>  address space of the current device. In addition, any future memory allocation on the
  !>  peer device will remain accessible from the current device, until the access is disabled using
  !>  hipDeviceDisablePeerAccess or device is reset using hipDeviceReset.
  !>
  !>  @param [in] peerDeviceId - Peer device to enable direct access to from the current device
  !>  @param [in] flags - Reserved for future use, must be zero
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`,
  !>  @returns `hipErrorPeerAccessAlreadyEnabled` if peer access is already enabled for this device.
  interface hipDeviceEnablePeerAccess
#ifdef USE_CUDA_NAMES
    function hipDeviceEnablePeerAccess_(peerDeviceId,flags) &
        bind(c, name="cudaDeviceEnablePeerAccess")
#else
    function hipDeviceEnablePeerAccess_(peerDeviceId,flags) &
        bind(c, name="hipDeviceEnablePeerAccess")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceEnablePeerAccess_
      integer(c_int),value :: peerDeviceId
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Disables direct access to memory allocations on a peer device.
  !>
  !>  If direct access to memory allocations on peer device has not been enabled yet from the
  !>  current
  !>  device, it returns `hipErrorPeerAccessNotEnabled`.
  !>
  !>  @param [in] peerDeviceId  Peer device to disable direct access to
  !>
  !>  @returns `hipSuccess`, `hipErrorPeerAccessNotEnabled`
  interface hipDeviceDisablePeerAccess
#ifdef USE_CUDA_NAMES
    function hipDeviceDisablePeerAccess_(peerDeviceId) bind(c, name="cudaDeviceDisablePeerAccess")
#else
    function hipDeviceDisablePeerAccess_(peerDeviceId) bind(c, name="hipDeviceDisablePeerAccess")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceDisablePeerAccess_
      integer(c_int),value :: peerDeviceId
    end function
  end interface

  !>  @brief Copies memory between two devices.
  !>
  !>  @param [out] dst - Destination device pointer
  !>  @param [in] dstDeviceId - Destination device
  !>  @param [in] src - Source device pointer
  !>  @param [in] srcDeviceId - Source device
  !>  @param [in] sizeBytes - Size of memory copy in bytes
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`
  interface hipMemcpyPeer
#ifdef USE_CUDA_NAMES
    function hipMemcpyPeer_(dst,dstDeviceId,src,srcDeviceId,sizeBytes) &
        bind(c, name="cudaMemcpyPeer")
#else
    function hipMemcpyPeer_(dst,dstDeviceId,src,srcDeviceId,sizeBytes) bind(c, name="hipMemcpyPeer")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyPeer_
      type(c_ptr),value :: dst
      integer(c_int),value :: dstDeviceId
      type(c_ptr),value :: src
      integer(c_int),value :: srcDeviceId
      integer(c_size_t),value :: sizeBytes
    end function
  end interface

  !>  @brief Copies memory between two devices asynchronously.
  !>
  !>  @param [out] dst - Destination device pointer
  !>  @param [in] dstDeviceId - Destination device
  !>  @param [in] src - Source device pointer
  !>  @param [in] srcDevice - Source device
  !>  @param [in] sizeBytes - Size of memory copy in bytes
  !>  @param [in] stream - Stream identifier
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`
  interface hipMemcpyPeerAsync
#ifdef USE_CUDA_NAMES
    function hipMemcpyPeerAsync_(dst,dstDeviceId,src,srcDevice,sizeBytes,stream) &
        bind(c, name="cudaMemcpyPeerAsync")
#else
    function hipMemcpyPeerAsync_(dst,dstDeviceId,src,srcDevice,sizeBytes,stream) &
        bind(c, name="hipMemcpyPeerAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyPeerAsync_
      type(c_ptr),value :: dst
      integer(c_int),value :: dstDeviceId
      type(c_ptr),value :: src
      integer(c_int),value :: srcDevice
      integer(c_size_t),value :: sizeBytes
      type(c_ptr),value :: stream
    end function
  end interface

  !> @ingroup ExecutionContext
  !>
  !>
  !>
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>  @brief Gets device resource of a given type for a device.
  !>
  !>  @param [out] resource - Output device resource pointer
  !>  @param [in]  device - Device to get resource for
  !>  @param [in]  type - Type of resource to retrieve
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceType`,
  !>  `hipErrorInvalidDevice`
  interface hipDeviceGetDevResource
#ifdef USE_CUDA_NAMES
    function hipDeviceGetDevResource_(device,resource,myType) &
        bind(c, name="cudaDeviceGetDevResource")
#else
    function hipDeviceGetDevResource_(device,resource,myType) &
        bind(c, name="hipDeviceGetDevResource")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetDevResource_
      integer(c_int),value :: device
      type(hipDevResource) :: resource
      integer(c_int),value :: myType
    end function
  end interface

  !>  @brief Splits SM resources into groups containing the specified number of SMs.
  !>
  !>  @param [out] result - Output device resource pointer
  !>  @param [in]  nbGroups - The poiter specifying the number of groups
  !>  @param [in]  input - Valid input SM resource to be split
  !>  @param [in]  remainder - If the input resource cannot be evenly split among nbGroups,
  !>  the remaining resourced are returned through this parameter.
  !>  @param [in]  flags - Flags specifying partition usage and constraints to apply when splitting
  !>  the inout resource.
  !>  @param [in]  minCount - Specifies the minimum number of SMs required
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceType`,
  !>  `hipErrorInvalidDevice`, `hipErrorNotSupported`
  interface
#ifdef USE_CUDA_NAMES
    function hipDevSmResourceSplitByCount_(myResult,nbGroups,input,remainder,flags,minCount) &
        bind(c, name="cudaDevSmResourceSplitByCount")
#else
    function hipDevSmResourceSplitByCount_(myResult,nbGroups,input,remainder,flags,minCount) &
        bind(c, name="hipDevSmResourceSplitByCount")
#endif
      import
      implicit none
      integer(c_int) :: hipDevSmResourceSplitByCount_
      type(c_ptr),value :: myResult
      type(c_ptr),value :: nbGroups
      type(hipDevResource) :: input
      type(c_ptr),value :: remainder
      integer(c_int),value :: flags
      integer(c_int),value :: minCount
    end function
  end interface

  interface hipDevSmResourceSplitByCount

    module procedure &
      hipDevSmResourceSplitByCount_opt,&
      hipDevSmResourceSplitByCount_typed
  end interface

  !>  @brief Splits SM resources into structured groups.
  !>
  !>  @param [out] result - Output device resource pointer
  !>  @param [in]  nbGroups - The poiter specifying the number of groups
  !>  @param [in]  input - Valid input SM resource to be split
  !>  @param [in]  remainder - If the input resource cannot be evenly split among nbGroups,
  !>  the remaining resourced are returned through this parameter.
  !>  @param [in]  flags - Flags specifying partition usage and constraints to apply when splitting
  !>  the inout resource.
  !>  @param [in]  groupParams - Describes how the SM resources should be partitioned and assigned
  !>  to the corresponding result entries.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceType`,
  !>  `hipErrorInvalidResourceConfiguration`, `hipErrorInvalidDevice`
  interface
#ifdef USE_CUDA_NAMES
    function hipDevSmResourceSplit_(myResult,nbGroups,input,remainder,flags,groupParams) &
        bind(c, name="cudaDevSmResourceSplit")
#else
    function hipDevSmResourceSplit_(myResult,nbGroups,input,remainder,flags,groupParams) &
        bind(c, name="hipDevSmResourceSplit")
#endif
      import
      implicit none
      integer(c_int) :: hipDevSmResourceSplit_
      type(hipDevResource) :: myResult(*)
      integer(c_int),value :: nbGroups
      type(hipDevResource) :: input
      type(c_ptr),value :: remainder
      integer(c_int),value :: flags
      type(hipDevSmResourceGroupParams) :: groupParams(*)
    end function
  end interface

  interface hipDevSmResourceSplit

    module procedure hipDevSmResourceSplit_opt
  end interface

  !>  @brief Generates a resource descriptor from one or more device resources.
  !>
  !>  @param [out] phDesc - Output parameter that receives the generated resource descriptor
  !>  @param [in]  resources - Pointer of device resources to be included in the descriptor
  !>  @param [in]  nbResources - Number of resources specified
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceType`,
  !>  `hipErrorInvalidDevice`
  interface hipDevResourceGenerateDesc
#ifdef USE_CUDA_NAMES
    function hipDevResourceGenerateDesc_(phDesc,resources,nbResources) &
        bind(c, name="cudaDevResourceGenerateDesc")
#else
    function hipDevResourceGenerateDesc_(phDesc,resources,nbResources) &
        bind(c, name="hipDevResourceGenerateDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipDevResourceGenerateDesc_
      type(c_ptr) :: phDesc
      type(hipDevResource) :: resources(*)
      integer(c_int),value :: nbResources
    end function
  end interface

  !>  @brief Creates a green context from a resource descriptor.
  !>
  !>  @param [out] ctx - Output parameter that receives the handle to the created green context
  !>  @param [in] desc - Resource descriptor generated via hipDevResourceGenerateDesc that specifies
  !>  the set of resources to be used
  !>  @param [in]  device - Device on which the green context is created
  !>  @param [in]  flags - Flags controlling green context creation
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`
  interface hipGreenCtxCreate
#ifdef USE_CUDA_NAMES
    function hipGreenCtxCreate_(ctx,desc,device,flags) bind(c, name="cudaGreenCtxCreate")
#else
    function hipGreenCtxCreate_(ctx,desc,device,flags) bind(c, name="hipGreenCtxCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipGreenCtxCreate_
      type(c_ptr) :: ctx
      type(c_ptr),value :: desc
      integer(c_int),value :: device
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Destroys an execution context.
  !>
  !>  @param [in]  ctx - Execution context to destroy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipExecutionCtxDestroy
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxDestroy_(ctx) bind(c, name="cudaExecutionCtxDestroy")
#else
    function hipExecutionCtxDestroy_(ctx) bind(c, name="hipExecutionCtxDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxDestroy_
      type(c_ptr),value :: ctx
    end function
  end interface

  !>  @brief Returns the default execution context for a device.
  !>
  !>  @param [out]  ctx - Output pointer for execution context
  !>  @param [in]  device - The device on which to receive the execution context
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDevice`, `hipErrorOutOfMemory`
  interface hipDeviceGetExecutionCtx
#ifdef USE_CUDA_NAMES
    function hipDeviceGetExecutionCtx_(ctx,device) bind(c, name="cudaDeviceGetExecutionCtx")
#else
    function hipDeviceGetExecutionCtx_(ctx,device) bind(c, name="hipDeviceGetExecutionCtx")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetExecutionCtx_
      type(c_ptr) :: ctx
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Creates a stream on an execution context with specified flags and priority
  !>
  !>  @param [out]  stream - Output pointer of the created stream
  !>  @param [in]   greenctx - Execution context used to create and initialize the stream
  !>  @param [in]   flags - Flags for stream creation
  !>  @param [in]   priority - Stream priority
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorOutOfMemory`
  interface hipExecutionCtxStreamCreate
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxStreamCreate_(stream,greenctx,flags,priority) &
        bind(c, name="cudaExecutionCtxStreamCreate")
#else
    function hipExecutionCtxStreamCreate_(stream,greenctx,flags,priority) &
        bind(c, name="hipExecutionCtxStreamCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxStreamCreate_
      type(c_ptr) :: stream
      type(c_ptr),value :: greenctx
      integer(c_int),value :: flags
      integer(c_int),value :: priority
    end function
  end interface

  !>  @brief Returns the device resource of a given type for an execution context
  !>
  !>  @param [out] resource - Output pointer that receives the structured device resource
  !>  @param [in]  ctx - Execution context to get resource for
  !>  @param [in]  type - Type of device resource
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipExecutionCtxGetDevResource
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxGetDevResource_(ctx,resource,myType) &
        bind(c, name="cudaExecutionCtxGetDevResource")
#else
    function hipExecutionCtxGetDevResource_(ctx,resource,myType) &
        bind(c, name="hipExecutionCtxGetDevResource")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxGetDevResource_
      type(c_ptr),value :: ctx
      type(hipDevResource) :: resource
      integer(c_int),value :: myType
    end function
  end interface

  !>  @brief Returns the device associated with an execution context
  !>
  !>  @param [out] device - Returns device handle for the specified execution context
  !>  @param [in]  ctx - Execution context to obtain the device
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipExecutionCtxGetDevice
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxGetDevice_(device,ctx) bind(c, name="cudaExecutionCtxGetDevice")
#else
    function hipExecutionCtxGetDevice_(device,ctx) bind(c, name="hipExecutionCtxGetDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxGetDevice_
      type(c_ptr),value :: device
      type(c_ptr),value :: ctx
    end function

    module procedure hipExecutionCtxGetDevice_typed
  end interface

  !>  @brief Returns a unique identifier for an execution context
  !>
  !>  @param [out] ctxId - Pointer to the context ID
  !>  @param [in]  ctx - Execution context to obtain the ID
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipExecutionCtxGetId
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxGetId_(ctx,ctxId) bind(c, name="cudaExecutionCtxGetId")
#else
    function hipExecutionCtxGetId_(ctx,ctxId) bind(c, name="hipExecutionCtxGetId")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxGetId_
      type(c_ptr),value :: ctx
      type(c_ptr),value :: ctxId
    end function

    module procedure hipExecutionCtxGetId_typed
  end interface

  !>  @brief Returns the device resource of a given type for a stream
  !>
  !>  @param [out] resource - Pointer to the structured device resource
  !>  @param [in]  hStream - Stream to get resource for
  !>  @param [in]  type - Type of resource
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceType`,
  !>  `hipErrorInvalidHandle`
  interface hipStreamGetDevResource
#ifdef USE_CUDA_NAMES
    function hipStreamGetDevResource_(hStream,resource,myType) &
        bind(c, name="cudaStreamGetDevResource")
#else
    function hipStreamGetDevResource_(hStream,resource,myType) &
        bind(c, name="hipStreamGetDevResource")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetDevResource_
      type(c_ptr),value :: hStream
      type(hipDevResource) :: resource
      integer(c_int),value :: myType
    end function
  end interface

  !>  @brief Records an event on an execution context
  !>
  !>  @param [out] event - Event to record
  !>  @param [in]  ctx - Execution context to record event for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`
  interface hipExecutionCtxRecordEvent
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxRecordEvent_(ctx,event) bind(c, name="cudaExecutionCtxRecordEvent")
#else
    function hipExecutionCtxRecordEvent_(ctx,event) bind(c, name="hipExecutionCtxRecordEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxRecordEvent_
      type(c_ptr),value :: ctx
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Blocks until all work on an execution context has completed
  !>
  !>  @param [in]  ctx - Execution context to synchronize
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`
  interface hipExecutionCtxSynchronize
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxSynchronize_(ctx) bind(c, name="cudaExecutionCtxSynchronize")
#else
    function hipExecutionCtxSynchronize_(ctx) bind(c, name="hipExecutionCtxSynchronize")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxSynchronize_
      type(c_ptr),value :: ctx
    end function
  end interface

  !>  @brief Makes an execution context wait on an event
  !>
  !>  @param [in]  event - Event to wait on
  !>  @param [in]  ctx - Execution context to wait for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`
  interface hipExecutionCtxWaitEvent
#ifdef USE_CUDA_NAMES
    function hipExecutionCtxWaitEvent_(ctx,event) bind(c, name="cudaExecutionCtxWaitEvent")
#else
    function hipExecutionCtxWaitEvent_(ctx,event) bind(c, name="hipExecutionCtxWaitEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipExecutionCtxWaitEvent_
      type(c_ptr),value :: ctx
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Create a context and set it as current/default context
  !>
  !>  @param [out] ctx  Context to create
  !>  @param [in] flags  Context creation flags
  !>  @param [in] device  device handle
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent, hipCtxPushCurrent,
  !>  hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxCreate
    function hipCtxCreate_(ctx,flags,device) bind(c, name="hipCtxCreate")
      import
      implicit none
      integer(c_int) :: hipCtxCreate_
      type(c_ptr) :: ctx
      integer(c_int),value :: flags
      integer(c_int),value :: device
    end function
  end interface
#endif

  !>  @brief Destroy a HIP context [Deprecated]
  !>
  !>  @param [in] ctx Context to destroy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`
  !>
  !>  @see hipCtxCreate, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,hipCtxSetCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize , hipCtxGetDevice
  !>  @warning Returns `hipErrorInvalidContext` when the context was not created by a prior
  !>  hipCtxCreate.
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxDestroy
    function hipCtxDestroy_(ctx) bind(c, name="hipCtxDestroy")
      import
      implicit none
      integer(c_int) :: hipCtxDestroy_
      type(c_ptr),value :: ctx
    end function
  end interface
#endif

  !>  @brief Pop the current/default context and return the popped context [Deprecated]
  !>
  !>  @param [out] ctx  The current context to pop
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidContext`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxSetCurrent, hipCtxGetCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxPopCurrent
    function hipCtxPopCurrent_(ctx) bind(c, name="hipCtxPopCurrent")
      import
      implicit none
      integer(c_int) :: hipCtxPopCurrent_
      type(c_ptr) :: ctx
    end function
  end interface
#endif

  !>  @brief Push the context to be set as current/ default context [Deprecated]
  !>
  !>  @param [in] ctx  The current context to push
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidContext`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize , hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxPushCurrent
    function hipCtxPushCurrent_(ctx) bind(c, name="hipCtxPushCurrent")
      import
      implicit none
      integer(c_int) :: hipCtxPushCurrent_
      type(c_ptr),value :: ctx
    end function
  end interface
#endif

  !>  @brief Set the passed context as current/default [Deprecated]
  !>
  !>  @param [in] ctx The context to set as current
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidContext`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize , hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxSetCurrent
    function hipCtxSetCurrent_(ctx) bind(c, name="hipCtxSetCurrent")
      import
      implicit none
      integer(c_int) :: hipCtxSetCurrent_
      type(c_ptr),value :: ctx
    end function
  end interface
#endif

  !>  @brief Get the handle of the current/ default context [Deprecated]
  !>
  !>  @param [out] ctx  The context to get as current
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidContext`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetDevice, hipCtxGetFlags, hipCtxPopCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxGetCurrent
    function hipCtxGetCurrent_(ctx) bind(c, name="hipCtxGetCurrent")
      import
      implicit none
      integer(c_int) :: hipCtxGetCurrent_
      type(c_ptr) :: ctx
    end function
  end interface
#endif

  !>  @brief Get the handle of the device associated with current/default context [Deprecated]
  !>
  !>  @param [out] device The device from the current context
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidContext`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxGetDevice
    function hipCtxGetDevice_(device) bind(c, name="hipCtxGetDevice")
      import
      implicit none
      integer(c_int) :: hipCtxGetDevice_
      type(c_ptr),value :: device
    end function

    module procedure hipCtxGetDevice_typed
  end interface
#endif

  !>  @brief Returns the approximate HIP api version.
  !>
  !>  @param [in]  ctx Context to check [Deprecated]
  !>  @param [out] apiVersion API version to get
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @warning The HIP feature set does not correspond to an exact CUDA SDK api revision.
  !>  This function always set *apiVersion to 4 as an approximation though HIP supports
  !>  some features which were introduced in later CUDA SDK revisions.
  !>  HIP apps code should not rely on the api revision number here and should
  !>  use arch feature flags to test device capabilities or conditional compilation.
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetDevice, hipCtxGetFlags, hipCtxPopCurrent,
  !>  hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxGetApiVersion
    function hipCtxGetApiVersion_(ctx,apiVersion) bind(c, name="hipCtxGetApiVersion")
      import
      implicit none
      integer(c_int) :: hipCtxGetApiVersion_
      type(c_ptr),value :: ctx
      type(c_ptr),value :: apiVersion
    end function

    module procedure hipCtxGetApiVersion_typed
  end interface
#endif

  !>  @brief Get Cache configuration for a specific function [Deprecated]
  !>
  !>  @param [out] cacheConfig  Cache configuration
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @warning AMD devices and some Nvidia GPUS do not support reconfigurable cache.  This hint is
  !>  ignored on those architectures.
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxGetCacheConfig
    function hipCtxGetCacheConfig_(cacheConfig) bind(c, name="hipCtxGetCacheConfig")
      import
      implicit none
      integer(c_int) :: hipCtxGetCacheConfig_
      type(c_ptr),value :: cacheConfig
    end function

    module procedure hipCtxGetCacheConfig_typed
  end interface
#endif

  !>  @brief Set L1/Shared cache partition [Deprecated]
  !>
  !>  @param [in] cacheConfig  Cache configuration to set
  !>
  !>  @return `hipSuccess`
  !>
  !>  @warning AMD devices and some Nvidia GPUS do not support reconfigurable cache.  This hint is
  !>  ignored on those architectures.
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxSetCacheConfig
    function hipCtxSetCacheConfig_(cacheConfig) bind(c, name="hipCtxSetCacheConfig")
      import
      implicit none
      integer(c_int) :: hipCtxSetCacheConfig_
      integer(c_int),value :: cacheConfig
    end function
  end interface
#endif

  !>  @brief Set Shared memory bank configuration  [Deprecated]
  !>
  !>  @param [in] config  Shared memory configuration to set
  !>
  !>  @return `hipSuccess`
  !>
  !>  @warning AMD devices and some Nvidia GPUS do not support shared cache banking, and the hint is
  !>  ignored on those architectures.
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxSetSharedMemConfig
    function hipCtxSetSharedMemConfig_(config) bind(c, name="hipCtxSetSharedMemConfig")
      import
      implicit none
      integer(c_int) :: hipCtxSetSharedMemConfig_
      integer(c_int),value :: config
    end function
  end interface
#endif

  !>  @brief Get Shared memory bank configuration [Deprecated]
  !>
  !>  @param [out] pConfig  Pointer of shared memory configuration
  !>
  !>  @return `hipSuccess`
  !>
  !>  @warning AMD devices and some Nvidia GPUS do not support shared cache banking, and the hint is
  !>  ignored on those architectures.
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxGetSharedMemConfig
    function hipCtxGetSharedMemConfig_(pConfig) bind(c, name="hipCtxGetSharedMemConfig")
      import
      implicit none
      integer(c_int) :: hipCtxGetSharedMemConfig_
      type(c_ptr),value :: pConfig
    end function

    module procedure hipCtxGetSharedMemConfig_typed
  end interface
#endif

  !>  @brief Blocks until the default context has completed all preceding requested tasks
  !>  [Deprecated]
  !>
  !>  @return `hipSuccess`
  !>
  !>  @warning This function waits for all streams on the default context to complete execution, and
  !>  then returns.
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxSynchronize
    function hipCtxSynchronize_() bind(c, name="hipCtxSynchronize")
      import
      implicit none
      integer(c_int) :: hipCtxSynchronize_
    end function
  end interface
#endif

  !>  @brief Return flags used for creating default context [Deprecated]
  !>
  !>  @param [out] flags  Pointer of flags
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxPopCurrent, hipCtxGetCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxGetFlags
    function hipCtxGetFlags_(flags) bind(c, name="hipCtxGetFlags")
      import
      implicit none
      integer(c_int) :: hipCtxGetFlags_
      type(c_ptr),value :: flags
    end function

    module procedure hipCtxGetFlags_typed
  end interface
#endif

  !>  @brief Enables direct access to memory allocations in a peer context [Deprecated]
  !>
  !>  Memory which already allocated on peer device will be mapped into the address space of the
  !>  current device. In addition, all future memory allocations on peerDeviceId will be mapped into
  !>  the address space of the current device when the memory is allocated. The peer memory remains
  !>  accessible from the current device until a call to hipDeviceDisablePeerAccess or
  !>  hipDeviceReset.
  !>
  !>
  !>  @param [in] peerCtx  Peer context
  !>  @param [in] flags  flags, need to set as 0
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidValue`,
  !>  `hipErrorPeerAccessAlreadyEnabled`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>  @warning PeerToPeer support is experimental.
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxEnablePeerAccess
    function hipCtxEnablePeerAccess_(peerCtx,flags) bind(c, name="hipCtxEnablePeerAccess")
      import
      implicit none
      integer(c_int) :: hipCtxEnablePeerAccess_
      type(c_ptr),value :: peerCtx
      integer(c_int),value :: flags
    end function
  end interface
#endif

  !>  @brief Disable direct access from current context's virtual address space to memory
  !>  allocations
  !>  physically located on a peer context.Disables direct access to memory allocations in a peer
  !>  context and unregisters any registered allocations [Deprecated]
  !>
  !>  Returns `hipErrorPeerAccessNotEnabled` if direct access to memory on peerDevice has not yet
  !>  been
  !>  enabled from the current device.
  !>
  !>  @param [in] peerCtx  Peer context to be disabled
  !>
  !>  @returns `hipSuccess`, `hipErrorPeerAccessNotEnabled`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>  @warning PeerToPeer support is experimental.
  !>
  !>  @warning This API is deprecated on the AMD platform, only for equivalent cuCtx driver API on
  !>  the
  !>  NVIDIA platform.
#ifndef USE_CUDA_NAMES
  interface hipCtxDisablePeerAccess
    function hipCtxDisablePeerAccess_(peerCtx) bind(c, name="hipCtxDisablePeerAccess")
      import
      implicit none
      integer(c_int) :: hipCtxDisablePeerAccess_
      type(c_ptr),value :: peerCtx
    end function
  end interface
#endif

  !>  @brief Get the state of the primary context [Deprecated]
  !>
  !>  @param [in] dev  Device to get primary context flags for
  !>  @param [out] flags  Pointer to store flags
  !>  @param [out] active  Pointer to store context state; 0 = inactive, 1 = active
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning  This API is deprecated on the AMD platform, only for equivalent driver API on the
  !>  NVIDIA platform.
  interface hipDevicePrimaryCtxGetState
#ifdef USE_CUDA_NAMES
    function hipDevicePrimaryCtxGetState_(dev,flags,active) &
        bind(c, name="cuDevicePrimaryCtxGetState")
#else
    function hipDevicePrimaryCtxGetState_(dev,flags,active) &
        bind(c, name="hipDevicePrimaryCtxGetState")
#endif
      import
      implicit none
      integer(c_int) :: hipDevicePrimaryCtxGetState_
      integer(c_int),value :: dev
      type(c_ptr),value :: flags
      type(c_ptr),value :: active
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipDevicePrimaryCtxGetState_typed
#endif
  end interface

  !>  @brief Release the primary context on the GPU.
  !>
  !>  @param [in] dev  Device which primary context is released [Deprecated]
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>  @warning This function return `hipSuccess` though doesn't release the primaryCtx by design on
  !>  HIP/HIP-CLANG path.
  !>
  !>  @warning  This API is deprecated on the AMD platform, only for equivalent driver API on the
  !>  NVIDIA platform.
  interface hipDevicePrimaryCtxRelease
#ifdef USE_CUDA_NAMES
    function hipDevicePrimaryCtxRelease_(dev) bind(c, name="cuDevicePrimaryCtxRelease_v2")
#else
    function hipDevicePrimaryCtxRelease_(dev) bind(c, name="hipDevicePrimaryCtxRelease")
#endif
      import
      implicit none
      integer(c_int) :: hipDevicePrimaryCtxRelease_
      integer(c_int),value :: dev
    end function
  end interface

  !>  @brief Retain the primary context on the GPU [Deprecated]
  !>
  !>  @param [out] pctx  Returned context handle of the new context
  !>  @param [in] dev  Device which primary context is released
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning  This API is deprecated on the AMD platform, only for equivalent driver API on the
  !>  NVIDIA platform.
  interface hipDevicePrimaryCtxRetain
#ifdef USE_CUDA_NAMES
    function hipDevicePrimaryCtxRetain_(pctx,dev) bind(c, name="cuDevicePrimaryCtxRetain")
#else
    function hipDevicePrimaryCtxRetain_(pctx,dev) bind(c, name="hipDevicePrimaryCtxRetain")
#endif
      import
      implicit none
      integer(c_int) :: hipDevicePrimaryCtxRetain_
      type(c_ptr) :: pctx
      integer(c_int),value :: dev
    end function
  end interface

  !>  @brief Resets the primary context on the GPU [Deprecated]
  !>
  !>  @param [in] dev  Device which primary context is reset
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning  This API is deprecated on the AMD platform, only for equivalent driver API on the
  !>  NVIDIA platform.
  interface hipDevicePrimaryCtxReset
#ifdef USE_CUDA_NAMES
    function hipDevicePrimaryCtxReset_(dev) bind(c, name="cuDevicePrimaryCtxReset_v2")
#else
    function hipDevicePrimaryCtxReset_(dev) bind(c, name="hipDevicePrimaryCtxReset")
#endif
      import
      implicit none
      integer(c_int) :: hipDevicePrimaryCtxReset_
      integer(c_int),value :: dev
    end function
  end interface

  !>  @brief Set flags for the primary context [Deprecated]
  !>
  !>  @param [in] dev  Device for which the primary context flags are set
  !>  @param [in] flags  New flags for the device
  !>
  !>  @returns `hipSuccess`, `hipErrorContextAlreadyInUse`
  !>
  !>  @see hipCtxCreate, hipCtxDestroy, hipCtxGetFlags, hipCtxPopCurrent, hipCtxGetCurrent,
  !>  hipCtxSetCurrent, hipCtxPushCurrent, hipCtxSetCacheConfig, hipCtxSynchronize, hipCtxGetDevice
  !>
  !>  @warning  This API is deprecated on the AMD platform, only for equivalent driver API on the
  !>  NVIDIA platform.
  interface hipDevicePrimaryCtxSetFlags
#ifdef USE_CUDA_NAMES
    function hipDevicePrimaryCtxSetFlags_(dev,flags) bind(c, name="cuDevicePrimaryCtxSetFlags_v2")
#else
    function hipDevicePrimaryCtxSetFlags_(dev,flags) bind(c, name="hipDevicePrimaryCtxSetFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipDevicePrimaryCtxSetFlags_
      integer(c_int),value :: dev
      integer(c_int),value :: flags
    end function
  end interface

  !> @ingroup Module
  !>
  !>
  !>
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>
  !>  @brief Loads fatbin object
  !>
  !>  @param [in] fatbin  fatbin to be loaded as a module
  !>  @param [out] module  Module
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`,
  !>  `hipErrorFileNotFound`,
  !>  `hipErrorOutOfMemory`, `hipErrorSharedObjectInitFailed`, `hipErrorNotInitialized`
  interface hipModuleLoadFatBinary
#ifdef USE_CUDA_NAMES
    function hipModuleLoadFatBinary_(myModule,fatbin) bind(c, name="cuModuleLoadFatBinary")
#else
    function hipModuleLoadFatBinary_(myModule,fatbin) bind(c, name="hipModuleLoadFatBinary")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleLoadFatBinary_
      type(c_ptr) :: myModule
      type(c_ptr),value :: fatbin
    end function
  end interface

  !>  @brief Loads code object from file into a module the currrent context.
  !>
  !>  @param [in] fname  Filename of code object to load
  !>
  !>  @param [out] module  Module
  !>
  !>  @warning File/memory resources allocated in this function are released only in
  !>  hipModuleUnload.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`,
  !>  `hipErrorFileNotFound`,
  !>  `hipErrorOutOfMemory`, `hipErrorSharedObjectInitFailed`, `hipErrorNotInitialized`
  interface hipModuleLoad
#ifdef USE_CUDA_NAMES
    function hipModuleLoad_(myModule,fname) bind(c, name="cuModuleLoad")
#else
    function hipModuleLoad_(myModule,fname) bind(c, name="hipModuleLoad")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleLoad_
      type(c_ptr) :: myModule
      type(c_ptr),value :: fname
    end function
  end interface

  !>  @brief Frees the module
  !>
  !>  @param [in] module  Module to free
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidResourceHandle`, `hipErrorNotFound`,
  !>           `hipErrorNotPermitted`
  !>
  !>  The module is freed, and the code objects associated with it are destroyed.
  !>
  !>  @note Returns `hipErrorNotPermitted` if @p module was obtained from
  !>  hipLibraryGetModule(). Such a module is owned by its library and should be released with
  !>  hipLibraryUnload() instead.
  !>
  !>  @see hipLibraryGetModule, hipLibraryUnload
  interface hipModuleUnload
#ifdef USE_CUDA_NAMES
    function hipModuleUnload_(myModule) bind(c, name="cuModuleUnload")
#else
    function hipModuleUnload_(myModule) bind(c, name="hipModuleUnload")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleUnload_
      type(c_ptr),value :: myModule
    end function
  end interface

  !>  @brief Function with kname will be extracted if present in module
  !>
  !>  @param [in] module  Module to get function from
  !>  @param [in] kname  Pointer to the name of function
  !>  @param [out] function  Pointer to function handle
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`,
  !>  `hipErrorNotInitialized`,
  !>  `hipErrorNotFound`,
  interface hipModuleGetFunction
#ifdef USE_CUDA_NAMES
    function hipModuleGetFunction_(myFunction,myModule,kname) bind(c, name="cuModuleGetFunction")
#else
    function hipModuleGetFunction_(myFunction,myModule,kname) bind(c, name="hipModuleGetFunction")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleGetFunction_
      type(c_ptr) :: myFunction
      type(c_ptr),value :: myModule
      type(c_ptr),value :: kname
    end function
  end interface

  !>  @brief Returns the number of functions within a module.
  !>
  !>  @param [in] mod  Module to get function count from
  !>  @param [out] count  function count from module
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidContext`,
  !>  `hipErrorNotInitialized`,
  !>  `hipErrorNotFound`,
  interface hipModuleGetFunctionCount
#ifdef USE_CUDA_NAMES
    function hipModuleGetFunctionCount_(count,mod) bind(c, name="cuModuleGetFunctionCount")
#else
    function hipModuleGetFunctionCount_(count,mod) bind(c, name="hipModuleGetFunctionCount")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleGetFunctionCount_
      type(c_ptr),value :: count
      type(c_ptr),value :: mod
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipModuleGetFunctionCount_typed
#endif
  end interface

  !>  @brief Returns the function handles within a module.
  !>
  !>  @param [out] functions Buffer where the function handles are returned
  !>  @param [in] numFunctions Maximum number of function handles to return to the buffer
  !>  @param [in] mod Module to query from
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`,
  !>  `hipErrorInvalidContext`, `hipErrorNotInitialized`, `hipErrorNotFound`
  interface hipModuleEnumerateFunctions
#ifdef USE_CUDA_NAMES
    function hipModuleEnumerateFunctions_(functions,numFunctions,mod) &
        bind(c, name="cuModuleEnumerateFunctions")
#else
    function hipModuleEnumerateFunctions_(functions,numFunctions,mod) &
        bind(c, name="hipModuleEnumerateFunctions")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleEnumerateFunctions_
      type(c_ptr) :: functions(*)
      integer(c_int),value :: numFunctions
      type(c_ptr),value :: mod
    end function
  end interface

  !>  @brief Returns information about a kernel.
  !>
  !>  @param[out] pi - Returned attribute value
  !>  @param[in] attrib - Attribute requested
  !>  @param[in] kernel - Kernel to query attribute of
  !>  @param[in] dev - Device to query attribute of
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`,
  !>  `hipErrorInvalidDevice`, `hipErrorInvalidDeviceFunction`, `hipErrorMissingConfiguration`
  !>
  !>  Returns in *pi the integer value of the attribute attrib for the kernel kernel for the
  !>  requested
  !>  device dev. The supported attributes are:
  !>  - HIP_FUNC_ATTRIBUTE_MAX_THREADS_PER_BLOCK The maximum number of threads per block. This
  !>  number depends on both the kernel and the requested device.
  !>  - HIP_FUNC_ATTRIBUTE_SHARED_SIZE_BYTES The size in bytes of statically-allocated shared memory
  !>  per block required by this kernel. This does not include dynamically-allocated shared memory
  !>  requested by the user at runtime.
  !>  - HIP_FUNC_ATTRIBUTE_CONST_SIZE_BYTES The size in bytes of user-allocated constant memory
  !>  required by this kernel.
  !>  - HIP_FUNC_ATTRIBUTE_LOCAL_SIZE_BYTES The size in bytes of local memory used by each thread of
  !>  this kernel.
  !>  - HIP_FUNC_ATTRIBUTE_NUM_REGS The number of registers used by each thread of this kernel.
  !>  - HIP_FUNC_ATTRIBUTE_PTX_VERSION The PTX virtual architecture version for which the kernel was
  !>  compiled. This value is the major PTX version * 10 + the minor PTX version, so a PTX version
  !>  1.3 function would return the value 13.
  !>  - HIP_FUNC_ATTRIBUTE_BINARY_VERSION The binary architecture version for which the kernel was
  !>  compiled. This value is the major binary version * 10 + the minor binary version, so a binary
  !>  version 1.3 function would return the value 13.
  !>  - HIP_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES The maximum size in bytes of
  !>  dynamically-allocated shared memory.
  !>  - HIP_FUNC_ATTRIBUTE_CACHE_MODE_CA The attribute to indicate whether the kernel has been
  !>  compiled with user specified option "-Xptxas --dlcm=ca" set.
  !>  - HIP_FUNC_ATTRIBUTE_PREFERRED_SHARED_MEMORY_CARVEOUT Preferred shared memory-L1 cache split
  !>  ratio in percent of total shared memory.
  !>
  !>  @see hipLibraryLoadData, hipLibraryLoadFromFile, hipLibraryUnload, hipKernelSetAttribute,
  !>  hipLibraryGetKernel, hipLaunchKernel, hipKernelGetFunction, hipLibraryGetModule,
  !>  hipModuleGetFunction, hipFuncGetAttribute
  interface hipKernelGetAttribute
#ifdef USE_CUDA_NAMES
    function hipKernelGetAttribute_(pi,attrib,kernel,dev) bind(c, name="cuKernelGetAttribute")
#else
    function hipKernelGetAttribute_(pi,attrib,kernel,dev) bind(c, name="hipKernelGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelGetAttribute_
      type(c_ptr),value :: pi
      integer(c_int),value :: attrib
      type(c_ptr),value :: kernel
      integer(c_int),value :: dev
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipKernelGetAttribute_typed
#endif
  end interface

  !>  @brief Load hip Library from inmemory object
  !>
  !>  @param [out] library Output Library
  !>  @param [in] code In memory object
  !>  @param [in] jitOptions JIT options, CUDA only
  !>  @param [in] jitOptionsValues JIT options values, CUDA only
  !>  @param [in] numJitOptions Number of JIT options
  !>  @param [in] libraryOptions Library options
  !>  @param [in] libraryOptionValues Library options values
  !>  @param [in] numLibraryOptions Number of library options
  !>  @return `hipSuccess`, `hipErrorInvalidValue`,
  interface
#ifdef USE_CUDA_NAMES
    function hipLibraryLoadData_(library,code,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions) &
        bind(c, name="cudaLibraryLoadData")
#else
    function hipLibraryLoadData_(library,code,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions) &
        bind(c, name="hipLibraryLoadData")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryLoadData_
      type(c_ptr) :: library
      type(c_ptr),value :: code
      type(c_ptr),value :: jitOptions
      type(c_ptr),value :: jitOptionsValues
      integer(c_int),value :: numJitOptions
      type(c_ptr),value :: libraryOptions
      type(c_ptr),value :: libraryOptionValues
      integer(c_int),value :: numLibraryOptions
    end function
  end interface

  interface hipLibraryLoadData

    module procedure hipLibraryLoadData_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipLibraryLoadData_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipLibraryLoadData_rank_0,&
      hipLibraryLoadData_rank_1
#endif
#endif
  end interface

  !>  @brief Load hip Library from file
  !>
  !>  @param [out] library Output Library
  !>  @param [in] fileName file which contains code object
  !>  @param [in] jitOptions JIT options, CUDA only
  !>  @param [in] jitOptionsValues JIT options values, CUDA only
  !>  @param [in] numJitOptions Number of JIT options
  !>  @param [in] libraryOptions Library options
  !>  @param [in] libraryOptionValues Library options values
  !>  @param [in] numLibraryOptions Number of library options
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipLibraryLoadFromFile_(library,fileName,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions) &
        bind(c, name="cudaLibraryLoadFromFile")
#else
    function hipLibraryLoadFromFile_(library,fileName,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions) &
        bind(c, name="hipLibraryLoadFromFile")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryLoadFromFile_
      type(c_ptr) :: library
      type(c_ptr),value :: fileName
      type(c_ptr),value :: jitOptions
      type(c_ptr),value :: jitOptionsValues
      integer(c_int),value :: numJitOptions
      type(c_ptr),value :: libraryOptions
      type(c_ptr),value :: libraryOptionValues
      integer(c_int),value :: numLibraryOptions
    end function
  end interface

  interface hipLibraryLoadFromFile

    module procedure hipLibraryLoadFromFile_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipLibraryLoadFromFile_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipLibraryLoadFromFile_rank_0,&
      hipLibraryLoadFromFile_rank_1
#endif
#endif
  end interface

  !>  @brief Unload HIP Library
  !>
  !>  @param [in] library Input created hip library
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipLibraryUnload
#ifdef USE_CUDA_NAMES
    function hipLibraryUnload_(library) bind(c, name="cudaLibraryUnload")
#else
    function hipLibraryUnload_(library) bind(c, name="hipLibraryUnload")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryUnload_
      type(c_ptr),value :: library
    end function
  end interface

  !>  @brief Get Kernel object from library
  !>
  !>  @param [out] pKernel Output kernel object
  !>  @param [in] library Input hip library
  !>  @param [in] name kernel name to be searched for
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipLibraryGetKernel
#ifdef USE_CUDA_NAMES
    function hipLibraryGetKernel_(pKernel,library,name) bind(c, name="cudaLibraryGetKernel")
#else
    function hipLibraryGetKernel_(pKernel,library,name) bind(c, name="hipLibraryGetKernel")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryGetKernel_
      type(c_ptr) :: pKernel
      type(c_ptr),value :: library
      type(c_ptr),value :: name
    end function
  end interface

  !>  @brief Get Kernel count in library
  !>
  !>  @param [out] count Count of kernels in library
  !>  @param [in] library Input created hip library
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipLibraryGetKernelCount
#ifdef USE_CUDA_NAMES
    function hipLibraryGetKernelCount_(count,library) bind(c, name="cudaLibraryGetKernelCount")
#else
    function hipLibraryGetKernelCount_(count,library) bind(c, name="hipLibraryGetKernelCount")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryGetKernelCount_
      type(c_ptr),value :: count
      type(c_ptr),value :: library
    end function

    module procedure hipLibraryGetKernelCount_typed
  end interface

  !>  @brief Get device pointer to a `__device__` global variable defined in a library.
  !>
  !>  Returns the device pointer and size of the named global symbol within the
  !>  library's code object. Mirrors CUDA's `cuLibraryGetGlobal` /
  !>  `cudaLibraryGetGlobal`. Either `dptr` or `bytes` (but not both) may be NULL.
  !>
  !>  @param [out] dptr   Pointer to receive the device pointer, may be NULL.
  !>  @param [out] bytes  Pointer to receive the size in bytes, may be NULL.
  !>  @param [in]  library Input hip library handle.
  !>  @param [in]  name   Name of the global symbol to look up.
  !>  @return `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`,
  !>          `hipErrorNotFound`, `hipErrorInvalidSymbol`
  interface
#ifdef USE_CUDA_NAMES
    function hipLibraryGetGlobal_(dptr,bytes,library,name) bind(c, name="cudaLibraryGetGlobal")
#else
    function hipLibraryGetGlobal_(dptr,bytes,library,name) bind(c, name="hipLibraryGetGlobal")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryGetGlobal_
      type(c_ptr),value :: dptr
      type(c_ptr),value :: bytes
      type(c_ptr),value :: library
      type(c_ptr),value :: name
    end function
  end interface

  interface hipLibraryGetGlobal

    module procedure &
      hipLibraryGetGlobal_opt,&
      hipLibraryGetGlobal_typed
  end interface

  !>  @brief Get host pointer to a `__managed__` variable defined in a library.
  !>
  !>  Returns the host-accessible managed pointer and size of the named managed
  !>  symbol within the library's code object. Mirrors CUDA's
  !>  `cuLibraryGetManaged` / `cudaLibraryGetManaged`. Either `dptr` or `bytes`
  !>  (but not both) may be NULL. Returns `hipErrorNotFound` if the symbol does
  !>  not exist or is not a `__managed__` variable.
  !>
  !>  @param [out] dptr   Pointer to receive the managed host pointer, may be NULL.
  !>  @param [out] bytes  Pointer to receive the size in bytes, may be NULL.
  !>  @param [in]  library Input hip library handle.
  !>  @param [in]  name   Name of the managed symbol to look up.
  !>  @return `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`,
  !>          `hipErrorNotFound`
  interface
#ifdef USE_CUDA_NAMES
    function hipLibraryGetManaged_(dptr,bytes,library,name) bind(c, name="cudaLibraryGetManaged")
#else
    function hipLibraryGetManaged_(dptr,bytes,library,name) bind(c, name="hipLibraryGetManaged")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryGetManaged_
      type(c_ptr),value :: dptr
      type(c_ptr),value :: bytes
      type(c_ptr),value :: library
      type(c_ptr),value :: name
    end function
  end interface

  interface hipLibraryGetManaged

    module procedure &
      hipLibraryGetManaged_opt,&
      hipLibraryGetManaged_typed
  end interface

  !>  @brief Get the module handle backing a library.
  !>
  !>  Returns the hipModule_t that @p library was loaded into, so a library can be
  !>  consumed by the module-based APIs
  !>
  !>  @param [out] pMod    Pointer to receive the module handle.
  !>  @param [in]  library Input hip library handle to retrieve module from.
  !>  @return `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidResourceHandle`,
  !>          `hipErrorNotFound`
  !>
  !>  @note The returned module is owned by @p library and stays valid until
  !>  hipLibraryUnload(). Do not release it with hipModuleUnload(), which returns
  !>  `hipErrorNotPermitted` for such a handle.
  !>
  !>  @see hipLibraryLoadData, hipLibraryLoadFromFile, hipLibraryUnload,
  !>  hipModuleGetFunction, hipModuleUnload
  interface hipLibraryGetModule
#ifdef USE_CUDA_NAMES
    function hipLibraryGetModule_(pMod,library) bind(c, name="cuLibraryGetModule")
#else
    function hipLibraryGetModule_(pMod,library) bind(c, name="hipLibraryGetModule")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryGetModule_
      type(c_ptr) :: pMod
      type(c_ptr),value :: library
    end function
  end interface

  !>  @brief Retrieve kernel handles within a library
  !>
  !>  @param [out] kernels Buffer for kernel handles
  !>  @param [in] numKernels Maximum number of kernel handles to return to buffer
  !>  @param [in] library Library handle to query from
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipLibraryEnumerateKernels
#ifdef USE_CUDA_NAMES
    function hipLibraryEnumerateKernels_(kernels,numKernels,library) &
        bind(c, name="cudaLibraryEnumerateKernels")
#else
    function hipLibraryEnumerateKernels_(kernels,numKernels,library) &
        bind(c, name="hipLibraryEnumerateKernels")
#endif
      import
      implicit none
      integer(c_int) :: hipLibraryEnumerateKernels_
      type(c_ptr) :: kernels(*)
      integer(c_int),value :: numKernels
      type(c_ptr),value :: library
    end function
  end interface

  !>  @brief Returns a Library Handle
  !>
  !>  @param [out] library Returned Library handle
  !>  @param [in] kernel Kernel to retrieve library Handle
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipKernelGetLibrary
#ifdef USE_CUDA_NAMES
    function hipKernelGetLibrary_(library,kernel) bind(c, name="cuKernelGetLibrary")
#else
    function hipKernelGetLibrary_(library,kernel) bind(c, name="hipKernelGetLibrary")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelGetLibrary_
      type(c_ptr) :: library
      type(c_ptr),value :: kernel
    end function
  end interface

  !>  @brief Returns a Kernel Name
  !>
  !>  @param [out] name Returned Kernel Name
  !>  @param [in] kernel Kernel handle to retrieve name
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipKernelGetName
#ifdef USE_CUDA_NAMES
    function hipKernelGetName_(name,kernel) bind(c, name="cuKernelGetName")
#else
    function hipKernelGetName_(name,kernel) bind(c, name="hipKernelGetName")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelGetName_
      type(c_ptr) :: name
      type(c_ptr),value :: kernel
    end function
  end interface

  !>  @brief Returns the offset and size of a kernel parameter
  !>
  !>  @param [in] kernel       Kernel handle to retrieve parameter info
  !>  @param [in] paramIndex   Index of the parameter
  !>  @param [out] paramOffset returns the offset of the parameter
  !>  @param [out] paramSize   Optionally returns the size of the parameter
  !>
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  interface hipKernelGetParamInfo
#ifdef USE_CUDA_NAMES
    function hipKernelGetParamInfo_(kernel,paramIndex,paramOffset,paramSize) &
        bind(c, name="cuKernelGetParamInfo")
#else
    function hipKernelGetParamInfo_(kernel,paramIndex,paramOffset,paramSize) &
        bind(c, name="hipKernelGetParamInfo")
#endif
      import
      implicit none
      integer(c_int) :: hipKernelGetParamInfo_
      type(c_ptr),value :: kernel
      integer(c_size_t),value :: paramIndex
      type(c_ptr),value :: paramOffset
      type(c_ptr),value :: paramSize
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipKernelGetParamInfo_typed
#endif
  end interface

  !>  @brief Find out attributes for a given function.
  !>  @ingroup Execution
  !>  @param [out] attr  Attributes of funtion
  !>  @param [in] func  Pointer to the function handle
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDeviceFunction`
  interface hipFuncGetAttributes
#ifdef USE_CUDA_NAMES
    function hipFuncGetAttributes_(attr,func) bind(c, name="cudaFuncGetAttributes")
#else
    function hipFuncGetAttributes_(attr,func) bind(c, name="hipFuncGetAttributes")
#endif
      import
      implicit none
      integer(c_int) :: hipFuncGetAttributes_
      type(hipFuncAttributes) :: attr
      type(c_ptr),value :: func
    end function
  end interface

  !>  @brief Find out a specific attribute for a given function.
  !>  @ingroup Execution
  !>  @param [out] value  Pointer to the value
  !>  @param [in]  attrib  Attributes of the given funtion
  !>  @param [in]  hfunc  Function to get attributes from
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDeviceFunction`
  interface hipFuncGetAttribute
#ifdef USE_CUDA_NAMES
    function hipFuncGetAttribute_(myValue,attrib,hfunc) bind(c, name="cuFuncGetAttribute")
#else
    function hipFuncGetAttribute_(myValue,attrib,hfunc) bind(c, name="hipFuncGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipFuncGetAttribute_
      type(c_ptr),value :: myValue
      integer(c_int),value :: attrib
      type(c_ptr),value :: hfunc
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipFuncGetAttribute_typed
#endif
  end interface

  !>  @brief Gets pointer to device entry function that matches entry function symbolPtr.
  !>
  !>  @param [out] functionPtr  Device entry function
  !>  @param [in]  symbolPtr  Pointer to device entry function to search for
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDeviceFunction`
  interface hipGetFuncBySymbol
#ifdef USE_CUDA_NAMES
    function hipGetFuncBySymbol_(functionPtr,symbolPtr) bind(c, name="cudaGetFuncBySymbol")
#else
    function hipGetFuncBySymbol_(functionPtr,symbolPtr) bind(c, name="hipGetFuncBySymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGetFuncBySymbol_
      type(c_ptr) :: functionPtr
      type(c_ptr),value :: symbolPtr
    end function
  end interface

  !>  @brief Gets function pointer of a requested HIP API
  !>
  !>  @param [in]  symbol  The API base name
  !>  @param [out] funcPtr  Pointer to the requested function
  !>  @param [in]  flags  Flags for the search
  !>  @param [out] driverStatus  Optional returned status of the search
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGetDriverEntryPoint
#ifdef USE_CUDA_NAMES
    function hipGetDriverEntryPoint_(symbol,funcPtr,flags,driverStatus) &
        bind(c, name="cudaGetDriverEntryPoint")
#else
    function hipGetDriverEntryPoint_(symbol,funcPtr,flags,driverStatus) &
        bind(c, name="hipGetDriverEntryPoint")
#endif
      import
      implicit none
      integer(c_int) :: hipGetDriverEntryPoint_
      type(c_ptr),value :: symbol
      type(c_ptr) :: funcPtr
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: driverStatus
    end function

    module procedure hipGetDriverEntryPoint_typed
  end interface

  !>  @brief returns the handle of the texture reference with the name from the module.
  !>
  !>  @param [in] hmod  Module
  !>  @param [in] name  Pointer of name of texture reference
  !>  @param [out] texRef  Pointer of texture reference
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorNotFound`, `hipErrorInvalidValue`
  interface hipModuleGetTexRef
#ifdef USE_CUDA_NAMES
    function hipModuleGetTexRef_(texRef,hmod,name) bind(c, name="cuModuleGetTexRef")
#else
    function hipModuleGetTexRef_(texRef,hmod,name) bind(c, name="hipModuleGetTexRef")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleGetTexRef_
      type(c_ptr) :: texRef
      type(c_ptr),value :: hmod
      type(c_ptr),value :: name
    end function
  end interface

  !>  @brief builds module from code object data which resides in host memory.
  !>
  !>  The "image" is a pointer to the location of code object data. This data can be either
  !>  a single code object or a fat binary (fatbin), which serves as the entry point for loading and
  !>  launching device-specific kernel executions.
  !>
  !>  By default, the following command generates a fatbin:
  !>
  !>  "amdclang++ -O3 -c --offload-device-only --offload-arch=<GPU_ARCH> <input_file> -o
  !>  <output_file>"
  !>
  !>  For more details, refer to:
  !>  <a
  !>  href=
  !>  "https://rocm.docs.amd.com/projects/HIP/en/latest/how-to/kernel_language_cpp_support.html#kernel-compilation">
  !>  Kernel Compilation</a> in the HIP kernel language C++ support, or
  !>  <a
  !>  href="https://rocm.docs.amd.com/projects/HIP/en/latest/how-to/hip_rtc.html">HIP runtime
  !>  compilation (HIP RTC)</a>.
  !>
  !>  @param [in] image  The pointer to the location of data
  !>  @param [out] module  Retuned module
  !>
  !>  @returns hipSuccess, hipErrorNotInitialized, hipErrorOutOfMemory, hipErrorNotInitialized
  interface hipModuleLoadData
#ifdef USE_CUDA_NAMES
    function hipModuleLoadData_(myModule,image) bind(c, name="cuModuleLoadData")
#else
    function hipModuleLoadData_(myModule,image) bind(c, name="hipModuleLoadData")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleLoadData_
      type(c_ptr) :: myModule
      type(c_ptr),value :: image
    end function
  end interface

  !>  @brief builds module from code object which resides in host memory. Image is pointer to that
  !>  location. Options are not used. hipModuleLoadData is called.
  !>
  !>  @param [in] image  The pointer to the location of data
  !>  @param [out] module  Retuned module
  !>  @param [in] numOptions Number of options
  !>  @param [in] options Options for JIT
  !>  @param [in] optionValues  Option values for JIT
  !>
  !>  @returns hipSuccess, hipErrorNotInitialized, hipErrorOutOfMemory, hipErrorNotInitialized
  interface
#ifdef USE_CUDA_NAMES
    function hipModuleLoadDataEx_(myModule,image,numOptions,options,optionValues) &
        bind(c, name="cuModuleLoadDataEx")
#else
    function hipModuleLoadDataEx_(myModule,image,numOptions,options,optionValues) &
        bind(c, name="hipModuleLoadDataEx")
#endif
      import
      implicit none
      integer(c_int) :: hipModuleLoadDataEx_
      type(c_ptr) :: myModule
      type(c_ptr),value :: image
      integer(c_int),value :: numOptions
      type(c_ptr),value :: options
      type(c_ptr),value :: optionValues
    end function
  end interface

  interface hipModuleLoadDataEx

    module procedure hipModuleLoadDataEx_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipModuleLoadDataEx_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipModuleLoadDataEx_rank_0,&
      hipModuleLoadDataEx_rank_1
#endif
#endif
  end interface

  !>  @brief Adds bitcode data to be linked with options.
  !>  @param [in] state hip link state
  !>  @param [in] type  Type of the input data or bitcode
  !>  @param [in] data  Input data which is null terminated
  !>  @param [in] size  Size of the input data
  !>  @param [in] name  Optional name for this input
  !>  @param [in] numOptions  Size of the options
  !>  @param [in] options  Array of options applied to this input
  !>  @param [in] optionValues  Array of option values cast to void*
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidHandle`
  !>
  !>  If adding the file fails, it will
  !>  @return `hipErrorInvalidConfiguration`
  !>
  !>  @see hipError_t
  interface
#ifdef USE_CUDA_NAMES
    function hipLinkAddData_(state,myType,myData,mySize,name,numOptions,options,optionValues) &
        bind(c, name="cuLinkAddData_v2")
#else
    function hipLinkAddData_(state,myType,myData,mySize,name,numOptions,options,optionValues) &
        bind(c, name="hipLinkAddData")
#endif
      import
      implicit none
      integer(c_int) :: hipLinkAddData_
      type(c_ptr),value :: state
      integer(c_int),value :: myType
      type(c_ptr),value :: myData
      integer(c_size_t),value :: mySize
      type(c_ptr),value :: name
      integer(c_int),value :: numOptions
      type(c_ptr),value :: options
      type(c_ptr),value :: optionValues
    end function
  end interface

  interface hipLinkAddData

    module procedure hipLinkAddData_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipLinkAddData_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipLinkAddData_rank_0,&
      hipLinkAddData_rank_1
#endif
#endif
  end interface

  !>  @brief Adds a file with bitcode to be linked with options.
  !>  @param [in] state hip link state
  !>  @param [in] type  Type of the input data or bitcode
  !>  @param [in] path  Path to the input file where bitcode is present
  !>  @param [in] numOptions  Size of the options
  !>  @param [in] options  Array of options applied to this input
  !>  @param [in] optionValues  Array of option values cast to void*
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  If adding the file fails, it will
  !>  @return `hipErrorInvalidConfiguration`
  !>
  !>  @see hipError_t
  interface
#ifdef USE_CUDA_NAMES
    function hipLinkAddFile_(state,myType,path,numOptions,options,optionValues) &
        bind(c, name="cuLinkAddFile_v2")
#else
    function hipLinkAddFile_(state,myType,path,numOptions,options,optionValues) &
        bind(c, name="hipLinkAddFile")
#endif
      import
      implicit none
      integer(c_int) :: hipLinkAddFile_
      type(c_ptr),value :: state
      integer(c_int),value :: myType
      type(c_ptr),value :: path
      integer(c_int),value :: numOptions
      type(c_ptr),value :: options
      type(c_ptr),value :: optionValues
    end function
  end interface

  interface hipLinkAddFile

    module procedure hipLinkAddFile_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipLinkAddFile_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipLinkAddFile_rank_0,&
      hipLinkAddFile_rank_1
#endif
#endif
  end interface

  !>  @brief Completes the linking of the given program.
  !>  @param [in]   state hip link state
  !>  @param [out]  hipBinOut  Upon success, points to the output binary
  !>  @param [out]  sizeOut  Size of the binary is stored (optional)
  !>
  !>  @returns `hipSuccess` `hipErrorInvalidValue`
  !>
  !>  If adding the data fails, it will
  !>  @return `hipErrorInvalidConfiguration`
  !>
  !>  @see hipError_t
  interface hipLinkComplete
#ifdef USE_CUDA_NAMES
    function hipLinkComplete_(state,hipBinOut,sizeOut) bind(c, name="cuLinkComplete")
#else
    function hipLinkComplete_(state,hipBinOut,sizeOut) bind(c, name="hipLinkComplete")
#endif
      import
      implicit none
      integer(c_int) :: hipLinkComplete_
      type(c_ptr),value :: state
      type(c_ptr) :: hipBinOut
      type(c_ptr),value :: sizeOut
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipLinkComplete_typed
#endif
  end interface

  !>  @brief Creates a linker instance with options.
  !>  @param [in] numOptions  Number of options
  !>  @param [in] options  Array of options
  !>  @param [in] optionValues  Array of option values cast to void*
  !>  @param [out] stateOut  hip link state created upon success
  !>
  !>  @returns `hipSuccess` `hipErrorInvalidValue` `hipErrorInvalidConfiguration`
  !>
  !>  @see hipSuccess
  interface
#ifdef USE_CUDA_NAMES
    function hipLinkCreate_(numOptions,options,optionValues,stateOut) &
        bind(c, name="cuLinkCreate_v2")
#else
    function hipLinkCreate_(numOptions,options,optionValues,stateOut) bind(c, name="hipLinkCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipLinkCreate_
      integer(c_int),value :: numOptions
      type(c_ptr),value :: options
      type(c_ptr),value :: optionValues
      type(c_ptr) :: stateOut
    end function
  end interface

  interface hipLinkCreate

    module procedure hipLinkCreate_opt

#ifdef USE_ASSUMED_RANK
    module procedure hipLinkCreate_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipLinkCreate_rank_0,&
      hipLinkCreate_rank_1
#endif
#endif
  end interface

  !>  @brief Deletes the linker instance.
  !>  @param [in] state link state instance
  !>
  !>  @returns `hipSuccess` `hipErrorInvalidValue`
  !>
  !>  @see hipSuccess
  interface hipLinkDestroy
#ifdef USE_CUDA_NAMES
    function hipLinkDestroy_(state) bind(c, name="cuLinkDestroy")
#else
    function hipLinkDestroy_(state) bind(c, name="hipLinkDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipLinkDestroy_
      type(c_ptr),value :: state
    end function
  end interface

  !>  @brief launches kernel f with launch parameters and shared memory on stream with arguments
  !>  passed
  !>  to kernelparams or extra
  !>  @ingroup Execution
  !>  @param [in] f         Kernel to launch.
  !>  @param [in] gridDimX  X grid dimension specified as multiple of blockDimX.
  !>  @param [in] gridDimY  Y grid dimension specified as multiple of blockDimY.
  !>  @param [in] gridDimZ  Z grid dimension specified as multiple of blockDimZ.
  !>  @param [in] blockDimX X block dimensions specified in work-items
  !>  @param [in] blockDimY Y grid dimension specified in work-items
  !>  @param [in] blockDimZ Z grid dimension specified in work-items
  !>  @param [in] sharedMemBytes Amount of dynamic shared memory to allocate for this kernel. The
  !>  HIP-Clang compiler provides support for extern shared declarations.
  !>  @param [in] stream Stream where the kernel should be dispatched. May be 0, in which case th
  !>  default stream is used with associated synchronization rules.
  !>  @param [in] kernelParams  Kernel parameters to launch
  !>  @param [in] extra Pointer to kernel arguments. These are passed directly to the kernel and
  !>  must be in the memory layout and alignment expected by the kernel.
  !>  All passed arguments must be naturally aligned according to their type. The memory address of
  !>  each argument should be a multiple of its size in bytes. Please refer to
  !>  hip_porting_driver_api.md for sample usage.
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size gridDim x blockDim >= 2^32. So gridDim.x * blockDim.x, gridDim.y * blockDim.y
  !>  and gridDim.z * blockDim.z are always less than 2^32.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface
    function hipModuleLaunchKernel_(f,gridDimX,gridDimY,gridDimZ,blockDimX,blockDimY,blockDimZ, &
        sharedMemBytes,stream,kernelParams,extra) &
        bind(c, name="hipModuleLaunchKernel")
      import
      implicit none
      integer(c_int) :: hipModuleLaunchKernel_
      type(c_ptr),value :: f
      integer(c_int),value :: gridDimX
      integer(c_int),value :: gridDimY
      integer(c_int),value :: gridDimZ
      integer(c_int),value :: blockDimX
      integer(c_int),value :: blockDimY
      integer(c_int),value :: blockDimZ
      integer(c_int),value :: sharedMemBytes
      type(c_ptr),value :: stream
      type(c_ptr),value :: kernelParams
      type(c_ptr),value :: extra
    end function
  end interface

  interface hipModuleLaunchKernel

    module procedure hipModuleLaunchKernel_opt
  end interface
#endif

  !>  \addtogroup ModuleCooperativeG Cooperative groups kernel launch of Module management.
  !>  \ingroup Module
  !>
  !>
  !>  @brief launches kernel f with launch parameters and shared memory on stream with arguments
  !>  passed
  !>  to kernelParams, where thread blocks can cooperate and synchronize as they execute
  !>
  !>  @param [in] f              Kernel to launch.
  !>  @param [in] gridDimX       X grid dimension specified as multiple of blockDimX.
  !>  @param [in] gridDimY       Y grid dimension specified as multiple of blockDimY.
  !>  @param [in] gridDimZ       Z grid dimension specified as multiple of blockDimZ.
  !>  @param [in] blockDimX      X block dimension specified in work-items.
  !>  @param [in] blockDimY      Y block dimension specified in work-items.
  !>  @param [in] blockDimZ      Z block dimension specified in work-items.
  !>  @param [in] sharedMemBytes Amount of dynamic shared memory to allocate for this kernel. The
  !>  HIP-Clang compiler provides support for extern shared declarations.
  !>  @param [in] stream         Stream where the kernel should be dispatched. May be 0,
  !>  in which case the default stream is used with associated synchronization rules.
  !>  @param [in] kernelParams   A list of kernel arguments.
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size \f$ gridDim \cdot blockDim &ge; 2^{32} \f$.
  !>
  !>  @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>  `hipErrorInvalidContext`,
  !>  `hipErrorInvalidHandle`, `hipErrorInvalidImage`, `hipErrorInvalidValue`,
  !>  `hipErrorInvalidConfiguration`, `hipErrorLaunchFailure`, `hipErrorLaunchOutOfResources`,
  !>  `hipErrorLaunchTimeOut`, `hipErrorCooperativeLaunchTooLarge`, `hipErrorSharedObjectInitFailed`
#ifndef USE_CUDA_NAMES
  interface
    function hipModuleLaunchCooperativeKernel_(f,gridDimX,gridDimY,gridDimZ,blockDimX,blockDimY, &
        blockDimZ,sharedMemBytes,stream,kernelParams) &
        bind(c, name="hipModuleLaunchCooperativeKernel")
      import
      implicit none
      integer(c_int) :: hipModuleLaunchCooperativeKernel_
      type(c_ptr),value :: f
      integer(c_int),value :: gridDimX
      integer(c_int),value :: gridDimY
      integer(c_int),value :: gridDimZ
      integer(c_int),value :: blockDimX
      integer(c_int),value :: blockDimY
      integer(c_int),value :: blockDimZ
      integer(c_int),value :: sharedMemBytes
      type(c_ptr),value :: stream
      type(c_ptr),value :: kernelParams
    end function
  end interface

  interface hipModuleLaunchCooperativeKernel

    module procedure hipModuleLaunchCooperativeKernel_opt
  end interface
#endif

  !>  @brief Launches kernels on multiple devices where thread blocks can cooperate and
  !>  synchronize as they execute.
  !>
  !>  @param [in] launchParamsList         List of launch parameters, one per device.
  !>  @param [in] numDevices               Size of the launchParamsList array.
  !>  @param [in] flags                    Flags to control launch behavior.
  !>
  !>  @returns `hipSuccess`, `hipErrorDeinitialized`, `hipErrorNotInitialized`,
  !>  `hipErrorInvalidContext`,
  !>  `hipErrorInvalidHandle`, `hipErrorInvalidImage`, `hipErrorInvalidValue`,
  !>  `hipErrorInvalidConfiguration`, `hipErrorInvalidResourceHandle`, `hipErrorLaunchFailure`,
  !>  `hipErrorLaunchOutOfResources`, `hipErrorLaunchTimeOut`, `hipErrorCooperativeLaunchTooLarge`,
  !>  `hipErrorSharedObjectInitFailed`
#ifndef USE_CUDA_NAMES
  interface hipModuleLaunchCooperativeKernelMultiDevice
    function hipModuleLaunchCooperativeKernelMultiDevice_(launchParamsList,numDevices,flags) &
        bind(c, name="hipModuleLaunchCooperativeKernelMultiDevice")
      import
      implicit none
      integer(c_int) :: hipModuleLaunchCooperativeKernelMultiDevice_
      type(hipFunctionLaunchParams) :: launchParamsList(*)
      integer(c_int),value :: numDevices
      integer(c_int),value :: flags
    end function
  end interface
#endif

  !>  @brief Launches kernel f with launch parameters and shared memory on stream with arguments
  !>  passed
  !>  to kernelparams or extra, where thread blocks can cooperate and synchronize as they execute.
  !>
  !>  @param [in] f - Kernel to launch.
  !>  @param [in] gridDim - Grid dimensions specified as multiple of blockDim.
  !>  @param [in] blockDimX - Block dimensions specified in work-items
  !>  @param [in] kernelParams - Pointer of arguments passed to the kernel. If the kernel has
  !>  multiple
  !>  parameters, 'kernelParams' should be array of pointers, each points the corresponding
  !>  argument.
  !>  @param [in] sharedMemBytes - Amount of dynamic shared memory to allocate for this kernel. The
  !>  HIP-Clang compiler provides support for extern shared declarations.
  !>  @param [in] stream - Stream where the kernel should be dispatched.  May be 0, in which case th
  !>  default stream is used with associated synchronization rules.
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size \f$ gridDim \cdot blockDim &ge; 2^{32} \f$.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`,
  !>  `hipErrorCooperativeLaunchTooLarge`
  interface
#ifdef USE_CUDA_NAMES
    function hipLaunchCooperativeKernel_(f,gridDim,blockDimX,kernelParams,sharedMemBytes,stream) &
        bind(c, name="cudaLaunchCooperativeKernel")
#else
    function hipLaunchCooperativeKernel_(f,gridDim,blockDimX,kernelParams,sharedMemBytes,stream) &
        bind(c, name="hipLaunchCooperativeKernel")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchCooperativeKernel_
      type(c_ptr),value :: f
      type(dim3),value :: gridDim
      type(dim3),value :: blockDimX
      type(c_ptr),value :: kernelParams
      integer(c_int),value :: sharedMemBytes
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipLaunchCooperativeKernel

    module procedure hipLaunchCooperativeKernel_opt
  end interface

  !>  @brief Launches kernels on multiple devices where thread blocks can cooperate and
  !>  synchronize as they execute.
  !>
  !>  @param [in] launchParamsList         List of launch parameters, one per device.
  !>  @param [in] numDevices               Size of the launchParamsList array.
  !>  @param [in] flags                    Flags to control launch behavior.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`,
  !>   `hipErrorCooperativeLaunchTooLarge`
  interface hipLaunchCooperativeKernelMultiDevice
#ifdef USE_CUDA_NAMES
    function hipLaunchCooperativeKernelMultiDevice_(launchParamsList,numDevices,flags) &
        bind(c, name="cuLaunchCooperativeKernelMultiDevice")
#else
    function hipLaunchCooperativeKernelMultiDevice_(launchParamsList,numDevices,flags) &
        bind(c, name="hipLaunchCooperativeKernelMultiDevice")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchCooperativeKernelMultiDevice_
      type(hipLaunchParams) :: launchParamsList(*)
      integer(c_int),value :: numDevices
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Launches kernels on multiple devices and guarantees all specified kernels are
  !>  dispatched
  !>  on respective streams before enqueuing any other work on the specified streams from any other
  !>  threads
  !>  @ingroup Execution
  !>  @param [in] launchParamsList          List of launch parameters, one per device.
  !>  @param [in] numDevices               Size of the launchParamsList array.
  !>  @param [in] flags                    Flags to control launch behavior.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipExtLaunchMultiKernelMultiDevice
    function hipExtLaunchMultiKernelMultiDevice_(launchParamsList,numDevices,flags) &
        bind(c, name="hipExtLaunchMultiKernelMultiDevice")
      import
      implicit none
      integer(c_int) :: hipExtLaunchMultiKernelMultiDevice_
      type(hipLaunchParams) :: launchParamsList(*)
      integer(c_int),value :: numDevices
      integer(c_int),value :: flags
    end function
  end interface
#endif

  !>  @brief Launches a HIP kernel using a generic function pointer and the specified configuration.
  !>  @ingroup Execution
  !>
  !>  This function is equivalent to hipLaunchKernelEx but accepts the kernel as a generic function
  !>  pointer.
  !>
  !>  @param [in] config                 Pointer to the kernel launch configuration structure.
  !>  @param [in] fPtr                   Pointer to the device kernel function.
  !>  @param [in] args                   Array of pointers to the kernel arguments.
  !>
  !>  @returns `hipSuccess` if the kernel is launched successfully, otherwise an appropriate error
  !>  code.
  interface
#ifdef USE_CUDA_NAMES
    function hipLaunchKernelExC_(config,fPtr,args) bind(c, name="cudaLaunchKernelExC")
#else
    function hipLaunchKernelExC_(config,fPtr,args) bind(c, name="hipLaunchKernelExC")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchKernelExC_
      type(hipLaunchConfig_t) :: config
      type(c_ptr),value :: fPtr
      type(c_ptr),value :: args
    end function
  end interface

  interface hipLaunchKernelExC

    module procedure hipLaunchKernelExC_opt
  end interface

  !>  @brief Launches a HIP kernel using the driver API with the specified configuration.
  !>  @ingroup Execution
  !>
  !>  This function dispatches the device kernel represented by a HIP function object.
  !>  It passes both the kernel parameters and any extra configuration arguments to the kernel
  !>  launch.
  !>
  !>  @param [in] config  Pointer to the kernel launch configuration structure.
  !>  @param [in] f       HIP function object representing the device kernel to be launched.
  !>  @param [in] params  Array of pointers to the kernel parameters.
  !>  @param [in] extra   Array of pointers for additional launch parameters or extra configuration
  !>  data.
  !>
  !>  @returns `hipSuccess` if the kernel is launched successfully, otherwise an appropriate error
  !>  code.
#ifndef USE_CUDA_NAMES
  interface
    function hipDrvLaunchKernelEx_(config,f,params,extra) bind(c, name="hipDrvLaunchKernelEx")
      import
      implicit none
      integer(c_int) :: hipDrvLaunchKernelEx_
      type(HIP_LAUNCH_CONFIG) :: config
      type(c_ptr),value :: f
      type(c_ptr),value :: params
      type(c_ptr),value :: extra
    end function
  end interface

  interface hipDrvLaunchKernelEx

    module procedure hipDrvLaunchKernelEx_opt
  end interface
#endif

  !>  @brief Returns a handle for the address range requested.
  !>
  !>  This function returns a handle to a device pointer created using either hipMalloc set of APIs
  !>  or through hipMemAddressReserve (as long as the ptr is mapped).
  !>
  !>  @param [out] handle     Ptr to the handle where the fd or other types will be returned.
  !>  @param [in] dptr        Device ptr for which we get the handle.
  !>  @param [in] size        Size of the address range.
  !>  @param [in] handleType  Type of the handle requested for the address range.
  !>  @param [in] flags       Any flags set regarding the handle requested.
  !>
  !>  @returns `hipSuccess` if the kernel is launched successfully, otherwise an appropriate error
  !>  code.
  interface hipMemGetHandleForAddressRange
#ifdef USE_CUDA_NAMES
    function hipMemGetHandleForAddressRange_(handle,dptr,mySize,handleType,flags) &
        bind(c, name="cuMemGetHandleForAddressRange")
#else
    function hipMemGetHandleForAddressRange_(handle,dptr,mySize,handleType,flags) &
        bind(c, name="hipMemGetHandleForAddressRange")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetHandleForAddressRange_
      type(c_ptr),value :: handle
      type(c_ptr),value :: dptr
      integer(c_size_t),value :: mySize
      integer(c_int),value :: handleType
      integer(c_int64_t),value :: flags
    end function
  end interface

  !> @ingroup Occupancy
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>  @brief determine the grid and block sizes to achieves maximum occupancy for a kernel
  !>
  !>  @param [out] gridSize           minimum grid size for maximum potential occupancy
  !>  @param [out] blockSize          block size for maximum potential occupancy
  !>  @param [in]  f                  kernel function for which occupancy is calculated
  !>  @param [in]  dynSharedMemPerBlk dynamic shared memory usage (in bytes) intended for each block
  !>  @param [in]  blockSizeLimit     the maximum block size for the kernel, use 0 for no limit
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size gridDim x blockDim >= 2^32.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipModuleOccupancyMaxPotentialBlockSize
    function hipModuleOccupancyMaxPotentialBlockSize_(gridSize,blockSize,f,dynSharedMemPerBlk, &
        blockSizeLimit) &
        bind(c, name="hipModuleOccupancyMaxPotentialBlockSize")
      import
      implicit none
      integer(c_int) :: hipModuleOccupancyMaxPotentialBlockSize_
      type(c_ptr),value :: gridSize
      type(c_ptr),value :: blockSize
      type(c_ptr),value :: f
      integer(c_size_t),value :: dynSharedMemPerBlk
      integer(c_int),value :: blockSizeLimit
    end function

    module procedure hipModuleOccupancyMaxPotentialBlockSize_typed
  end interface
#endif

  !>  @brief determine the grid and block sizes to achieves maximum occupancy for a kernel
  !>
  !>  @param [out] gridSize           minimum grid size for maximum potential occupancy
  !>  @param [out] blockSize          block size for maximum potential occupancy
  !>  @param [in]  f                  kernel function for which occupancy is calculated
  !>  @param [in]  dynSharedMemPerBlk dynamic shared memory usage (in bytes) intended for each block
  !>  @param [in]  blockSizeLimit     the maximum block size for the kernel, use 0 for no limit
  !>  @param [in]  flags            Extra flags for occupancy calculation (only default supported)
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size gridDim x blockDim >= 2^32.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipModuleOccupancyMaxPotentialBlockSizeWithFlags
    function hipModuleOccupancyMaxPotentialBlockSizeWithFlags_(gridSize,blockSize,f, &
        dynSharedMemPerBlk,blockSizeLimit,flags) &
        bind(c, name="hipModuleOccupancyMaxPotentialBlockSizeWithFlags")
      import
      implicit none
      integer(c_int) :: hipModuleOccupancyMaxPotentialBlockSizeWithFlags_
      type(c_ptr),value :: gridSize
      type(c_ptr),value :: blockSize
      type(c_ptr),value :: f
      integer(c_size_t),value :: dynSharedMemPerBlk
      integer(c_int),value :: blockSizeLimit
      integer(c_int),value :: flags
    end function

    module procedure hipModuleOccupancyMaxPotentialBlockSizeWithFlags_typed
  end interface
#endif

  !>  @brief Returns occupancy for a device function.
  !>
  !>  @param [out] numBlocks        Returned occupancy
  !>  @param [in]  f                Kernel function (hipFunction) for which occupancy is calculated
  !>  @param [in]  blockSize        Block size the kernel is intended to be launched with
  !>  @param [in]  dynSharedMemPerBlk Dynamic shared memory usage (in bytes) intended for each block
  !>  @returns  `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipModuleOccupancyMaxActiveBlocksPerMultiprocessor
    function hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_(numBlocks,f,blockSize, &
        dynSharedMemPerBlk) &
        bind(c, name="hipModuleOccupancyMaxActiveBlocksPerMultiprocessor")
      import
      implicit none
      integer(c_int) :: hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_
      type(c_ptr),value :: numBlocks
      type(c_ptr),value :: f
      integer(c_int),value :: blockSize
      integer(c_size_t),value :: dynSharedMemPerBlk
    end function

    module procedure hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_typed
  end interface
#endif

  !>  @brief Returns occupancy for a device function.
  !>
  !>  @param [out] numBlocks        Returned occupancy
  !>  @param [in]  f                Kernel function(hipFunction_t) for which occupancy is calculated
  !>  @param [in]  blockSize        Block size the kernel is intended to be launched with
  !>  @param [in]  dynSharedMemPerBlk Dynamic shared memory usage (in bytes) intended for each block
  !>  @param [in]  flags            Extra flags for occupancy calculation (only default supported)
  !>  @returns  `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags
    function hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_(numBlocks,f,blockSize, &
        dynSharedMemPerBlk,flags) &
        bind(c, name="hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags")
      import
      implicit none
      integer(c_int) :: hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_
      type(c_ptr),value :: numBlocks
      type(c_ptr),value :: f
      integer(c_int),value :: blockSize
      integer(c_size_t),value :: dynSharedMemPerBlk
      integer(c_int),value :: flags
    end function

    module procedure hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFla_typed
  end interface
#endif

  !>  @brief Returns occupancy for a device function.
  !>
  !>  @param [out] numBlocks        Returned occupancy
  !>  @param [in]  f                Kernel function for which occupancy is calculated
  !>  @param [in]  blockSize        Block size the kernel is intended to be launched with
  !>  @param [in]  dynSharedMemPerBlk Dynamic shared memory usage (in bytes) intended for each block
  !>  @returns  `hipSuccess`, `hipErrorInvalidDeviceFunction`, `hipErrorInvalidValue`
  interface hipOccupancyMaxActiveBlocksPerMultiprocessor
#ifdef USE_CUDA_NAMES
    function hipOccupancyMaxActiveBlocksPerMultiprocessor_(numBlocks,f,blockSize, &
        dynSharedMemPerBlk) &
        bind(c, name="cudaOccupancyMaxActiveBlocksPerMultiprocessor")
#else
    function hipOccupancyMaxActiveBlocksPerMultiprocessor_(numBlocks,f,blockSize, &
        dynSharedMemPerBlk) &
        bind(c, name="hipOccupancyMaxActiveBlocksPerMultiprocessor")
#endif
      import
      implicit none
      integer(c_int) :: hipOccupancyMaxActiveBlocksPerMultiprocessor_
      type(c_ptr),value :: numBlocks
      type(c_funptr),value :: f
      integer(c_int),value :: blockSize
      integer(c_size_t),value :: dynSharedMemPerBlk
    end function

    module procedure hipOccupancyMaxActiveBlocksPerMultiprocessor_typed
  end interface

  !>  @brief Returns occupancy for a device function.
  !>
  !>  @param [out] numBlocks        Returned occupancy
  !>  @param [in]  f                Kernel function for which occupancy is calculated
  !>  @param [in]  blockSize        Block size the kernel is intended to be launched with
  !>  @param [in]  dynSharedMemPerBlk Dynamic shared memory usage (in bytes) intended for each block
  !>  @param [in]  flags            Extra flags for occupancy calculation (currently ignored)
  !>  @returns  `hipSuccess`, `hipErrorInvalidDeviceFunction`, `hipErrorInvalidValue`
  interface hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags
#ifdef USE_CUDA_NAMES
    function hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_(numBlocks,f,blockSize, &
        dynSharedMemPerBlk,flags) &
        bind(c, name="cudaOccupancyMaxActiveBlocksPerMultiprocessorWithFlags")
#else
    function hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_(numBlocks,f,blockSize, &
        dynSharedMemPerBlk,flags) &
        bind(c, name="hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_
      type(c_ptr),value :: numBlocks
      type(c_funptr),value :: f
      integer(c_int),value :: blockSize
      integer(c_size_t),value :: dynSharedMemPerBlk
      integer(c_int),value :: flags
    end function

    module procedure hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_typed
  end interface

  !>  @brief determine the grid and block sizes to achieves maximum occupancy for a kernel
  !>
  !>  @param [out] gridSize           minimum grid size for maximum potential occupancy
  !>  @param [out] blockSize          block size for maximum potential occupancy
  !>  @param [in]  f                  kernel function for which occupancy is calculated
  !>  @param [in]  dynSharedMemPerBlk dynamic shared memory usage (in bytes) intended for each block
  !>  @param [in]  blockSizeLimit     the maximum block size for the kernel, use 0 for no limit
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size gridDim x blockDim >= 2^32.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipOccupancyMaxPotentialBlockSize
    function hipOccupancyMaxPotentialBlockSize_(gridSize,blockSize,f,dynSharedMemPerBlk, &
        blockSizeLimit) &
        bind(c, name="hipOccupancyMaxPotentialBlockSize")
      import
      implicit none
      integer(c_int) :: hipOccupancyMaxPotentialBlockSize_
      type(c_ptr),value :: gridSize
      type(c_ptr),value :: blockSize
      type(c_funptr),value :: f
      integer(c_size_t),value :: dynSharedMemPerBlk
      integer(c_int),value :: blockSizeLimit
    end function

    module procedure hipOccupancyMaxPotentialBlockSize_typed
  end interface
#endif

  !>  @brief Returns dynamic shared memory available per block when launching numBlocks blocks on
  !>  SM.
  !>
  !>  @ingroup Occupancy
  !>  Returns in \p *dynamicSmemSize the maximum size of dynamic shared memory /
  !>  to allow numBlocks blocks per SM.
  !>
  !>  @param [out] dynamicSmemSize Returned maximum dynamic shared memory.
  !>  @param [in]  f               Kernel function for which occupancy is calculated.
  !>  @param [in]  numBlocks       Number of blocks to fit on SM
  !>  @param [in]  blockSize       Size of the block
  !>
  !>  @return `hipSuccess`, `hipErrorInvalidDevice`, `hipErrorInvalidDeviceFunction`,
  !>  `hipErrorInvalidValue`,
  !>  `hipErrorUnknown`
  interface hipOccupancyAvailableDynamicSMemPerBlock
#ifdef USE_CUDA_NAMES
    function hipOccupancyAvailableDynamicSMemPerBlock_(dynamicSmemSize,f,numBlocks,blockSize) &
        bind(c, name="cudaOccupancyAvailableDynamicSMemPerBlock")
#else
    function hipOccupancyAvailableDynamicSMemPerBlock_(dynamicSmemSize,f,numBlocks,blockSize) &
        bind(c, name="hipOccupancyAvailableDynamicSMemPerBlock")
#endif
      import
      implicit none
      integer(c_int) :: hipOccupancyAvailableDynamicSMemPerBlock_
      type(c_ptr),value :: dynamicSmemSize
      type(c_funptr),value :: f
      integer(c_int),value :: numBlocks
      integer(c_int),value :: blockSize
    end function

    module procedure hipOccupancyAvailableDynamicSMemPerBlock_typed
  end interface

  !>  @brief determines the amount of active kernel clusters can co-exist at the same time in a
  !>  device
  !>
  !>  @param [out] numClusters the amount of clusters
  !>  @param [in]  f           kernel function for which occupancy is calculated
  !>  @param [in]  config      pointer to the kernel launch configuration structure
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDeviceFunction`, hipErrorInvalidClusterSize,
  !>           `hipErrorInvalidValue`
  interface hipOccupancyMaxActiveClusters
#ifdef USE_CUDA_NAMES
    function hipOccupancyMaxActiveClusters_(numClusters,f,config) &
        bind(c, name="cudaOccupancyMaxActiveClusters")
#else
    function hipOccupancyMaxActiveClusters_(numClusters,f,config) &
        bind(c, name="hipOccupancyMaxActiveClusters")
#endif
      import
      implicit none
      integer(c_int) :: hipOccupancyMaxActiveClusters_
      type(c_ptr),value :: numClusters
      type(c_funptr),value :: f
      type(hipLaunchConfig_t) :: config
    end function

    module procedure hipOccupancyMaxActiveClusters_typed
  end interface

  !>  @brief returns the maximum cluster size (in number of blocks) that can run on the device
  !>
  !>  @param [out] clusterSize the maximum cluster size
  !>  @param [in]  f           kernel function for which occupancy is calculated
  !>  @param [in]  config      pointer to the kernel launch configuration structure
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidDeviceFunction`, hipErrorInvalidClusterSize,
  !>           `hipErrorInvalidValue`
  interface hipOccupancyMaxPotentialClusterSize
#ifdef USE_CUDA_NAMES
    function hipOccupancyMaxPotentialClusterSize_(clusterSize,f,config) &
        bind(c, name="cudaOccupancyMaxPotentialClusterSize")
#else
    function hipOccupancyMaxPotentialClusterSize_(clusterSize,f,config) &
        bind(c, name="hipOccupancyMaxPotentialClusterSize")
#endif
      import
      implicit none
      integer(c_int) :: hipOccupancyMaxPotentialClusterSize_
      type(c_ptr),value :: clusterSize
      type(c_funptr),value :: f
      type(hipLaunchConfig_t) :: config
    end function

    module procedure hipOccupancyMaxPotentialClusterSize_typed
  end interface

  !>  @brief Start recording of profiling information [Deprecated]
  !>  When using this API, start the profiler with profiling disabled.  (--startdisabled)
  !>  @returns  `hipErrorNotSupported`
  !>  @warning hipProfilerStart API is deprecated, use roctracer/rocTX instead.
  interface hipProfilerStart
#ifdef USE_CUDA_NAMES
    function hipProfilerStart_() bind(c, name="cudaProfilerStart")
#else
    function hipProfilerStart_() bind(c, name="hipProfilerStart")
#endif
      import
      implicit none
      integer(c_int) :: hipProfilerStart_
    end function
  end interface

  !>  @brief Stop recording of profiling information [Deprecated]
  !>  When using this API, start the profiler with profiling disabled.  (--startdisabled)
  !>  @returns  `hipErrorNotSupported`
  !>  @warning  hipProfilerStart API is deprecated, use roctracer/rocTX instead.
  interface hipProfilerStop
#ifdef USE_CUDA_NAMES
    function hipProfilerStop_() bind(c, name="cudaProfilerStop")
#else
    function hipProfilerStop_() bind(c, name="hipProfilerStop")
#endif
      import
      implicit none
      integer(c_int) :: hipProfilerStop_
    end function
  end interface

  !> @ingroup Clang
  !>
  !>
  !>
  !>
  !>
  !> -------------------------------------------------------------------------------------------------
  !> -------------------------------------------------------------------------------------------------
  !>  @brief Configure a kernel launch.
  !>
  !>  @param [in] gridDim   grid dimension specified as multiple of blockDim.
  !>  @param [in] blockDim  block dimensions specified in work-items
  !>  @param [in] sharedMem Amount of dynamic shared memory to allocate for this kernel. The
  !>  HIP-Clang compiler provides support for extern shared declarations.
  !>  @param [in] stream Stream where the kernel should be dispatched. May be 0, in which case the
  !>  default stream is used with associated synchronization rules.
  !>
  !>  Please note, HIP does not support kernel launch with total work items defined in dimension
  !>  with
  !>  size gridDim x blockDim >= 2^32.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipConfigureCall
    function hipConfigureCall_(gridDim,blockDim,sharedMem,stream) bind(c, name="hipConfigureCall")
      import
      implicit none
      integer(c_int) :: hipConfigureCall_
      type(dim3),value :: gridDim
      type(dim3),value :: blockDim
      integer(c_size_t),value :: sharedMem
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>  @brief Set a kernel argument.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
  !>
  !>  @param [in] arg    Pointer the argument in host memory.
  !>  @param [in] size   Size of the argument.
  !>  @param [in] offset Offset of the argument on the argument stack.
#ifndef USE_CUDA_NAMES
  interface hipSetupArgument
    function hipSetupArgument_(arg,mySize,offset) bind(c, name="hipSetupArgument")
      import
      implicit none
      integer(c_int) :: hipSetupArgument_
      type(c_ptr),value :: arg
      integer(c_size_t),value :: mySize
      integer(c_size_t),value :: offset
    end function
  end interface
#endif

  !>  @brief Launch a kernel.
  !>
  !>  @param [in] func Kernel to launch.
  !>
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipLaunchByPtr
    function hipLaunchByPtr_(func) bind(c, name="hipLaunchByPtr")
      import
      implicit none
      integer(c_int) :: hipLaunchByPtr_
      type(c_ptr),value :: func
    end function
  end interface
#endif

  !>  @brief C compliant kernel launch API
  !>
  !>  @param [in] function_address - Kernel stub function pointer.
  !>  @param [in] numBlocks - Number of blocks.
  !>  @param [in] dimBlocks - Dimension of a block
  !>  @param [in] args - Pointer of arguments passed to the kernel. If the kernel has multiple
  !>  parameters, 'args' should be array of pointers, each points the corresponding argument.
  !>  @param [in] sharedMemBytes - Amount of dynamic shared memory to allocate for this kernel. The
  !>  HIP-Clang compiler provides support for extern shared declarations.
  !>  @param [in] stream - Stream where the kernel should be dispatched.  May be 0, in which case th
  !>   default stream is used with associated synchronization rules.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipLaunchKernel_(function_address,numBlocks,dimBlocks,args,sharedMemBytes,stream) &
        bind(c, name="cudaLaunchKernel")
#else
    function hipLaunchKernel_(function_address,numBlocks,dimBlocks,args,sharedMemBytes,stream) &
        bind(c, name="hipLaunchKernel")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchKernel_
      type(c_ptr),value :: function_address
      type(dim3),value :: numBlocks
      type(dim3),value :: dimBlocks
      type(c_ptr),value :: args
      integer(c_size_t),value :: sharedMemBytes
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipLaunchKernel

    module procedure hipLaunchKernel_opt
  end interface

  !>  @brief Enqueues a host function call in a stream.
  !>
  !>  @param [in] stream - The stream to enqueue work in.
  !>  @param [in] fn - The function to call once enqueued preceeding operations are complete.
  !>  @param [in] userData - User-specified data to be passed to the function.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidResourceHandle`, `hipErrorInvalidValue`,
  !>  `hipErrorNotSupported`
  !>
  !>  The host function to call in this API will be executed after the preceding operations in
  !>  the stream are complete. The function is a blocking operation that blocks operations in the
  !>  stream that follow it, until the function is returned.
  !>  Event synchronization and internal callback functions make sure enqueued operations will
  !>  execute in order, in the stream.
  !>
  !>  The host function must not make any HIP API calls. The host function is non-reentrant. It must
  !>  not perform sychronization with any operation that may depend on other processing execution
  !>  but is not enqueued to run earlier in the stream.
  !>
  !>  Host functions that are enqueued respectively in different non-blocking streams can run
  !>  concurrently.
  !>
  !>  @warning  This API is marked as beta, meaning, while this is feature complete,
  !>  it is still open to changes and may have outstanding issues.
  interface hipLaunchHostFunc
#ifdef USE_CUDA_NAMES
    function hipLaunchHostFunc_(stream,fn,userData) bind(c, name="cudaLaunchHostFunc")
#else
    function hipLaunchHostFunc_(stream,fn,userData) bind(c, name="hipLaunchHostFunc")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchHostFunc_
      type(c_ptr),value :: stream
      type(c_funptr),value :: fn
      type(c_ptr),value :: userData
    end function
  end interface

  !>  Copies memory for 2D arrays.
  !>
  !>  @param pCopy - Parameters for the memory copy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipDrvMemcpy2DUnaligned
    function hipDrvMemcpy2DUnaligned_(pCopy) bind(c, name="hipDrvMemcpy2DUnaligned")
      import
      implicit none
      integer(c_int) :: hipDrvMemcpy2DUnaligned_
      type(hip_Memcpy2D) :: pCopy
    end function
  end interface
#endif

  !>  @brief Launches kernel from the pointer address, with arguments and shared memory on stream.
  !>
  !>  @param [in] function_address - Pointer to the Kernel to launch.
  !>  @param [in] numBlocks -  Number of blocks.
  !>  @param [in] dimBlocks - Dimension of a block.
  !>  @param [in] args - Pointer of arguments passed to the kernel. If the kernel has multiple
  !>  parameters, 'args' should be array of pointers, each points the corresponding argument.
  !>  @param [in] sharedMemBytes - Amount of dynamic shared memory to allocate for this kernel.
  !>  HIP-Clang compiler provides support for extern shared declarations.
  !>  @param [in] stream - Stream where the kernel should be dispatched.
  !>  May be 0, in which case the default stream is used with associated synchronization rules.
  !>  @param [in] startEvent - If non-null, specified event will be updated to track the start time
  !>  of
  !>  the kernel launch. The event must be created before calling this API.
  !>  @param [in] stopEvent - If non-null, specified event will be updated to track the stop time of
  !>  the kernel launch. The event must be created before calling this API.
  !>  @param [in] flags - The value of hipExtAnyOrderLaunch, signifies if kernel can be
  !>  launched in any order.
  !>  @returns `hipSuccess`, `hipErrorNotInitialized`, `hipErrorInvalidValue`.
#ifndef USE_CUDA_NAMES
  interface
    function hipExtLaunchKernel_(function_address,numBlocks,dimBlocks,args,sharedMemBytes,stream, &
        startEvent,stopEvent,flags) &
        bind(c, name="hipExtLaunchKernel")
      import
      implicit none
      integer(c_int) :: hipExtLaunchKernel_
      type(c_ptr),value :: function_address
      type(dim3),value :: numBlocks
      type(dim3),value :: dimBlocks
      type(c_ptr),value :: args
      integer(c_size_t),value :: sharedMemBytes
      type(c_ptr),value :: stream
      type(c_ptr),value :: startEvent
      type(c_ptr),value :: stopEvent
      integer(c_int),value :: flags
    end function
  end interface

  interface hipExtLaunchKernel

    module procedure hipExtLaunchKernel_opt
  end interface
#endif

  !>  @brief Creates a texture object.
  !>
  !>  @param [out] pTexObject  pointer to the texture object to create
  !>  @param [in] pResDesc  pointer to resource descriptor
  !>  @param [in] pTexDesc  pointer to texture descriptor
  !>  @param [in] pResViewDesc  pointer to resource view descriptor
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`, `hipErrorOutOfMemory`
  !>
  !>  @note 3D linear filter isn't supported on GFX90A boards, on which the API @p
  !>  hipCreateTextureObject will return hipErrorNotSupported.
  interface hipCreateTextureObject
#ifdef USE_CUDA_NAMES
    function hipCreateTextureObject_(pTexObject,pResDesc,pTexDesc,pResViewDesc) &
        bind(c, name="cudaCreateTextureObject")
#else
    function hipCreateTextureObject_(pTexObject,pResDesc,pTexDesc,pResViewDesc) &
        bind(c, name="hipCreateTextureObject")
#endif
      import
      implicit none
      integer(c_int) :: hipCreateTextureObject_
      type(c_ptr) :: pTexObject
      type(hipResourceDesc) :: pResDesc
      type(hipTextureDesc) :: pTexDesc
      type(hipResourceViewDesc) :: pResViewDesc
    end function
  end interface

  !>  @brief Destroys a texture object.
  !>
  !>  @param [in] textureObject  texture object to destroy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipDestroyTextureObject
#ifdef USE_CUDA_NAMES
    function hipDestroyTextureObject_(textureObject) bind(c, name="cudaDestroyTextureObject")
#else
    function hipDestroyTextureObject_(textureObject) bind(c, name="hipDestroyTextureObject")
#endif
      import
      implicit none
      integer(c_int) :: hipDestroyTextureObject_
      type(c_ptr),value :: textureObject
    end function
  end interface

  !>  @brief Gets the channel descriptor in an array.
  !>
  !>  @param [in] desc  pointer to channel format descriptor
  !>  @param [out] array  memory array on the device
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGetChannelDesc
#ifdef USE_CUDA_NAMES
    function hipGetChannelDesc_(desc,array) bind(c, name="cudaGetChannelDesc")
#else
    function hipGetChannelDesc_(desc,array) bind(c, name="hipGetChannelDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipGetChannelDesc_
      type(hipChannelFormatDesc) :: desc
      type(c_ptr),value :: array
    end function
  end interface

  !>  @brief Gets resource descriptor for the texture object.
  !>
  !>  @param [out] pResDesc  pointer to resource descriptor
  !>  @param [in] textureObject  texture object
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGetTextureObjectResourceDesc
#ifdef USE_CUDA_NAMES
    function hipGetTextureObjectResourceDesc_(pResDesc,textureObject) &
        bind(c, name="cudaGetTextureObjectResourceDesc")
#else
    function hipGetTextureObjectResourceDesc_(pResDesc,textureObject) &
        bind(c, name="hipGetTextureObjectResourceDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipGetTextureObjectResourceDesc_
      type(hipResourceDesc) :: pResDesc
      type(c_ptr),value :: textureObject
    end function
  end interface

  !>  @brief Gets resource view descriptor for the texture object.
  !>
  !>  @param [out] pResViewDesc  pointer to resource view descriptor
  !>  @param [in] textureObject  texture object
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGetTextureObjectResourceViewDesc
#ifdef USE_CUDA_NAMES
    function hipGetTextureObjectResourceViewDesc_(pResViewDesc,textureObject) &
        bind(c, name="cudaGetTextureObjectResourceViewDesc")
#else
    function hipGetTextureObjectResourceViewDesc_(pResViewDesc,textureObject) &
        bind(c, name="hipGetTextureObjectResourceViewDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipGetTextureObjectResourceViewDesc_
      type(hipResourceViewDesc) :: pResViewDesc
      type(c_ptr),value :: textureObject
    end function
  end interface

  !>  @brief Gets texture descriptor for the texture object.
  !>
  !>  @param [out] pTexDesc  pointer to texture descriptor
  !>  @param [in] textureObject  texture object
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGetTextureObjectTextureDesc
#ifdef USE_CUDA_NAMES
    function hipGetTextureObjectTextureDesc_(pTexDesc,textureObject) &
        bind(c, name="cudaGetTextureObjectTextureDesc")
#else
    function hipGetTextureObjectTextureDesc_(pTexDesc,textureObject) &
        bind(c, name="hipGetTextureObjectTextureDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipGetTextureObjectTextureDesc_
      type(hipTextureDesc) :: pTexDesc
      type(c_ptr),value :: textureObject
    end function
  end interface

  !>  @brief Creates a texture object.
  !>
  !>  @param [out] pTexObject  pointer to texture object to create
  !>  @param [in] pResDesc  pointer to resource descriptor
  !>  @param [in] pTexDesc  pointer to texture descriptor
  !>  @param [in] pResViewDesc  pointer to resource view descriptor
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipTexObjectCreate
#ifdef USE_CUDA_NAMES
    function hipTexObjectCreate_(pTexObject,pResDesc,pTexDesc,pResViewDesc) &
        bind(c, name="cuTexObjectCreate")
#else
    function hipTexObjectCreate_(pTexObject,pResDesc,pTexDesc,pResViewDesc) &
        bind(c, name="hipTexObjectCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipTexObjectCreate_
      type(c_ptr) :: pTexObject
      type(HIP_RESOURCE_DESC) :: pResDesc
      type(HIP_TEXTURE_DESC) :: pTexDesc
      type(HIP_RESOURCE_VIEW_DESC) :: pResViewDesc
    end function
  end interface

  !>  @brief Destroys a texture object.
  !>
  !>  @param [in] texObject  texture object to destroy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipTexObjectDestroy
#ifdef USE_CUDA_NAMES
    function hipTexObjectDestroy_(texObject) bind(c, name="cuTexObjectDestroy")
#else
    function hipTexObjectDestroy_(texObject) bind(c, name="hipTexObjectDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipTexObjectDestroy_
      type(c_ptr),value :: texObject
    end function
  end interface

  !>  @brief Gets resource descriptor of a texture object.
  !>
  !>  @param [out] pResDesc  pointer to resource descriptor
  !>  @param [in] texObject  texture object
  !>
  !>  @returns `hipSuccess`, `hipErrorNotSupported`, `hipErrorInvalidValue`
  interface hipTexObjectGetResourceDesc
#ifdef USE_CUDA_NAMES
    function hipTexObjectGetResourceDesc_(pResDesc,texObject) &
        bind(c, name="cuTexObjectGetResourceDesc")
#else
    function hipTexObjectGetResourceDesc_(pResDesc,texObject) &
        bind(c, name="hipTexObjectGetResourceDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipTexObjectGetResourceDesc_
      type(HIP_RESOURCE_DESC) :: pResDesc
      type(c_ptr),value :: texObject
    end function
  end interface

  !>  @brief Gets resource view descriptor of a texture object.
  !>
  !>  @param [out] pResViewDesc  pointer to resource view descriptor
  !>  @param [in] texObject  texture object
  !>
  !>  @returns `hipSuccess`, `hipErrorNotSupported`, `hipErrorInvalidValue`
  interface hipTexObjectGetResourceViewDesc
#ifdef USE_CUDA_NAMES
    function hipTexObjectGetResourceViewDesc_(pResViewDesc,texObject) &
        bind(c, name="cuTexObjectGetResourceViewDesc")
#else
    function hipTexObjectGetResourceViewDesc_(pResViewDesc,texObject) &
        bind(c, name="hipTexObjectGetResourceViewDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipTexObjectGetResourceViewDesc_
      type(HIP_RESOURCE_VIEW_DESC) :: pResViewDesc
      type(c_ptr),value :: texObject
    end function
  end interface

  !>  @brief Gets texture descriptor of a texture object.
  !>
  !>  @param [out] pTexDesc  pointer to texture descriptor
  !>  @param [in] texObject  texture object
  !>
  !>  @returns `hipSuccess`, `hipErrorNotSupported`, `hipErrorInvalidValue`
  interface hipTexObjectGetTextureDesc
#ifdef USE_CUDA_NAMES
    function hipTexObjectGetTextureDesc_(pTexDesc,texObject) &
        bind(c, name="cuTexObjectGetTextureDesc")
#else
    function hipTexObjectGetTextureDesc_(pTexDesc,texObject) &
        bind(c, name="hipTexObjectGetTextureDesc")
#endif
      import
      implicit none
      integer(c_int) :: hipTexObjectGetTextureDesc_
      type(HIP_TEXTURE_DESC) :: pTexDesc
      type(c_ptr),value :: texObject
    end function
  end interface

  !>  @brief Allocate a mipmapped array on the device.
  !>
  !>  @param[out] mipmappedArray - Pointer to allocated mipmapped array in device memory
  !>  @param[in] desc - Requested channel format
  !>  @param[in] extent - Requested allocation size (width field in elements)
  !>  @param[in] numLevels - Number of mipmap levels to allocate
  !>  @param[in] flags - Flags for extensions
  !>
  !>  @return `hipSuccess`, `hipErrorInvalidValue`, `hipErrorMemoryAllocation`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMallocMipmappedArray
#ifdef USE_CUDA_NAMES
    function hipMallocMipmappedArray_(mipmappedArray,desc,extent,numLevels,flags) &
        bind(c, name="cudaMallocMipmappedArray")
#else
    function hipMallocMipmappedArray_(mipmappedArray,desc,extent,numLevels,flags) &
        bind(c, name="hipMallocMipmappedArray")
#endif
      import
      implicit none
      integer(c_int) :: hipMallocMipmappedArray_
      type(c_ptr) :: mipmappedArray
      type(hipChannelFormatDesc) :: desc
      type(hipExtent),value :: extent
      integer(c_int),value :: numLevels
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Frees a mipmapped array on the device.
  !>
  !>  @param[in] mipmappedArray - Pointer to mipmapped array to free
  !>
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipFreeMipmappedArray
#ifdef USE_CUDA_NAMES
    function hipFreeMipmappedArray_(mipmappedArray) bind(c, name="cudaFreeMipmappedArray")
#else
    function hipFreeMipmappedArray_(mipmappedArray) bind(c, name="hipFreeMipmappedArray")
#endif
      import
      implicit none
      integer(c_int) :: hipFreeMipmappedArray_
      type(c_ptr),value :: mipmappedArray
    end function
  end interface

  !>  @brief Gets a mipmap level of a HIP mipmapped array.
  !>
  !>  @param[out] levelArray - Returned mipmap level HIP array
  !>  @param[in] mipmappedArray - HIP mipmapped array
  !>  @param[in] level - Mipmap level
  !>
  !>  @return `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipGetMipmappedArrayLevel
#ifdef USE_CUDA_NAMES
    function hipGetMipmappedArrayLevel_(levelArray,mipmappedArray,level) &
        bind(c, name="cudaGetMipmappedArrayLevel")
#else
    function hipGetMipmappedArrayLevel_(levelArray,mipmappedArray,level) &
        bind(c, name="hipGetMipmappedArrayLevel")
#endif
      import
      implicit none
      integer(c_int) :: hipGetMipmappedArrayLevel_
      type(c_ptr) :: levelArray
      type(c_ptr),value :: mipmappedArray
      integer(c_int),value :: level
    end function
  end interface

  !>  @brief Create a mipmapped array.
  !>
  !>  @param [out] pHandle  pointer to mipmapped array
  !>  @param [in] pMipmappedArrayDesc  mipmapped array descriptor
  !>  @param [in] numMipmapLevels  mipmap level
  !>
  !>  @returns `hipSuccess`, `hipErrorNotSupported`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMipmappedArrayCreate
#ifdef USE_CUDA_NAMES
    function hipMipmappedArrayCreate_(pHandle,pMipmappedArrayDesc,numMipmapLevels) &
        bind(c, name="cuMipmappedArrayCreate")
#else
    function hipMipmappedArrayCreate_(pHandle,pMipmappedArrayDesc,numMipmapLevels) &
        bind(c, name="hipMipmappedArrayCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipMipmappedArrayCreate_
      type(c_ptr) :: pHandle
      type(HIP_ARRAY3D_DESCRIPTOR) :: pMipmappedArrayDesc
      integer(c_int),value :: numMipmapLevels
    end function
  end interface

  !>  @brief Destroy a mipmapped array.
  !>
  !>  @param [out] hMipmappedArray  pointer to mipmapped array to destroy
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMipmappedArrayDestroy
#ifdef USE_CUDA_NAMES
    function hipMipmappedArrayDestroy_(hMipmappedArray) bind(c, name="cuMipmappedArrayDestroy")
#else
    function hipMipmappedArrayDestroy_(hMipmappedArray) bind(c, name="hipMipmappedArrayDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipMipmappedArrayDestroy_
      type(c_ptr),value :: hMipmappedArray
    end function
  end interface

  !>  @brief Get a mipmapped array on a mipmapped level.
  !>
  !>  @param [in] pLevelArray Pointer of array
  !>  @param [out] hMipMappedArray Pointer of mipmapped array on the requested mipmap level
  !>  @param [out] level  Mipmap level
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMipmappedArrayGetLevel
#ifdef USE_CUDA_NAMES
    function hipMipmappedArrayGetLevel_(pLevelArray,hMipMappedArray,level) &
        bind(c, name="cuMipmappedArrayGetLevel")
#else
    function hipMipmappedArrayGetLevel_(pLevelArray,hMipMappedArray,level) &
        bind(c, name="hipMipmappedArrayGetLevel")
#endif
      import
      implicit none
      integer(c_int) :: hipMipmappedArrayGetLevel_
      type(c_ptr) :: pLevelArray
      type(c_ptr),value :: hMipMappedArray
      integer(c_int),value :: level
    end function
  end interface

  !>  @brief  Binds a mipmapped array to a texture [Deprecated]
  !>
  !>  @param [in] tex  pointer to the texture reference to bind
  !>  @param [in] mipmappedArray memory mipmapped array on the device
  !>  @param [in] desc  opointer to the channel format
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipBindTextureToMipmappedArray
    function hipBindTextureToMipmappedArray_(tex,mipmappedArray,desc) &
        bind(c, name="hipBindTextureToMipmappedArray")
      import
      implicit none
      integer(c_int) :: hipBindTextureToMipmappedArray_
      type(textureReference) :: tex
      type(c_ptr),value :: mipmappedArray
      type(hipChannelFormatDesc) :: desc
    end function
  end interface
#endif

  !>  @brief Gets the texture reference related with the symbol [Deprecated]
  !>
  !>  @param [out] texref  texture reference
  !>  @param [in] symbol  pointer to the symbol related with the texture for the reference
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipGetTextureReference
    function hipGetTextureReference_(texref,symbol) bind(c, name="hipGetTextureReference")
      import
      implicit none
      integer(c_int) :: hipGetTextureReference_
      type(c_ptr) :: texref
      type(c_ptr),value :: symbol
    end function
  end interface
#endif

  !>  @brief Gets the border color used by a texture reference [Deprecated]
  !>
  !>  @param [out] pBorderColor  Returned Type and Value of RGBA color.
  !>  @param [in] texRef  Texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>  @warning This API is deprecated.
  interface hipTexRefGetBorderColor
#ifdef USE_CUDA_NAMES
    function hipTexRefGetBorderColor_(pBorderColor,texRef) bind(c, name="cuTexRefGetBorderColor")
#else
    function hipTexRefGetBorderColor_(pBorderColor,texRef) bind(c, name="hipTexRefGetBorderColor")
#endif
      import
      implicit none
      integer(c_int) :: hipTexRefGetBorderColor_
      type(c_ptr),value :: pBorderColor
      type(textureReference) :: texRef
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipTexRefGetBorderColor_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipTexRefGetBorderColor_rank_0,&
      hipTexRefGetBorderColor_rank_1
#endif
#endif
  end interface

  !>  @brief Gets the array bound to a texture reference [Deprecated]
  !>
  !>
  !>  @param [in] pArray  Returned array.
  !>  @param [in] texRef  texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>  @warning This API is deprecated.
  interface hipTexRefGetArray
#ifdef USE_CUDA_NAMES
    function hipTexRefGetArray_(pArray,texRef) bind(c, name="cuTexRefGetArray")
#else
    function hipTexRefGetArray_(pArray,texRef) bind(c, name="hipTexRefGetArray")
#endif
      import
      implicit none
      integer(c_int) :: hipTexRefGetArray_
      type(c_ptr) :: pArray
      type(textureReference) :: texRef
    end function
  end interface

  !>  @brief Sets address mode for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  texture reference.
  !>  @param [in] dim  Dimension of the texture.
  !>  @param [in] am  Value of the texture address mode.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetAddressMode
    function hipTexRefSetAddressMode_(texRef,dim,am) bind(c, name="hipTexRefSetAddressMode")
      import
      implicit none
      integer(c_int) :: hipTexRefSetAddressMode_
      type(textureReference) :: texRef
      integer(c_int),value :: dim
      integer(c_int),value :: am
    end function
  end interface
#endif

  !>  @brief Binds an array as a texture reference [Deprecated]
  !>
  !>  @param [in] tex  Pointer texture reference.
  !>  @param [in] array  Array to bind.
  !>  @param [in] flags  Flags should be set as HIP_TRSA_OVERRIDE_FORMAT, as a valid value.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetArray
    function hipTexRefSetArray_(tex,array,flags) bind(c, name="hipTexRefSetArray")
      import
      implicit none
      integer(c_int) :: hipTexRefSetArray_
      type(textureReference) :: tex
      type(c_ptr),value :: array
      integer(c_int),value :: flags
    end function
  end interface
#endif

  !>  @brief Set filter mode for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer texture reference.
  !>  @param [in] fm  Value of texture filter mode.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetFilterMode
    function hipTexRefSetFilterMode_(texRef,fm) bind(c, name="hipTexRefSetFilterMode")
      import
      implicit none
      integer(c_int) :: hipTexRefSetFilterMode_
      type(textureReference) :: texRef
      integer(c_int),value :: fm
    end function
  end interface
#endif

  !>  @brief Set flags for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer texture reference.
  !>  @param [in] Flags  Value of flags.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetFlags
    function hipTexRefSetFlags_(texRef,Flags) bind(c, name="hipTexRefSetFlags")
      import
      implicit none
      integer(c_int) :: hipTexRefSetFlags_
      type(textureReference) :: texRef
      integer(c_int),value :: Flags
    end function
  end interface
#endif

  !>  @brief Set format for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer texture reference.
  !>  @param [in] fmt  Value of format.
  !>  @param [in] NumPackedComponents  Number of components per array.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetFormat
    function hipTexRefSetFormat_(texRef,fmt,NumPackedComponents) bind(c, name="hipTexRefSetFormat")
      import
      implicit none
      integer(c_int) :: hipTexRefSetFormat_
      type(textureReference) :: texRef
      integer(c_int),value :: fmt
      integer(c_int),value :: NumPackedComponents
    end function
  end interface
#endif

  !>  @brief Binds a memory area to a texture [Deprecated]
  !>
  !>  @param [in] offset  Offset in bytes.
  !>  @param [in] tex  Texture to bind.
  !>  @param [in] devPtr  Pointer of memory on the device.
  !>  @param [in] desc  Pointer of channel format descriptor.
  !>  @param [in] size  Size of memory in bites.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipBindTexture
    function hipBindTexture_(offset,tex,devPtr,desc,mySize) bind(c, name="hipBindTexture")
      import
      implicit none
      integer(c_int) :: hipBindTexture_
      type(c_ptr),value :: offset
      type(textureReference) :: tex
      type(c_ptr),value :: devPtr
      type(hipChannelFormatDesc) :: desc
      integer(c_size_t),value :: mySize
    end function

    module procedure hipBindTexture_typed
  end interface
#endif

  !>  @brief Binds a 2D memory area to a texture [Deprecated]
  !>
  !>  @param [in] offset  Offset in bytes.
  !>  @param [in] tex  Texture to bind.
  !>  @param [in] devPtr  Pointer of 2D memory area on the device.
  !>  @param [in] desc  Pointer of channel format descriptor.
  !>  @param [in] width  Width in texel units.
  !>  @param [in] height  Height in texel units.
  !>  @param [in] pitch  Pitch in bytes.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipBindTexture2D
    function hipBindTexture2D_(offset,tex,devPtr,desc,width,height,pitch) &
        bind(c, name="hipBindTexture2D")
      import
      implicit none
      integer(c_int) :: hipBindTexture2D_
      type(c_ptr),value :: offset
      type(textureReference) :: tex
      type(c_ptr),value :: devPtr
      type(hipChannelFormatDesc) :: desc
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_size_t),value :: pitch
    end function

    module procedure hipBindTexture2D_typed
  end interface
#endif

  !>  @brief Binds a memory area to a texture [Deprecated]
  !>
  !>  @param [in] tex  Pointer of texture reference.
  !>  @param [in] array  Array to bind.
  !>  @param [in] desc  Pointer of channel format descriptor.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipBindTextureToArray
    function hipBindTextureToArray_(tex,array,desc) bind(c, name="hipBindTextureToArray")
      import
      implicit none
      integer(c_int) :: hipBindTextureToArray_
      type(textureReference) :: tex
      type(c_ptr),value :: array
      type(hipChannelFormatDesc) :: desc
    end function
  end interface
#endif

  !>  @brief Get the offset of the alignment in a texture [Deprecated]
  !>
  !>  @param [in] offset  Offset in bytes.
  !>  @param [in] texref  Pointer of texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipGetTextureAlignmentOffset
    function hipGetTextureAlignmentOffset_(offset,texref) &
        bind(c, name="hipGetTextureAlignmentOffset")
      import
      implicit none
      integer(c_int) :: hipGetTextureAlignmentOffset_
      type(c_ptr),value :: offset
      type(textureReference) :: texref
    end function

    module procedure hipGetTextureAlignmentOffset_typed
  end interface
#endif

  !>  @brief Unbinds a texture [Deprecated]
  !>
  !>  @param [in] tex  Texture to unbind.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipUnbindTexture
    function hipUnbindTexture_(tex) bind(c, name="hipUnbindTexture")
      import
      implicit none
      integer(c_int) :: hipUnbindTexture_
      type(textureReference) :: tex
    end function
  end interface
#endif

  !>  @brief Gets the address for a texture reference [Deprecated]
  !>
  !>  @param [out] dev_ptr  Pointer of device address.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetAddress
    function hipTexRefGetAddress_(dev_ptr,texRef) bind(c, name="hipTexRefGetAddress")
      import
      implicit none
      integer(c_int) :: hipTexRefGetAddress_
      type(c_ptr) :: dev_ptr
      type(textureReference) :: texRef
    end function
  end interface
#endif

  !>  @brief Gets the address mode for a texture reference [Deprecated]
  !>
  !>  @param [out] pam  Pointer of address mode.
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] dim  Dimension.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetAddressMode
    function hipTexRefGetAddressMode_(pam,texRef,dim) bind(c, name="hipTexRefGetAddressMode")
      import
      implicit none
      integer(c_int) :: hipTexRefGetAddressMode_
      type(c_ptr),value :: pam
      type(textureReference) :: texRef
      integer(c_int),value :: dim
    end function

    module procedure hipTexRefGetAddressMode_typed
  end interface
#endif

  !>  @brief Gets filter mode for a texture reference [Deprecated]
  !>
  !>  @param [out] pfm  Pointer of filter mode.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetFilterMode
    function hipTexRefGetFilterMode_(pfm,texRef) bind(c, name="hipTexRefGetFilterMode")
      import
      implicit none
      integer(c_int) :: hipTexRefGetFilterMode_
      type(c_ptr),value :: pfm
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetFilterMode_typed
  end interface
#endif

  !>  @brief Gets flags for a texture reference [Deprecated]
  !>
  !>  @param [out] pFlags  Pointer of flags.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetFlags
    function hipTexRefGetFlags_(pFlags,texRef) bind(c, name="hipTexRefGetFlags")
      import
      implicit none
      integer(c_int) :: hipTexRefGetFlags_
      type(c_ptr),value :: pFlags
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetFlags_typed
  end interface
#endif

  !>  @brief Gets texture format for a texture reference [Deprecated]
  !>
  !>  @param [out] pFormat  Pointer of the format.
  !>  @param [out] pNumChannels  Pointer of number of channels.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetFormat
    function hipTexRefGetFormat_(pFormat,pNumChannels,texRef) bind(c, name="hipTexRefGetFormat")
      import
      implicit none
      integer(c_int) :: hipTexRefGetFormat_
      type(c_ptr),value :: pFormat
      type(c_ptr),value :: pNumChannels
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetFormat_typed
  end interface
#endif

  !>  @brief Gets the maximum anisotropy for a texture reference [Deprecated]
  !>
  !>  @param [out] pmaxAnsio  Pointer of the maximum anisotropy.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetMaxAnisotropy
    function hipTexRefGetMaxAnisotropy_(pmaxAnsio,texRef) bind(c, name="hipTexRefGetMaxAnisotropy")
      import
      implicit none
      integer(c_int) :: hipTexRefGetMaxAnisotropy_
      type(c_ptr),value :: pmaxAnsio
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetMaxAnisotropy_typed
  end interface
#endif

  !>  @brief Gets the mipmap filter mode for a texture reference [Deprecated]
  !>
  !>  @param [out] pfm  Pointer of the mipmap filter mode.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetMipmapFilterMode
    function hipTexRefGetMipmapFilterMode_(pfm,texRef) bind(c, name="hipTexRefGetMipmapFilterMode")
      import
      implicit none
      integer(c_int) :: hipTexRefGetMipmapFilterMode_
      type(c_ptr),value :: pfm
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetMipmapFilterMode_typed
  end interface
#endif

  !>  @brief Gets the mipmap level bias for a texture reference [Deprecated]
  !>
  !>  @param [out] pbias  Pointer of the mipmap level bias.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetMipmapLevelBias
    function hipTexRefGetMipmapLevelBias_(pbias,texRef) bind(c, name="hipTexRefGetMipmapLevelBias")
      import
      implicit none
      integer(c_int) :: hipTexRefGetMipmapLevelBias_
      type(c_ptr),value :: pbias
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetMipmapLevelBias_typed
  end interface
#endif

  !>  @brief Gets the minimum and maximum mipmap level clamps for a texture reference [Deprecated]
  !>
  !>  @param [out] pminMipmapLevelClamp  Pointer of the minimum mipmap level clamp.
  !>  @param [out] pmaxMipmapLevelClamp  Pointer of the maximum mipmap level clamp.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetMipmapLevelClamp
    function hipTexRefGetMipmapLevelClamp_(pminMipmapLevelClamp,pmaxMipmapLevelClamp,texRef) &
        bind(c, name="hipTexRefGetMipmapLevelClamp")
      import
      implicit none
      integer(c_int) :: hipTexRefGetMipmapLevelClamp_
      type(c_ptr),value :: pminMipmapLevelClamp
      type(c_ptr),value :: pmaxMipmapLevelClamp
      type(textureReference) :: texRef
    end function

    module procedure hipTexRefGetMipmapLevelClamp_typed
  end interface
#endif

  !>  @brief Gets the mipmapped array bound to a texture reference [Deprecated]
  !>
  !>  @param [out] pArray  Pointer of the mipmapped array.
  !>  @param [in] texRef  Pointer of texture reference.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefGetMipMappedArray
    function hipTexRefGetMipMappedArray_(pArray,texRef) bind(c, name="hipTexRefGetMipMappedArray")
      import
      implicit none
      integer(c_int) :: hipTexRefGetMipMappedArray_
      type(c_ptr) :: pArray
      type(textureReference) :: texRef
    end function
  end interface
#endif

  !>  @brief Sets an bound address for a texture reference [Deprecated]
  !>
  !>  @param [out] ByteOffset  Pointer of the offset in bytes.
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] dptr  Pointer of device address to bind.
  !>  @param [in] bytes  Size in bytes.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetAddress
    function hipTexRefSetAddress_(ByteOffset,texRef,dptr,bytes) bind(c, name="hipTexRefSetAddress")
      import
      implicit none
      integer(c_int) :: hipTexRefSetAddress_
      type(c_ptr),value :: ByteOffset
      type(textureReference) :: texRef
      type(c_ptr),value :: dptr
      integer(c_size_t),value :: bytes
    end function

    module procedure hipTexRefSetAddress_typed
  end interface
#endif

  !>  @brief Set a bind an address as a 2D texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] desc  Pointer of array descriptor.
  !>  @param [in] dptr  Pointer of device address to bind.
  !>  @param [in] Pitch  Pitch in bytes.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetAddress2D
    function hipTexRefSetAddress2D_(texRef,desc,dptr,Pitch) bind(c, name="hipTexRefSetAddress2D")
      import
      implicit none
      integer(c_int) :: hipTexRefSetAddress2D_
      type(textureReference) :: texRef
      type(HIP_ARRAY_DESCRIPTOR) :: desc
      type(c_ptr),value :: dptr
      integer(c_size_t),value :: Pitch
    end function
  end interface
#endif

  !>  @brief Sets the maximum anisotropy for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [out] maxAniso  Value of the maximum anisotropy.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetMaxAnisotropy
    function hipTexRefSetMaxAnisotropy_(texRef,maxAniso) bind(c, name="hipTexRefSetMaxAnisotropy")
      import
      implicit none
      integer(c_int) :: hipTexRefSetMaxAnisotropy_
      type(textureReference) :: texRef
      integer(c_int),value :: maxAniso
    end function
  end interface
#endif

  !>  @brief Sets border color for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] pBorderColor  Pointer of border color.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetBorderColor
    function hipTexRefSetBorderColor_(texRef,pBorderColor) bind(c, name="hipTexRefSetBorderColor")
      import
      implicit none
      integer(c_int) :: hipTexRefSetBorderColor_
      type(textureReference) :: texRef
      type(c_ptr),value :: pBorderColor
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipTexRefSetBorderColor_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipTexRefSetBorderColor_rank_0,&
      hipTexRefSetBorderColor_rank_1
#endif
#endif
  end interface
#endif

  !>  @brief Sets mipmap filter mode for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] fm  Value of filter mode.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetMipmapFilterMode
    function hipTexRefSetMipmapFilterMode_(texRef,fm) bind(c, name="hipTexRefSetMipmapFilterMode")
      import
      implicit none
      integer(c_int) :: hipTexRefSetMipmapFilterMode_
      type(textureReference) :: texRef
      integer(c_int),value :: fm
    end function
  end interface
#endif

  !>  @brief Sets mipmap level bias for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] bias  Value of mipmap bias.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetMipmapLevelBias
    function hipTexRefSetMipmapLevelBias_(texRef,bias) bind(c, name="hipTexRefSetMipmapLevelBias")
      import
      implicit none
      integer(c_int) :: hipTexRefSetMipmapLevelBias_
      type(textureReference) :: texRef
      real(c_float),value :: bias
    end function
  end interface
#endif

  !>  @brief Sets mipmap level clamp for a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference.
  !>  @param [in] minMipMapLevelClamp  Value of minimum mipmap level clamp.
  !>  @param [in] maxMipMapLevelClamp  Value of maximum mipmap level clamp.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetMipmapLevelClamp
    function hipTexRefSetMipmapLevelClamp_(texRef,minMipMapLevelClamp,maxMipMapLevelClamp) &
        bind(c, name="hipTexRefSetMipmapLevelClamp")
      import
      implicit none
      integer(c_int) :: hipTexRefSetMipmapLevelClamp_
      type(textureReference) :: texRef
      real(c_float),value :: minMipMapLevelClamp
      real(c_float),value :: maxMipMapLevelClamp
    end function
  end interface
#endif

  !>  @brief Binds mipmapped array to a texture reference [Deprecated]
  !>
  !>  @param [in] texRef  Pointer of texture reference to bind.
  !>  @param [in] mipmappedArray  Pointer of mipmapped array to bind.
  !>  @param [in] Flags  Flags should be set as HIP_TRSA_OVERRIDE_FORMAT, as a valid value.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API is deprecated.
#ifndef USE_CUDA_NAMES
  interface hipTexRefSetMipmappedArray
    function hipTexRefSetMipmappedArray_(texRef,mipmappedArray,Flags) &
        bind(c, name="hipTexRefSetMipmappedArray")
      import
      implicit none
      integer(c_int) :: hipTexRefSetMipmappedArray_
      type(textureReference) :: texRef
      type(hipMipmappedArray) :: mipmappedArray
      integer(c_int),value :: Flags
    end function
  end interface
#endif

  !> @ingroup Callback
  !>
  !>
  !>
  !>  @brief Returns HIP API name by ID.
  !>
  !>  @param [in] id ID of HIP API
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipApiName
    function hipApiName_(id) bind(c, name="hipApiName")
      import
      implicit none
      type(c_ptr) :: hipApiName_
      integer(c_int32_t),value :: id
    end function
  end interface
#endif

  !>  @brief Returns kernel name reference by function name.
  !>
  !>  @param [in] f Name of function
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipKernelNameRef
    function hipKernelNameRef_(f) bind(c, name="hipKernelNameRef")
      import
      implicit none
      type(c_ptr) :: hipKernelNameRef_
      type(c_ptr),value :: f
    end function
  end interface
#endif

  !>  @brief Retrives kernel for a given host pointer, unless stated otherwise.
  !>
  !>  @param [in] hostFunction Pointer of host function.
  !>  @param [in] stream Stream the kernel is executed on.
  !>
  !>  @returns The name of the passed kernel function object, or nullptr.
#ifndef USE_CUDA_NAMES
  interface hipKernelNameRefByPtr
    function hipKernelNameRefByPtr_(hostFunction,stream) bind(c, name="hipKernelNameRefByPtr")
      import
      implicit none
      type(c_ptr) :: hipKernelNameRefByPtr_
      type(c_ptr),value :: hostFunction
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>  @brief Returns device ID on the stream.
  !>
  !>  @param [in] stream Stream of device executed on.
  !>
  !>  @returns The device ID on the stream.
#ifndef USE_CUDA_NAMES
  interface hipGetStreamDeviceId
    function hipGetStreamDeviceId_(stream) bind(c, name="hipGetStreamDeviceId")
      import
      implicit none
      integer(c_int) :: hipGetStreamDeviceId_
      type(c_ptr),value :: stream
    end function
  end interface
#endif

  !>  @brief Begins graph capture on a stream.
  !>
  !>  @param [in] stream - Stream to initiate capture.
  !>  @param [in] mode - Controls the interaction of this capture sequence with other API calls that
  !>  are not safe.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipStreamBeginCapture
#ifdef USE_CUDA_NAMES
    function hipStreamBeginCapture_(stream,mode) bind(c, name="cudaStreamBeginCapture")
#else
    function hipStreamBeginCapture_(stream,mode) bind(c, name="hipStreamBeginCapture")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamBeginCapture_
      type(c_ptr),value :: stream
      integer(c_int),value :: mode
    end function
  end interface

  !>  @brief Begins graph capture on a stream to an existing graph.
  !>
  !>  @param [in] stream - Stream to initiate capture.
  !>  @param [in] graph - Graph to capture into.
  !>  @param [in] dependencies - Dependencies of the first node captured in the stream. Can be NULL
  !>  if
  !>  numDependencies is 0.
  !>  @param [in] dependencyData - Optional array of data associated with each dependency.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] mode - Controls the interaction of this capture sequence with other API calls that
  !> are not safe.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning param "const hipGraphEdgeData* dependencyData" is currently not supported and has to
  !>  be
  !> passed as nullptr. This API is marked as beta, meaning, while this is feature complete, it is
  !> still
  !> open to changes and may have outstanding issues.
  interface
#ifdef USE_CUDA_NAMES
    function hipStreamBeginCaptureToGraph_(stream,graph,dependencies,dependencyData, &
        numDependencies,mode) &
        bind(c, name="cudaStreamBeginCaptureToGraph")
#else
    function hipStreamBeginCaptureToGraph_(stream,graph,dependencies,dependencyData, &
        numDependencies,mode) &
        bind(c, name="hipStreamBeginCaptureToGraph")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamBeginCaptureToGraph_
      type(c_ptr),value :: stream
      type(c_ptr),value :: graph
      type(c_ptr),value :: dependencies
      type(c_ptr),value :: dependencyData
      integer(c_size_t),value :: numDependencies
      integer(c_int),value :: mode
    end function
  end interface

  interface hipStreamBeginCaptureToGraph

    module procedure hipStreamBeginCaptureToGraph_opt
  end interface

  !>  @brief Ends capture on a stream, returning the captured graph.
  !>
  !>  @param [in] stream - Stream to end capture.
  !>  @param [out] pGraph - Captured graph. Set to NULL on every error.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorStreamCaptureInvalidated`,
  !>  `hipErrorStreamCaptureUnjoined`
  interface hipStreamEndCapture
#ifdef USE_CUDA_NAMES
    function hipStreamEndCapture_(stream,pGraph) bind(c, name="cudaStreamEndCapture")
#else
    function hipStreamEndCapture_(stream,pGraph) bind(c, name="hipStreamEndCapture")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamEndCapture_
      type(c_ptr),value :: stream
      type(c_ptr) :: pGraph
    end function
  end interface

  !>  @brief Get capture status of a stream.
  !>
  !>  @param [in] stream - Stream of which to get capture status from.
  !>  @param [out] pCaptureStatus - Returns current capture status.
  !>  @param [out] pId - Unique capture ID.
  !>
  !>  @returns `hipSuccess`, `hipErrorStreamCaptureImplicit`
#ifndef USE_CUDA_NAMES
  interface hipStreamGetCaptureInfo
    function hipStreamGetCaptureInfo_(stream,pCaptureStatus,pId) &
        bind(c, name="hipStreamGetCaptureInfo")
      import
      implicit none
      integer(c_int) :: hipStreamGetCaptureInfo_
      type(c_ptr),value :: stream
      type(c_ptr),value :: pCaptureStatus
      type(c_ptr),value :: pId
    end function

    module procedure hipStreamGetCaptureInfo_typed
  end interface
#endif

  !>  @brief Get stream's capture state
  !>
  !>  @param [in] stream - Stream of which to get capture status from.
  !>  @param [out] captureStatus_out - Returns current capture status.
  !>  @param [out] id_out - Unique capture ID.
  !>  @param [out] graph_out - Returns the graph being captured into.
  !>  @param [out] dependencies_out - Pointer to an array of nodes representing the graphs
  !>  dependencies.
  !>  @param [out] numDependencies_out - Returns size of the array returned in dependencies_out.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorStreamCaptureImplicit`
  interface
#ifdef USE_CUDA_NAMES
    function hipStreamGetCaptureInfo_v2_(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out) &
        bind(c, name="cuStreamGetCaptureInfo_v2")
#else
    function hipStreamGetCaptureInfo_v2_(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out) &
        bind(c, name="hipStreamGetCaptureInfo_v2")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetCaptureInfo_v2_
      type(c_ptr),value :: stream
      type(c_ptr),value :: captureStatus_out
      type(c_ptr),value :: id_out
      type(c_ptr),value :: graph_out
      type(c_ptr),value :: dependencies_out
      type(c_ptr),value :: numDependencies_out
    end function
  end interface

  interface hipStreamGetCaptureInfo_v2

#ifdef USE_CUDA_NAMES
    module procedure hipStreamGetCaptureInfo_v2_opt
#else
    module procedure &
      hipStreamGetCaptureInfo_v2_opt,&
      hipStreamGetCaptureInfo_v2_typed
#endif
  end interface

  !>  @brief Get stream's capture state
  !>
  !>  @param [in] stream - Stream of which to get capture status from.
  !>  @param [out] pCaptureStatus - Returns current capture status.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorStreamCaptureImplicit`
  interface hipStreamIsCapturing
#ifdef USE_CUDA_NAMES
    function hipStreamIsCapturing_(stream,pCaptureStatus) bind(c, name="cudaStreamIsCapturing")
#else
    function hipStreamIsCapturing_(stream,pCaptureStatus) bind(c, name="hipStreamIsCapturing")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamIsCapturing_
      type(c_ptr),value :: stream
      type(c_ptr),value :: pCaptureStatus
    end function

    module procedure hipStreamIsCapturing_typed
  end interface

  !>  @brief Update the set of dependencies in a capturing stream
  !>
  !>  @param [in] stream  Stream that is being captured.
  !>  @param [in] dependencies  Pointer to an array of nodes to add/replace.
  !>  @param [in] numDependencies  Size of the dependencies array.
  !>  @param [in] flags  Flag to update dependency set. Should be one of the values
  !>  in enum `hipStreamUpdateCaptureDependenciesFlags`.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorIllegalState`,
  !>  `hipErrorStreamCaptureInvalidated`
#ifndef USE_CUDA_NAMES
  interface
    function hipStreamUpdateCaptureDependencies_(stream,dependencies,numDependencies,flags) &
        bind(c, name="hipStreamUpdateCaptureDependencies")
      import
      implicit none
      integer(c_int) :: hipStreamUpdateCaptureDependencies_
      type(c_ptr),value :: stream
      type(c_ptr),value :: dependencies
      integer(c_size_t),value :: numDependencies
      integer(c_int),value :: flags
    end function
  end interface

  interface hipStreamUpdateCaptureDependencies

    module procedure hipStreamUpdateCaptureDependencies_opt
  end interface
#endif

  !>  @brief Swaps the stream capture mode of a thread.
  !>
  !>  @param [in] mode - Pointer to mode value to swap with the current mode.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipThreadExchangeStreamCaptureMode
#ifdef USE_CUDA_NAMES
    function hipThreadExchangeStreamCaptureMode_(mode) &
        bind(c, name="cudaThreadExchangeStreamCaptureMode")
#else
    function hipThreadExchangeStreamCaptureMode_(mode) &
        bind(c, name="hipThreadExchangeStreamCaptureMode")
#endif
      import
      implicit none
      integer(c_int) :: hipThreadExchangeStreamCaptureMode_
      type(c_ptr),value :: mode
    end function

    module procedure hipThreadExchangeStreamCaptureMode_typed
  end interface

  !>  @brief Creates a graph
  !>
  !>  @param [out] pGraph - pointer to graph to create.
  !>  @param [in] flags - flags for graph creation, must be 0.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorMemoryAllocation`
  interface hipGraphCreate
#ifdef USE_CUDA_NAMES
    function hipGraphCreate_(pGraph,flags) bind(c, name="cudaGraphCreate")
#else
    function hipGraphCreate_(pGraph,flags) bind(c, name="hipGraphCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphCreate_
      type(c_ptr) :: pGraph
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Destroys a graph
  !>
  !>  @param [in] graph - instance of graph to destroy.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphDestroy
#ifdef USE_CUDA_NAMES
    function hipGraphDestroy_(graph) bind(c, name="cudaGraphDestroy")
#else
    function hipGraphDestroy_(graph) bind(c, name="hipGraphDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphDestroy_
      type(c_ptr),value :: graph
    end function
  end interface

  !>  @brief Adds dependency edges to a graph.
  !>
  !>  @param [in] graph - Instance of the graph to add dependencies to.
  !>  @param [in] from - Pointer to the graph nodes with dependencies to add from.
  !>  @param [in] to - Pointer to the graph nodes to add dependencies to.
  !>  @param [in] numDependencies - Number of dependencies to add.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface
    function hipGraphAddDependencies_(graph,from,to,numDependencies) &
        bind(c, name="hipGraphAddDependencies")
      import
      implicit none
      integer(c_int) :: hipGraphAddDependencies_
      type(c_ptr),value :: graph
      type(c_ptr),value :: from
      type(c_ptr),value :: to
      integer(c_size_t),value :: numDependencies
    end function
  end interface

  interface hipGraphAddDependencies

    module procedure hipGraphAddDependencies_opt
  end interface
#endif

  !>  @brief Removes dependency edges from a graph.
  !>
  !>  @param [in] graph - Instance of the graph to remove dependencies from.
  !>  @param [in] from - Array of nodes that provide the dependencies.
  !>  @param [in] to - Array of dependent nodes.
  !>  @param [in] numDependencies - Number of dependencies to remove.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface
    function hipGraphRemoveDependencies_(graph,from,to,numDependencies) &
        bind(c, name="hipGraphRemoveDependencies")
      import
      implicit none
      integer(c_int) :: hipGraphRemoveDependencies_
      type(c_ptr),value :: graph
      type(c_ptr),value :: from
      type(c_ptr),value :: to
      integer(c_size_t),value :: numDependencies
    end function
  end interface

  interface hipGraphRemoveDependencies

    module procedure hipGraphRemoveDependencies_opt
  end interface
#endif

  !>  @brief Returns a graph's dependency edges.
  !>
  !>  @param [in] graph - Instance of the graph to get the edges from.
  !>  @param [out] from - Pointer to the graph nodes to return edge endpoints.
  !>  @param [out] to - Pointer to the graph nodes to return edge endpoints.
  !>  @param [out] numEdges - Returns number of edges.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  from and to may both be NULL, in which case this function only returns the number of edges in
  !>  numEdges. Otherwise, numEdges entries will be filled in. If numEdges is higher than the actual
  !>  number of edges, the remaining entries in from and to will be set to NULL, and the number of
  !>  edges actually returned will be written to numEdges.
#ifndef USE_CUDA_NAMES
  interface
    function hipGraphGetEdges_(graph,from,to,numEdges) bind(c, name="hipGraphGetEdges")
      import
      implicit none
      integer(c_int) :: hipGraphGetEdges_
      type(c_ptr),value :: graph
      type(c_ptr),value :: from
      type(c_ptr),value :: to
      type(c_ptr),value :: numEdges
    end function
  end interface

  interface hipGraphGetEdges

    module procedure &
      hipGraphGetEdges_opt,&
      hipGraphGetEdges_typed
  end interface
#endif

  !>  @brief Returns a graph's nodes.
  !>
  !>  @param [in] graph - Instance of graph to get the nodes from.
  !>  @param [out] nodes - Pointer to return the  graph nodes.
  !>  @param [out] numNodes - Returns the number of graph nodes.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  nodes may be NULL, in which case this function will return the number of nodes in numNodes.
  !>  Otherwise, numNodes entries will be filled in. If numNodes is higher than the actual number of
  !>  nodes, the remaining entries in nodes will be set to NULL, and the number of nodes actually
  !>  obtained will be returned in numNodes.
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphGetNodes_(graph,nodes,numNodes) bind(c, name="cudaGraphGetNodes")
#else
    function hipGraphGetNodes_(graph,nodes,numNodes) bind(c, name="hipGraphGetNodes")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphGetNodes_
      type(c_ptr),value :: graph
      type(c_ptr),value :: nodes
      type(c_ptr),value :: numNodes
    end function
  end interface

  interface hipGraphGetNodes

    module procedure &
      hipGraphGetNodes_opt,&
      hipGraphGetNodes_typed
  end interface

  !>  @brief Returns a graph's root nodes.
  !>
  !>  @param [in] graph - Instance of the graph to get the nodes from.
  !>  @param [out] pRootNodes - Pointer to return the graph's root nodes.
  !>  @param [out] pNumRootNodes - Returns the number of graph's root nodes.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  pRootNodes may be NULL, in which case this function will return the number of root nodes in
  !>  pNumRootNodes. Otherwise, pNumRootNodes entries will be filled in. If pNumRootNodes is higher
  !>  than the actual number of root nodes, the remaining entries in pRootNodes will be set to NULL,
  !>  and the number of nodes actually obtained will be returned in pNumRootNodes.
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphGetRootNodes_(graph,pRootNodes,pNumRootNodes) &
        bind(c, name="cudaGraphGetRootNodes")
#else
    function hipGraphGetRootNodes_(graph,pRootNodes,pNumRootNodes) &
        bind(c, name="hipGraphGetRootNodes")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphGetRootNodes_
      type(c_ptr),value :: graph
      type(c_ptr),value :: pRootNodes
      type(c_ptr),value :: pNumRootNodes
    end function
  end interface

  interface hipGraphGetRootNodes

    module procedure &
      hipGraphGetRootNodes_opt,&
      hipGraphGetRootNodes_typed
  end interface

  !>  @brief Returns a node's dependencies.
  !>
  !>  @param [in] node - Graph node to get the dependencies from.
  !>  @param [out] pDependencies - Pointer to return the dependencies.
  !>  @param [out] pNumDependencies -  Returns the number of graph node dependencies.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  pDependencies may be NULL, in which case this function will return the number of dependencies
  !>  in
  !>  pNumDependencies. Otherwise, pNumDependencies entries will be filled in. If pNumDependencies
  !>  is
  !>  higher than the actual number of dependencies, the remaining entries in pDependencies will be
  !>  set
  !>  to NULL, and the number of nodes actually obtained will be returned in pNumDependencies.
#ifndef USE_CUDA_NAMES
  interface
    function hipGraphNodeGetDependencies_(node,pDependencies,pNumDependencies) &
        bind(c, name="hipGraphNodeGetDependencies")
      import
      implicit none
      integer(c_int) :: hipGraphNodeGetDependencies_
      type(c_ptr),value :: node
      type(c_ptr),value :: pDependencies
      type(c_ptr),value :: pNumDependencies
    end function
  end interface

  interface hipGraphNodeGetDependencies

    module procedure &
      hipGraphNodeGetDependencies_opt,&
      hipGraphNodeGetDependencies_typed
  end interface
#endif

  !>  @brief Returns a node's dependent nodes.
  !>
  !>  @param [in] node - Graph node to get the dependent nodes from.
  !>  @param [out] pDependentNodes - Pointer to return the graph dependent nodes.
  !>  @param [out] pNumDependentNodes - Returns the number of graph node dependent nodes.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  pDependentNodes may be NULL, in which case this function will return the number of dependent
  !>  nodes in pNumDependentNodes. Otherwise, pNumDependentNodes entries will be filled in. If
  !>  pNumDependentNodes is higher than the actual number of dependent nodes, the remaining entries
  !>  in
  !>  pDependentNodes will be set to NULL, and the number of nodes actually obtained will be
  !>  returned
  !>  in pNumDependentNodes.
#ifndef USE_CUDA_NAMES
  interface
    function hipGraphNodeGetDependentNodes_(node,pDependentNodes,pNumDependentNodes) &
        bind(c, name="hipGraphNodeGetDependentNodes")
      import
      implicit none
      integer(c_int) :: hipGraphNodeGetDependentNodes_
      type(c_ptr),value :: node
      type(c_ptr),value :: pDependentNodes
      type(c_ptr),value :: pNumDependentNodes
    end function
  end interface

  interface hipGraphNodeGetDependentNodes

    module procedure &
      hipGraphNodeGetDependentNodes_opt,&
      hipGraphNodeGetDependentNodes_typed
  end interface
#endif

  !>  @brief Returns a node's type.
  !>
  !>  @param [in] node - Node to get type of.
  !>  @param [out] pType - Returns the node's type.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphNodeGetType
#ifdef USE_CUDA_NAMES
    function hipGraphNodeGetType_(node,pType) bind(c, name="cudaGraphNodeGetType")
#else
    function hipGraphNodeGetType_(node,pType) bind(c, name="hipGraphNodeGetType")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphNodeGetType_
      type(c_ptr),value :: node
      type(c_ptr),value :: pType
    end function

    module procedure hipGraphNodeGetType_typed
  end interface

  !>  @brief Returns the local node ID of a graph node.
  !>
  !>  @param [in] node - Node to query.
  !>  @param [out] nodeId - Returns the node ID.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  Returns the node ID of @p node in @p nodeId. The value matches the node ID reported by
  !>  `hipGraphDebugDotPrint`. The local node ID and graph ID together uniquely identify the node.
  interface hipGraphNodeGetLocalId
#ifdef USE_CUDA_NAMES
    function hipGraphNodeGetLocalId_(node,nodeId) bind(c, name="cudaGraphNodeGetLocalId")
#else
    function hipGraphNodeGetLocalId_(node,nodeId) bind(c, name="hipGraphNodeGetLocalId")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphNodeGetLocalId_
      type(c_ptr),value :: node
      type(c_ptr),value :: nodeId
    end function

    module procedure hipGraphNodeGetLocalId_typed
  end interface

  !>  @brief Returns an ID used by tools to identify a graph node.
  !>
  !>  @param [in] node - Node to query.
  !>  @param [out] toolsId - Returns the ID used by tools.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipGraphNodeGetToolsId
#ifdef USE_CUDA_NAMES
    function hipGraphNodeGetToolsId_(node,toolsId) bind(c, name="cudaGraphNodeGetToolsId")
#else
    function hipGraphNodeGetToolsId_(node,toolsId) bind(c, name="hipGraphNodeGetToolsId")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphNodeGetToolsId_
      type(c_ptr),value :: node
      type(c_ptr),value :: toolsId
    end function

    module procedure hipGraphNodeGetToolsId_typed
  end interface

  !>  @brief Returns the ID of a graph.
  !>
  !>  @param [in] graph - Graph to query.
  !>  @param [out] graphId - Returns the graph ID.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  Returns the ID of @p graph in @p graphId. The value matches the graph ID reported by
  !>  `hipGraphDebugDotPrint`.
  interface hipGraphGetId
#ifdef USE_CUDA_NAMES
    function hipGraphGetId_(graph,graphId) bind(c, name="cudaGraphGetId")
#else
    function hipGraphGetId_(graph,graphId) bind(c, name="hipGraphGetId")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphGetId_
      type(c_ptr),value :: graph
      type(c_ptr),value :: graphId
    end function

    module procedure hipGraphGetId_typed
  end interface

  !>  @brief Returns the ID of an executable graph.
  !>
  !>  @param [in] graphExec - Executable graph to query.
  !>  @param [out] graphId - Returns the executable graph ID.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  Returns the ID of @p graphExec in @p graphId.
  interface hipGraphExecGetId
#ifdef USE_CUDA_NAMES
    function hipGraphExecGetId_(graphExec,graphId) bind(c, name="cudaGraphExecGetId")
#else
    function hipGraphExecGetId_(graphExec,graphId) bind(c, name="hipGraphExecGetId")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecGetId_
      type(c_ptr),value :: graphExec
      type(c_ptr),value :: graphId
    end function

    module procedure hipGraphExecGetId_typed
  end interface

  !>  @brief Remove a node from the graph.
  !>
  !>  @param [in] node - graph node to remove
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphDestroyNode
#ifdef USE_CUDA_NAMES
    function hipGraphDestroyNode_(node) bind(c, name="cudaGraphDestroyNode")
#else
    function hipGraphDestroyNode_(node) bind(c, name="hipGraphDestroyNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphDestroyNode_
      type(c_ptr),value :: node
    end function
  end interface

  !>  @brief Clones a graph.
  !>
  !>  @param [out] pGraphClone - Returns newly created cloned graph.
  !>  @param [in] originalGraph - original graph to clone from.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorMemoryAllocation`
  interface hipGraphClone
#ifdef USE_CUDA_NAMES
    function hipGraphClone_(pGraphClone,originalGraph) bind(c, name="cudaGraphClone")
#else
    function hipGraphClone_(pGraphClone,originalGraph) bind(c, name="hipGraphClone")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphClone_
      type(c_ptr) :: pGraphClone
      type(c_ptr),value :: originalGraph
    end function
  end interface

  !>  @brief Finds a cloned version of a node.
  !>
  !>  @param [out] pNode - Returns the cloned node.
  !>  @param [in] originalNode - original node handle.
  !>  @param [in] clonedGraph - Cloned graph to query.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphNodeFindInClone
#ifdef USE_CUDA_NAMES
    function hipGraphNodeFindInClone_(pNode,originalNode,clonedGraph) &
        bind(c, name="cudaGraphNodeFindInClone")
#else
    function hipGraphNodeFindInClone_(pNode,originalNode,clonedGraph) &
        bind(c, name="hipGraphNodeFindInClone")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphNodeFindInClone_
      type(c_ptr) :: pNode
      type(c_ptr),value :: originalNode
      type(c_ptr),value :: clonedGraph
    end function
  end interface

  !>  @brief Creates an executable graph from a graph
  !>
  !>  @param [out] pGraphExec - Pointer to instantiated executable graph.
  !>  @param [in] graph - Instance of graph to instantiate.
  !>  @param [out] pErrorNode - Pointer to error node. In case an error occured during
  !>  graph instantiation, it could modify the corresponding node.
  !>  @param [out] pLogBuffer - Pointer to log buffer.
  !>  @param [out] bufferSize - Size of the log buffer.
  !>
  !>  @returns `hipSuccess`, `hipErrorOutOfMemory`
  interface hipGraphInstantiate
#ifdef USE_CUDA_NAMES
    function hipGraphInstantiate_(pGraphExec,graph,pErrorNode,pLogBuffer,bufferSize) &
        bind(c, name="cuGraphInstantiate_v2")
#else
    function hipGraphInstantiate_(pGraphExec,graph,pErrorNode,pLogBuffer,bufferSize) &
        bind(c, name="hipGraphInstantiate")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphInstantiate_
      type(c_ptr) :: pGraphExec
      type(c_ptr),value :: graph
      type(c_ptr) :: pErrorNode
      type(c_ptr),value :: pLogBuffer
      integer(c_size_t),value :: bufferSize
    end function
  end interface

  !>  @brief Creates an executable graph from a graph.
  !>
  !>  @param [out] pGraphExec - Pointer to instantiated executable graph.
  !>  @param [in] graph - Instance of graph to instantiate.
  !>  @param [in] flags - Flags to control instantiation.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @warning This API does not support any of flag and is behaving as hipGraphInstantiate.
  interface hipGraphInstantiateWithFlags
#ifdef USE_CUDA_NAMES
    function hipGraphInstantiateWithFlags_(pGraphExec,graph,flags) &
        bind(c, name="cudaGraphInstantiateWithFlags")
#else
    function hipGraphInstantiateWithFlags_(pGraphExec,graph,flags) &
        bind(c, name="hipGraphInstantiateWithFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphInstantiateWithFlags_
      type(c_ptr) :: pGraphExec
      type(c_ptr),value :: graph
      integer(c_int64_t),value :: flags
    end function
  end interface

  !>  @brief Creates an executable graph from a graph.
  !>
  !>  @param [out] pGraphExec - Pointer to instantiated executable graph.
  !>  @param [in] graph - Instance of graph to instantiate.
  !>  @param [in] instantiateParams - Graph instantiation Params
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphInstantiateWithParams
#ifdef USE_CUDA_NAMES
    function hipGraphInstantiateWithParams_(pGraphExec,graph,instantiateParams) &
        bind(c, name="cudaGraphInstantiateWithParams")
#else
    function hipGraphInstantiateWithParams_(pGraphExec,graph,instantiateParams) &
        bind(c, name="hipGraphInstantiateWithParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphInstantiateWithParams_
      type(c_ptr) :: pGraphExec
      type(c_ptr),value :: graph
      type(hipGraphInstantiateParams) :: instantiateParams
    end function
  end interface

  !>  @brief Launches an executable graph in the specified stream.
  !>
  !>  @param [in] graphExec - Instance of executable graph to launch.
  !>  @param [in] stream - Instance of stream in which to launch executable graph.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphLaunch
#ifdef USE_CUDA_NAMES
    function hipGraphLaunch_(graphExec,stream) bind(c, name="cudaGraphLaunch")
#else
    function hipGraphLaunch_(graphExec,stream) bind(c, name="hipGraphLaunch")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphLaunch_
      type(c_ptr),value :: graphExec
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Uploads an executable graph to a stream
  !>
  !>  @param [in] graphExec - Instance of executable graph to be uploaded.
  !>  @param [in] stream - Instance of stream to which the executable graph is uploaded to.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphUpload
#ifdef USE_CUDA_NAMES
    function hipGraphUpload_(graphExec,stream) bind(c, name="cudaGraphUpload")
#else
    function hipGraphUpload_(graphExec,stream) bind(c, name="hipGraphUpload")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphUpload_
      type(c_ptr),value :: graphExec
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Creates a kernel execution node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to kernel graph node that is created.
  !>  @param [in] graph - Instance of graph to add the created node to.
  !>  @param [in] pDependencies - Pointer to the dependencies on the kernel execution node.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] nodeParams - Pointer to the node parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`.
#ifndef USE_CUDA_NAMES
  interface
    function hipGraphAddNode_(pGraphNode,graph,pDependencies,numDependencies,nodeParams) &
        bind(c, name="hipGraphAddNode")
      import
      implicit none
      integer(c_int) :: hipGraphAddNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipGraphNodeParams) :: nodeParams
    end function
  end interface

  interface hipGraphAddNode

    module procedure hipGraphAddNode_opt
  end interface
#endif

  !>  @brief Return the flags of an executable graph.
  !>
  !>  @param [in] graphExec - Executable graph to get the flags from.
  !>  @param [out] flags - Flags used to instantiate this executable graph.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`.
  interface hipGraphExecGetFlags
#ifdef USE_CUDA_NAMES
    function hipGraphExecGetFlags_(graphExec,flags) bind(c, name="cudaGraphExecGetFlags")
#else
    function hipGraphExecGetFlags_(graphExec,flags) bind(c, name="hipGraphExecGetFlags")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecGetFlags_
      type(c_ptr),value :: graphExec
      type(c_ptr),value :: flags
    end function

    module procedure hipGraphExecGetFlags_typed
  end interface

  !>  @brief Updates parameters of a graph's node.
  !>
  !>  @param [in] node - Instance of the node to set parameters for.
  !>  @param [in] nodeParams - Pointer to the parameters to be set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDeviceFunction`,
  !>  `hipErrorNotSupported`.
#ifndef USE_CUDA_NAMES
  interface hipGraphNodeSetParams
    function hipGraphNodeSetParams_(node,nodeParams) bind(c, name="hipGraphNodeSetParams")
      import
      implicit none
      integer(c_int) :: hipGraphNodeSetParams_
      type(c_ptr),value :: node
      type(hipGraphNodeParams) :: nodeParams
    end function
  end interface
#endif

  !>  @brief Updates parameters of an executable graph's node.
  !>
  !>  @param [in] graphExec - Instance of the executable graph.
  !>  @param [in] node - Instance of the node to set parameters to.
  !>  @param [in] nodeParams - Pointer to the parameters to be set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDeviceFunction`,
  !>  `hipErrorNotSupported`.
#ifndef USE_CUDA_NAMES
  interface hipGraphExecNodeSetParams
    function hipGraphExecNodeSetParams_(graphExec,node,nodeParams) &
        bind(c, name="hipGraphExecNodeSetParams")
      import
      implicit none
      integer(c_int) :: hipGraphExecNodeSetParams_
      type(c_ptr),value :: graphExec
      type(c_ptr),value :: node
      type(hipGraphNodeParams) :: nodeParams
    end function
  end interface
#endif

  !>  @brief Destroys an executable graph
  !>
  !>  @param [in] graphExec - Instance of executable graph to destroy.
  !>
  !>  @returns `hipSuccess`.
  interface hipGraphExecDestroy
#ifdef USE_CUDA_NAMES
    function hipGraphExecDestroy_(graphExec) bind(c, name="cudaGraphExecDestroy")
#else
    function hipGraphExecDestroy_(graphExec) bind(c, name="hipGraphExecDestroy")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecDestroy_
      type(c_ptr),value :: graphExec
    end function
  end interface

  !>  @brief Check whether an executable graph can be updated with a graph and perform the update if
  !>  *
  !>  possible.
  !>
  !>  @param [in] hGraphExec - instance of executable graph to update.
  !>  @param [in] hGraph - graph that contains the updated parameters.
  !>  @param [in] hErrorNode_out -  node which caused the permissibility check to forbid the update.
  !>  @param [in] updateResult_out - Return code whether the graph update was performed.
  !>  @returns `hipSuccess`, `hipErrorGraphExecUpdateFailure`
#ifndef USE_CUDA_NAMES
  interface hipGraphExecUpdate
    function hipGraphExecUpdate_(hGraphExec,hGraph,hErrorNode_out,updateResult_out) &
        bind(c, name="hipGraphExecUpdate")
      import
      implicit none
      integer(c_int) :: hipGraphExecUpdate_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hGraph
      type(c_ptr) :: hErrorNode_out
      type(c_ptr),value :: updateResult_out
    end function

    module procedure hipGraphExecUpdate_typed
  end interface
#endif

  !>  @brief Creates a kernel execution node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created
  !>  @param [in] graph - Instance of graph to add the created node to.
  !>  @param [in] pDependencies - Pointer to the dependencies of the kernel execution node.
  !>  @param [in] numDependencies - The number of the dependencies.
  !>  @param [in] pNodeParams - Pointer to the parameters of the kernel execution node.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorInvalidDeviceFunction`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddKernelNode_(pGraphNode,graph,pDependencies,numDependencies,pNodeParams) &
        bind(c, name="cudaGraphAddKernelNode")
#else
    function hipGraphAddKernelNode_(pGraphNode,graph,pDependencies,numDependencies,pNodeParams) &
        bind(c, name="hipGraphAddKernelNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddKernelNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipKernelNodeParams) :: pNodeParams
    end function
  end interface

  interface hipGraphAddKernelNode

    module procedure hipGraphAddKernelNode_opt
  end interface

  !>  @brief Gets kernel node's parameters.
  !>
  !>  @param [in] node - instance of the node to get parameters from.
  !>  @param [out] pNodeParams - pointer to the parameters
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphKernelNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphKernelNodeGetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphKernelNodeGetParams")
#else
    function hipGraphKernelNodeGetParams_(node,pNodeParams) &
        bind(c, name="hipGraphKernelNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphKernelNodeGetParams_
      type(c_ptr),value :: node
      type(hipKernelNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Sets a kernel node's parameters.
  !>
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - const pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphKernelNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphKernelNodeSetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphKernelNodeSetParams")
#else
    function hipGraphKernelNodeSetParams_(node,pNodeParams) &
        bind(c, name="hipGraphKernelNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphKernelNodeSetParams_
      type(c_ptr),value :: node
      type(hipKernelNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Sets the parameters for a kernel node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - const pointer to the kernel node parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecKernelNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecKernelNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="cudaGraphExecKernelNodeSetParams")
#else
    function hipGraphExecKernelNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="hipGraphExecKernelNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecKernelNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(hipKernelNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Creates a memcpy node and adds it to a graph.
  !>
  !>  @param [out] phGraphNode - Pointer to graph node that is created.
  !>  @param [in] hGraph - Instance of graph to add the created node to.
  !>  @param [in] dependencies - const pointer to the dependencies of the memcpy execution node.
  !>  @param [in] numDependencies - The number of dependencies.
  !>  @param [in] copyParams - const pointer to the parameters for the memory copy.
  !>  @param [in] ctx - context related to current device.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface
    function hipDrvGraphAddMemcpyNode_(phGraphNode,hGraph,dependencies,numDependencies,copyParams, &
        ctx) &
        bind(c, name="hipDrvGraphAddMemcpyNode")
      import
      implicit none
      integer(c_int) :: hipDrvGraphAddMemcpyNode_
      type(c_ptr) :: phGraphNode
      type(c_ptr),value :: hGraph
      type(c_ptr),value :: dependencies
      integer(c_size_t),value :: numDependencies
      type(HIP_MEMCPY3D) :: copyParams
      type(c_ptr),value :: ctx
    end function
  end interface

  interface hipDrvGraphAddMemcpyNode

    module procedure hipDrvGraphAddMemcpyNode_opt
  end interface
#endif

  !>  @brief Creates a memcpy node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of graph to add the created node to.
  !>  @param [in] pDependencies - const pointer to the dependencies of the memcpy execution node.
  !>  @param [in] numDependencies - The number of dependencies.
  !>  @param [in] pCopyParams - const pointer to the parameters for the memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemcpyNode_(pGraphNode,graph,pDependencies,numDependencies,pCopyParams) &
        bind(c, name="cudaGraphAddMemcpyNode")
#else
    function hipGraphAddMemcpyNode_(pGraphNode,graph,pDependencies,numDependencies,pCopyParams) &
        bind(c, name="hipGraphAddMemcpyNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemcpyNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipMemcpy3DParms) :: pCopyParams
    end function
  end interface

  interface hipGraphAddMemcpyNode

    module procedure hipGraphAddMemcpyNode_opt
  end interface

  !>  @brief Gets a memcpy node's parameters.
  !>
  !>  @param [in] node - instance of the node to get parameters from.
  !>  @param [out] pNodeParams - pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemcpyNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphMemcpyNodeGetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphMemcpyNodeGetParams")
#else
    function hipGraphMemcpyNodeGetParams_(node,pNodeParams) &
        bind(c, name="hipGraphMemcpyNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemcpyNodeGetParams_
      type(c_ptr),value :: node
      type(hipMemcpy3DParms) :: pNodeParams
    end function
  end interface

  !>  @brief Sets a memcpy node's parameters.
  !>
  !>  @param [in] node - instance of the node to set parameters to.
  !>  @param [in] pNodeParams - const pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemcpyNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphMemcpyNodeSetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphMemcpyNodeSetParams")
#else
    function hipGraphMemcpyNodeSetParams_(node,pNodeParams) &
        bind(c, name="hipGraphMemcpyNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemcpyNodeSetParams_
      type(c_ptr),value :: node
      type(hipMemcpy3DParms) :: pNodeParams
    end function
  end interface

  !>  @brief Sets a node's attribute.
  !>
  !>  @param [in] hNode - Instance of the node to set parameters of.
  !>  @param [in] attr - The attribute type to be set.
  !>  @param [in] value - const pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphKernelNodeSetAttribute
#ifdef USE_CUDA_NAMES
    function hipGraphKernelNodeSetAttribute_(hNode,attr,myValue) &
        bind(c, name="cudaGraphKernelNodeSetAttribute")
#else
    function hipGraphKernelNodeSetAttribute_(hNode,attr,myValue) &
        bind(c, name="hipGraphKernelNodeSetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphKernelNodeSetAttribute_
      type(c_ptr),value :: hNode
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !>  @brief Gets a node's attribute.
  !>
  !>  @param [in] hNode - Instance of the node to set parameters of.
  !>  @param [in] attr - The attribute type to be set.
  !>  @param [in] value - const pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphKernelNodeGetAttribute
#ifdef USE_CUDA_NAMES
    function hipGraphKernelNodeGetAttribute_(hNode,attr,myValue) &
        bind(c, name="cudaGraphKernelNodeGetAttribute")
#else
    function hipGraphKernelNodeGetAttribute_(hNode,attr,myValue) &
        bind(c, name="hipGraphKernelNodeGetAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphKernelNodeGetAttribute_
      type(c_ptr),value :: hNode
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !>  @brief Sets the parameters of a memcpy node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - const pointer to the kernel node parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecMemcpyNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecMemcpyNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="cudaGraphExecMemcpyNodeSetParams")
#else
    function hipGraphExecMemcpyNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="hipGraphExecMemcpyNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecMemcpyNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(hipMemcpy3DParms) :: pNodeParams
    end function
  end interface

  !>  @brief Creates a 1D memcpy node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of graph to add the created node to.
  !>  @param [in] pDependencies - const pointer to the dependencies of the memcpy execution node.
  !>  @param [in] numDependencies - The number of dependencies.
  !>  @param [in] dst - Pointer to memory address of the destination.
  !>  @param [in] src - Pointer to memory address of the source.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemcpyNode1D_(pGraphNode,graph,pDependencies,numDependencies,dst,src, &
        count,myKind) &
        bind(c, name="cudaGraphAddMemcpyNode1D")
#else
    function hipGraphAddMemcpyNode1D_(pGraphNode,graph,pDependencies,numDependencies,dst,src, &
        count,myKind) &
        bind(c, name="hipGraphAddMemcpyNode1D")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemcpyNode1D_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipGraphAddMemcpyNode1D

    module procedure hipGraphAddMemcpyNode1D_opt
  end interface

  !>  @brief Sets a memcpy node's parameters to perform a 1-dimensional copy.
  !>
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] dst - Pointer to memory address of the destination.
  !>  @param [in] src - Pointer to memory address of the source.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemcpyNodeSetParams1D
#ifdef USE_CUDA_NAMES
    function hipGraphMemcpyNodeSetParams1D_(node,dst,src,count,myKind) &
        bind(c, name="cudaGraphMemcpyNodeSetParams1D")
#else
    function hipGraphMemcpyNodeSetParams1D_(node,dst,src,count,myKind) &
        bind(c, name="hipGraphMemcpyNodeSetParams1D")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemcpyNodeSetParams1D_
      type(c_ptr),value :: node
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_int),value :: myKind
    end function
  end interface

  !>  @brief Sets the parameters for a memcpy node in the given graphExec to perform a 1-dimensional
  !>  copy.
  !>
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] dst - Pointer to memory address of the destination.
  !>  @param [in] src - Pointer to memory address of the source.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecMemcpyNodeSetParams1D
#ifdef USE_CUDA_NAMES
    function hipGraphExecMemcpyNodeSetParams1D_(hGraphExec,node,dst,src,count,myKind) &
        bind(c, name="cudaGraphExecMemcpyNodeSetParams1D")
#else
    function hipGraphExecMemcpyNodeSetParams1D_(hGraphExec,node,dst,src,count,myKind) &
        bind(c, name="hipGraphExecMemcpyNodeSetParams1D")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecMemcpyNodeSetParams1D_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_int),value :: myKind
    end function
  end interface

  !>  @brief Creates a memcpy node to copy from a symbol on the device and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of graph to add the created node to.
  !>  @param [in] pDependencies - const pointer to the dependencies of the memcpy execution node.
  !>  @param [in] numDependencies - Number of the dependencies.
  !>  @param [in] dst - Pointer to memory address of the destination.
  !>  @param [in] symbol - Device symbol address.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] offset - Offset from start of symbol in bytes.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemcpyNodeFromSymbol_(pGraphNode,graph,pDependencies,numDependencies,dst, &
        symbol,count,offset,myKind) &
        bind(c, name="cudaGraphAddMemcpyNodeFromSymbol")
#else
    function hipGraphAddMemcpyNodeFromSymbol_(pGraphNode,graph,pDependencies,numDependencies,dst, &
        symbol,count,offset,myKind) &
        bind(c, name="hipGraphAddMemcpyNodeFromSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemcpyNodeFromSymbol_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: count
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipGraphAddMemcpyNodeFromSymbol

    module procedure hipGraphAddMemcpyNodeFromSymbol_opt
  end interface

  !>  @brief Sets a memcpy node's parameters to copy from a symbol on the device.
  !>
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] dst - Pointer to memory address of the destination.
  !>  @param [in] symbol - Device symbol address.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] offset - Offset from start of symbol in bytes.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemcpyNodeSetParamsFromSymbol
#ifdef USE_CUDA_NAMES
    function hipGraphMemcpyNodeSetParamsFromSymbol_(node,dst,symbol,count,offset,myKind) &
        bind(c, name="cudaGraphMemcpyNodeSetParamsFromSymbol")
#else
    function hipGraphMemcpyNodeSetParamsFromSymbol_(node,dst,symbol,count,offset,myKind) &
        bind(c, name="hipGraphMemcpyNodeSetParamsFromSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemcpyNodeSetParamsFromSymbol_
      type(c_ptr),value :: node
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: count
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  !>  @brief Sets the parameters for a memcpy node in the given graphExec to copy from a symbol on
  !>  the
  !>  * device.
  !>
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] dst - Pointer to memory address of the destination.
  !>  @param [in] symbol - Device symbol address.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] offset - Offset from start of symbol in bytes.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecMemcpyNodeSetParamsFromSymbol
#ifdef USE_CUDA_NAMES
    function hipGraphExecMemcpyNodeSetParamsFromSymbol_(hGraphExec,node,dst,symbol,count,offset, &
        myKind) &
        bind(c, name="cudaGraphExecMemcpyNodeSetParamsFromSymbol")
#else
    function hipGraphExecMemcpyNodeSetParamsFromSymbol_(hGraphExec,node,dst,symbol,count,offset, &
        myKind) &
        bind(c, name="hipGraphExecMemcpyNodeSetParamsFromSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecMemcpyNodeSetParamsFromSymbol_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: count
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  !>  @brief Creates a memcpy node to copy to a symbol on the device and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of graph to add the created node to.
  !>  @param [in] pDependencies - const pointer to the dependencies on the memcpy execution node.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] symbol - Device symbol address.
  !>  @param [in] src - Pointer to memory address of the src.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] offset - Offset from start of symbol in bytes.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemcpyNodeToSymbol_(pGraphNode,graph,pDependencies,numDependencies,symbol, &
        src,count,offset,myKind) &
        bind(c, name="cudaGraphAddMemcpyNodeToSymbol")
#else
    function hipGraphAddMemcpyNodeToSymbol_(pGraphNode,graph,pDependencies,numDependencies,symbol, &
        src,count,offset,myKind) &
        bind(c, name="hipGraphAddMemcpyNodeToSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemcpyNodeToSymbol_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipGraphAddMemcpyNodeToSymbol

    module procedure hipGraphAddMemcpyNodeToSymbol_opt
  end interface

  !>  @brief Sets a memcpy node's parameters to copy to a symbol on the device.
  !>
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] symbol - Device symbol address.
  !>  @param [in] src - Pointer to memory address of the src.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] offset - Offset from start of symbol in bytes.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemcpyNodeSetParamsToSymbol
#ifdef USE_CUDA_NAMES
    function hipGraphMemcpyNodeSetParamsToSymbol_(node,symbol,src,count,offset,myKind) &
        bind(c, name="cudaGraphMemcpyNodeSetParamsToSymbol")
#else
    function hipGraphMemcpyNodeSetParamsToSymbol_(node,symbol,src,count,offset,myKind) &
        bind(c, name="hipGraphMemcpyNodeSetParamsToSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemcpyNodeSetParamsToSymbol_
      type(c_ptr),value :: node
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  !>  @brief Sets the parameters for a memcpy node in the given graphExec to copy to a symbol on the
  !>  device.
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] symbol - Device symbol address.
  !>  @param [in] src - Pointer to memory address of the src.
  !>  @param [in] count - Size of the memory to copy.
  !>  @param [in] offset - Offset from start of symbol in bytes.
  !>  @param [in] kind - Type of memory copy.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecMemcpyNodeSetParamsToSymbol
#ifdef USE_CUDA_NAMES
    function hipGraphExecMemcpyNodeSetParamsToSymbol_(hGraphExec,node,symbol,src,count,offset, &
        myKind) &
        bind(c, name="cudaGraphExecMemcpyNodeSetParamsToSymbol")
#else
    function hipGraphExecMemcpyNodeSetParamsToSymbol_(hGraphExec,node,symbol,src,count,offset, &
        myKind) &
        bind(c, name="hipGraphExecMemcpyNodeSetParamsToSymbol")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecMemcpyNodeSetParamsToSymbol_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: count
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  !>  @brief Creates a memset node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of the graph to add the created node to.
  !>  @param [in] pDependencies - const pointer to the dependencies on the memset execution node.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] pMemsetParams - const pointer to the parameters for the memory set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemsetNode_(pGraphNode,graph,pDependencies,numDependencies,pMemsetParams) &
        bind(c, name="cudaGraphAddMemsetNode")
#else
    function hipGraphAddMemsetNode_(pGraphNode,graph,pDependencies,numDependencies,pMemsetParams) &
        bind(c, name="hipGraphAddMemsetNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemsetNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipMemsetParams) :: pMemsetParams
    end function
  end interface

  interface hipGraphAddMemsetNode

    module procedure hipGraphAddMemsetNode_opt
  end interface

  !>  @brief Gets a memset node's parameters.
  !>
  !>  @param [in] node - Instance of the node to get parameters of.
  !>  @param [out] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemsetNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphMemsetNodeGetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphMemsetNodeGetParams")
#else
    function hipGraphMemsetNodeGetParams_(node,pNodeParams) &
        bind(c, name="hipGraphMemsetNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemsetNodeGetParams_
      type(c_ptr),value :: node
      type(hipMemsetParams) :: pNodeParams
    end function
  end interface

  !>  @brief Sets a memset node's parameters.
  !>
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemsetNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphMemsetNodeSetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphMemsetNodeSetParams")
#else
    function hipGraphMemsetNodeSetParams_(node,pNodeParams) &
        bind(c, name="hipGraphMemsetNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemsetNodeSetParams_
      type(c_ptr),value :: node
      type(hipMemsetParams) :: pNodeParams
    end function
  end interface

  !>  @brief Sets the parameters for a memset node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecMemsetNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecMemsetNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="cudaGraphExecMemsetNodeSetParams")
#else
    function hipGraphExecMemsetNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="hipGraphExecMemsetNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecMemsetNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(hipMemsetParams) :: pNodeParams
    end function
  end interface

  !>  @brief Creates a host execution node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of the graph to add the created node to.
  !>  @param [in] pDependencies - const pointer to the dependencies of the memset execution node.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddHostNode_(pGraphNode,graph,pDependencies,numDependencies,pNodeParams) &
        bind(c, name="cudaGraphAddHostNode")
#else
    function hipGraphAddHostNode_(pGraphNode,graph,pDependencies,numDependencies,pNodeParams) &
        bind(c, name="hipGraphAddHostNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddHostNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipHostNodeParams) :: pNodeParams
    end function
  end interface

  interface hipGraphAddHostNode

    module procedure hipGraphAddHostNode_opt
  end interface

  !>  @brief Returns a host node's parameters.
  !>
  !>  @param [in] node - Instance of the node to get parameters of.
  !>  @param [out] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphHostNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphHostNodeGetParams_(node,pNodeParams) bind(c, name="cudaGraphHostNodeGetParams")
#else
    function hipGraphHostNodeGetParams_(node,pNodeParams) bind(c, name="hipGraphHostNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphHostNodeGetParams_
      type(c_ptr),value :: node
      type(hipHostNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Sets a host node's parameters.
  !>
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphHostNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphHostNodeSetParams_(node,pNodeParams) bind(c, name="cudaGraphHostNodeSetParams")
#else
    function hipGraphHostNodeSetParams_(node,pNodeParams) bind(c, name="hipGraphHostNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphHostNodeSetParams_
      type(c_ptr),value :: node
      type(hipHostNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Sets the parameters for a host node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - Instance of the executable graph with the node.
  !>  @param [in] node - Instance of the node to set parameters of.
  !>  @param [in] pNodeParams - Pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecHostNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecHostNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="cudaGraphExecHostNodeSetParams")
#else
    function hipGraphExecHostNodeSetParams_(hGraphExec,node,pNodeParams) &
        bind(c, name="hipGraphExecHostNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecHostNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(hipHostNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Creates a child graph node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of the graph to add the created node.
  !>  @param [in] pDependencies - const pointer to the dependencies of the memset execution node.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] childGraph - Graph to clone into this node
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddChildGraphNode_(pGraphNode,graph,pDependencies,numDependencies,childGraph) &
        bind(c, name="cudaGraphAddChildGraphNode")
#else
    function hipGraphAddChildGraphNode_(pGraphNode,graph,pDependencies,numDependencies,childGraph) &
        bind(c, name="hipGraphAddChildGraphNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddChildGraphNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: childGraph
    end function
  end interface

  interface hipGraphAddChildGraphNode

    module procedure hipGraphAddChildGraphNode_opt
  end interface

  !>  @brief Gets a handle to the embedded graph of a child graph node.
  !>
  !>  @param [in] node - Instance of the node to get child graph of.
  !>  @param [out] pGraph - Pointer to get the graph.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphChildGraphNodeGetGraph
#ifdef USE_CUDA_NAMES
    function hipGraphChildGraphNodeGetGraph_(node,pGraph) &
        bind(c, name="cudaGraphChildGraphNodeGetGraph")
#else
    function hipGraphChildGraphNodeGetGraph_(node,pGraph) &
        bind(c, name="hipGraphChildGraphNodeGetGraph")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphChildGraphNodeGetGraph_
      type(c_ptr),value :: node
      type(c_ptr) :: pGraph
    end function
  end interface

  !>  @brief Updates node parameters in the child graph node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - instance of the executable graph with the node.
  !>  @param [in] node - node from the graph which was used to instantiate graphExec.
  !>  @param [in] childGraph - child graph with updated parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecChildGraphNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecChildGraphNodeSetParams_(hGraphExec,node,childGraph) &
        bind(c, name="cudaGraphExecChildGraphNodeSetParams")
#else
    function hipGraphExecChildGraphNodeSetParams_(hGraphExec,node,childGraph) &
        bind(c, name="hipGraphExecChildGraphNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecChildGraphNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: node
      type(c_ptr),value :: childGraph
    end function
  end interface

  !>  @brief Creates an empty node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of the graph the node is added to.
  !>  @param [in] pDependencies - const pointer to the node dependencies.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddEmptyNode_(pGraphNode,graph,pDependencies,numDependencies) &
        bind(c, name="cudaGraphAddEmptyNode")
#else
    function hipGraphAddEmptyNode_(pGraphNode,graph,pDependencies,numDependencies) &
        bind(c, name="hipGraphAddEmptyNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddEmptyNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
    end function
  end interface

  interface hipGraphAddEmptyNode

    module procedure hipGraphAddEmptyNode_opt
  end interface

  !>  @brief Creates an event record node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of the graph the node is added to.
  !>  @param [in] pDependencies - const pointer to the node dependencies.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] event - Event of the node.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddEventRecordNode_(pGraphNode,graph,pDependencies,numDependencies,event) &
        bind(c, name="cudaGraphAddEventRecordNode")
#else
    function hipGraphAddEventRecordNode_(pGraphNode,graph,pDependencies,numDependencies,event) &
        bind(c, name="hipGraphAddEventRecordNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddEventRecordNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: event
    end function
  end interface

  interface hipGraphAddEventRecordNode

    module procedure hipGraphAddEventRecordNode_opt
  end interface

  !>  @brief Returns the event associated with an event record node.
  !>
  !>  @param [in] node -  Instance of the node to get event of.
  !>  @param [out] event_out - Pointer to return the event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphEventRecordNodeGetEvent
#ifdef USE_CUDA_NAMES
    function hipGraphEventRecordNodeGetEvent_(node,event_out) &
        bind(c, name="cudaGraphEventRecordNodeGetEvent")
#else
    function hipGraphEventRecordNodeGetEvent_(node,event_out) &
        bind(c, name="hipGraphEventRecordNodeGetEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphEventRecordNodeGetEvent_
      type(c_ptr),value :: node
      type(c_ptr) :: event_out
    end function
  end interface

  !>  @brief Sets an event record node's event.
  !>
  !>  @param [in] node - Instance of the node to set event to.
  !>  @param [in] event - Pointer to the event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphEventRecordNodeSetEvent
#ifdef USE_CUDA_NAMES
    function hipGraphEventRecordNodeSetEvent_(node,event) &
        bind(c, name="cudaGraphEventRecordNodeSetEvent")
#else
    function hipGraphEventRecordNodeSetEvent_(node,event) &
        bind(c, name="hipGraphEventRecordNodeSetEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphEventRecordNodeSetEvent_
      type(c_ptr),value :: node
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Sets the event for an event record node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - instance of the executable graph with the node.
  !>  @param [in] hNode - node from the graph which was used to instantiate graphExec.
  !>  @param [in] event - pointer to the event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecEventRecordNodeSetEvent
#ifdef USE_CUDA_NAMES
    function hipGraphExecEventRecordNodeSetEvent_(hGraphExec,hNode,event) &
        bind(c, name="cudaGraphExecEventRecordNodeSetEvent")
#else
    function hipGraphExecEventRecordNodeSetEvent_(hGraphExec,hNode,event) &
        bind(c, name="hipGraphExecEventRecordNodeSetEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecEventRecordNodeSetEvent_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Creates an event wait node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - Pointer to graph node that is created.
  !>  @param [in] graph - Instance of the graph the node to be added.
  !>  @param [in] pDependencies - const pointer to the node dependencies.
  !>  @param [in] numDependencies - Number of dependencies.
  !>  @param [in] event - Event for the node.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddEventWaitNode_(pGraphNode,graph,pDependencies,numDependencies,event) &
        bind(c, name="cudaGraphAddEventWaitNode")
#else
    function hipGraphAddEventWaitNode_(pGraphNode,graph,pDependencies,numDependencies,event) &
        bind(c, name="hipGraphAddEventWaitNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddEventWaitNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: event
    end function
  end interface

  interface hipGraphAddEventWaitNode

    module procedure hipGraphAddEventWaitNode_opt
  end interface

  !>  @brief Returns the event associated with an event wait node.
  !>
  !>  @param [in] node -  Instance of the node to get event of.
  !>  @param [out] event_out - Pointer to return the event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphEventWaitNodeGetEvent
#ifdef USE_CUDA_NAMES
    function hipGraphEventWaitNodeGetEvent_(node,event_out) &
        bind(c, name="cudaGraphEventWaitNodeGetEvent")
#else
    function hipGraphEventWaitNodeGetEvent_(node,event_out) &
        bind(c, name="hipGraphEventWaitNodeGetEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphEventWaitNodeGetEvent_
      type(c_ptr),value :: node
      type(c_ptr) :: event_out
    end function
  end interface

  !>  @brief Sets an event wait node's event.
  !>
  !>  @param [in] node - Instance of the node to set event of.
  !>  @param [in] event - Pointer to the event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphEventWaitNodeSetEvent
#ifdef USE_CUDA_NAMES
    function hipGraphEventWaitNodeSetEvent_(node,event) &
        bind(c, name="cudaGraphEventWaitNodeSetEvent")
#else
    function hipGraphEventWaitNodeSetEvent_(node,event) &
        bind(c, name="hipGraphEventWaitNodeSetEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphEventWaitNodeSetEvent_
      type(c_ptr),value :: node
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Sets the event for an event record node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - instance of the executable graph with the node.
  !>  @param [in] hNode - node from the graph which was used to instantiate graphExec.
  !>  @param [in] event - pointer to the event.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecEventWaitNodeSetEvent
#ifdef USE_CUDA_NAMES
    function hipGraphExecEventWaitNodeSetEvent_(hGraphExec,hNode,event) &
        bind(c, name="cudaGraphExecEventWaitNodeSetEvent")
#else
    function hipGraphExecEventWaitNodeSetEvent_(hGraphExec,hNode,event) &
        bind(c, name="hipGraphExecEventWaitNodeSetEvent")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecEventWaitNodeSetEvent_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(c_ptr),value :: event
    end function
  end interface

  !>  @brief Creates a memory allocation node and adds it to a graph
  !>
  !>  @param [out] pGraphNode      - Pointer to the graph node to create and add to the graph
  !>  @param [in] graph            - Instance of the graph node to be added
  !>  @param [in] pDependencies    - Const pointer to the node dependencies
  !>  @param [in] numDependencies  - The number of dependencies
  !>  @param [in, out] pNodeParams - Node parameters for memory allocation, returns a pointer to the
  !>  allocated memory.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemAllocNode_(pGraphNode,graph,pDependencies,numDependencies,pNodeParams) &
        bind(c, name="cudaGraphAddMemAllocNode")
#else
    function hipGraphAddMemAllocNode_(pGraphNode,graph,pDependencies,numDependencies,pNodeParams) &
        bind(c, name="hipGraphAddMemAllocNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemAllocNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipMemAllocNodeParams) :: pNodeParams
    end function
  end interface

  interface hipGraphAddMemAllocNode

    module procedure hipGraphAddMemAllocNode_opt
  end interface

  !>  @brief Returns parameters for memory allocation node
  !>
  !>  @param [in] node         - Memory allocation node to query
  !>  @param [out] pNodeParams - Parameters for the specified memory allocation node
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemAllocNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphMemAllocNodeGetParams_(node,pNodeParams) &
        bind(c, name="cudaGraphMemAllocNodeGetParams")
#else
    function hipGraphMemAllocNodeGetParams_(node,pNodeParams) &
        bind(c, name="hipGraphMemAllocNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemAllocNodeGetParams_
      type(c_ptr),value :: node
      type(hipMemAllocNodeParams) :: pNodeParams
    end function
  end interface

  !>  @brief Creates a memory free node and adds it to a graph
  !>
  !>  @param [out] pGraphNode      - Pointer to the graph node to create and add to the graph
  !>  @param [in] graph            - Instance of the graph node to be added
  !>  @param [in] pDependencies    - Const pointer to the node dependencies
  !>  @param [in] numDependencies  - The number of dependencies
  !>  @param [in] dev_ptr          - Pointer to the memory to be freed
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddMemFreeNode_(pGraphNode,graph,pDependencies,numDependencies,dev_ptr) &
        bind(c, name="cudaGraphAddMemFreeNode")
#else
    function hipGraphAddMemFreeNode_(pGraphNode,graph,pDependencies,numDependencies,dev_ptr) &
        bind(c, name="hipGraphAddMemFreeNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddMemFreeNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: dev_ptr
    end function
  end interface

  interface hipGraphAddMemFreeNode

    module procedure hipGraphAddMemFreeNode_opt
  end interface

  !>  @brief Returns parameters for memory free node
  !>
  !>  @param [in] node     - Memory free node to query
  !>  @param [out] dev_ptr - Device pointer of the specified memory free node
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphMemFreeNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphMemFreeNodeGetParams_(node,dev_ptr) &
        bind(c, name="cudaGraphMemFreeNodeGetParams")
#else
    function hipGraphMemFreeNodeGetParams_(node,dev_ptr) &
        bind(c, name="hipGraphMemFreeNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphMemFreeNodeGetParams_
      type(c_ptr),value :: node
      type(c_ptr),value :: dev_ptr
    end function
  end interface

  !>  @brief Get the mem attribute for graphs.
  !>
  !>  @param [in] device - Device to get attributes from
  !>  @param [in] attr - Attribute type to be queried
  !>  @param [out] value - Value of the queried attribute
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceGetGraphMemAttribute
#ifdef USE_CUDA_NAMES
    function hipDeviceGetGraphMemAttribute_(device,attr,myValue) &
        bind(c, name="cudaDeviceGetGraphMemAttribute")
#else
    function hipDeviceGetGraphMemAttribute_(device,attr,myValue) &
        bind(c, name="hipDeviceGetGraphMemAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGetGraphMemAttribute_
      integer(c_int),value :: device
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !>  @brief Set the mem attribute for graphs.
  !>
  !>  @param [in] device - Device to set attribute of.
  !>  @param [in] attr - Attribute type to be set.
  !>  @param [in] value - Value of the attribute.
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceSetGraphMemAttribute
#ifdef USE_CUDA_NAMES
    function hipDeviceSetGraphMemAttribute_(device,attr,myValue) &
        bind(c, name="cudaDeviceSetGraphMemAttribute")
#else
    function hipDeviceSetGraphMemAttribute_(device,attr,myValue) &
        bind(c, name="hipDeviceSetGraphMemAttribute")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceSetGraphMemAttribute_
      integer(c_int),value :: device
      integer(c_int),value :: attr
      type(c_ptr),value :: myValue
    end function
  end interface

  !>  @brief Free unused memory reserved for graphs on a specific device and return it back to the
  !>  OS.
  !>
  !>  @param [in] device - Device for which memory should be trimmed
  !>  @returns `hipSuccess`, `hipErrorInvalidDevice`
  interface hipDeviceGraphMemTrim
#ifdef USE_CUDA_NAMES
    function hipDeviceGraphMemTrim_(device) bind(c, name="cudaDeviceGraphMemTrim")
#else
    function hipDeviceGraphMemTrim_(device) bind(c, name="hipDeviceGraphMemTrim")
#endif
      import
      implicit none
      integer(c_int) :: hipDeviceGraphMemTrim_
      integer(c_int),value :: device
    end function
  end interface

  !>  @brief Create an instance of userObject to manage lifetime of a resource.
  !>
  !>  @param [out] object_out - pointer to instace of userobj.
  !>  @param [in] ptr - pointer to pass to destroy function.
  !>  @param [in] destroy - destroy callback to remove resource.
  !>  @param [in] initialRefcount - reference to resource.
  !>  @param [in] flags - flags passed to API.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipUserObjectCreate
#ifdef USE_CUDA_NAMES
    function hipUserObjectCreate_(object_out,ptr,destroy,initialRefcount,flags) &
        bind(c, name="cudaUserObjectCreate")
#else
    function hipUserObjectCreate_(object_out,ptr,destroy,initialRefcount,flags) &
        bind(c, name="hipUserObjectCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipUserObjectCreate_
      type(c_ptr) :: object_out
      type(c_ptr),value :: ptr
      type(c_funptr),value :: destroy
      integer(c_int),value :: initialRefcount
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Release number of references to resource.
  !>
  !>  @param [in] object - pointer to instace of userobj.
  !>  @param [in] count - reference to resource to be retained.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipUserObjectRelease
#ifdef USE_CUDA_NAMES
    function hipUserObjectRelease_(object,count) bind(c, name="cudaUserObjectRelease")
#else
    function hipUserObjectRelease_(object,count) bind(c, name="hipUserObjectRelease")
#endif
      import
      implicit none
      integer(c_int) :: hipUserObjectRelease_
      type(c_ptr),value :: object
      integer(c_int),value :: count
    end function
  end interface

  !>  @brief Retain number of references to resource.
  !>
  !>  @param [in] object - pointer to instace of userobj.
  !>  @param [in] count - reference to resource to be retained.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipUserObjectRetain
#ifdef USE_CUDA_NAMES
    function hipUserObjectRetain_(object,count) bind(c, name="cudaUserObjectRetain")
#else
    function hipUserObjectRetain_(object,count) bind(c, name="hipUserObjectRetain")
#endif
      import
      implicit none
      integer(c_int) :: hipUserObjectRetain_
      type(c_ptr),value :: object
      integer(c_int),value :: count
    end function
  end interface

  !>  @brief Retain user object for graphs.
  !>
  !>  @param [in] graph - pointer to graph to retain the user object for.
  !>  @param [in] object - pointer to instace of userobj.
  !>  @param [in] count - reference to resource to be retained.
  !>  @param [in] flags - flags passed to API.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphRetainUserObject
#ifdef USE_CUDA_NAMES
    function hipGraphRetainUserObject_(graph,object,count,flags) &
        bind(c, name="cudaGraphRetainUserObject")
#else
    function hipGraphRetainUserObject_(graph,object,count,flags) &
        bind(c, name="hipGraphRetainUserObject")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphRetainUserObject_
      type(c_ptr),value :: graph
      type(c_ptr),value :: object
      integer(c_int),value :: count
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Release user object from graphs.
  !>
  !>  @param [in] graph - pointer to graph to retain the user object for.
  !>  @param [in] object - pointer to instace of userobj.
  !>  @param [in] count - reference to resource to be retained.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphReleaseUserObject
#ifdef USE_CUDA_NAMES
    function hipGraphReleaseUserObject_(graph,object,count) &
        bind(c, name="cudaGraphReleaseUserObject")
#else
    function hipGraphReleaseUserObject_(graph,object,count) &
        bind(c, name="hipGraphReleaseUserObject")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphReleaseUserObject_
      type(c_ptr),value :: graph
      type(c_ptr),value :: object
      integer(c_int),value :: count
    end function
  end interface

  !>  @brief Write a DOT file describing graph structure.
  !>
  !>  @param [in] graph - graph object for which DOT file has to be generated.
  !>  @param [in] path - path to write the DOT file.
  !>  @param [in] flags - Flags from hipGraphDebugDotFlags to get additional node information.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorOperatingSystem`
  interface hipGraphDebugDotPrint
#ifdef USE_CUDA_NAMES
    function hipGraphDebugDotPrint_(graph,path,flags) bind(c, name="cudaGraphDebugDotPrint")
#else
    function hipGraphDebugDotPrint_(graph,path,flags) bind(c, name="hipGraphDebugDotPrint")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphDebugDotPrint_
      type(c_ptr),value :: graph
      type(c_ptr),value :: path
      integer(c_int),value :: flags
    end function
  end interface

  !>  @brief Copies attributes from source node to destination node.
  !>
  !>  Copies attributes from source node to destination node.
  !>  Both node must have the same context.
  !>
  !>  @param [out] hDst - Destination node.
  !>  @param [in] hSrc - Source node.
  !>  For list of attributes see `hipKernelNodeAttrID`.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidContext`
  interface hipGraphKernelNodeCopyAttributes
#ifdef USE_CUDA_NAMES
    function hipGraphKernelNodeCopyAttributes_(hSrc,hDst) &
        bind(c, name="cudaGraphKernelNodeCopyAttributes")
#else
    function hipGraphKernelNodeCopyAttributes_(hSrc,hDst) &
        bind(c, name="hipGraphKernelNodeCopyAttributes")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphKernelNodeCopyAttributes_
      type(c_ptr),value :: hSrc
      type(c_ptr),value :: hDst
    end function
  end interface

  !>  @brief Enables or disables the specified node in the given graphExec
  !>
  !>  Sets hNode to be either enabled or disabled. Disabled nodes are functionally equivalent
  !>  to empty nodes until they are reenabled. Existing node parameters are not affected by
  !>  disabling/enabling the node.
  !>
  !>  The node is identified by the corresponding hNode in the non-executable graph, from which the
  !>  executable graph was instantiated.
  !>
  !>  hNode must not have been removed from the original graph.
  !>
  !>  @note Currently only kernel, memset and memcpy nodes are supported.
  !>
  !>  @param [in] hGraphExec - The executable graph in which to set the specified node.
  !>  @param [in] hNode      - Node from the graph from which graphExec was instantiated.
  !>  @param [in] isEnabled  - Node is enabled if != 0, otherwise the node is disabled.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`,
  interface hipGraphNodeSetEnabled
#ifdef USE_CUDA_NAMES
    function hipGraphNodeSetEnabled_(hGraphExec,hNode,isEnabled) &
        bind(c, name="cudaGraphNodeSetEnabled")
#else
    function hipGraphNodeSetEnabled_(hGraphExec,hNode,isEnabled) &
        bind(c, name="hipGraphNodeSetEnabled")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphNodeSetEnabled_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      integer(c_int),value :: isEnabled
    end function
  end interface

  !>  @brief Query whether a node in the given graphExec is enabled
  !>
  !>  Sets isEnabled to 1 if hNode is enabled, or 0 if it is disabled.
  !>
  !>  The node is identified by the corresponding node in the non-executable graph, from which the
  !>  executable graph was instantiated.
  !>
  !>  hNode must not have been removed from the original graph.
  !>
  !>  @note Currently only kernel, memset and memcpy nodes are supported.
  !>
  !>  @param [in]  hGraphExec - The executable graph in which to set the specified node.
  !>  @param [in]  hNode      - Node from the graph from which graphExec was instantiated.
  !>  @param [out] isEnabled  - Location to return the enabled status of the node.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphNodeGetEnabled
#ifdef USE_CUDA_NAMES
    function hipGraphNodeGetEnabled_(hGraphExec,hNode,isEnabled) &
        bind(c, name="cudaGraphNodeGetEnabled")
#else
    function hipGraphNodeGetEnabled_(hGraphExec,hNode,isEnabled) &
        bind(c, name="hipGraphNodeGetEnabled")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphNodeGetEnabled_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(c_ptr),value :: isEnabled
    end function

    module procedure hipGraphNodeGetEnabled_typed
  end interface

  !>  @brief Creates a external semaphor wait node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - pointer to the graph node to create.
  !>  @param [in] graph - instance of the graph to add the created node.
  !>  @param [in] pDependencies - const pointer to the dependencies on the memset execution node.
  !>  @param [in] numDependencies - the number of the dependencies.
  !>  @param [in] nodeParams -pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddExternalSemaphoresWaitNode_(pGraphNode,graph,pDependencies, &
        numDependencies,nodeParams) &
        bind(c, name="cudaGraphAddExternalSemaphoresWaitNode")
#else
    function hipGraphAddExternalSemaphoresWaitNode_(pGraphNode,graph,pDependencies, &
        numDependencies,nodeParams) &
        bind(c, name="hipGraphAddExternalSemaphoresWaitNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddExternalSemaphoresWaitNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipExternalSemaphoreWaitNodeParams) :: nodeParams
    end function
  end interface

  interface hipGraphAddExternalSemaphoresWaitNode

    module procedure hipGraphAddExternalSemaphoresWaitNode_opt
  end interface

  !>  @brief Creates a external semaphor signal node and adds it to a graph.
  !>
  !>  @param [out] pGraphNode - pointer to the graph node to create.
  !>  @param [in] graph - instance of the graph to add the created node.
  !>  @param [in] pDependencies - const pointer to the dependencies on the memset execution node.
  !>  @param [in] numDependencies - the number of the dependencies.
  !>  @param [in] nodeParams -pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface
#ifdef USE_CUDA_NAMES
    function hipGraphAddExternalSemaphoresSignalNode_(pGraphNode,graph,pDependencies, &
        numDependencies,nodeParams) &
        bind(c, name="cudaGraphAddExternalSemaphoresSignalNode")
#else
    function hipGraphAddExternalSemaphoresSignalNode_(pGraphNode,graph,pDependencies, &
        numDependencies,nodeParams) &
        bind(c, name="hipGraphAddExternalSemaphoresSignalNode")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphAddExternalSemaphoresSignalNode_
      type(c_ptr) :: pGraphNode
      type(c_ptr),value :: graph
      type(c_ptr),value :: pDependencies
      integer(c_size_t),value :: numDependencies
      type(hipExternalSemaphoreSignalNodeParams) :: nodeParams
    end function
  end interface

  interface hipGraphAddExternalSemaphoresSignalNode

    module procedure hipGraphAddExternalSemaphoresSignalNode_opt
  end interface

  !>  @brief Updates node parameters in the external semaphore signal node.
  !>
  !>  @param [in]  hNode      - Node from the graph from which graphExec was instantiated.
  !>  @param [in]  nodeParams  - Pointer to the params to be set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExternalSemaphoresSignalNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExternalSemaphoresSignalNodeSetParams_(hNode,nodeParams) &
        bind(c, name="cudaGraphExternalSemaphoresSignalNodeSetParams")
#else
    function hipGraphExternalSemaphoresSignalNodeSetParams_(hNode,nodeParams) &
        bind(c, name="hipGraphExternalSemaphoresSignalNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExternalSemaphoresSignalNodeSetParams_
      type(c_ptr),value :: hNode
      type(hipExternalSemaphoreSignalNodeParams) :: nodeParams
    end function
  end interface

  !>  @brief Updates node parameters in the external semaphore wait node.
  !>
  !>  @param [in]  hNode      - Node from the graph from which graphExec was instantiated.
  !>  @param [in]  nodeParams  - Pointer to the params to be set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExternalSemaphoresWaitNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExternalSemaphoresWaitNodeSetParams_(hNode,nodeParams) &
        bind(c, name="cudaGraphExternalSemaphoresWaitNodeSetParams")
#else
    function hipGraphExternalSemaphoresWaitNodeSetParams_(hNode,nodeParams) &
        bind(c, name="hipGraphExternalSemaphoresWaitNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExternalSemaphoresWaitNodeSetParams_
      type(c_ptr),value :: hNode
      type(hipExternalSemaphoreWaitNodeParams) :: nodeParams
    end function
  end interface

  !>  @brief Returns external semaphore signal node params.
  !>
  !>  @param [in]   hNode       - Node from the graph from which graphExec was instantiated.
  !>  @param [out]  params_out  - Pointer to params.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExternalSemaphoresSignalNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExternalSemaphoresSignalNodeGetParams_(hNode,params_out) &
        bind(c, name="cudaGraphExternalSemaphoresSignalNodeGetParams")
#else
    function hipGraphExternalSemaphoresSignalNodeGetParams_(hNode,params_out) &
        bind(c, name="hipGraphExternalSemaphoresSignalNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExternalSemaphoresSignalNodeGetParams_
      type(c_ptr),value :: hNode
      type(hipExternalSemaphoreSignalNodeParams) :: params_out
    end function
  end interface

  !>  @brief Returns external semaphore wait node params.
  !>
  !>  @param [in]   hNode       - Node from the graph from which graphExec was instantiated.
  !>  @param [out]  params_out  - Pointer to params.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExternalSemaphoresWaitNodeGetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExternalSemaphoresWaitNodeGetParams_(hNode,params_out) &
        bind(c, name="cudaGraphExternalSemaphoresWaitNodeGetParams")
#else
    function hipGraphExternalSemaphoresWaitNodeGetParams_(hNode,params_out) &
        bind(c, name="hipGraphExternalSemaphoresWaitNodeGetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExternalSemaphoresWaitNodeGetParams_
      type(c_ptr),value :: hNode
      type(hipExternalSemaphoreWaitNodeParams) :: params_out
    end function
  end interface

  !>  @brief Updates node parameters in the external semaphore signal node in the given graphExec.
  !>
  !>  @param [in]  hGraphExec - The executable graph in which to set the specified node.
  !>  @param [in]  hNode      - Node from the graph from which graphExec was instantiated.
  !>  @param [in]  nodeParams  - Pointer to the params to be set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecExternalSemaphoresSignalNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecExternalSemaphoresSignalNodeSetParams_(hGraphExec,hNode,nodeParams) &
        bind(c, name="cudaGraphExecExternalSemaphoresSignalNodeSetParams")
#else
    function hipGraphExecExternalSemaphoresSignalNodeSetParams_(hGraphExec,hNode,nodeParams) &
        bind(c, name="hipGraphExecExternalSemaphoresSignalNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecExternalSemaphoresSignalNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(hipExternalSemaphoreSignalNodeParams) :: nodeParams
    end function
  end interface

  !>  @brief Updates node parameters in the external semaphore wait node in the given graphExec.
  !>
  !>  @param [in]  hGraphExec - The executable graph in which to set the specified node.
  !>  @param [in]  hNode      - Node from the graph from which graphExec was instantiated.
  !>  @param [in]  nodeParams  - Pointer to the params to be set.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphExecExternalSemaphoresWaitNodeSetParams
#ifdef USE_CUDA_NAMES
    function hipGraphExecExternalSemaphoresWaitNodeSetParams_(hGraphExec,hNode,nodeParams) &
        bind(c, name="cudaGraphExecExternalSemaphoresWaitNodeSetParams")
#else
    function hipGraphExecExternalSemaphoresWaitNodeSetParams_(hGraphExec,hNode,nodeParams) &
        bind(c, name="hipGraphExecExternalSemaphoresWaitNodeSetParams")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphExecExternalSemaphoresWaitNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(hipExternalSemaphoreWaitNodeParams) :: nodeParams
    end function
  end interface

  !>  @brief Gets a memcpy node's parameters.
  !>
  !>  @param [in] hNode - instance of the node to get parameters from.
  !>  @param [out] nodeParams - pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipDrvGraphMemcpyNodeGetParams
    function hipDrvGraphMemcpyNodeGetParams_(hNode,nodeParams) &
        bind(c, name="hipDrvGraphMemcpyNodeGetParams")
      import
      implicit none
      integer(c_int) :: hipDrvGraphMemcpyNodeGetParams_
      type(c_ptr),value :: hNode
      type(HIP_MEMCPY3D) :: nodeParams
    end function
  end interface
#endif

  !>  @brief Sets a memcpy node's parameters.
  !>
  !>  @param [in] hNode - instance of the node to Set parameters for.
  !>  @param [out] nodeParams - pointer to the parameters.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipDrvGraphMemcpyNodeSetParams
    function hipDrvGraphMemcpyNodeSetParams_(hNode,nodeParams) &
        bind(c, name="hipDrvGraphMemcpyNodeSetParams")
      import
      implicit none
      integer(c_int) :: hipDrvGraphMemcpyNodeSetParams_
      type(c_ptr),value :: hNode
      type(HIP_MEMCPY3D) :: nodeParams
    end function
  end interface
#endif

  !>  @brief Creates a memset node and adds it to a graph.
  !>
  !>  @param [out] phGraphNode - pointer to graph node to create.
  !>  @param [in] hGraph - instance of graph to add the created node to.
  !>  @param [in] dependencies - const pointer to the dependencies on the memset execution node.
  !>  @param [in] numDependencies - number of the dependencies.
  !>  @param [in] memsetParams - const pointer to the parameters for the memory set.
  !>  @param [in] ctx - cotext related to current device.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface
    function hipDrvGraphAddMemsetNode_(phGraphNode,hGraph,dependencies,numDependencies, &
        memsetParams,ctx) &
        bind(c, name="hipDrvGraphAddMemsetNode")
      import
      implicit none
      integer(c_int) :: hipDrvGraphAddMemsetNode_
      type(c_ptr) :: phGraphNode
      type(c_ptr),value :: hGraph
      type(c_ptr),value :: dependencies
      integer(c_size_t),value :: numDependencies
      type(hipMemsetParams) :: memsetParams
      type(c_ptr),value :: ctx
    end function
  end interface

  interface hipDrvGraphAddMemsetNode

    module procedure hipDrvGraphAddMemsetNode_opt
  end interface
#endif

  !>  @brief Creates a memory free node and adds it to a graph
  !>
  !>  @param [out] phGraphNode - Pointer to the graph node to create and add to the graph
  !>  @param [in]  hGraph - Instance of the graph the node to be added
  !>  @param [in]  dependencies - Const pointer to the node dependencies
  !>  @param [in]  numDependencies - The number of dependencies
  !>  @param [in]  dptr - Pointer to the memory to be freed
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface
    function hipDrvGraphAddMemFreeNode_(phGraphNode,hGraph,dependencies,numDependencies,dptr) &
        bind(c, name="hipDrvGraphAddMemFreeNode")
      import
      implicit none
      integer(c_int) :: hipDrvGraphAddMemFreeNode_
      type(c_ptr) :: phGraphNode
      type(c_ptr),value :: hGraph
      type(c_ptr),value :: dependencies
      integer(c_size_t),value :: numDependencies
      type(c_ptr),value :: dptr
    end function
  end interface

  interface hipDrvGraphAddMemFreeNode

    module procedure hipDrvGraphAddMemFreeNode_opt
  end interface
#endif

  !>  @brief Sets the parameters for a memcpy node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - instance of the executable graph with the node.
  !>  @param [in] hNode - instance of the node to set parameters to.
  !>  @param [in] copyParams - const pointer to the memcpy node params.
  !>  @param [in] ctx - cotext related to current device.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipDrvGraphExecMemcpyNodeSetParams
    function hipDrvGraphExecMemcpyNodeSetParams_(hGraphExec,hNode,copyParams,ctx) &
        bind(c, name="hipDrvGraphExecMemcpyNodeSetParams")
      import
      implicit none
      integer(c_int) :: hipDrvGraphExecMemcpyNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(HIP_MEMCPY3D) :: copyParams
      type(c_ptr),value :: ctx
    end function
  end interface
#endif

  !>  @brief Sets the parameters for a memset node in the given graphExec.
  !>
  !>  @param [in] hGraphExec - instance of the executable graph with the node.
  !>  @param [in] hNode - instance of the node to set parameters to.
  !>  @param [in] memsetParams - pointer to the parameters.
  !>  @param [in] ctx - cotext related to current device.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
#ifndef USE_CUDA_NAMES
  interface hipDrvGraphExecMemsetNodeSetParams
    function hipDrvGraphExecMemsetNodeSetParams_(hGraphExec,hNode,memsetParams,ctx) &
        bind(c, name="hipDrvGraphExecMemsetNodeSetParams")
      import
      implicit none
      integer(c_int) :: hipDrvGraphExecMemsetNodeSetParams_
      type(c_ptr),value :: hGraphExec
      type(c_ptr),value :: hNode
      type(hipMemsetParams) :: memsetParams
      type(c_ptr),value :: ctx
    end function
  end interface
#endif

  !>  @brief Frees an address range reservation made via hipMemAddressReserve
  !>
  !>  @param [in] devPtr - starting address of the range.
  !>  @param [in] size - size of the range.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemAddressFree
#ifdef USE_CUDA_NAMES
    function hipMemAddressFree_(devPtr,mySize) bind(c, name="cuMemAddressFree")
#else
    function hipMemAddressFree_(devPtr,mySize) bind(c, name="hipMemAddressFree")
#endif
      import
      implicit none
      integer(c_int) :: hipMemAddressFree_
      type(c_ptr),value :: devPtr
      integer(c_size_t),value :: mySize
    end function
  end interface

  !>  @brief Reserves an address range
  !>
  !>  @param [out] ptr - starting address of the reserved range.
  !>  @param [in] size - size of the reservation.
  !>  @param [in] alignment - alignment of the address.
  !>  @param [in] addr - requested starting address of the range.
  !>  @param [in] flags - currently unused, must be zero.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemAddressReserve
#ifdef USE_CUDA_NAMES
    function hipMemAddressReserve_(ptr,mySize,alignment,addr,flags) &
        bind(c, name="cuMemAddressReserve")
#else
    function hipMemAddressReserve_(ptr,mySize,alignment,addr,flags) &
        bind(c, name="hipMemAddressReserve")
#endif
      import
      implicit none
      integer(c_int) :: hipMemAddressReserve_
      type(c_ptr) :: ptr
      integer(c_size_t),value :: mySize
      integer(c_size_t),value :: alignment
      type(c_ptr),value :: addr
      integer(c_int64_t),value :: flags
    end function
  end interface

  !>  @brief Creates a memory handle for the allocation described by the properties and given size
  !>
  !>  @param [out] handle - value of the returned handle.
  !>  @param [in] size - size of the allocation.
  !>  @param [in] prop - properties of the allocation.
  !>  @param [in] flags - currently unused, must be zero.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  This API creates a memory allocation on the target device specified through the prop
  !>  structure.
  !>  The prop allocation type must be specified as either `hipMemAllocationTypePinned` or
  !>  `hipMemAllocationTypeUncached`.
  !>  The prop location type must be specified as `hipMemLocationTypeDevice` or
  !>  `hipMemLocationTypeHost`.
  !>  Any other value results in `hipErrorInvalidValue`.
  interface hipMemCreate
#ifdef USE_CUDA_NAMES
    function hipMemCreate_(handle,mySize,prop,flags) bind(c, name="cuMemCreate")
#else
    function hipMemCreate_(handle,mySize,prop,flags) bind(c, name="hipMemCreate")
#endif
      import
      implicit none
      integer(c_int) :: hipMemCreate_
      type(c_ptr) :: handle
      integer(c_size_t),value :: mySize
      type(hipMemAllocationProp) :: prop
      integer(c_int64_t),value :: flags
    end function
  end interface

  !>  @brief Exports an allocation to a requested shareable handle type.
  !>
  !>  @param [out] shareableHandle - value of the returned handle.
  !>  @param [in] handle - handle to share.
  !>  @param [in] handleType - type of the shareable handle.
  !>  @param [in] flags - currently unused, must be zero.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemExportToShareableHandle
#ifdef USE_CUDA_NAMES
    function hipMemExportToShareableHandle_(shareableHandle,handle,handleType,flags) &
        bind(c, name="cuMemExportToShareableHandle")
#else
    function hipMemExportToShareableHandle_(shareableHandle,handle,handleType,flags) &
        bind(c, name="hipMemExportToShareableHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipMemExportToShareableHandle_
      type(c_ptr),value :: shareableHandle
      type(c_ptr),value :: handle
      integer(c_int),value :: handleType
      integer(c_int64_t),value :: flags
    end function
  end interface

  !>  @brief Get the access flags set for the given location and ptr.
  !>
  !>  @param [out] flags - flags for this location.
  !>  @param [in] location - target location.
  !>  @param [in] ptr - address to check the access flags.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemGetAccess
#ifdef USE_CUDA_NAMES
    function hipMemGetAccess_(flags,location,ptr) bind(c, name="cuMemGetAccess")
#else
    function hipMemGetAccess_(flags,location,ptr) bind(c, name="hipMemGetAccess")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetAccess_
      type(c_ptr),value :: flags
      type(hipMemLocation) :: location
      type(c_ptr),value :: ptr
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipMemGetAccess_typed
#endif
  end interface

  !>  @brief Calculates either the minimal or recommended granularity.
  !>
  !>  @param [out] granularity - returned granularity.
  !>  @param [in] prop - location properties.
  !>  @param [in] option - determines which granularity to return.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemGetAllocationGranularity
#ifdef USE_CUDA_NAMES
    function hipMemGetAllocationGranularity_(granularity,prop,option) &
        bind(c, name="cuMemGetAllocationGranularity")
#else
    function hipMemGetAllocationGranularity_(granularity,prop,option) &
        bind(c, name="hipMemGetAllocationGranularity")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetAllocationGranularity_
      type(c_ptr),value :: granularity
      type(hipMemAllocationProp) :: prop
      integer(c_int),value :: option
    end function

#ifndef USE_CUDA_NAMES
    module procedure hipMemGetAllocationGranularity_typed
#endif
  end interface

  !>  @brief Retrieve the property structure of the given handle.
  !>
  !>  @param [out] prop - properties of the given handle.
  !>  @param [in] handle - handle to perform the query on.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemGetAllocationPropertiesFromHandle
#ifdef USE_CUDA_NAMES
    function hipMemGetAllocationPropertiesFromHandle_(prop,handle) &
        bind(c, name="cuMemGetAllocationPropertiesFromHandle")
#else
    function hipMemGetAllocationPropertiesFromHandle_(prop,handle) &
        bind(c, name="hipMemGetAllocationPropertiesFromHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipMemGetAllocationPropertiesFromHandle_
      type(hipMemAllocationProp) :: prop
      type(c_ptr),value :: handle
    end function
  end interface

  !>  @brief Imports an allocation from a requested shareable handle type.
  !>
  !>  @param [out] handle - returned value.
  !>  @param [in] osHandle - shareable handle representing the memory allocation.
  !>  @param [in] shHandleType - handle type.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  !>
  !>  @note  This API is implemented on Linux and is under development on Microsoft Windows.
  interface hipMemImportFromShareableHandle
#ifdef USE_CUDA_NAMES
    function hipMemImportFromShareableHandle_(handle,osHandle,shHandleType) &
        bind(c, name="cuMemImportFromShareableHandle")
#else
    function hipMemImportFromShareableHandle_(handle,osHandle,shHandleType) &
        bind(c, name="hipMemImportFromShareableHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipMemImportFromShareableHandle_
      type(c_ptr) :: handle
      type(c_ptr),value :: osHandle
      integer(c_int),value :: shHandleType
    end function
  end interface

  !>  @brief Maps an allocation handle to a reserved virtual address range.
  !>
  !>  @param [in] ptr - address where the memory will be mapped.
  !>  @param [in] size - size of the mapping.
  !>  @param [in] offset - offset into the memory, currently must be zero.
  !>  @param [in] handle - memory allocation to be mapped.
  !>  @param [in] flags - currently unused, must be zero.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemMap
#ifdef USE_CUDA_NAMES
    function hipMemMap_(ptr,mySize,offset,handle,flags) bind(c, name="cuMemMap")
#else
    function hipMemMap_(ptr,mySize,offset,handle,flags) bind(c, name="hipMemMap")
#endif
      import
      implicit none
      integer(c_int) :: hipMemMap_
      type(c_ptr),value :: ptr
      integer(c_size_t),value :: mySize
      integer(c_size_t),value :: offset
      type(c_ptr),value :: handle
      integer(c_int64_t),value :: flags
    end function
  end interface

  !>  @brief Maps or unmaps subregions of sparse HIP arrays and sparse HIP mipmapped arrays.
  !>
  !>  @param [in] mapInfoList - list of hipArrayMapInfo.
  !>  @param [in] count - number of hipArrayMapInfo in mapInfoList.
  !>  @param [in] stream - stream identifier for the stream to use for map or unmap operations.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemMapArrayAsync
#ifdef USE_CUDA_NAMES
    function hipMemMapArrayAsync_(mapInfoList,count,stream) bind(c, name="cuMemMapArrayAsync")
#else
    function hipMemMapArrayAsync_(mapInfoList,count,stream) bind(c, name="hipMemMapArrayAsync")
#endif
      import
      implicit none
      integer(c_int) :: hipMemMapArrayAsync_
      type(hipArrayMapInfo) :: mapInfoList(*)
      integer(c_int),value :: count
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Release a memory handle representing a memory allocation which was previously allocated
  !>  through hipMemCreate.
  !>
  !>  @param [in] handle - handle of the memory allocation.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemRelease
#ifdef USE_CUDA_NAMES
    function hipMemRelease_(handle) bind(c, name="cuMemRelease")
#else
    function hipMemRelease_(handle) bind(c, name="hipMemRelease")
#endif
      import
      implicit none
      integer(c_int) :: hipMemRelease_
      type(c_ptr),value :: handle
    end function
  end interface

  !>  @brief Returns the allocation handle of the backing memory allocation given the address.
  !>
  !>  @param [out] handle - handle representing addr.
  !>  @param [in] addr - address to look up.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemRetainAllocationHandle
#ifdef USE_CUDA_NAMES
    function hipMemRetainAllocationHandle_(handle,addr) bind(c, name="cuMemRetainAllocationHandle")
#else
    function hipMemRetainAllocationHandle_(handle,addr) bind(c, name="hipMemRetainAllocationHandle")
#endif
      import
      implicit none
      integer(c_int) :: hipMemRetainAllocationHandle_
      type(c_ptr) :: handle
      type(c_ptr),value :: addr
    end function
  end interface

  !>  @brief Set the access flags for each location specified in desc for the given virtual address
  !>  range.
  !>
  !>  @param [in] ptr - starting address of the virtual address range.
  !>  @param [in] size - size of the range.
  !>  @param [in] desc - array of hipMemAccessDesc.
  !>  @param [in] count - number of hipMemAccessDesc in desc.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemSetAccess
#ifdef USE_CUDA_NAMES
    function hipMemSetAccess_(ptr,mySize,desc,count) bind(c, name="cuMemSetAccess")
#else
    function hipMemSetAccess_(ptr,mySize,desc,count) bind(c, name="hipMemSetAccess")
#endif
      import
      implicit none
      integer(c_int) :: hipMemSetAccess_
      type(c_ptr),value :: ptr
      integer(c_size_t),value :: mySize
      type(hipMemAccessDesc) :: desc(*)
      integer(c_size_t),value :: count
    end function
  end interface

  !>  @brief Unmap memory allocation of a given address range.
  !>
  !>  @param [in] ptr - starting address of the range to unmap.
  !>  @param [in] size - size of the virtual address range.
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorNotSupported`
  interface hipMemUnmap
#ifdef USE_CUDA_NAMES
    function hipMemUnmap_(ptr,mySize) bind(c, name="cuMemUnmap")
#else
    function hipMemUnmap_(ptr,mySize) bind(c, name="hipMemUnmap")
#endif
      import
      implicit none
      integer(c_int) :: hipMemUnmap_
      type(c_ptr),value :: ptr
      integer(c_size_t),value :: mySize
    end function
  end interface

  !>  @brief Maps a graphics resource for access.
  !>
  !>  @param [in] count - Number of resources to map.
  !>  @param [in] resources - Pointer of resources to map.
  !>  @param [in] stream - Stream for synchronization.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorUnknown`,
  !>  `hipErrorInvalidResourceHandle`
  interface hipGraphicsMapResources
#ifdef USE_CUDA_NAMES
    function hipGraphicsMapResources_(count,resources,stream) &
        bind(c, name="cudaGraphicsMapResources")
#else
    function hipGraphicsMapResources_(count,resources,stream) &
        bind(c, name="hipGraphicsMapResources")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphicsMapResources_
      integer(c_int),value :: count
      type(c_ptr) :: resources(*)
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Get an array through which to access a subresource of a mapped graphics resource.
  !>
  !>  @param [out] array - Pointer of array through which a subresource of resource may be accessed.
  !>  @param [in] resource - Mapped resource to access.
  !>  @param [in] arrayIndex - Array index for the subresource to access.
  !>  @param [in] mipLevel - Mipmap level for the subresource to access.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @note  In this API, the value of arrayIndex higher than zero is currently not supported.
  interface hipGraphicsSubResourceGetMappedArray
#ifdef USE_CUDA_NAMES
    function hipGraphicsSubResourceGetMappedArray_(array,resource,arrayIndex,mipLevel) &
        bind(c, name="cudaGraphicsSubResourceGetMappedArray")
#else
    function hipGraphicsSubResourceGetMappedArray_(array,resource,arrayIndex,mipLevel) &
        bind(c, name="hipGraphicsSubResourceGetMappedArray")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphicsSubResourceGetMappedArray_
      type(c_ptr) :: array
      type(c_ptr),value :: resource
      integer(c_int),value :: arrayIndex
      integer(c_int),value :: mipLevel
    end function
  end interface

  !>  @brief Gets device accessible address of a graphics resource.
  !>
  !>  @param [out] devPtr - Pointer of device through which graphic resource may be accessed.
  !>  @param [out] size - Size of the buffer accessible from devPtr.
  !>  @param [in] resource - Mapped resource to access.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipGraphicsResourceGetMappedPointer
#ifdef USE_CUDA_NAMES
    function hipGraphicsResourceGetMappedPointer_(devPtr,mySize,resource) &
        bind(c, name="cudaGraphicsResourceGetMappedPointer")
#else
    function hipGraphicsResourceGetMappedPointer_(devPtr,mySize,resource) &
        bind(c, name="hipGraphicsResourceGetMappedPointer")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphicsResourceGetMappedPointer_
      type(c_ptr) :: devPtr
      type(c_ptr),value :: mySize
      type(c_ptr),value :: resource
    end function

    module procedure hipGraphicsResourceGetMappedPointer_typed
  end interface

  !>  @brief Unmaps graphics resources.
  !>
  !>  @param [in] count - Number of resources to unmap.
  !>  @param [in] resources - Pointer of resources to unmap.
  !>  @param [in] stream - Stream for synchronization.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`, `hipErrorUnknown`, `hipErrorContextIsDestroyed`
  interface hipGraphicsUnmapResources
#ifdef USE_CUDA_NAMES
    function hipGraphicsUnmapResources_(count,resources,stream) &
        bind(c, name="cudaGraphicsUnmapResources")
#else
    function hipGraphicsUnmapResources_(count,resources,stream) &
        bind(c, name="hipGraphicsUnmapResources")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphicsUnmapResources_
      integer(c_int),value :: count
      type(c_ptr) :: resources(*)
      type(c_ptr),value :: stream
    end function
  end interface

  !>  @brief Unregisters a graphics resource.
  !>
  !>  @param [in] resource - Graphics resources to unregister.
  !>
  !>  @returns `hipSuccess`
  interface hipGraphicsUnregisterResource
#ifdef USE_CUDA_NAMES
    function hipGraphicsUnregisterResource_(resource) bind(c, name="cudaGraphicsUnregisterResource")
#else
    function hipGraphicsUnregisterResource_(resource) bind(c, name="hipGraphicsUnregisterResource")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphicsUnregisterResource_
      type(c_ptr),value :: resource
    end function
  end interface

  !>  @brief Create a surface object.
  !>
  !>  @param [out] pSurfObject  Pointer of surface object to be created.
  !>  @param [in] pResDesc  Pointer of suface object descriptor.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipCreateSurfaceObject
#ifdef USE_CUDA_NAMES
    function hipCreateSurfaceObject_(pSurfObject,pResDesc) bind(c, name="cudaCreateSurfaceObject")
#else
    function hipCreateSurfaceObject_(pSurfObject,pResDesc) bind(c, name="hipCreateSurfaceObject")
#endif
      import
      implicit none
      integer(c_int) :: hipCreateSurfaceObject_
      type(c_ptr) :: pSurfObject
      type(hipResourceDesc) :: pResDesc
    end function
  end interface

  !>  @brief Destroy a surface object.
  !>
  !>  @param [in] surfaceObject  Surface object to be destroyed.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipDestroySurfaceObject
#ifdef USE_CUDA_NAMES
    function hipDestroySurfaceObject_(surfaceObject) bind(c, name="cudaDestroySurfaceObject")
#else
    function hipDestroySurfaceObject_(surfaceObject) bind(c, name="hipDestroySurfaceObject")
#endif
      import
      implicit none
      integer(c_int) :: hipDestroySurfaceObject_
      type(c_ptr),value :: surfaceObject
    end function
  end interface

  !>  @brief Enable HIP runtime logging.
  !>
  !>  This function enables the HIP runtime logging mechanism, allowing diagnostic
  !>  and trace information to be captured during HIP API execution.
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipExtDisableLogging, hipExtSetLoggingParams
#ifndef USE_CUDA_NAMES
  interface hipExtEnableLogging
    function hipExtEnableLogging_() bind(c, name="hipExtEnableLogging")
      import
      implicit none
      integer(c_int) :: hipExtEnableLogging_
    end function
  end interface
#endif

  !>  @brief Disable HIP runtime logging.
  !>
  !>  This function disables the HIP runtime logging mechanism, stopping the capture
  !>  of diagnostic and trace information during HIP API execution.
  !>
  !>  @returns `hipSuccess`
  !>
  !>  @see hipExtEnableLogging, hipExtSetLoggingParams
#ifndef USE_CUDA_NAMES
  interface hipExtDisableLogging
    function hipExtDisableLogging_() bind(c, name="hipExtDisableLogging")
      import
      implicit none
      integer(c_int) :: hipExtDisableLogging_
    end function
  end interface
#endif

  !>  @brief Set HIP runtime logging parameters.
  !>
  !>  This function configures the logging behavior of the HIP runtime, including
  !>  the verbosity level, buffer size, and which components to log.
  !>
  !>  @param [in] log_level The logging verbosity level. Higher values produce more detailed output.
  !>  @param [in] log_size   Reserved for future use. Currently not implemented.
  !>  @param [in] log_mask   A bitmask specifying which HIP runtime components to log.
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  !>
  !>  @see hipExtEnableLogging, hipExtDisableLogging
#ifndef USE_CUDA_NAMES
  interface hipExtSetLoggingParams
    function hipExtSetLoggingParams_(log_level,log_size,log_mask) &
        bind(c, name="hipExtSetLoggingParams")
      import
      implicit none
      integer(c_int) :: hipExtSetLoggingParams_
      integer(c_size_t),value :: log_level
      integer(c_size_t),value :: log_size
      integer(c_size_t),value :: log_mask
    end function
  end interface
#endif

  interface hipMemcpy_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy_spt_(dst,src,sizeBytes,myKind) bind(c, name="cudaMemcpy_ptds")
#else
    function hipMemcpy_spt_(dst,src,sizeBytes,myKind) bind(c, name="hipMemcpy_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy_spt_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpyToSymbol_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpyToSymbol_spt_(symbol,src,sizeBytes,offset,myKind) &
        bind(c, name="cudaMemcpyToSymbol_ptds")
#else
    function hipMemcpyToSymbol_spt_(symbol,src,sizeBytes,offset,myKind) &
        bind(c, name="hipMemcpyToSymbol_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyToSymbol_spt_
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpyFromSymbol_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpyFromSymbol_spt_(dst,symbol,sizeBytes,offset,myKind) &
        bind(c, name="cudaMemcpyFromSymbol_ptds")
#else
    function hipMemcpyFromSymbol_spt_(dst,symbol,sizeBytes,offset,myKind) &
        bind(c, name="hipMemcpyFromSymbol_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyFromSymbol_spt_
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpy2D_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy2D_spt_(dst,dpitch,src,spitch,width,height,myKind) &
        bind(c, name="cudaMemcpy2D_ptds")
#else
    function hipMemcpy2D_spt_(dst,dpitch,src,spitch,width,height,myKind) &
        bind(c, name="hipMemcpy2D_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2D_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dpitch
      type(c_ptr),value :: src
      integer(c_size_t),value :: spitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpy2DFromArray_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DFromArray_spt_(dst,dpitch,src,wOffset,hOffset,width,height,myKind) &
        bind(c, name="cudaMemcpy2DFromArray_ptds")
#else
    function hipMemcpy2DFromArray_spt_(dst,dpitch,src,wOffset,hOffset,width,height,myKind) &
        bind(c, name="hipMemcpy2DFromArray_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DFromArray_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dpitch
      type(c_ptr),value :: src
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpy3D_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy3D_spt_(p) bind(c, name="cudaMemcpy3D_ptds")
#else
    function hipMemcpy3D_spt_(p) bind(c, name="hipMemcpy3D_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3D_spt_
      type(hipMemcpy3DParms) :: p
    end function
  end interface

  interface hipMemset_spt
#ifdef USE_CUDA_NAMES
    function hipMemset_spt_(dst,myValue,sizeBytes) bind(c, name="cudaMemset_ptds")
#else
    function hipMemset_spt_(dst,myValue,sizeBytes) bind(c, name="hipMemset_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset_spt_
      type(c_ptr),value :: dst
      integer(c_int),value :: myValue
      integer(c_size_t),value :: sizeBytes
    end function
  end interface

  interface hipMemsetAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemsetAsync_spt_(dst,myValue,sizeBytes,stream) bind(c, name="cudaMemsetAsync_ptsz")
#else
    function hipMemsetAsync_spt_(dst,myValue,sizeBytes,stream) bind(c, name="hipMemsetAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemsetAsync_spt_
      type(c_ptr),value :: dst
      integer(c_int),value :: myValue
      integer(c_size_t),value :: sizeBytes
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemset2D_spt
#ifdef USE_CUDA_NAMES
    function hipMemset2D_spt_(dst,pitch,myValue,width,height) bind(c, name="cudaMemset2D_ptds")
#else
    function hipMemset2D_spt_(dst,pitch,myValue,width,height) bind(c, name="hipMemset2D_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset2D_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: pitch
      integer(c_int),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
    end function
  end interface

  interface hipMemset2DAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemset2DAsync_spt_(dst,pitch,myValue,width,height,stream) &
        bind(c, name="cudaMemset2DAsync_ptsz")
#else
    function hipMemset2DAsync_spt_(dst,pitch,myValue,width,height,stream) &
        bind(c, name="hipMemset2DAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset2DAsync_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: pitch
      integer(c_int),value :: myValue
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemset3DAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemset3DAsync_spt_(pitchedDevPtr,myValue,extent,stream) &
        bind(c, name="cudaMemset3DAsync_ptsz")
#else
    function hipMemset3DAsync_spt_(pitchedDevPtr,myValue,extent,stream) &
        bind(c, name="hipMemset3DAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset3DAsync_spt_
      type(hipPitchedPtr),value :: pitchedDevPtr
      integer(c_int),value :: myValue
      type(hipExtent),value :: extent
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemset3D_spt
#ifdef USE_CUDA_NAMES
    function hipMemset3D_spt_(pitchedDevPtr,myValue,extent) bind(c, name="cudaMemset3D_ptds")
#else
    function hipMemset3D_spt_(pitchedDevPtr,myValue,extent) bind(c, name="hipMemset3D_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemset3D_spt_
      type(hipPitchedPtr),value :: pitchedDevPtr
      integer(c_int),value :: myValue
      type(hipExtent),value :: extent
    end function
  end interface

  interface hipMemcpyAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpyAsync_spt_(dst,src,sizeBytes,myKind,stream) &
        bind(c, name="cudaMemcpyAsync_ptsz")
#else
    function hipMemcpyAsync_spt_(dst,src,sizeBytes,myKind,stream) bind(c, name="hipMemcpyAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyAsync_spt_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemcpy3DAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy3DAsync_spt_(p,stream) bind(c, name="cudaMemcpy3DAsync_ptsz")
#else
    function hipMemcpy3DAsync_spt_(p,stream) bind(c, name="hipMemcpy3DAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy3DAsync_spt_
      type(hipMemcpy3DParms) :: p
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemcpy2DAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DAsync_spt_(dst,dpitch,src,spitch,width,height,myKind,stream) &
        bind(c, name="cudaMemcpy2DAsync_ptsz")
#else
    function hipMemcpy2DAsync_spt_(dst,dpitch,src,spitch,width,height,myKind,stream) &
        bind(c, name="hipMemcpy2DAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DAsync_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dpitch
      type(c_ptr),value :: src
      integer(c_size_t),value :: spitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemcpyFromSymbolAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpyFromSymbolAsync_spt_(dst,symbol,sizeBytes,offset,myKind,stream) &
        bind(c, name="cudaMemcpyFromSymbolAsync_ptsz")
#else
    function hipMemcpyFromSymbolAsync_spt_(dst,symbol,sizeBytes,offset,myKind,stream) &
        bind(c, name="hipMemcpyFromSymbolAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyFromSymbolAsync_spt_
      type(c_ptr),value :: dst
      type(c_ptr),value :: symbol
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemcpyToSymbolAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpyToSymbolAsync_spt_(symbol,src,sizeBytes,offset,myKind,stream) &
        bind(c, name="cudaMemcpyToSymbolAsync_ptsz")
#else
    function hipMemcpyToSymbolAsync_spt_(symbol,src,sizeBytes,offset,myKind,stream) &
        bind(c, name="hipMemcpyToSymbolAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyToSymbolAsync_spt_
      type(c_ptr),value :: symbol
      type(c_ptr),value :: src
      integer(c_size_t),value :: sizeBytes
      integer(c_size_t),value :: offset
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemcpyFromArray_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpyFromArray_spt_(dst,src,wOffsetSrc,hOffset,count,myKind) &
        bind(c, name="cudaMemcpyFromArray_ptds")
#else
    function hipMemcpyFromArray_spt_(dst,src,wOffsetSrc,hOffset,count,myKind) &
        bind(c, name="hipMemcpyFromArray_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpyFromArray_spt_
      type(c_ptr),value :: dst
      type(c_ptr),value :: src
      integer(c_size_t),value :: wOffsetSrc
      integer(c_size_t),value :: hOffset
      integer(c_size_t),value :: count
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpy2DToArray_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DToArray_spt_(dst,wOffset,hOffset,src,spitch,width,height,myKind) &
        bind(c, name="cudaMemcpy2DToArray_ptds")
#else
    function hipMemcpy2DToArray_spt_(dst,wOffset,hOffset,src,spitch,width,height,myKind) &
        bind(c, name="hipMemcpy2DToArray_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DToArray_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      type(c_ptr),value :: src
      integer(c_size_t),value :: spitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
    end function
  end interface

  interface hipMemcpy2DFromArrayAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DFromArrayAsync_spt_(dst,dpitch,src,wOffsetSrc,hOffsetSrc,width,height, &
        myKind,stream) &
        bind(c, name="cudaMemcpy2DFromArrayAsync_ptsz")
#else
    function hipMemcpy2DFromArrayAsync_spt_(dst,dpitch,src,wOffsetSrc,hOffsetSrc,width,height, &
        myKind,stream) &
        bind(c, name="hipMemcpy2DFromArrayAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DFromArrayAsync_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: dpitch
      type(c_ptr),value :: src
      integer(c_size_t),value :: wOffsetSrc
      integer(c_size_t),value :: hOffsetSrc
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipMemcpy2DToArrayAsync_spt
#ifdef USE_CUDA_NAMES
    function hipMemcpy2DToArrayAsync_spt_(dst,wOffset,hOffset,src,spitch,width,height,myKind, &
        stream) &
        bind(c, name="cudaMemcpy2DToArrayAsync_ptsz")
#else
    function hipMemcpy2DToArrayAsync_spt_(dst,wOffset,hOffset,src,spitch,width,height,myKind, &
        stream) &
        bind(c, name="hipMemcpy2DToArrayAsync_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipMemcpy2DToArrayAsync_spt_
      type(c_ptr),value :: dst
      integer(c_size_t),value :: wOffset
      integer(c_size_t),value :: hOffset
      type(c_ptr),value :: src
      integer(c_size_t),value :: spitch
      integer(c_size_t),value :: width
      integer(c_size_t),value :: height
      integer(c_int),value :: myKind
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipStreamQuery_spt
#ifdef USE_CUDA_NAMES
    function hipStreamQuery_spt_(stream) bind(c, name="cudaStreamQuery_ptsz")
#else
    function hipStreamQuery_spt_(stream) bind(c, name="hipStreamQuery_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamQuery_spt_
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipStreamSynchronize_spt
#ifdef USE_CUDA_NAMES
    function hipStreamSynchronize_spt_(stream) bind(c, name="cudaStreamSynchronize_ptsz")
#else
    function hipStreamSynchronize_spt_(stream) bind(c, name="hipStreamSynchronize_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamSynchronize_spt_
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipStreamGetPriority_spt
#ifdef USE_CUDA_NAMES
    function hipStreamGetPriority_spt_(stream,priority) bind(c, name="cudaStreamGetPriority_ptsz")
#else
    function hipStreamGetPriority_spt_(stream,priority) bind(c, name="hipStreamGetPriority_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetPriority_spt_
      type(c_ptr),value :: stream
      type(c_ptr),value :: priority
    end function

    module procedure hipStreamGetPriority_spt_typed
  end interface

  interface hipStreamWaitEvent_spt
#ifdef USE_CUDA_NAMES
    function hipStreamWaitEvent_spt_(stream,event,flags) bind(c, name="cudaStreamWaitEvent_ptsz")
#else
    function hipStreamWaitEvent_spt_(stream,event,flags) bind(c, name="hipStreamWaitEvent_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamWaitEvent_spt_
      type(c_ptr),value :: stream
      type(c_ptr),value :: event
      integer(c_int),value :: flags
    end function
  end interface

  interface hipStreamGetFlags_spt
#ifdef USE_CUDA_NAMES
    function hipStreamGetFlags_spt_(stream,flags) bind(c, name="cudaStreamGetFlags_ptsz")
#else
    function hipStreamGetFlags_spt_(stream,flags) bind(c, name="hipStreamGetFlags_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetFlags_spt_
      type(c_ptr),value :: stream
      type(c_ptr),value :: flags
    end function

    module procedure hipStreamGetFlags_spt_typed
  end interface

  interface hipStreamAddCallback_spt
#ifdef USE_CUDA_NAMES
    function hipStreamAddCallback_spt_(stream,callback,userData,flags) &
        bind(c, name="cudaStreamAddCallback_ptsz")
#else
    function hipStreamAddCallback_spt_(stream,callback,userData,flags) &
        bind(c, name="hipStreamAddCallback_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamAddCallback_spt_
      type(c_ptr),value :: stream
      type(c_funptr),value :: callback
      type(c_ptr),value :: userData
      integer(c_int),value :: flags
    end function
  end interface

  interface hipEventRecord_spt
#ifdef USE_CUDA_NAMES
    function hipEventRecord_spt_(event,stream) bind(c, name="cudaEventRecord_ptsz")
#else
    function hipEventRecord_spt_(event,stream) bind(c, name="hipEventRecord_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipEventRecord_spt_
      type(c_ptr),value :: event
      type(c_ptr),value :: stream
    end function
  end interface

  interface
#ifdef USE_CUDA_NAMES
    function hipLaunchCooperativeKernel_spt_(f,gridDim,blockDim,kernelParams,sharedMemBytes, &
        hStream) &
        bind(c, name="cudaLaunchCooperativeKernel_ptsz")
#else
    function hipLaunchCooperativeKernel_spt_(f,gridDim,blockDim,kernelParams,sharedMemBytes, &
        hStream) &
        bind(c, name="hipLaunchCooperativeKernel_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchCooperativeKernel_spt_
      type(c_ptr),value :: f
      type(dim3),value :: gridDim
      type(dim3),value :: blockDim
      type(c_ptr),value :: kernelParams
      integer(c_int32_t),value :: sharedMemBytes
      type(c_ptr),value :: hStream
    end function
  end interface

  interface hipLaunchCooperativeKernel_spt

    module procedure hipLaunchCooperativeKernel_spt_opt
  end interface

  interface
#ifdef USE_CUDA_NAMES
    function hipLaunchKernel_spt_(function_address,numBlocks,dimBlocks,args,sharedMemBytes,stream) &
        bind(c, name="cudaLaunchKernel_ptsz")
#else
    function hipLaunchKernel_spt_(function_address,numBlocks,dimBlocks,args,sharedMemBytes,stream) &
        bind(c, name="hipLaunchKernel_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchKernel_spt_
      type(c_ptr),value :: function_address
      type(dim3),value :: numBlocks
      type(dim3),value :: dimBlocks
      type(c_ptr),value :: args
      integer(c_size_t),value :: sharedMemBytes
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipLaunchKernel_spt

    module procedure hipLaunchKernel_spt_opt
  end interface

  interface hipGraphLaunch_spt
#ifdef USE_CUDA_NAMES
    function hipGraphLaunch_spt_(graphExec,stream) bind(c, name="cudaGraphLaunch_ptsz")
#else
    function hipGraphLaunch_spt_(graphExec,stream) bind(c, name="hipGraphLaunch_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipGraphLaunch_spt_
      type(c_ptr),value :: graphExec
      type(c_ptr),value :: stream
    end function
  end interface

  interface hipStreamBeginCapture_spt
#ifdef USE_CUDA_NAMES
    function hipStreamBeginCapture_spt_(stream,mode) bind(c, name="cudaStreamBeginCapture_ptsz")
#else
    function hipStreamBeginCapture_spt_(stream,mode) bind(c, name="hipStreamBeginCapture_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamBeginCapture_spt_
      type(c_ptr),value :: stream
      integer(c_int),value :: mode
    end function
  end interface

  interface hipStreamEndCapture_spt
#ifdef USE_CUDA_NAMES
    function hipStreamEndCapture_spt_(stream,pGraph) bind(c, name="cudaStreamEndCapture_ptsz")
#else
    function hipStreamEndCapture_spt_(stream,pGraph) bind(c, name="hipStreamEndCapture_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamEndCapture_spt_
      type(c_ptr),value :: stream
      type(c_ptr) :: pGraph
    end function
  end interface

  interface hipStreamIsCapturing_spt
#ifdef USE_CUDA_NAMES
    function hipStreamIsCapturing_spt_(stream,pCaptureStatus) &
        bind(c, name="cudaStreamIsCapturing_ptsz")
#else
    function hipStreamIsCapturing_spt_(stream,pCaptureStatus) &
        bind(c, name="hipStreamIsCapturing_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamIsCapturing_spt_
      type(c_ptr),value :: stream
      type(c_ptr),value :: pCaptureStatus
    end function

    module procedure hipStreamIsCapturing_spt_typed
  end interface

#ifndef USE_CUDA_NAMES
  interface hipStreamGetCaptureInfo_spt
    function hipStreamGetCaptureInfo_spt_(stream,pCaptureStatus,pId) &
        bind(c, name="hipStreamGetCaptureInfo_spt")
      import
      implicit none
      integer(c_int) :: hipStreamGetCaptureInfo_spt_
      type(c_ptr),value :: stream
      type(c_ptr),value :: pCaptureStatus
      type(c_ptr),value :: pId
    end function

    module procedure hipStreamGetCaptureInfo_spt_typed
  end interface
#endif

  interface
#ifdef USE_CUDA_NAMES
    function hipStreamGetCaptureInfo_v2_spt_(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out) &
        bind(c, name="cuStreamGetCaptureInfo_v2_ptsz")
#else
    function hipStreamGetCaptureInfo_v2_spt_(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out) &
        bind(c, name="hipStreamGetCaptureInfo_v2_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipStreamGetCaptureInfo_v2_spt_
      type(c_ptr),value :: stream
      type(c_ptr),value :: captureStatus_out
      type(c_ptr),value :: id_out
      type(c_ptr),value :: graph_out
      type(c_ptr),value :: dependencies_out
      type(c_ptr),value :: numDependencies_out
    end function
  end interface

  interface hipStreamGetCaptureInfo_v2_spt

#ifdef USE_CUDA_NAMES
    module procedure hipStreamGetCaptureInfo_v2_spt_opt
#else
    module procedure &
      hipStreamGetCaptureInfo_v2_spt_opt,&
      hipStreamGetCaptureInfo_v2_spt_typed
#endif
  end interface

  interface hipLaunchHostFunc_spt
#ifdef USE_CUDA_NAMES
    function hipLaunchHostFunc_spt_(stream,fn,userData) bind(c, name="cudaLaunchHostFunc_ptsz")
#else
    function hipLaunchHostFunc_spt_(stream,fn,userData) bind(c, name="hipLaunchHostFunc_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipLaunchHostFunc_spt_
      type(c_ptr),value :: stream
      type(c_funptr),value :: fn
      type(c_ptr),value :: userData
    end function
  end interface

  interface hipGetDriverEntryPoint_spt
#ifdef USE_CUDA_NAMES
    function hipGetDriverEntryPoint_spt_(symbol,funcPtr,flags,status) &
        bind(c, name="cudaGetDriverEntryPoint_ptsz")
#else
    function hipGetDriverEntryPoint_spt_(symbol,funcPtr,flags,status) &
        bind(c, name="hipGetDriverEntryPoint_spt")
#endif
      import
      implicit none
      integer(c_int) :: hipGetDriverEntryPoint_spt_
      type(c_ptr),value :: symbol
      type(c_ptr) :: funcPtr
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: status
    end function

#ifdef USE_ASSUMED_RANK
    module procedure hipGetDriverEntryPoint_spt_assumed_rank
#else
#ifdef USE_ASSUMED_SHAPE
    module procedure &
      hipGetDriverEntryPoint_spt_rank_0,&
      hipGetDriverEntryPoint_spt_rank_1
#endif
#endif
  end interface

#ifndef USE_CUDA_NAMES
  interface hipGetProcAddress_spt
    function hipGetProcAddress_spt_(symbol,pfn,hipVersion,flags,symbolStatus) &
        bind(c, name="hipGetProcAddress_spt")
      import
      implicit none
      integer(c_int) :: hipGetProcAddress_spt_
      type(c_ptr),value :: symbol
      type(c_ptr) :: pfn
      integer(c_int),value :: hipVersion
      integer(c_int64_t),value :: flags
      type(c_ptr),value :: symbolStatus
    end function

    module procedure hipGetProcAddress_spt_typed
  end interface
#endif

  !>  @brief Device which matches hipDeviceProp_t is returned
  !>
  !>  @param [out] device Pointer of the device
  !>  @param [in]  prop Pointer of the properties
  !>
  !>  @returns `hipSuccess`, `hipErrorInvalidValue`
  interface hipChooseDevice
    procedure hipChooseDeviceR0600_

    module procedure hipChooseDeviceR0600_typed
  end interface


  contains

    function hipDriverGetVersion_typed(driverVersion)
      implicit none
      integer(kind(hipSuccess)) :: hipDriverGetVersion_typed
      integer(c_int),target :: driverVersion
      !
      hipDriverGetVersion_typed = hipDriverGetVersion_(c_loc(driverVersion))
    end function

    function hipRuntimeGetVersion_typed(runtimeVersion)
      implicit none
      integer(kind(hipSuccess)) :: hipRuntimeGetVersion_typed
      integer(c_int),target :: runtimeVersion
      !
      hipRuntimeGetVersion_typed = hipRuntimeGetVersion_(c_loc(runtimeVersion))
    end function

#ifndef USE_CUDA_NAMES
    function hipDeviceGet_typed(device,ordinal)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGet_typed
      integer(c_int),target :: device
      integer(c_int) :: ordinal
      !
      hipDeviceGet_typed = hipDeviceGet_(c_loc(device),ordinal)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipDeviceComputeCapability_typed(major,minor,device)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceComputeCapability_typed
      integer(c_int),target :: major
      integer(c_int),target :: minor
      integer(c_int) :: device
      !
      hipDeviceComputeCapability_typed = hipDeviceComputeCapability_(c_loc(major),c_loc(minor), &
        device)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipDeviceGetLuid_typed(luid,deviceNodeMask,device)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetLuid_typed
      type(c_ptr), value :: luid
      integer(c_int),target :: deviceNodeMask
      integer(c_int) :: device
      !
      hipDeviceGetLuid_typed = hipDeviceGetLuid_(luid,c_loc(deviceNodeMask),device)
    end function

#endif
    function hipDeviceGetP2PAttribute_typed(myValue,attr,srcDevice,dstDevice)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetP2PAttribute_typed
      integer(c_int),target :: myValue
      integer(kind(hipDevP2PAttrPerformanceRank)) :: attr
      integer(c_int) :: srcDevice
      integer(c_int) :: dstDevice
      !
      hipDeviceGetP2PAttribute_typed = hipDeviceGetP2PAttribute_(c_loc(myValue),attr,srcDevice, &
        dstDevice)
    end function

    function hipDeviceGetByPCIBusId_typed(device,pciBusId)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetByPCIBusId_typed
      integer(c_int),target :: device
      type(c_ptr), value :: pciBusId
      !
      hipDeviceGetByPCIBusId_typed = hipDeviceGetByPCIBusId_(c_loc(device),pciBusId)
    end function

#ifndef USE_CUDA_NAMES
    function hipDeviceTotalMem_typed(bytes,device)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceTotalMem_typed
      integer(c_size_t),target :: bytes
      integer(c_int) :: device
      !
      hipDeviceTotalMem_typed = hipDeviceTotalMem_(c_loc(bytes),device)
    end function

#endif
    function hipGetDevice_typed(deviceId)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDevice_typed
      integer(c_int),target :: deviceId
      !
      hipGetDevice_typed = hipGetDevice_(c_loc(deviceId))
    end function

    function hipGetDeviceCount_typed(count)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDeviceCount_typed
      integer(c_int),target :: count
      !
      hipGetDeviceCount_typed = hipGetDeviceCount_(c_loc(count))
    end function

    function hipDeviceGetAttribute_typed(pi,attr,deviceId)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetAttribute_typed
      integer(c_int),target :: pi
      integer(kind(hipDeviceAttributeCudaCompatibleBegin)) :: attr
      integer(c_int) :: deviceId
      !
      hipDeviceGetAttribute_typed = hipDeviceGetAttribute_(c_loc(pi),attr,deviceId)
    end function

    function hipDeviceGetTexture1DLinearMaxWidth_typed(max_width,desc,device)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetTexture1DLinearMaxWidth_typed
      integer(c_size_t),target :: max_width
      type(hipChannelFormatDesc) :: desc
      integer(c_int) :: device
      !
      hipDeviceGetTexture1DLinearMaxWidth_typed = hipDeviceGetTexture1DLinearMaxWidth_(c_loc( &
        max_width),desc,device)
    end function

    function hipDeviceGetCacheConfig_typed(cacheConfig)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetCacheConfig_typed
      integer(kind(hipFuncCachePreferNone)),target :: cacheConfig
      !
      hipDeviceGetCacheConfig_typed = hipDeviceGetCacheConfig_(c_loc(cacheConfig))
    end function

    function hipDeviceGetLimit_typed(pValue,limit)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetLimit_typed
      integer(c_size_t),target :: pValue
      integer(kind(hipLimitStackSize)) :: limit
      !
      hipDeviceGetLimit_typed = hipDeviceGetLimit_(c_loc(pValue),limit)
    end function

    function hipDeviceGetSharedMemConfig_typed(pConfig)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetSharedMemConfig_typed
      integer(kind(hipSharedMemBankSizeDefault)),target :: pConfig
      !
      hipDeviceGetSharedMemConfig_typed = hipDeviceGetSharedMemConfig_(c_loc(pConfig))
    end function

    function hipGetDeviceFlags_typed(flags)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDeviceFlags_typed
      integer(c_int),target :: flags
      !
      hipGetDeviceFlags_typed = hipGetDeviceFlags_(c_loc(flags))
    end function

    function hipChooseDeviceR0600_typed(device,prop)
      implicit none
      integer(kind(hipSuccess)) :: hipChooseDeviceR0600_typed
      integer(c_int),target :: device
      type(hipDeviceProp_t) :: prop
      !
      hipChooseDeviceR0600_typed = hipChooseDeviceR0600_(c_loc(device),prop)
    end function

#ifndef USE_CUDA_NAMES
    function hipExtGetLinkTypeAndHopCount_typed(device1,device2,linktype,hopcount)
      implicit none
      integer(kind(hipSuccess)) :: hipExtGetLinkTypeAndHopCount_typed
      integer(c_int) :: device1
      integer(c_int) :: device2
      integer(c_int32_t),target :: linktype
      integer(c_int32_t),target :: hopcount
      !
      hipExtGetLinkTypeAndHopCount_typed = hipExtGetLinkTypeAndHopCount_(device1,device2, &
        c_loc(linktype),c_loc(hopcount))
    end function

#endif
    function hipDeviceGetStreamPriorityRange_typed(leastPriority,greatestPriority)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetStreamPriorityRange_typed
      integer(c_int),target :: leastPriority
      integer(c_int),target :: greatestPriority
      !
      hipDeviceGetStreamPriorityRange_typed = hipDeviceGetStreamPriorityRange_(c_loc( &
        leastPriority),c_loc(greatestPriority))
    end function

    function hipStreamGetFlags_typed(stream,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetFlags_typed
      type(c_ptr), value :: stream
      integer(c_int),target :: flags
      !
      hipStreamGetFlags_typed = hipStreamGetFlags_(stream,c_loc(flags))
    end function

    function hipStreamGetId_typed(stream,streamId)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetId_typed
      type(c_ptr), value :: stream
      integer(c_int64_t),target :: streamId
      !
      hipStreamGetId_typed = hipStreamGetId_(stream,c_loc(streamId))
    end function

    function hipStreamGetPriority_typed(stream,priority)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetPriority_typed
      type(c_ptr), value :: stream
      integer(c_int),target :: priority
      !
      hipStreamGetPriority_typed = hipStreamGetPriority_(stream,c_loc(priority))
    end function

    function hipStreamGetDevice_typed(stream,device)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetDevice_typed
      type(c_ptr), value :: stream
      integer(c_int),target :: device
      !
      hipStreamGetDevice_typed = hipStreamGetDevice_(stream,c_loc(device))
    end function

    function hipGraphAddBatchMemOpNode_opt(phGraphNode,hGraph,dependencies,numDependencies, &
        nodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddBatchMemOpNode_opt
      type(c_ptr) :: phGraphNode
      type(c_ptr), value :: hGraph
      type(c_ptr),optional,target :: dependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipBatchMemOpNodeParams) :: nodeParams
      type(c_ptr) :: dependencies__p
      !
      dependencies__p = c_null_ptr
      if (present(dependencies)) dependencies__p = c_loc(dependencies(1))
      hipGraphAddBatchMemOpNode_opt = hipGraphAddBatchMemOpNode_(phGraphNode,hGraph, &
        dependencies__p,numDependencies,nodeParams)
    end function

    function hipEventElapsedTime_typed(ms,start,myStop)
      implicit none
      integer(kind(hipSuccess)) :: hipEventElapsedTime_typed
      real(c_float),target :: ms
      type(c_ptr), value :: start
      type(c_ptr), value :: myStop
      !
      hipEventElapsedTime_typed = hipEventElapsedTime_(c_loc(ms),start,myStop)
    end function

    function hipMemPoolGetAccess_typed(flags,mem_pool,location)
      implicit none
      integer(kind(hipSuccess)) :: hipMemPoolGetAccess_typed
      integer(kind(hipMemAccessFlagsProtNone)),target :: flags
      type(c_ptr), value :: mem_pool
      type(hipMemLocation) :: location
      !
      hipMemPoolGetAccess_typed = hipMemPoolGetAccess_(c_loc(flags),mem_pool,location)
    end function

    function hipMallocPitch_typed(ptr,pitch,width,height)
      implicit none
      integer(kind(hipSuccess)) :: hipMallocPitch_typed
      type(c_ptr) :: ptr
      integer(c_size_t),target :: pitch
      integer(c_size_t) :: width
      integer(c_size_t) :: height
      !
      hipMallocPitch_typed = hipMallocPitch_(ptr,c_loc(pitch),width,height)
    end function

#ifndef USE_CUDA_NAMES
    function hipMemAllocPitch_typed(dptr,pitch,widthInBytes,height,elementSizeBytes)
      implicit none
      integer(kind(hipSuccess)) :: hipMemAllocPitch_typed
      type(c_ptr) :: dptr
      integer(c_size_t),target :: pitch
      integer(c_size_t) :: widthInBytes
      integer(c_size_t) :: height
      integer(c_int) :: elementSizeBytes
      !
      hipMemAllocPitch_typed = hipMemAllocPitch_(dptr,c_loc(pitch),widthInBytes,height, &
        elementSizeBytes)
    end function

#endif
    function hipModuleGetGlobal_opt(dptr,bytes,hmod,name)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleGetGlobal_opt
      type(c_ptr),optional,target :: dptr
      type(c_ptr),value :: bytes
      type(c_ptr), value :: hmod
      type(c_ptr), value :: name
      type(c_ptr) :: dptr__p
      !
      dptr__p = c_null_ptr
      if (present(dptr)) dptr__p = c_loc(dptr)
      hipModuleGetGlobal_opt = hipModuleGetGlobal_(dptr__p,bytes,hmod,name)
    end function

#ifndef USE_CUDA_NAMES
    function hipModuleGetGlobal_typed(dptr,bytes,hmod,name)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleGetGlobal_typed
      type(c_ptr),optional,target :: dptr
      integer(c_size_t),optional,target :: bytes
      type(c_ptr), value :: hmod
      type(c_ptr), value :: name
      type(c_ptr) :: dptr__p
      type(c_ptr) :: bytes__p
      !
      dptr__p = c_null_ptr
      if (present(dptr)) dptr__p = c_loc(dptr)
      bytes__p = c_null_ptr
      if (present(bytes)) bytes__p = c_loc(bytes)
      hipModuleGetGlobal_typed = hipModuleGetGlobal_(dptr__p,bytes__p,hmod,name)
    end function

#endif
    function hipGetSymbolSize_typed(mySize,symbol)
      implicit none
      integer(kind(hipSuccess)) :: hipGetSymbolSize_typed
      integer(c_size_t),target :: mySize
      type(c_ptr), value :: symbol
      !
      hipGetSymbolSize_typed = hipGetSymbolSize_(c_loc(mySize),symbol)
    end function

#ifndef USE_CUDA_NAMES
    function hipGetProcAddress_typed(symbol,pfn,hipVersion,flags,symbolStatus)
      implicit none
      integer(kind(hipSuccess)) :: hipGetProcAddress_typed
      type(c_ptr), value :: symbol
      type(c_ptr) :: pfn
      integer(c_int) :: hipVersion
      integer(c_int64_t) :: flags
      integer(kind(HIP_GET_PROC_ADDRESS_SUCCESS)),optional,target :: symbolStatus
      type(c_ptr) :: symbolStatus__p
      !
      symbolStatus__p = c_null_ptr
      if (present(symbolStatus)) symbolStatus__p = c_loc(symbolStatus)
      hipGetProcAddress_typed = hipGetProcAddress_(symbol,pfn,hipVersion,flags,symbolStatus__p)
    end function

#endif
    function hipMemGetInfo_typed(free,total)
      implicit none
      integer(kind(hipSuccess)) :: hipMemGetInfo_typed
      integer(c_size_t),target :: free
      integer(c_size_t),target :: total
      !
      hipMemGetInfo_typed = hipMemGetInfo_(c_loc(free),c_loc(total))
    end function

#ifndef USE_CUDA_NAMES
    function hipMemPtrGetInfo_typed(ptr,mySize)
      implicit none
      integer(kind(hipSuccess)) :: hipMemPtrGetInfo_typed
      type(c_ptr), value :: ptr
      integer(c_size_t),target :: mySize
      !
      hipMemPtrGetInfo_typed = hipMemPtrGetInfo_(ptr,c_loc(mySize))
    end function

#endif
    function hipArrayGetInfo_typed(desc,extent,flags,array)
      implicit none
      integer(kind(hipSuccess)) :: hipArrayGetInfo_typed
      type(hipChannelFormatDesc) :: desc
      type(hipExtent) :: extent
      integer(c_int),target :: flags
      type(c_ptr), value :: array
      !
      hipArrayGetInfo_typed = hipArrayGetInfo_(desc,extent,c_loc(flags),array)
    end function

#ifndef USE_CUDA_NAMES
    function hipMemGetAddressRange_typed(pbase,psize,dptr)
      implicit none
      integer(kind(hipSuccess)) :: hipMemGetAddressRange_typed
      type(c_ptr) :: pbase
      integer(c_size_t),target :: psize
      type(c_ptr), value :: dptr
      !
      hipMemGetAddressRange_typed = hipMemGetAddressRange_(pbase,c_loc(psize),dptr)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipMemcpyBatchAsync_typed(dsts,srcs,sizes,count,attrs,attrsIdxs,numAttrs,failIdx, &
        stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemcpyBatchAsync_typed
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      type(c_ptr) :: sizes
      integer(c_size_t) :: count
      type(hipMemcpyAttributes) :: attrs(*)
      type(c_ptr) :: attrsIdxs
      integer(c_size_t) :: numAttrs
      integer(c_size_t),target :: failIdx
      type(c_ptr), value :: stream
      !
      hipMemcpyBatchAsync_typed = hipMemcpyBatchAsync_(dsts,srcs,sizes,count,attrs,attrsIdxs, &
        numAttrs,c_loc(failIdx),stream)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipExtMemcpyBatchAsync_opt(dsts,srcs,sizes,sizesDst,waits,signals,count,attrs, &
        attrsIdxs,numAttrs,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipExtMemcpyBatchAsync_opt
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      type(c_ptr) :: sizes
      type(c_ptr) :: sizesDst
      type(hipExtMemcpyWait),optional,target :: waits(*)
      type(hipExtMemcpySignal),optional,target :: signals(*)
      integer(c_size_t) :: count
      type(hipExtMemcpyAttributes) :: attrs(*)
      type(c_ptr) :: attrsIdxs
      integer(c_size_t) :: numAttrs
      type(c_ptr), value :: stream
      type(c_ptr) :: waits__p
      type(c_ptr) :: signals__p
      !
      waits__p = c_null_ptr
      if (present(waits)) waits__p = c_loc(waits(1))
      signals__p = c_null_ptr
      if (present(signals)) signals__p = c_loc(signals(1))
      hipExtMemcpyBatchAsync_opt = hipExtMemcpyBatchAsync_(dsts,srcs,sizes,sizesDst,waits__p, &
        signals__p,count,attrs,attrsIdxs,numAttrs,stream)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipMemcpy3DBatchAsync_typed(numOps,opList,failIdx,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemcpy3DBatchAsync_typed
      integer(c_size_t) :: numOps
      type(hipMemcpy3DBatchOp) :: opList(*)
      integer(c_size_t),target :: failIdx
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemcpy3DBatchAsync_typed = hipMemcpy3DBatchAsync_(numOps,opList,c_loc(failIdx),flags, &
        stream)
    end function

#endif
    function hipDeviceCanAccessPeer_typed(canAccessPeer,deviceId,peerDeviceId)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceCanAccessPeer_typed
      integer(c_int),target :: canAccessPeer
      integer(c_int) :: deviceId
      integer(c_int) :: peerDeviceId
      !
      hipDeviceCanAccessPeer_typed = hipDeviceCanAccessPeer_(c_loc(canAccessPeer),deviceId, &
        peerDeviceId)
    end function

    function hipDevSmResourceSplitByCount_opt(myResult,nbGroups,input,remainder,flags,minCount)
      implicit none
      integer(kind(hipSuccess)) :: hipDevSmResourceSplitByCount_opt
      type(hipDevResource),optional,target :: myResult(*)
      type(c_ptr),value :: nbGroups
      type(hipDevResource) :: input
      type(hipDevResource),optional,target :: remainder
      integer(c_int) :: flags
      integer(c_int) :: minCount
      type(c_ptr) :: myResult__p
      type(c_ptr) :: remainder__p
      !
      myResult__p = c_null_ptr
      if (present(myResult)) myResult__p = c_loc(myResult(1))
      remainder__p = c_null_ptr
      if (present(remainder)) remainder__p = c_loc(remainder)
      hipDevSmResourceSplitByCount_opt = hipDevSmResourceSplitByCount_(myResult__p,nbGroups,input, &
        remainder__p,flags,minCount)
    end function

    function hipDevSmResourceSplitByCount_typed(myResult,nbGroups,input,remainder,flags,minCount)
      implicit none
      integer(kind(hipSuccess)) :: hipDevSmResourceSplitByCount_typed
      type(hipDevResource),optional,target :: myResult(*)
      integer(c_int),target :: nbGroups
      type(hipDevResource) :: input
      type(hipDevResource),optional,target :: remainder
      integer(c_int) :: flags
      integer(c_int) :: minCount
      type(c_ptr) :: myResult__p
      type(c_ptr) :: remainder__p
      !
      myResult__p = c_null_ptr
      if (present(myResult)) myResult__p = c_loc(myResult(1))
      remainder__p = c_null_ptr
      if (present(remainder)) remainder__p = c_loc(remainder)
      hipDevSmResourceSplitByCount_typed = hipDevSmResourceSplitByCount_(myResult__p, &
        c_loc(nbGroups),input,remainder__p,flags,minCount)
    end function

    function hipDevSmResourceSplit_opt(myResult,nbGroups,input,remainder,flags,groupParams)
      implicit none
      integer(kind(hipSuccess)) :: hipDevSmResourceSplit_opt
      type(hipDevResource) :: myResult(*)
      integer(c_int) :: nbGroups
      type(hipDevResource) :: input
      type(hipDevResource),optional,target :: remainder
      integer(c_int) :: flags
      type(hipDevSmResourceGroupParams) :: groupParams(*)
      type(c_ptr) :: remainder__p
      !
      remainder__p = c_null_ptr
      if (present(remainder)) remainder__p = c_loc(remainder)
      hipDevSmResourceSplit_opt = hipDevSmResourceSplit_(myResult,nbGroups,input,remainder__p, &
        flags,groupParams)
    end function

    function hipExecutionCtxGetDevice_typed(device,ctx)
      implicit none
      integer(kind(hipSuccess)) :: hipExecutionCtxGetDevice_typed
      integer(c_int),target :: device
      type(c_ptr), value :: ctx
      !
      hipExecutionCtxGetDevice_typed = hipExecutionCtxGetDevice_(c_loc(device),ctx)
    end function

    function hipExecutionCtxGetId_typed(ctx,ctxId)
      implicit none
      integer(kind(hipSuccess)) :: hipExecutionCtxGetId_typed
      type(c_ptr), value :: ctx
      integer(c_int64_t),target :: ctxId
      !
      hipExecutionCtxGetId_typed = hipExecutionCtxGetId_(ctx,c_loc(ctxId))
    end function

#ifndef USE_CUDA_NAMES
    function hipCtxGetDevice_typed(device)
      implicit none
      integer(kind(hipSuccess)) :: hipCtxGetDevice_typed
      integer(c_int),target :: device
      !
      hipCtxGetDevice_typed = hipCtxGetDevice_(c_loc(device))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipCtxGetApiVersion_typed(ctx,apiVersion)
      implicit none
      integer(kind(hipSuccess)) :: hipCtxGetApiVersion_typed
      type(c_ptr), value :: ctx
      integer(c_int),target :: apiVersion
      !
      hipCtxGetApiVersion_typed = hipCtxGetApiVersion_(ctx,c_loc(apiVersion))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipCtxGetCacheConfig_typed(cacheConfig)
      implicit none
      integer(kind(hipSuccess)) :: hipCtxGetCacheConfig_typed
      integer(kind(hipFuncCachePreferNone)),target :: cacheConfig
      !
      hipCtxGetCacheConfig_typed = hipCtxGetCacheConfig_(c_loc(cacheConfig))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipCtxGetSharedMemConfig_typed(pConfig)
      implicit none
      integer(kind(hipSuccess)) :: hipCtxGetSharedMemConfig_typed
      integer(kind(hipSharedMemBankSizeDefault)),target :: pConfig
      !
      hipCtxGetSharedMemConfig_typed = hipCtxGetSharedMemConfig_(c_loc(pConfig))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipCtxGetFlags_typed(flags)
      implicit none
      integer(kind(hipSuccess)) :: hipCtxGetFlags_typed
      integer(c_int),target :: flags
      !
      hipCtxGetFlags_typed = hipCtxGetFlags_(c_loc(flags))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipDevicePrimaryCtxGetState_typed(dev,flags,active)
      implicit none
      integer(kind(hipSuccess)) :: hipDevicePrimaryCtxGetState_typed
      integer(c_int) :: dev
      integer(c_int),target :: flags
      integer(c_int),target :: active
      !
      hipDevicePrimaryCtxGetState_typed = hipDevicePrimaryCtxGetState_(dev,c_loc(flags), &
        c_loc(active))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipModuleGetFunctionCount_typed(count,mod)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleGetFunctionCount_typed
      integer(c_int),target :: count
      type(c_ptr), value :: mod
      !
      hipModuleGetFunctionCount_typed = hipModuleGetFunctionCount_(c_loc(count),mod)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipKernelGetAttribute_typed(pi,attrib,kernel,dev)
      implicit none
      integer(kind(hipSuccess)) :: hipKernelGetAttribute_typed
      integer(c_int),target :: pi
      integer(kind(HIP_FUNC_ATTRIBUTE_MAX_THREADS_PER_BLOCK)) :: attrib
      type(c_ptr), value :: kernel
      integer(c_int) :: dev
      !
      hipKernelGetAttribute_typed = hipKernelGetAttribute_(c_loc(pi),attrib,kernel,dev)
    end function

#endif
    function hipLibraryLoadData_opt(library,code,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadData_opt
      type(c_ptr) :: library
      type(c_ptr), value :: code
      type(c_ptr) :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      type(c_ptr) :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadData_opt = hipLibraryLoadData_(library,code,jitOptions,jitOptionsValues__p, &
        numJitOptions,libraryOptions,libraryOptionValues__p,numLibraryOptions)
    end function

    function hipLibraryLoadFromFile_opt(library,fileName,jitOptions,jitOptionsValues, &
        numJitOptions,libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadFromFile_opt
      type(c_ptr) :: library
      type(c_ptr), value :: fileName
      type(c_ptr) :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      type(c_ptr) :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadFromFile_opt = hipLibraryLoadFromFile_(library,fileName,jitOptions, &
        jitOptionsValues__p,numJitOptions,libraryOptions,libraryOptionValues__p,numLibraryOptions)
    end function

    function hipLibraryGetKernelCount_typed(count,library)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryGetKernelCount_typed
      integer(c_int),target :: count
      type(c_ptr), value :: library
      !
      hipLibraryGetKernelCount_typed = hipLibraryGetKernelCount_(c_loc(count),library)
    end function

    function hipLibraryGetGlobal_opt(dptr,bytes,library,name)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryGetGlobal_opt
      type(c_ptr),optional,target :: dptr
      type(c_ptr),value :: bytes
      type(c_ptr), value :: library
      type(c_ptr), value :: name
      type(c_ptr) :: dptr__p
      !
      dptr__p = c_null_ptr
      if (present(dptr)) dptr__p = c_loc(dptr)
      hipLibraryGetGlobal_opt = hipLibraryGetGlobal_(dptr__p,bytes,library,name)
    end function

    function hipLibraryGetGlobal_typed(dptr,bytes,library,name)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryGetGlobal_typed
      type(c_ptr),optional,target :: dptr
      integer(c_size_t),optional,target :: bytes
      type(c_ptr), value :: library
      type(c_ptr), value :: name
      type(c_ptr) :: dptr__p
      type(c_ptr) :: bytes__p
      !
      dptr__p = c_null_ptr
      if (present(dptr)) dptr__p = c_loc(dptr)
      bytes__p = c_null_ptr
      if (present(bytes)) bytes__p = c_loc(bytes)
      hipLibraryGetGlobal_typed = hipLibraryGetGlobal_(dptr__p,bytes__p,library,name)
    end function

    function hipLibraryGetManaged_opt(dptr,bytes,library,name)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryGetManaged_opt
      type(c_ptr),optional,target :: dptr
      type(c_ptr),value :: bytes
      type(c_ptr), value :: library
      type(c_ptr), value :: name
      type(c_ptr) :: dptr__p
      !
      dptr__p = c_null_ptr
      if (present(dptr)) dptr__p = c_loc(dptr)
      hipLibraryGetManaged_opt = hipLibraryGetManaged_(dptr__p,bytes,library,name)
    end function

    function hipLibraryGetManaged_typed(dptr,bytes,library,name)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryGetManaged_typed
      type(c_ptr),optional,target :: dptr
      integer(c_size_t),optional,target :: bytes
      type(c_ptr), value :: library
      type(c_ptr), value :: name
      type(c_ptr) :: dptr__p
      type(c_ptr) :: bytes__p
      !
      dptr__p = c_null_ptr
      if (present(dptr)) dptr__p = c_loc(dptr)
      bytes__p = c_null_ptr
      if (present(bytes)) bytes__p = c_loc(bytes)
      hipLibraryGetManaged_typed = hipLibraryGetManaged_(dptr__p,bytes__p,library,name)
    end function

#ifndef USE_CUDA_NAMES
    function hipKernelGetParamInfo_typed(kernel,paramIndex,paramOffset,paramSize)
      implicit none
      integer(kind(hipSuccess)) :: hipKernelGetParamInfo_typed
      type(c_ptr), value :: kernel
      integer(c_size_t) :: paramIndex
      integer(c_size_t),target :: paramOffset
      integer(c_size_t),optional,target :: paramSize
      type(c_ptr) :: paramSize__p
      !
      paramSize__p = c_null_ptr
      if (present(paramSize)) paramSize__p = c_loc(paramSize)
      hipKernelGetParamInfo_typed = hipKernelGetParamInfo_(kernel,paramIndex,c_loc(paramOffset), &
        paramSize__p)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipFuncGetAttribute_typed(myValue,attrib,hfunc)
      implicit none
      integer(kind(hipSuccess)) :: hipFuncGetAttribute_typed
      integer(c_int),target :: myValue
      integer(kind(HIP_FUNC_ATTRIBUTE_MAX_THREADS_PER_BLOCK)) :: attrib
      type(c_ptr), value :: hfunc
      !
      hipFuncGetAttribute_typed = hipFuncGetAttribute_(c_loc(myValue),attrib,hfunc)
    end function

#endif
    function hipGetDriverEntryPoint_typed(symbol,funcPtr,flags,driverStatus)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDriverEntryPoint_typed
      type(c_ptr), value :: symbol
      type(c_ptr) :: funcPtr
      integer(c_int64_t) :: flags
      integer(kind(hipDriverEntryPointSuccess)),optional,target :: driverStatus
      type(c_ptr) :: driverStatus__p
      !
      driverStatus__p = c_null_ptr
      if (present(driverStatus)) driverStatus__p = c_loc(driverStatus)
      hipGetDriverEntryPoint_typed = hipGetDriverEntryPoint_(symbol,funcPtr,flags,driverStatus__p)
    end function

    function hipModuleLoadDataEx_opt(myModule,image,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleLoadDataEx_opt
      type(c_ptr) :: myModule
      type(c_ptr), value :: image
      integer(c_int) :: numOptions
      type(c_ptr) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipModuleLoadDataEx_opt = hipModuleLoadDataEx_(myModule,image,numOptions,options, &
        optionValues__p)
    end function

    function hipLinkAddData_opt(state,myType,myData,mySize,name,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddData_opt
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: myData
      integer(c_size_t) :: mySize
      type(c_ptr), value :: name
      integer(c_int) :: numOptions
      type(c_ptr) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddData_opt = hipLinkAddData_(state,myType,myData,mySize,name,numOptions,options, &
        optionValues__p)
    end function

    function hipLinkAddFile_opt(state,myType,path,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddFile_opt
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: path
      integer(c_int) :: numOptions
      type(c_ptr) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddFile_opt = hipLinkAddFile_(state,myType,path,numOptions,options,optionValues__p)
    end function

#ifndef USE_CUDA_NAMES
    function hipLinkComplete_typed(state,hipBinOut,sizeOut)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkComplete_typed
      type(c_ptr), value :: state
      type(c_ptr) :: hipBinOut
      integer(c_size_t),optional,target :: sizeOut
      type(c_ptr) :: sizeOut__p
      !
      sizeOut__p = c_null_ptr
      if (present(sizeOut)) sizeOut__p = c_loc(sizeOut)
      hipLinkComplete_typed = hipLinkComplete_(state,hipBinOut,sizeOut__p)
    end function

#endif
    function hipLinkCreate_opt(numOptions,options,optionValues,stateOut)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkCreate_opt
      integer(c_int) :: numOptions
      type(c_ptr) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: stateOut
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkCreate_opt = hipLinkCreate_(numOptions,options,optionValues__p,stateOut)
    end function

#ifndef USE_CUDA_NAMES
    function hipModuleLaunchKernel_opt(f,gridDimX,gridDimY,gridDimZ,blockDimX,blockDimY,blockDimZ, &
        sharedMemBytes,stream,kernelParams,extra)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleLaunchKernel_opt
      type(c_ptr), value :: f
      integer(c_int) :: gridDimX
      integer(c_int) :: gridDimY
      integer(c_int) :: gridDimZ
      integer(c_int) :: blockDimX
      integer(c_int) :: blockDimY
      integer(c_int) :: blockDimZ
      integer(c_int) :: sharedMemBytes
      type(c_ptr), value :: stream
      type(c_ptr),optional,target :: kernelParams(*)
      type(c_ptr), value :: extra
      type(c_ptr) :: kernelParams__p
      !
      kernelParams__p = c_null_ptr
      if (present(kernelParams)) kernelParams__p = c_loc(kernelParams(1))
      hipModuleLaunchKernel_opt = hipModuleLaunchKernel_(f,gridDimX,gridDimY,gridDimZ,blockDimX, &
        blockDimY,blockDimZ,sharedMemBytes,stream,kernelParams__p,extra)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipModuleLaunchCooperativeKernel_opt(f,gridDimX,gridDimY,gridDimZ,blockDimX, &
        blockDimY,blockDimZ,sharedMemBytes,stream,kernelParams)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleLaunchCooperativeKernel_opt
      type(c_ptr), value :: f
      integer(c_int) :: gridDimX
      integer(c_int) :: gridDimY
      integer(c_int) :: gridDimZ
      integer(c_int) :: blockDimX
      integer(c_int) :: blockDimY
      integer(c_int) :: blockDimZ
      integer(c_int) :: sharedMemBytes
      type(c_ptr), value :: stream
      type(c_ptr),optional,target :: kernelParams(*)
      type(c_ptr) :: kernelParams__p
      !
      kernelParams__p = c_null_ptr
      if (present(kernelParams)) kernelParams__p = c_loc(kernelParams(1))
      hipModuleLaunchCooperativeKernel_opt = hipModuleLaunchCooperativeKernel_(f,gridDimX, &
        gridDimY,gridDimZ,blockDimX,blockDimY,blockDimZ,sharedMemBytes,stream,kernelParams__p)
    end function

#endif
    function hipLaunchCooperativeKernel_opt(f,gridDim,blockDimX,kernelParams,sharedMemBytes,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipLaunchCooperativeKernel_opt
      type(c_ptr), value :: f
      type(dim3) :: gridDim
      type(dim3) :: blockDimX
      type(c_ptr),optional,target :: kernelParams(*)
      integer(c_int) :: sharedMemBytes
      type(c_ptr), value :: stream
      type(c_ptr) :: kernelParams__p
      !
      kernelParams__p = c_null_ptr
      if (present(kernelParams)) kernelParams__p = c_loc(kernelParams(1))
      hipLaunchCooperativeKernel_opt = hipLaunchCooperativeKernel_(f,gridDim,blockDimX, &
        kernelParams__p,sharedMemBytes,stream)
    end function

    function hipLaunchKernelExC_opt(config,fPtr,args)
      implicit none
      integer(kind(hipSuccess)) :: hipLaunchKernelExC_opt
      type(hipLaunchConfig_t) :: config
      type(c_ptr), value :: fPtr
      type(c_ptr),optional,target :: args(*)
      type(c_ptr) :: args__p
      !
      args__p = c_null_ptr
      if (present(args)) args__p = c_loc(args(1))
      hipLaunchKernelExC_opt = hipLaunchKernelExC_(config,fPtr,args__p)
    end function

#ifndef USE_CUDA_NAMES
    function hipDrvLaunchKernelEx_opt(config,f,params,extra)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvLaunchKernelEx_opt
      type(HIP_LAUNCH_CONFIG) :: config
      type(c_ptr), value :: f
      type(c_ptr),optional,target :: params(*)
      type(c_ptr), value :: extra
      type(c_ptr) :: params__p
      !
      params__p = c_null_ptr
      if (present(params)) params__p = c_loc(params(1))
      hipDrvLaunchKernelEx_opt = hipDrvLaunchKernelEx_(config,f,params__p,extra)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipModuleOccupancyMaxPotentialBlockSize_typed(gridSize,blockSize,f, &
        dynSharedMemPerBlk,blockSizeLimit)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleOccupancyMaxPotentialBlockSize_typed
      integer(c_int),target :: gridSize
      integer(c_int),target :: blockSize
      type(c_ptr), value :: f
      integer(c_size_t) :: dynSharedMemPerBlk
      integer(c_int) :: blockSizeLimit
      !
      hipModuleOccupancyMaxPotentialBlockSize_typed = hipModuleOccupancyMaxPotentialBlockSize_( &
        c_loc(gridSize),c_loc(blockSize),f,dynSharedMemPerBlk,blockSizeLimit)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipModuleOccupancyMaxPotentialBlockSizeWithFlags_typed(gridSize,blockSize,f, &
        dynSharedMemPerBlk,blockSizeLimit,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleOccupancyMaxPotentialBlockSizeWithFlags_typed
      integer(c_int),target :: gridSize
      integer(c_int),target :: blockSize
      type(c_ptr), value :: f
      integer(c_size_t) :: dynSharedMemPerBlk
      integer(c_int) :: blockSizeLimit
      integer(c_int) :: flags
      !
      hipModuleOccupancyMaxPotentialBlockSizeWithFlags_typed = &
        hipModuleOccupancyMaxPotentialBlockSizeWithFlags_(c_loc(gridSize),c_loc(blockSize),f, &
        dynSharedMemPerBlk,blockSizeLimit,flags)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_typed(numBlocks,f,blockSize, &
        dynSharedMemPerBlk)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_typed
      integer(c_int),target :: numBlocks
      type(c_ptr), value :: f
      integer(c_int) :: blockSize
      integer(c_size_t) :: dynSharedMemPerBlk
      !
      hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_typed = &
        hipModuleOccupancyMaxActiveBlocksPerMultiprocessor_(c_loc(numBlocks),f,blockSize, &
        dynSharedMemPerBlk)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFla_typed(numBlocks,f, &
        blockSize,dynSharedMemPerBlk,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFla_typed
      integer(c_int),target :: numBlocks
      type(c_ptr), value :: f
      integer(c_int) :: blockSize
      integer(c_size_t) :: dynSharedMemPerBlk
      integer(c_int) :: flags
      !
      hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFla_typed = &
        hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_(c_loc(numBlocks),f,blockSize, &
        dynSharedMemPerBlk,flags)
    end function

#endif
    function hipOccupancyMaxActiveBlocksPerMultiprocessor_typed(numBlocks,f,blockSize, &
        dynSharedMemPerBlk)
      implicit none
      integer(kind(hipSuccess)) :: hipOccupancyMaxActiveBlocksPerMultiprocessor_typed
      integer(c_int),target :: numBlocks
      type(c_funptr), value :: f
      integer(c_int) :: blockSize
      integer(c_size_t) :: dynSharedMemPerBlk
      !
      hipOccupancyMaxActiveBlocksPerMultiprocessor_typed = &
        hipOccupancyMaxActiveBlocksPerMultiprocessor_(c_loc(numBlocks),f,blockSize, &
        dynSharedMemPerBlk)
    end function

    function hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_typed(numBlocks,f,blockSize, &
        dynSharedMemPerBlk,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_typed
      integer(c_int),target :: numBlocks
      type(c_funptr), value :: f
      integer(c_int) :: blockSize
      integer(c_size_t) :: dynSharedMemPerBlk
      integer(c_int) :: flags
      !
      hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_typed = &
        hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags_(c_loc(numBlocks),f,blockSize, &
        dynSharedMemPerBlk,flags)
    end function

#ifndef USE_CUDA_NAMES
    function hipOccupancyMaxPotentialBlockSize_typed(gridSize,blockSize,f,dynSharedMemPerBlk, &
        blockSizeLimit)
      implicit none
      integer(kind(hipSuccess)) :: hipOccupancyMaxPotentialBlockSize_typed
      integer(c_int),target :: gridSize
      integer(c_int),target :: blockSize
      type(c_funptr), value :: f
      integer(c_size_t) :: dynSharedMemPerBlk
      integer(c_int) :: blockSizeLimit
      !
      hipOccupancyMaxPotentialBlockSize_typed = hipOccupancyMaxPotentialBlockSize_(c_loc( &
        gridSize),c_loc(blockSize),f,dynSharedMemPerBlk,blockSizeLimit)
    end function

#endif
    function hipOccupancyAvailableDynamicSMemPerBlock_typed(dynamicSmemSize,f,numBlocks,blockSize)
      implicit none
      integer(kind(hipSuccess)) :: hipOccupancyAvailableDynamicSMemPerBlock_typed
      integer(c_size_t),target :: dynamicSmemSize
      type(c_funptr), value :: f
      integer(c_int) :: numBlocks
      integer(c_int) :: blockSize
      !
      hipOccupancyAvailableDynamicSMemPerBlock_typed = hipOccupancyAvailableDynamicSMemPerBlock_( &
        c_loc(dynamicSmemSize),f,numBlocks,blockSize)
    end function

    function hipOccupancyMaxActiveClusters_typed(numClusters,f,config)
      implicit none
      integer(kind(hipSuccess)) :: hipOccupancyMaxActiveClusters_typed
      integer(c_int),target :: numClusters
      type(c_funptr), value :: f
      type(hipLaunchConfig_t) :: config
      !
      hipOccupancyMaxActiveClusters_typed = hipOccupancyMaxActiveClusters_(c_loc(numClusters),f, &
        config)
    end function

    function hipOccupancyMaxPotentialClusterSize_typed(clusterSize,f,config)
      implicit none
      integer(kind(hipSuccess)) :: hipOccupancyMaxPotentialClusterSize_typed
      integer(c_int),target :: clusterSize
      type(c_funptr), value :: f
      type(hipLaunchConfig_t) :: config
      !
      hipOccupancyMaxPotentialClusterSize_typed = hipOccupancyMaxPotentialClusterSize_(c_loc( &
        clusterSize),f,config)
    end function

    function hipLaunchKernel_opt(function_address,numBlocks,dimBlocks,args,sharedMemBytes,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipLaunchKernel_opt
      type(c_ptr), value :: function_address
      type(dim3) :: numBlocks
      type(dim3) :: dimBlocks
      type(c_ptr),optional,target :: args(*)
      integer(c_size_t) :: sharedMemBytes
      type(c_ptr), value :: stream
      type(c_ptr) :: args__p
      !
      args__p = c_null_ptr
      if (present(args)) args__p = c_loc(args(1))
      hipLaunchKernel_opt = hipLaunchKernel_(function_address,numBlocks,dimBlocks,args__p, &
        sharedMemBytes,stream)
    end function

#ifndef USE_CUDA_NAMES
    function hipExtLaunchKernel_opt(function_address,numBlocks,dimBlocks,args,sharedMemBytes, &
        stream,startEvent,stopEvent,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipExtLaunchKernel_opt
      type(c_ptr), value :: function_address
      type(dim3) :: numBlocks
      type(dim3) :: dimBlocks
      type(c_ptr),optional,target :: args(*)
      integer(c_size_t) :: sharedMemBytes
      type(c_ptr), value :: stream
      type(c_ptr), value :: startEvent
      type(c_ptr), value :: stopEvent
      integer(c_int) :: flags
      type(c_ptr) :: args__p
      !
      args__p = c_null_ptr
      if (present(args)) args__p = c_loc(args(1))
      hipExtLaunchKernel_opt = hipExtLaunchKernel_(function_address,numBlocks,dimBlocks,args__p, &
        sharedMemBytes,stream,startEvent,stopEvent,flags)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipBindTexture_typed(offset,tex,devPtr,desc,mySize)
      implicit none
      integer(kind(hipSuccess)) :: hipBindTexture_typed
      integer(c_size_t),target :: offset
      type(textureReference) :: tex
      type(c_ptr), value :: devPtr
      type(hipChannelFormatDesc) :: desc
      integer(c_size_t) :: mySize
      !
      hipBindTexture_typed = hipBindTexture_(c_loc(offset),tex,devPtr,desc,mySize)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipBindTexture2D_typed(offset,tex,devPtr,desc,width,height,pitch)
      implicit none
      integer(kind(hipSuccess)) :: hipBindTexture2D_typed
      integer(c_size_t),target :: offset
      type(textureReference) :: tex
      type(c_ptr), value :: devPtr
      type(hipChannelFormatDesc) :: desc
      integer(c_size_t) :: width
      integer(c_size_t) :: height
      integer(c_size_t) :: pitch
      !
      hipBindTexture2D_typed = hipBindTexture2D_(c_loc(offset),tex,devPtr,desc,width,height,pitch)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipGetTextureAlignmentOffset_typed(offset,texref)
      implicit none
      integer(kind(hipSuccess)) :: hipGetTextureAlignmentOffset_typed
      integer(c_size_t),target :: offset
      type(textureReference) :: texref
      !
      hipGetTextureAlignmentOffset_typed = hipGetTextureAlignmentOffset_(c_loc(offset),texref)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetAddressMode_typed(pam,texRef,dim)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetAddressMode_typed
      integer(kind(hipAddressModeWrap)),target :: pam
      type(textureReference) :: texRef
      integer(c_int) :: dim
      !
      hipTexRefGetAddressMode_typed = hipTexRefGetAddressMode_(c_loc(pam),texRef,dim)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetFilterMode_typed(pfm,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetFilterMode_typed
      integer(kind(hipFilterModePoint)),target :: pfm
      type(textureReference) :: texRef
      !
      hipTexRefGetFilterMode_typed = hipTexRefGetFilterMode_(c_loc(pfm),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetFlags_typed(pFlags,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetFlags_typed
      integer(c_int),target :: pFlags
      type(textureReference) :: texRef
      !
      hipTexRefGetFlags_typed = hipTexRefGetFlags_(c_loc(pFlags),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetFormat_typed(pFormat,pNumChannels,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetFormat_typed
      integer(kind(HIP_AD_FORMAT_UNSIGNED_INT8)),target :: pFormat
      integer(c_int),target :: pNumChannels
      type(textureReference) :: texRef
      !
      hipTexRefGetFormat_typed = hipTexRefGetFormat_(c_loc(pFormat),c_loc(pNumChannels),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetMaxAnisotropy_typed(pmaxAnsio,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetMaxAnisotropy_typed
      integer(c_int),target :: pmaxAnsio
      type(textureReference) :: texRef
      !
      hipTexRefGetMaxAnisotropy_typed = hipTexRefGetMaxAnisotropy_(c_loc(pmaxAnsio),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetMipmapFilterMode_typed(pfm,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetMipmapFilterMode_typed
      integer(kind(hipFilterModePoint)),target :: pfm
      type(textureReference) :: texRef
      !
      hipTexRefGetMipmapFilterMode_typed = hipTexRefGetMipmapFilterMode_(c_loc(pfm),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetMipmapLevelBias_typed(pbias,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetMipmapLevelBias_typed
      real(c_float),target :: pbias
      type(textureReference) :: texRef
      !
      hipTexRefGetMipmapLevelBias_typed = hipTexRefGetMipmapLevelBias_(c_loc(pbias),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefGetMipmapLevelClamp_typed(pminMipmapLevelClamp,pmaxMipmapLevelClamp,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetMipmapLevelClamp_typed
      real(c_float),target :: pminMipmapLevelClamp
      real(c_float),target :: pmaxMipmapLevelClamp
      type(textureReference) :: texRef
      !
      hipTexRefGetMipmapLevelClamp_typed = hipTexRefGetMipmapLevelClamp_(c_loc( &
        pminMipmapLevelClamp),c_loc(pmaxMipmapLevelClamp),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipTexRefSetAddress_typed(ByteOffset,texRef,dptr,bytes)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefSetAddress_typed
      integer(c_size_t),target :: ByteOffset
      type(textureReference) :: texRef
      type(c_ptr), value :: dptr
      integer(c_size_t) :: bytes
      !
      hipTexRefSetAddress_typed = hipTexRefSetAddress_(c_loc(ByteOffset),texRef,dptr,bytes)
    end function

#endif
    function hipStreamBeginCaptureToGraph_opt(stream,graph,dependencies,dependencyData, &
        numDependencies,mode)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamBeginCaptureToGraph_opt
      type(c_ptr), value :: stream
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: dependencies(*)
      type(hipGraphEdgeData),optional,target :: dependencyData(*)
      integer(c_size_t) :: numDependencies
      integer(kind(hipStreamCaptureModeGlobal)) :: mode
      type(c_ptr) :: dependencies__p
      type(c_ptr) :: dependencyData__p
      !
      dependencies__p = c_null_ptr
      if (present(dependencies)) dependencies__p = c_loc(dependencies(1))
      dependencyData__p = c_null_ptr
      if (present(dependencyData)) dependencyData__p = c_loc(dependencyData(1))
      hipStreamBeginCaptureToGraph_opt = hipStreamBeginCaptureToGraph_(stream,graph, &
        dependencies__p,dependencyData__p,numDependencies,mode)
    end function

#ifndef USE_CUDA_NAMES
    function hipStreamGetCaptureInfo_typed(stream,pCaptureStatus,pId)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetCaptureInfo_typed
      type(c_ptr), value :: stream
      integer(kind(hipStreamCaptureStatusNone)),target :: pCaptureStatus
      integer(c_int64_t),optional,target :: pId
      type(c_ptr) :: pId__p
      !
      pId__p = c_null_ptr
      if (present(pId)) pId__p = c_loc(pId)
      hipStreamGetCaptureInfo_typed = hipStreamGetCaptureInfo_(stream,c_loc(pCaptureStatus),pId__p)
    end function

#endif
    function hipStreamGetCaptureInfo_v2_opt(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetCaptureInfo_v2_opt
      type(c_ptr), value :: stream
      type(c_ptr),value :: captureStatus_out
      type(c_ptr),value :: id_out
      type(c_ptr),optional,target :: graph_out
      type(c_ptr),optional,target :: dependencies_out
      type(c_ptr),value :: numDependencies_out
      type(c_ptr) :: graph_out__p
      type(c_ptr) :: dependencies_out__p
      !
      graph_out__p = c_null_ptr
      if (present(graph_out)) graph_out__p = c_loc(graph_out)
      dependencies_out__p = c_null_ptr
      if (present(dependencies_out)) dependencies_out__p = c_loc(dependencies_out)
      hipStreamGetCaptureInfo_v2_opt = hipStreamGetCaptureInfo_v2_(stream,captureStatus_out, &
        id_out,graph_out__p,dependencies_out__p,numDependencies_out)
    end function

#ifndef USE_CUDA_NAMES
    function hipStreamGetCaptureInfo_v2_typed(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetCaptureInfo_v2_typed
      type(c_ptr), value :: stream
      integer(kind(hipStreamCaptureStatusNone)),target :: captureStatus_out
      integer(c_int64_t),optional,target :: id_out
      type(c_ptr),optional,target :: graph_out
      type(c_ptr),optional,target :: dependencies_out
      integer(c_size_t),optional,target :: numDependencies_out
      type(c_ptr) :: id_out__p
      type(c_ptr) :: graph_out__p
      type(c_ptr) :: dependencies_out__p
      type(c_ptr) :: numDependencies_out__p
      !
      id_out__p = c_null_ptr
      if (present(id_out)) id_out__p = c_loc(id_out)
      graph_out__p = c_null_ptr
      if (present(graph_out)) graph_out__p = c_loc(graph_out)
      dependencies_out__p = c_null_ptr
      if (present(dependencies_out)) dependencies_out__p = c_loc(dependencies_out)
      numDependencies_out__p = c_null_ptr
      if (present(numDependencies_out)) numDependencies_out__p = c_loc(numDependencies_out)
      hipStreamGetCaptureInfo_v2_typed = hipStreamGetCaptureInfo_v2_(stream, &
        c_loc(captureStatus_out),id_out__p,graph_out__p,dependencies_out__p,numDependencies_out__p)
    end function

#endif
    function hipStreamIsCapturing_typed(stream,pCaptureStatus)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamIsCapturing_typed
      type(c_ptr), value :: stream
      integer(kind(hipStreamCaptureStatusNone)),target :: pCaptureStatus
      !
      hipStreamIsCapturing_typed = hipStreamIsCapturing_(stream,c_loc(pCaptureStatus))
    end function

#ifndef USE_CUDA_NAMES
    function hipStreamUpdateCaptureDependencies_opt(stream,dependencies,numDependencies,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamUpdateCaptureDependencies_opt
      type(c_ptr), value :: stream
      type(c_ptr),optional,target :: dependencies(*)
      integer(c_size_t) :: numDependencies
      integer(c_int) :: flags
      type(c_ptr) :: dependencies__p
      !
      dependencies__p = c_null_ptr
      if (present(dependencies)) dependencies__p = c_loc(dependencies(1))
      hipStreamUpdateCaptureDependencies_opt = hipStreamUpdateCaptureDependencies_(stream, &
        dependencies__p,numDependencies,flags)
    end function

#endif
    function hipThreadExchangeStreamCaptureMode_typed(mode)
      implicit none
      integer(kind(hipSuccess)) :: hipThreadExchangeStreamCaptureMode_typed
      integer(kind(hipStreamCaptureModeGlobal)),target :: mode
      !
      hipThreadExchangeStreamCaptureMode_typed = hipThreadExchangeStreamCaptureMode_(c_loc(mode))
    end function

#ifndef USE_CUDA_NAMES
    function hipGraphAddDependencies_opt(graph,from,to,numDependencies)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddDependencies_opt
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: from(*)
      type(c_ptr),optional,target :: to(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr) :: from__p
      type(c_ptr) :: to__p
      !
      from__p = c_null_ptr
      if (present(from)) from__p = c_loc(from(1))
      to__p = c_null_ptr
      if (present(to)) to__p = c_loc(to(1))
      hipGraphAddDependencies_opt = hipGraphAddDependencies_(graph,from__p,to__p,numDependencies)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipGraphRemoveDependencies_opt(graph,from,to,numDependencies)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphRemoveDependencies_opt
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: from(*)
      type(c_ptr),optional,target :: to(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr) :: from__p
      type(c_ptr) :: to__p
      !
      from__p = c_null_ptr
      if (present(from)) from__p = c_loc(from(1))
      to__p = c_null_ptr
      if (present(to)) to__p = c_loc(to(1))
      hipGraphRemoveDependencies_opt = hipGraphRemoveDependencies_(graph,from__p,to__p, &
        numDependencies)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipGraphGetEdges_opt(graph,from,to,numEdges)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetEdges_opt
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: from(*)
      type(c_ptr),optional,target :: to(*)
      type(c_ptr),value :: numEdges
      type(c_ptr) :: from__p
      type(c_ptr) :: to__p
      !
      from__p = c_null_ptr
      if (present(from)) from__p = c_loc(from(1))
      to__p = c_null_ptr
      if (present(to)) to__p = c_loc(to(1))
      hipGraphGetEdges_opt = hipGraphGetEdges_(graph,from__p,to__p,numEdges)
    end function

    function hipGraphGetEdges_typed(graph,from,to,numEdges)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetEdges_typed
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: from(*)
      type(c_ptr),optional,target :: to(*)
      integer(c_size_t),target :: numEdges
      type(c_ptr) :: from__p
      type(c_ptr) :: to__p
      !
      from__p = c_null_ptr
      if (present(from)) from__p = c_loc(from(1))
      to__p = c_null_ptr
      if (present(to)) to__p = c_loc(to(1))
      hipGraphGetEdges_typed = hipGraphGetEdges_(graph,from__p,to__p,c_loc(numEdges))
    end function

#endif
    function hipGraphGetNodes_opt(graph,nodes,numNodes)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetNodes_opt
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: nodes(*)
      type(c_ptr),value :: numNodes
      type(c_ptr) :: nodes__p
      !
      nodes__p = c_null_ptr
      if (present(nodes)) nodes__p = c_loc(nodes(1))
      hipGraphGetNodes_opt = hipGraphGetNodes_(graph,nodes__p,numNodes)
    end function

    function hipGraphGetNodes_typed(graph,nodes,numNodes)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetNodes_typed
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: nodes(*)
      integer(c_size_t),target :: numNodes
      type(c_ptr) :: nodes__p
      !
      nodes__p = c_null_ptr
      if (present(nodes)) nodes__p = c_loc(nodes(1))
      hipGraphGetNodes_typed = hipGraphGetNodes_(graph,nodes__p,c_loc(numNodes))
    end function

    function hipGraphGetRootNodes_opt(graph,pRootNodes,pNumRootNodes)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetRootNodes_opt
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pRootNodes(*)
      type(c_ptr),value :: pNumRootNodes
      type(c_ptr) :: pRootNodes__p
      !
      pRootNodes__p = c_null_ptr
      if (present(pRootNodes)) pRootNodes__p = c_loc(pRootNodes(1))
      hipGraphGetRootNodes_opt = hipGraphGetRootNodes_(graph,pRootNodes__p,pNumRootNodes)
    end function

    function hipGraphGetRootNodes_typed(graph,pRootNodes,pNumRootNodes)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetRootNodes_typed
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pRootNodes(*)
      integer(c_size_t),target :: pNumRootNodes
      type(c_ptr) :: pRootNodes__p
      !
      pRootNodes__p = c_null_ptr
      if (present(pRootNodes)) pRootNodes__p = c_loc(pRootNodes(1))
      hipGraphGetRootNodes_typed = hipGraphGetRootNodes_(graph,pRootNodes__p,c_loc(pNumRootNodes))
    end function

#ifndef USE_CUDA_NAMES
    function hipGraphNodeGetDependencies_opt(node,pDependencies,pNumDependencies)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetDependencies_opt
      type(c_ptr), value :: node
      type(c_ptr),optional,target :: pDependencies(*)
      type(c_ptr),value :: pNumDependencies
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphNodeGetDependencies_opt = hipGraphNodeGetDependencies_(node,pDependencies__p, &
        pNumDependencies)
    end function

    function hipGraphNodeGetDependencies_typed(node,pDependencies,pNumDependencies)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetDependencies_typed
      type(c_ptr), value :: node
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t),target :: pNumDependencies
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphNodeGetDependencies_typed = hipGraphNodeGetDependencies_(node,pDependencies__p, &
        c_loc(pNumDependencies))
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipGraphNodeGetDependentNodes_opt(node,pDependentNodes,pNumDependentNodes)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetDependentNodes_opt
      type(c_ptr), value :: node
      type(c_ptr),optional,target :: pDependentNodes(*)
      type(c_ptr),value :: pNumDependentNodes
      type(c_ptr) :: pDependentNodes__p
      !
      pDependentNodes__p = c_null_ptr
      if (present(pDependentNodes)) pDependentNodes__p = c_loc(pDependentNodes(1))
      hipGraphNodeGetDependentNodes_opt = hipGraphNodeGetDependentNodes_(node,pDependentNodes__p, &
        pNumDependentNodes)
    end function

    function hipGraphNodeGetDependentNodes_typed(node,pDependentNodes,pNumDependentNodes)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetDependentNodes_typed
      type(c_ptr), value :: node
      type(c_ptr),optional,target :: pDependentNodes(*)
      integer(c_size_t),target :: pNumDependentNodes
      type(c_ptr) :: pDependentNodes__p
      !
      pDependentNodes__p = c_null_ptr
      if (present(pDependentNodes)) pDependentNodes__p = c_loc(pDependentNodes(1))
      hipGraphNodeGetDependentNodes_typed = hipGraphNodeGetDependentNodes_(node, &
        pDependentNodes__p,c_loc(pNumDependentNodes))
    end function

#endif
    function hipGraphNodeGetType_typed(node,pType)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetType_typed
      type(c_ptr), value :: node
      integer(kind(hipGraphNodeTypeKernel)),target :: pType
      !
      hipGraphNodeGetType_typed = hipGraphNodeGetType_(node,c_loc(pType))
    end function

    function hipGraphNodeGetLocalId_typed(node,nodeId)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetLocalId_typed
      type(c_ptr), value :: node
      integer(c_int),target :: nodeId
      !
      hipGraphNodeGetLocalId_typed = hipGraphNodeGetLocalId_(node,c_loc(nodeId))
    end function

    function hipGraphNodeGetToolsId_typed(node,toolsId)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetToolsId_typed
      type(c_ptr), value :: node
      integer(c_int64_t),target :: toolsId
      !
      hipGraphNodeGetToolsId_typed = hipGraphNodeGetToolsId_(node,c_loc(toolsId))
    end function

    function hipGraphGetId_typed(graph,graphId)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphGetId_typed
      type(c_ptr), value :: graph
      integer(c_int),target :: graphId
      !
      hipGraphGetId_typed = hipGraphGetId_(graph,c_loc(graphId))
    end function

    function hipGraphExecGetId_typed(graphExec,graphId)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphExecGetId_typed
      type(c_ptr), value :: graphExec
      integer(c_int),target :: graphId
      !
      hipGraphExecGetId_typed = hipGraphExecGetId_(graphExec,c_loc(graphId))
    end function

#ifndef USE_CUDA_NAMES
    function hipGraphAddNode_opt(pGraphNode,graph,pDependencies,numDependencies,nodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipGraphNodeParams) :: nodeParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddNode_opt = hipGraphAddNode_(pGraphNode,graph,pDependencies__p,numDependencies, &
        nodeParams)
    end function

#endif
    function hipGraphExecGetFlags_typed(graphExec,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphExecGetFlags_typed
      type(c_ptr), value :: graphExec
      integer(c_int64_t),target :: flags
      !
      hipGraphExecGetFlags_typed = hipGraphExecGetFlags_(graphExec,c_loc(flags))
    end function

#ifndef USE_CUDA_NAMES
    function hipGraphExecUpdate_typed(hGraphExec,hGraph,hErrorNode_out,updateResult_out)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphExecUpdate_typed
      type(c_ptr), value :: hGraphExec
      type(c_ptr), value :: hGraph
      type(c_ptr) :: hErrorNode_out
      integer(kind(hipGraphExecUpdateSuccess)),target :: updateResult_out
      !
      hipGraphExecUpdate_typed = hipGraphExecUpdate_(hGraphExec,hGraph,hErrorNode_out, &
        c_loc(updateResult_out))
    end function

#endif
    function hipGraphAddKernelNode_opt(pGraphNode,graph,pDependencies,numDependencies,pNodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddKernelNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipKernelNodeParams) :: pNodeParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddKernelNode_opt = hipGraphAddKernelNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,pNodeParams)
    end function

#ifndef USE_CUDA_NAMES
    function hipDrvGraphAddMemcpyNode_opt(phGraphNode,hGraph,dependencies,numDependencies, &
        copyParams,ctx)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvGraphAddMemcpyNode_opt
      type(c_ptr) :: phGraphNode
      type(c_ptr), value :: hGraph
      type(c_ptr),optional,target :: dependencies(*)
      integer(c_size_t) :: numDependencies
      type(HIP_MEMCPY3D) :: copyParams
      type(c_ptr), value :: ctx
      type(c_ptr) :: dependencies__p
      !
      dependencies__p = c_null_ptr
      if (present(dependencies)) dependencies__p = c_loc(dependencies(1))
      hipDrvGraphAddMemcpyNode_opt = hipDrvGraphAddMemcpyNode_(phGraphNode,hGraph,dependencies__p, &
        numDependencies,copyParams,ctx)
    end function

#endif
    function hipGraphAddMemcpyNode_opt(pGraphNode,graph,pDependencies,numDependencies,pCopyParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemcpyNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipMemcpy3DParms) :: pCopyParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemcpyNode_opt = hipGraphAddMemcpyNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,pCopyParams)
    end function

    function hipGraphAddMemcpyNode1D_opt(pGraphNode,graph,pDependencies,numDependencies,dst,src, &
        count,myKind)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemcpyNode1D_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: dst
      type(c_ptr), value :: src
      integer(c_size_t) :: count
      integer(kind(hipMemcpyHostToHost)) :: myKind
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemcpyNode1D_opt = hipGraphAddMemcpyNode1D_(pGraphNode,graph,pDependencies__p, &
        numDependencies,dst,src,count,myKind)
    end function

    function hipGraphAddMemcpyNodeFromSymbol_opt(pGraphNode,graph,pDependencies,numDependencies, &
        dst,symbol,count,offset,myKind)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemcpyNodeFromSymbol_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: dst
      type(c_ptr), value :: symbol
      integer(c_size_t) :: count
      integer(c_size_t) :: offset
      integer(kind(hipMemcpyHostToHost)) :: myKind
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemcpyNodeFromSymbol_opt = hipGraphAddMemcpyNodeFromSymbol_(pGraphNode,graph, &
        pDependencies__p,numDependencies,dst,symbol,count,offset,myKind)
    end function

    function hipGraphAddMemcpyNodeToSymbol_opt(pGraphNode,graph,pDependencies,numDependencies, &
        symbol,src,count,offset,myKind)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemcpyNodeToSymbol_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: symbol
      type(c_ptr), value :: src
      integer(c_size_t) :: count
      integer(c_size_t) :: offset
      integer(kind(hipMemcpyHostToHost)) :: myKind
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemcpyNodeToSymbol_opt = hipGraphAddMemcpyNodeToSymbol_(pGraphNode,graph, &
        pDependencies__p,numDependencies,symbol,src,count,offset,myKind)
    end function

    function hipGraphAddMemsetNode_opt(pGraphNode,graph,pDependencies,numDependencies,pMemsetParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemsetNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipMemsetParams) :: pMemsetParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemsetNode_opt = hipGraphAddMemsetNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,pMemsetParams)
    end function

    function hipGraphAddHostNode_opt(pGraphNode,graph,pDependencies,numDependencies,pNodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddHostNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipHostNodeParams) :: pNodeParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddHostNode_opt = hipGraphAddHostNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,pNodeParams)
    end function

    function hipGraphAddChildGraphNode_opt(pGraphNode,graph,pDependencies,numDependencies, &
        childGraph)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddChildGraphNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: childGraph
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddChildGraphNode_opt = hipGraphAddChildGraphNode_(pGraphNode,graph, &
        pDependencies__p,numDependencies,childGraph)
    end function

    function hipGraphAddEmptyNode_opt(pGraphNode,graph,pDependencies,numDependencies)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddEmptyNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddEmptyNode_opt = hipGraphAddEmptyNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies)
    end function

    function hipGraphAddEventRecordNode_opt(pGraphNode,graph,pDependencies,numDependencies,event)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddEventRecordNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: event
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddEventRecordNode_opt = hipGraphAddEventRecordNode_(pGraphNode,graph, &
        pDependencies__p,numDependencies,event)
    end function

    function hipGraphAddEventWaitNode_opt(pGraphNode,graph,pDependencies,numDependencies,event)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddEventWaitNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: event
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddEventWaitNode_opt = hipGraphAddEventWaitNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,event)
    end function

    function hipGraphAddMemAllocNode_opt(pGraphNode,graph,pDependencies,numDependencies,pNodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemAllocNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipMemAllocNodeParams) :: pNodeParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemAllocNode_opt = hipGraphAddMemAllocNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,pNodeParams)
    end function

    function hipGraphAddMemFreeNode_opt(pGraphNode,graph,pDependencies,numDependencies,dev_ptr)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddMemFreeNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: dev_ptr
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddMemFreeNode_opt = hipGraphAddMemFreeNode_(pGraphNode,graph,pDependencies__p, &
        numDependencies,dev_ptr)
    end function

    function hipGraphNodeGetEnabled_typed(hGraphExec,hNode,isEnabled)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphNodeGetEnabled_typed
      type(c_ptr), value :: hGraphExec
      type(c_ptr), value :: hNode
      integer(c_int),target :: isEnabled
      !
      hipGraphNodeGetEnabled_typed = hipGraphNodeGetEnabled_(hGraphExec,hNode,c_loc(isEnabled))
    end function

    function hipGraphAddExternalSemaphoresWaitNode_opt(pGraphNode,graph,pDependencies, &
        numDependencies,nodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddExternalSemaphoresWaitNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipExternalSemaphoreWaitNodeParams) :: nodeParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddExternalSemaphoresWaitNode_opt = hipGraphAddExternalSemaphoresWaitNode_( &
        pGraphNode,graph,pDependencies__p,numDependencies,nodeParams)
    end function

    function hipGraphAddExternalSemaphoresSignalNode_opt(pGraphNode,graph,pDependencies, &
        numDependencies,nodeParams)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphAddExternalSemaphoresSignalNode_opt
      type(c_ptr) :: pGraphNode
      type(c_ptr), value :: graph
      type(c_ptr),optional,target :: pDependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipExternalSemaphoreSignalNodeParams) :: nodeParams
      type(c_ptr) :: pDependencies__p
      !
      pDependencies__p = c_null_ptr
      if (present(pDependencies)) pDependencies__p = c_loc(pDependencies(1))
      hipGraphAddExternalSemaphoresSignalNode_opt = hipGraphAddExternalSemaphoresSignalNode_( &
        pGraphNode,graph,pDependencies__p,numDependencies,nodeParams)
    end function

#ifndef USE_CUDA_NAMES
    function hipDrvGraphAddMemsetNode_opt(phGraphNode,hGraph,dependencies,numDependencies, &
        memsetParams,ctx)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvGraphAddMemsetNode_opt
      type(c_ptr) :: phGraphNode
      type(c_ptr), value :: hGraph
      type(c_ptr),optional,target :: dependencies(*)
      integer(c_size_t) :: numDependencies
      type(hipMemsetParams) :: memsetParams
      type(c_ptr), value :: ctx
      type(c_ptr) :: dependencies__p
      !
      dependencies__p = c_null_ptr
      if (present(dependencies)) dependencies__p = c_loc(dependencies(1))
      hipDrvGraphAddMemsetNode_opt = hipDrvGraphAddMemsetNode_(phGraphNode,hGraph,dependencies__p, &
        numDependencies,memsetParams,ctx)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipDrvGraphAddMemFreeNode_opt(phGraphNode,hGraph,dependencies,numDependencies,dptr)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvGraphAddMemFreeNode_opt
      type(c_ptr) :: phGraphNode
      type(c_ptr), value :: hGraph
      type(c_ptr),optional,target :: dependencies(*)
      integer(c_size_t) :: numDependencies
      type(c_ptr), value :: dptr
      type(c_ptr) :: dependencies__p
      !
      dependencies__p = c_null_ptr
      if (present(dependencies)) dependencies__p = c_loc(dependencies(1))
      hipDrvGraphAddMemFreeNode_opt = hipDrvGraphAddMemFreeNode_(phGraphNode,hGraph, &
        dependencies__p,numDependencies,dptr)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipMemGetAccess_typed(flags,location,ptr)
      implicit none
      integer(kind(hipSuccess)) :: hipMemGetAccess_typed
      integer(c_int64_t),target :: flags
      type(hipMemLocation) :: location
      type(c_ptr), value :: ptr
      !
      hipMemGetAccess_typed = hipMemGetAccess_(c_loc(flags),location,ptr)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipMemGetAllocationGranularity_typed(granularity,prop,option)
      implicit none
      integer(kind(hipSuccess)) :: hipMemGetAllocationGranularity_typed
      integer(c_size_t),target :: granularity
      type(hipMemAllocationProp) :: prop
      integer(kind(hipMemAllocationGranularityMinimum)) :: option
      !
      hipMemGetAllocationGranularity_typed = hipMemGetAllocationGranularity_(c_loc(granularity), &
        prop,option)
    end function

#endif
    function hipGraphicsResourceGetMappedPointer_typed(devPtr,mySize,resource)
      implicit none
      integer(kind(hipSuccess)) :: hipGraphicsResourceGetMappedPointer_typed
      type(c_ptr) :: devPtr
      integer(c_size_t),target :: mySize
      type(c_ptr), value :: resource
      !
      hipGraphicsResourceGetMappedPointer_typed = hipGraphicsResourceGetMappedPointer_(devPtr, &
        c_loc(mySize),resource)
    end function

    function hipStreamGetPriority_spt_typed(stream,priority)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetPriority_spt_typed
      type(c_ptr), value :: stream
      integer(c_int),target :: priority
      !
      hipStreamGetPriority_spt_typed = hipStreamGetPriority_spt_(stream,c_loc(priority))
    end function

    function hipStreamGetFlags_spt_typed(stream,flags)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetFlags_spt_typed
      type(c_ptr), value :: stream
      integer(c_int),target :: flags
      !
      hipStreamGetFlags_spt_typed = hipStreamGetFlags_spt_(stream,c_loc(flags))
    end function

    function hipLaunchCooperativeKernel_spt_opt(f,gridDim,blockDim,kernelParams,sharedMemBytes, &
        hStream)
      implicit none
      integer(kind(hipSuccess)) :: hipLaunchCooperativeKernel_spt_opt
      type(c_ptr), value :: f
      type(dim3) :: gridDim
      type(dim3) :: blockDim
      type(c_ptr),optional,target :: kernelParams(*)
      integer(c_int32_t) :: sharedMemBytes
      type(c_ptr), value :: hStream
      type(c_ptr) :: kernelParams__p
      !
      kernelParams__p = c_null_ptr
      if (present(kernelParams)) kernelParams__p = c_loc(kernelParams(1))
      hipLaunchCooperativeKernel_spt_opt = hipLaunchCooperativeKernel_spt_(f,gridDim,blockDim, &
        kernelParams__p,sharedMemBytes,hStream)
    end function

    function hipLaunchKernel_spt_opt(function_address,numBlocks,dimBlocks,args,sharedMemBytes, &
        stream)
      implicit none
      integer(kind(hipSuccess)) :: hipLaunchKernel_spt_opt
      type(c_ptr), value :: function_address
      type(dim3) :: numBlocks
      type(dim3) :: dimBlocks
      type(c_ptr),optional,target :: args(*)
      integer(c_size_t) :: sharedMemBytes
      type(c_ptr), value :: stream
      type(c_ptr) :: args__p
      !
      args__p = c_null_ptr
      if (present(args)) args__p = c_loc(args(1))
      hipLaunchKernel_spt_opt = hipLaunchKernel_spt_(function_address,numBlocks,dimBlocks,args__p, &
        sharedMemBytes,stream)
    end function

    function hipStreamIsCapturing_spt_typed(stream,pCaptureStatus)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamIsCapturing_spt_typed
      type(c_ptr), value :: stream
      integer(kind(hipStreamCaptureStatusNone)),target :: pCaptureStatus
      !
      hipStreamIsCapturing_spt_typed = hipStreamIsCapturing_spt_(stream,c_loc(pCaptureStatus))
    end function

#ifndef USE_CUDA_NAMES
    function hipStreamGetCaptureInfo_spt_typed(stream,pCaptureStatus,pId)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetCaptureInfo_spt_typed
      type(c_ptr), value :: stream
      integer(kind(hipStreamCaptureStatusNone)),target :: pCaptureStatus
      integer(c_int64_t),optional,target :: pId
      type(c_ptr) :: pId__p
      !
      pId__p = c_null_ptr
      if (present(pId)) pId__p = c_loc(pId)
      hipStreamGetCaptureInfo_spt_typed = hipStreamGetCaptureInfo_spt_(stream, &
        c_loc(pCaptureStatus),pId__p)
    end function

#endif
    function hipStreamGetCaptureInfo_v2_spt_opt(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetCaptureInfo_v2_spt_opt
      type(c_ptr), value :: stream
      type(c_ptr),value :: captureStatus_out
      type(c_ptr),value :: id_out
      type(c_ptr),optional,target :: graph_out
      type(c_ptr),optional,target :: dependencies_out
      type(c_ptr),value :: numDependencies_out
      type(c_ptr) :: graph_out__p
      type(c_ptr) :: dependencies_out__p
      !
      graph_out__p = c_null_ptr
      if (present(graph_out)) graph_out__p = c_loc(graph_out)
      dependencies_out__p = c_null_ptr
      if (present(dependencies_out)) dependencies_out__p = c_loc(dependencies_out)
      hipStreamGetCaptureInfo_v2_spt_opt = hipStreamGetCaptureInfo_v2_spt_(stream, &
        captureStatus_out,id_out,graph_out__p,dependencies_out__p,numDependencies_out)
    end function

#ifndef USE_CUDA_NAMES
    function hipStreamGetCaptureInfo_v2_spt_typed(stream,captureStatus_out,id_out,graph_out, &
        dependencies_out,numDependencies_out)
      implicit none
      integer(kind(hipSuccess)) :: hipStreamGetCaptureInfo_v2_spt_typed
      type(c_ptr), value :: stream
      integer(kind(hipStreamCaptureStatusNone)),target :: captureStatus_out
      integer(c_int64_t),optional,target :: id_out
      type(c_ptr),optional,target :: graph_out
      type(c_ptr),optional,target :: dependencies_out
      integer(c_size_t),optional,target :: numDependencies_out
      type(c_ptr) :: id_out__p
      type(c_ptr) :: graph_out__p
      type(c_ptr) :: dependencies_out__p
      type(c_ptr) :: numDependencies_out__p
      !
      id_out__p = c_null_ptr
      if (present(id_out)) id_out__p = c_loc(id_out)
      graph_out__p = c_null_ptr
      if (present(graph_out)) graph_out__p = c_loc(graph_out)
      dependencies_out__p = c_null_ptr
      if (present(dependencies_out)) dependencies_out__p = c_loc(dependencies_out)
      numDependencies_out__p = c_null_ptr
      if (present(numDependencies_out)) numDependencies_out__p = c_loc(numDependencies_out)
      hipStreamGetCaptureInfo_v2_spt_typed = hipStreamGetCaptureInfo_v2_spt_(stream, &
        c_loc(captureStatus_out),id_out__p,graph_out__p,dependencies_out__p,numDependencies_out__p)
    end function

#endif
#ifndef USE_CUDA_NAMES
    function hipGetProcAddress_spt_typed(symbol,pfn,hipVersion,flags,symbolStatus)
      implicit none
      integer(kind(hipSuccess)) :: hipGetProcAddress_spt_typed
      type(c_ptr), value :: symbol
      type(c_ptr) :: pfn
      integer(c_int) :: hipVersion
      integer(c_int64_t) :: flags
      integer(kind(HIP_GET_PROC_ADDRESS_SUCCESS)),optional,target :: symbolStatus
      type(c_ptr) :: symbolStatus__p
      !
      symbolStatus__p = c_null_ptr
      if (present(symbolStatus)) symbolStatus__p = c_loc(symbolStatus)
      hipGetProcAddress_spt_typed = hipGetProcAddress_spt_(symbol,pfn,hipVersion,flags, &
        symbolStatus__p)
    end function

#endif

#if defined(USE_ASSUMED_SHAPE) || defined(USE_ASSUMED_RANK)

#ifdef USE_ASSUMED_RANK
    function hipSetValidDevices_assumed_rank(device_arr,len)
      implicit none
      integer(kind(hipSuccess)) :: hipSetValidDevices_assumed_rank
      integer(c_int),target,dimension(..) :: device_arr
      integer(c_int) :: len
      !
      hipSetValidDevices_assumed_rank = hipSetValidDevices_(c_loc(device_arr),len)
    end function

#else
    function hipSetValidDevices_rank_0(device_arr,len)
      implicit none
      integer(kind(hipSuccess)) :: hipSetValidDevices_rank_0
      integer(c_int),target :: device_arr
      integer(c_int) :: len
      !
      hipSetValidDevices_rank_0 = hipSetValidDevices_(c_loc(device_arr),len)
    end function

    function hipSetValidDevices_rank_1(device_arr,len)
      implicit none
      integer(kind(hipSuccess)) :: hipSetValidDevices_rank_1
      integer(c_int),target,dimension(:) :: device_arr
      integer(c_int) :: len
      !
      hipSetValidDevices_rank_1 = hipSetValidDevices_(c_loc(device_arr),len)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipDeviceGetExecAffinitySupport_assumed_rank(pi,myType,dev)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetExecAffinitySupport_assumed_rank
      integer(c_int),target,dimension(..) :: pi
      integer(kind(hipExecAffinityTypeCUCount)) :: myType
      integer(c_int) :: dev
      !
      hipDeviceGetExecAffinitySupport_assumed_rank = hipDeviceGetExecAffinitySupport_(c_loc(pi), &
        myType,dev)
    end function

#else
    function hipDeviceGetExecAffinitySupport_rank_0(pi,myType,dev)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetExecAffinitySupport_rank_0
      integer(c_int),target :: pi
      integer(kind(hipExecAffinityTypeCUCount)) :: myType
      integer(c_int) :: dev
      !
      hipDeviceGetExecAffinitySupport_rank_0 = hipDeviceGetExecAffinitySupport_(c_loc(pi),myType, &
        dev)
    end function

    function hipDeviceGetExecAffinitySupport_rank_1(pi,myType,dev)
      implicit none
      integer(kind(hipSuccess)) :: hipDeviceGetExecAffinitySupport_rank_1
      integer(c_int),target,dimension(:) :: pi
      integer(kind(hipExecAffinityTypeCUCount)) :: myType
      integer(c_int) :: dev
      !
      hipDeviceGetExecAffinitySupport_rank_1 = hipDeviceGetExecAffinitySupport_(c_loc(pi),myType, &
        dev)
    end function

#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipExtStreamCreateWithCUMask_assumed_rank(stream,cuMaskSize,cuMask)
      implicit none
      integer(kind(hipSuccess)) :: hipExtStreamCreateWithCUMask_assumed_rank
      type(c_ptr) :: stream
      integer(c_int32_t) :: cuMaskSize
      integer(c_int32_t),target,dimension(..) :: cuMask
      !
      hipExtStreamCreateWithCUMask_assumed_rank = hipExtStreamCreateWithCUMask_(stream,cuMaskSize, &
        c_loc(cuMask))
    end function

#else
    function hipExtStreamCreateWithCUMask_rank_0(stream,cuMaskSize,cuMask)
      implicit none
      integer(kind(hipSuccess)) :: hipExtStreamCreateWithCUMask_rank_0
      type(c_ptr) :: stream
      integer(c_int32_t) :: cuMaskSize
      integer(c_int32_t),target :: cuMask
      !
      hipExtStreamCreateWithCUMask_rank_0 = hipExtStreamCreateWithCUMask_(stream,cuMaskSize, &
        c_loc(cuMask))
    end function

    function hipExtStreamCreateWithCUMask_rank_1(stream,cuMaskSize,cuMask)
      implicit none
      integer(kind(hipSuccess)) :: hipExtStreamCreateWithCUMask_rank_1
      type(c_ptr) :: stream
      integer(c_int32_t) :: cuMaskSize
      integer(c_int32_t),target,dimension(:) :: cuMask
      !
      hipExtStreamCreateWithCUMask_rank_1 = hipExtStreamCreateWithCUMask_(stream,cuMaskSize, &
        c_loc(cuMask))
    end function

#endif
#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipExtStreamGetCUMask_assumed_rank(stream,cuMaskSize,cuMask)
      implicit none
      integer(kind(hipSuccess)) :: hipExtStreamGetCUMask_assumed_rank
      type(c_ptr), value :: stream
      integer(c_int32_t) :: cuMaskSize
      integer(c_int32_t),target,dimension(..) :: cuMask
      !
      hipExtStreamGetCUMask_assumed_rank = hipExtStreamGetCUMask_(stream,cuMaskSize,c_loc(cuMask))
    end function

#else
    function hipExtStreamGetCUMask_rank_0(stream,cuMaskSize,cuMask)
      implicit none
      integer(kind(hipSuccess)) :: hipExtStreamGetCUMask_rank_0
      type(c_ptr), value :: stream
      integer(c_int32_t) :: cuMaskSize
      integer(c_int32_t),target :: cuMask
      !
      hipExtStreamGetCUMask_rank_0 = hipExtStreamGetCUMask_(stream,cuMaskSize,c_loc(cuMask))
    end function

    function hipExtStreamGetCUMask_rank_1(stream,cuMaskSize,cuMask)
      implicit none
      integer(kind(hipSuccess)) :: hipExtStreamGetCUMask_rank_1
      type(c_ptr), value :: stream
      integer(c_int32_t) :: cuMaskSize
      integer(c_int32_t),target,dimension(:) :: cuMask
      !
      hipExtStreamGetCUMask_rank_1 = hipExtStreamGetCUMask_(stream,cuMaskSize,c_loc(cuMask))
    end function

#endif
#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipDrvPointerGetAttributes_assumed_rank(numAttributes,attributes,myData,ptr)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvPointerGetAttributes_assumed_rank
      integer(c_int) :: numAttributes
      integer(kind(HIP_POINTER_ATTRIBUTE_CONTEXT)),target,dimension(..) :: attributes
      type(c_ptr) :: myData(*)
      type(c_ptr), value :: ptr
      !
      hipDrvPointerGetAttributes_assumed_rank = hipDrvPointerGetAttributes_(numAttributes, &
        c_loc(attributes),myData,ptr)
    end function

#else
    function hipDrvPointerGetAttributes_rank_0(numAttributes,attributes,myData,ptr)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvPointerGetAttributes_rank_0
      integer(c_int) :: numAttributes
      integer(kind(HIP_POINTER_ATTRIBUTE_CONTEXT)),target :: attributes
      type(c_ptr) :: myData(*)
      type(c_ptr), value :: ptr
      !
      hipDrvPointerGetAttributes_rank_0 = hipDrvPointerGetAttributes_(numAttributes, &
        c_loc(attributes),myData,ptr)
    end function

    function hipDrvPointerGetAttributes_rank_1(numAttributes,attributes,myData,ptr)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvPointerGetAttributes_rank_1
      integer(c_int) :: numAttributes
      integer(kind(HIP_POINTER_ATTRIBUTE_CONTEXT)),target,dimension(:) :: attributes
      type(c_ptr) :: myData(*)
      type(c_ptr), value :: ptr
      !
      hipDrvPointerGetAttributes_rank_1 = hipDrvPointerGetAttributes_(numAttributes, &
        c_loc(attributes),myData,ptr)
    end function

#endif
#endif
#ifdef USE_ASSUMED_RANK
    function hipMemPrefetchBatchAsync_assumed_rank(dev_ptrs,sizes,count,prefetch_locs, &
        prefetch_loc_idxs,num_prefetch_locs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemPrefetchBatchAsync_assumed_rank
      type(c_ptr) :: dev_ptrs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetch_locs(*)
      integer(c_size_t),target,dimension(..) :: prefetch_loc_idxs
      integer(c_size_t) :: num_prefetch_locs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemPrefetchBatchAsync_assumed_rank = hipMemPrefetchBatchAsync_(dev_ptrs,c_loc(sizes), &
        count,prefetch_locs,c_loc(prefetch_loc_idxs),num_prefetch_locs,flags,stream)
    end function

#else
    function hipMemPrefetchBatchAsync_rank_0(dev_ptrs,sizes,count,prefetch_locs,prefetch_loc_idxs, &
        num_prefetch_locs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemPrefetchBatchAsync_rank_0
      type(c_ptr) :: dev_ptrs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetch_locs(*)
      integer(c_size_t),target :: prefetch_loc_idxs
      integer(c_size_t) :: num_prefetch_locs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemPrefetchBatchAsync_rank_0 = hipMemPrefetchBatchAsync_(dev_ptrs,c_loc(sizes),count, &
        prefetch_locs,c_loc(prefetch_loc_idxs),num_prefetch_locs,flags,stream)
    end function

    function hipMemPrefetchBatchAsync_rank_1(dev_ptrs,sizes,count,prefetch_locs,prefetch_loc_idxs, &
        num_prefetch_locs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemPrefetchBatchAsync_rank_1
      type(c_ptr) :: dev_ptrs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetch_locs(*)
      integer(c_size_t),target,dimension(:) :: prefetch_loc_idxs
      integer(c_size_t) :: num_prefetch_locs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemPrefetchBatchAsync_rank_1 = hipMemPrefetchBatchAsync_(dev_ptrs,c_loc(sizes),count, &
        prefetch_locs,c_loc(prefetch_loc_idxs),num_prefetch_locs,flags,stream)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipMemDiscardBatchAsync_assumed_rank(dev_ptrs,sizes,count,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemDiscardBatchAsync_assumed_rank
      type(c_ptr) :: dev_ptrs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t) :: count
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemDiscardBatchAsync_assumed_rank = hipMemDiscardBatchAsync_(dev_ptrs,c_loc(sizes),count, &
        flags,stream)
    end function

#else
    function hipMemDiscardBatchAsync_rank_0(dev_ptrs,sizes,count,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemDiscardBatchAsync_rank_0
      type(c_ptr) :: dev_ptrs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t) :: count
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemDiscardBatchAsync_rank_0 = hipMemDiscardBatchAsync_(dev_ptrs,c_loc(sizes),count,flags, &
        stream)
    end function

    function hipMemDiscardBatchAsync_rank_1(dev_ptrs,sizes,count,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemDiscardBatchAsync_rank_1
      type(c_ptr) :: dev_ptrs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t) :: count
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemDiscardBatchAsync_rank_1 = hipMemDiscardBatchAsync_(dev_ptrs,c_loc(sizes),count,flags, &
        stream)
    end function

#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipDrvMemDiscardBatchAsync_assumed_rank(dptrs,sizes,count,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvMemDiscardBatchAsync_assumed_rank
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t) :: count
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipDrvMemDiscardBatchAsync_assumed_rank = hipDrvMemDiscardBatchAsync_(dptrs,c_loc(sizes), &
        count,flags,stream)
    end function

#else
    function hipDrvMemDiscardBatchAsync_rank_0(dptrs,sizes,count,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvMemDiscardBatchAsync_rank_0
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t) :: count
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipDrvMemDiscardBatchAsync_rank_0 = hipDrvMemDiscardBatchAsync_(dptrs,c_loc(sizes),count, &
        flags,stream)
    end function

    function hipDrvMemDiscardBatchAsync_rank_1(dptrs,sizes,count,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvMemDiscardBatchAsync_rank_1
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t) :: count
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipDrvMemDiscardBatchAsync_rank_1 = hipDrvMemDiscardBatchAsync_(dptrs,c_loc(sizes),count, &
        flags,stream)
    end function

#endif
#endif
#ifdef USE_ASSUMED_RANK
    function hipMemDiscardAndPrefetchBatchAsync_assumed_rank(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemDiscardAndPrefetchBatchAsync_assumed_rank
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetchLocs(*)
      integer(c_size_t),target,dimension(..) :: prefetchLocIdxs
      integer(c_size_t) :: numPrefetchLocs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemDiscardAndPrefetchBatchAsync_assumed_rank = hipMemDiscardAndPrefetchBatchAsync_(dptrs, &
        c_loc(sizes),count,prefetchLocs,c_loc(prefetchLocIdxs),numPrefetchLocs,flags,stream)
    end function

#else
    function hipMemDiscardAndPrefetchBatchAsync_rank_0(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemDiscardAndPrefetchBatchAsync_rank_0
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetchLocs(*)
      integer(c_size_t),target :: prefetchLocIdxs
      integer(c_size_t) :: numPrefetchLocs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemDiscardAndPrefetchBatchAsync_rank_0 = hipMemDiscardAndPrefetchBatchAsync_(dptrs, &
        c_loc(sizes),count,prefetchLocs,c_loc(prefetchLocIdxs),numPrefetchLocs,flags,stream)
    end function

    function hipMemDiscardAndPrefetchBatchAsync_rank_1(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemDiscardAndPrefetchBatchAsync_rank_1
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetchLocs(*)
      integer(c_size_t),target,dimension(:) :: prefetchLocIdxs
      integer(c_size_t) :: numPrefetchLocs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipMemDiscardAndPrefetchBatchAsync_rank_1 = hipMemDiscardAndPrefetchBatchAsync_(dptrs, &
        c_loc(sizes),count,prefetchLocs,c_loc(prefetchLocIdxs),numPrefetchLocs,flags,stream)
    end function

#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipDrvMemDiscardAndPrefetchBatchAsync_assumed_rank(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvMemDiscardAndPrefetchBatchAsync_assumed_rank
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetchLocs(*)
      integer(c_size_t),target,dimension(..) :: prefetchLocIdxs
      integer(c_size_t) :: numPrefetchLocs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipDrvMemDiscardAndPrefetchBatchAsync_assumed_rank = hipDrvMemDiscardAndPrefetchBatchAsync_( &
        dptrs,c_loc(sizes),count,prefetchLocs,c_loc(prefetchLocIdxs),numPrefetchLocs,flags,stream)
    end function

#else
    function hipDrvMemDiscardAndPrefetchBatchAsync_rank_0(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvMemDiscardAndPrefetchBatchAsync_rank_0
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetchLocs(*)
      integer(c_size_t),target :: prefetchLocIdxs
      integer(c_size_t) :: numPrefetchLocs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipDrvMemDiscardAndPrefetchBatchAsync_rank_0 = hipDrvMemDiscardAndPrefetchBatchAsync_(dptrs, &
        c_loc(sizes),count,prefetchLocs,c_loc(prefetchLocIdxs),numPrefetchLocs,flags,stream)
    end function

    function hipDrvMemDiscardAndPrefetchBatchAsync_rank_1(dptrs,sizes,count,prefetchLocs, &
        prefetchLocIdxs,numPrefetchLocs,flags,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipDrvMemDiscardAndPrefetchBatchAsync_rank_1
      type(c_ptr) :: dptrs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t) :: count
      type(hipMemLocation) :: prefetchLocs(*)
      integer(c_size_t),target,dimension(:) :: prefetchLocIdxs
      integer(c_size_t) :: numPrefetchLocs
      integer(c_int64_t) :: flags
      type(c_ptr), value :: stream
      !
      hipDrvMemDiscardAndPrefetchBatchAsync_rank_1 = hipDrvMemDiscardAndPrefetchBatchAsync_(dptrs, &
        c_loc(sizes),count,prefetchLocs,c_loc(prefetchLocIdxs),numPrefetchLocs,flags,stream)
    end function

#endif
#endif
#ifdef USE_ASSUMED_RANK
    function hipMemRangeGetAttributes_assumed_rank(myData,data_sizes,attributes,num_attributes, &
        dev_ptr,count)
      implicit none
      integer(kind(hipSuccess)) :: hipMemRangeGetAttributes_assumed_rank
      type(c_ptr) :: myData(*)
      integer(c_size_t),target,dimension(..) :: data_sizes
      integer(kind(hipMemRangeAttributeReadMostly)),target,dimension(..) :: attributes
      integer(c_size_t) :: num_attributes
      type(c_ptr), value :: dev_ptr
      integer(c_size_t) :: count
      !
      hipMemRangeGetAttributes_assumed_rank = hipMemRangeGetAttributes_(myData,c_loc(data_sizes), &
        c_loc(attributes),num_attributes,dev_ptr,count)
    end function

#else
    function hipMemRangeGetAttributes_rank_0(myData,data_sizes,attributes,num_attributes,dev_ptr, &
        count)
      implicit none
      integer(kind(hipSuccess)) :: hipMemRangeGetAttributes_rank_0
      type(c_ptr) :: myData(*)
      integer(c_size_t),target :: data_sizes
      integer(kind(hipMemRangeAttributeReadMostly)),target :: attributes
      integer(c_size_t) :: num_attributes
      type(c_ptr), value :: dev_ptr
      integer(c_size_t) :: count
      !
      hipMemRangeGetAttributes_rank_0 = hipMemRangeGetAttributes_(myData,c_loc(data_sizes), &
        c_loc(attributes),num_attributes,dev_ptr,count)
    end function

    function hipMemRangeGetAttributes_rank_1(myData,data_sizes,attributes,num_attributes,dev_ptr, &
        count)
      implicit none
      integer(kind(hipSuccess)) :: hipMemRangeGetAttributes_rank_1
      type(c_ptr) :: myData(*)
      integer(c_size_t),target,dimension(:) :: data_sizes
      integer(kind(hipMemRangeAttributeReadMostly)),target,dimension(:) :: attributes
      integer(c_size_t) :: num_attributes
      type(c_ptr), value :: dev_ptr
      integer(c_size_t) :: count
      !
      hipMemRangeGetAttributes_rank_1 = hipMemRangeGetAttributes_(myData,c_loc(data_sizes), &
        c_loc(attributes),num_attributes,dev_ptr,count)
    end function

#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipMemcpyBatchAsync_assumed_rank(dsts,srcs,sizes,count,attrs,attrsIdxs,numAttrs, &
        failIdx,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemcpyBatchAsync_assumed_rank
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t) :: count
      type(hipMemcpyAttributes) :: attrs(*)
      integer(c_size_t),target,dimension(..) :: attrsIdxs
      integer(c_size_t) :: numAttrs
      integer(c_size_t),target :: failIdx
      type(c_ptr), value :: stream
      !
      hipMemcpyBatchAsync_assumed_rank = hipMemcpyBatchAsync_(dsts,srcs,c_loc(sizes),count,attrs, &
        c_loc(attrsIdxs),numAttrs,c_loc(failIdx),stream)
    end function

#else
    function hipMemcpyBatchAsync_rank_0(dsts,srcs,sizes,count,attrs,attrsIdxs,numAttrs,failIdx, &
        stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemcpyBatchAsync_rank_0
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t) :: count
      type(hipMemcpyAttributes) :: attrs(*)
      integer(c_size_t),target :: attrsIdxs
      integer(c_size_t) :: numAttrs
      integer(c_size_t),target :: failIdx
      type(c_ptr), value :: stream
      !
      hipMemcpyBatchAsync_rank_0 = hipMemcpyBatchAsync_(dsts,srcs,c_loc(sizes),count,attrs, &
        c_loc(attrsIdxs),numAttrs,c_loc(failIdx),stream)
    end function

    function hipMemcpyBatchAsync_rank_1(dsts,srcs,sizes,count,attrs,attrsIdxs,numAttrs,failIdx, &
        stream)
      implicit none
      integer(kind(hipSuccess)) :: hipMemcpyBatchAsync_rank_1
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t) :: count
      type(hipMemcpyAttributes) :: attrs(*)
      integer(c_size_t),target,dimension(:) :: attrsIdxs
      integer(c_size_t) :: numAttrs
      integer(c_size_t),target :: failIdx
      type(c_ptr), value :: stream
      !
      hipMemcpyBatchAsync_rank_1 = hipMemcpyBatchAsync_(dsts,srcs,c_loc(sizes),count,attrs, &
        c_loc(attrsIdxs),numAttrs,c_loc(failIdx),stream)
    end function

#endif
#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipExtMemcpyBatchAsync_assumed_rank(dsts,srcs,sizes,sizesDst,waits,signals,count, &
        attrs,attrsIdxs,numAttrs,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipExtMemcpyBatchAsync_assumed_rank
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      integer(c_size_t),target,dimension(..) :: sizes
      integer(c_size_t),target,dimension(..) :: sizesDst
      type(hipExtMemcpyWait),optional,target :: waits(*)
      type(hipExtMemcpySignal),optional,target :: signals(*)
      integer(c_size_t) :: count
      type(hipExtMemcpyAttributes) :: attrs(*)
      integer(c_size_t),target,dimension(..) :: attrsIdxs
      integer(c_size_t) :: numAttrs
      type(c_ptr), value :: stream
      type(c_ptr) :: waits__p
      type(c_ptr) :: signals__p
      !
      waits__p = c_null_ptr
      if (present(waits)) waits__p = c_loc(waits(1))
      signals__p = c_null_ptr
      if (present(signals)) signals__p = c_loc(signals(1))
      hipExtMemcpyBatchAsync_assumed_rank = hipExtMemcpyBatchAsync_(dsts,srcs,c_loc(sizes), &
        c_loc(sizesDst),waits__p,signals__p,count,attrs,c_loc(attrsIdxs),numAttrs,stream)
    end function

#else
    function hipExtMemcpyBatchAsync_rank_0(dsts,srcs,sizes,sizesDst,waits,signals,count,attrs, &
        attrsIdxs,numAttrs,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipExtMemcpyBatchAsync_rank_0
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      integer(c_size_t),target :: sizes
      integer(c_size_t),target :: sizesDst
      type(hipExtMemcpyWait),optional,target :: waits(*)
      type(hipExtMemcpySignal),optional,target :: signals(*)
      integer(c_size_t) :: count
      type(hipExtMemcpyAttributes) :: attrs(*)
      integer(c_size_t),target :: attrsIdxs
      integer(c_size_t) :: numAttrs
      type(c_ptr), value :: stream
      type(c_ptr) :: waits__p
      type(c_ptr) :: signals__p
      !
      waits__p = c_null_ptr
      if (present(waits)) waits__p = c_loc(waits(1))
      signals__p = c_null_ptr
      if (present(signals)) signals__p = c_loc(signals(1))
      hipExtMemcpyBatchAsync_rank_0 = hipExtMemcpyBatchAsync_(dsts,srcs,c_loc(sizes), &
        c_loc(sizesDst),waits__p,signals__p,count,attrs,c_loc(attrsIdxs),numAttrs,stream)
    end function

    function hipExtMemcpyBatchAsync_rank_1(dsts,srcs,sizes,sizesDst,waits,signals,count,attrs, &
        attrsIdxs,numAttrs,stream)
      implicit none
      integer(kind(hipSuccess)) :: hipExtMemcpyBatchAsync_rank_1
      type(c_ptr) :: dsts(*)
      type(c_ptr) :: srcs(*)
      integer(c_size_t),target,dimension(:) :: sizes
      integer(c_size_t),target,dimension(:) :: sizesDst
      type(hipExtMemcpyWait),optional,target :: waits(*)
      type(hipExtMemcpySignal),optional,target :: signals(*)
      integer(c_size_t) :: count
      type(hipExtMemcpyAttributes) :: attrs(*)
      integer(c_size_t),target,dimension(:) :: attrsIdxs
      integer(c_size_t) :: numAttrs
      type(c_ptr), value :: stream
      type(c_ptr) :: waits__p
      type(c_ptr) :: signals__p
      !
      waits__p = c_null_ptr
      if (present(waits)) waits__p = c_loc(waits(1))
      signals__p = c_null_ptr
      if (present(signals)) signals__p = c_loc(signals(1))
      hipExtMemcpyBatchAsync_rank_1 = hipExtMemcpyBatchAsync_(dsts,srcs,c_loc(sizes), &
        c_loc(sizesDst),waits__p,signals__p,count,attrs,c_loc(attrsIdxs),numAttrs,stream)
    end function

#endif
#endif
#ifdef USE_ASSUMED_RANK
    function hipLibraryLoadData_assumed_rank(library,code,jitOptions,jitOptionsValues, &
        numJitOptions,libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadData_assumed_rank
      type(c_ptr) :: library
      type(c_ptr), value :: code
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(..) :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      integer(kind(hipLibraryHostUniversalFunctionAndDataTable)),target,dimension(..) :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadData_assumed_rank = hipLibraryLoadData_(library,code,c_loc(jitOptions), &
        jitOptionsValues__p,numJitOptions,c_loc(libraryOptions),libraryOptionValues__p, &
        numLibraryOptions)
    end function

#else
    function hipLibraryLoadData_rank_0(library,code,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadData_rank_0
      type(c_ptr) :: library
      type(c_ptr), value :: code
      integer(kind(hipJitOptionMaxRegisters)),target :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      integer(kind(hipLibraryHostUniversalFunctionAndDataTable)),target :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadData_rank_0 = hipLibraryLoadData_(library,code,c_loc(jitOptions), &
        jitOptionsValues__p,numJitOptions,c_loc(libraryOptions),libraryOptionValues__p, &
        numLibraryOptions)
    end function

    function hipLibraryLoadData_rank_1(library,code,jitOptions,jitOptionsValues,numJitOptions, &
        libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadData_rank_1
      type(c_ptr) :: library
      type(c_ptr), value :: code
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(:) :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      integer(kind(hipLibraryHostUniversalFunctionAndDataTable)),target,dimension(:) :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadData_rank_1 = hipLibraryLoadData_(library,code,c_loc(jitOptions), &
        jitOptionsValues__p,numJitOptions,c_loc(libraryOptions),libraryOptionValues__p, &
        numLibraryOptions)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipLibraryLoadFromFile_assumed_rank(library,fileName,jitOptions,jitOptionsValues, &
        numJitOptions,libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadFromFile_assumed_rank
      type(c_ptr) :: library
      type(c_ptr), value :: fileName
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(..) :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      integer(kind(hipLibraryHostUniversalFunctionAndDataTable)),target,dimension(..) :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadFromFile_assumed_rank = hipLibraryLoadFromFile_(library,fileName, &
        c_loc(jitOptions),jitOptionsValues__p,numJitOptions,c_loc(libraryOptions), &
        libraryOptionValues__p,numLibraryOptions)
    end function

#else
    function hipLibraryLoadFromFile_rank_0(library,fileName,jitOptions,jitOptionsValues, &
        numJitOptions,libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadFromFile_rank_0
      type(c_ptr) :: library
      type(c_ptr), value :: fileName
      integer(kind(hipJitOptionMaxRegisters)),target :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      integer(kind(hipLibraryHostUniversalFunctionAndDataTable)),target :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadFromFile_rank_0 = hipLibraryLoadFromFile_(library,fileName,c_loc(jitOptions), &
        jitOptionsValues__p,numJitOptions,c_loc(libraryOptions),libraryOptionValues__p, &
        numLibraryOptions)
    end function

    function hipLibraryLoadFromFile_rank_1(library,fileName,jitOptions,jitOptionsValues, &
        numJitOptions,libraryOptions,libraryOptionValues,numLibraryOptions)
      implicit none
      integer(kind(hipSuccess)) :: hipLibraryLoadFromFile_rank_1
      type(c_ptr) :: library
      type(c_ptr), value :: fileName
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(:) :: jitOptions
      type(c_ptr),optional,target :: jitOptionsValues(*)
      integer(c_int) :: numJitOptions
      integer(kind(hipLibraryHostUniversalFunctionAndDataTable)),target,dimension(:) :: libraryOptions
      type(c_ptr),optional,target :: libraryOptionValues(*)
      integer(c_int) :: numLibraryOptions
      type(c_ptr) :: jitOptionsValues__p
      type(c_ptr) :: libraryOptionValues__p
      !
      jitOptionsValues__p = c_null_ptr
      if (present(jitOptionsValues)) jitOptionsValues__p = c_loc(jitOptionsValues(1))
      libraryOptionValues__p = c_null_ptr
      if (present(libraryOptionValues)) libraryOptionValues__p = c_loc(libraryOptionValues(1))
      hipLibraryLoadFromFile_rank_1 = hipLibraryLoadFromFile_(library,fileName,c_loc(jitOptions), &
        jitOptionsValues__p,numJitOptions,c_loc(libraryOptions),libraryOptionValues__p, &
        numLibraryOptions)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipModuleLoadDataEx_assumed_rank(myModule,image,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleLoadDataEx_assumed_rank
      type(c_ptr) :: myModule
      type(c_ptr), value :: image
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(..) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipModuleLoadDataEx_assumed_rank = hipModuleLoadDataEx_(myModule,image,numOptions, &
        c_loc(options),optionValues__p)
    end function

#else
    function hipModuleLoadDataEx_rank_0(myModule,image,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleLoadDataEx_rank_0
      type(c_ptr) :: myModule
      type(c_ptr), value :: image
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipModuleLoadDataEx_rank_0 = hipModuleLoadDataEx_(myModule,image,numOptions,c_loc(options), &
        optionValues__p)
    end function

    function hipModuleLoadDataEx_rank_1(myModule,image,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipModuleLoadDataEx_rank_1
      type(c_ptr) :: myModule
      type(c_ptr), value :: image
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(:) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipModuleLoadDataEx_rank_1 = hipModuleLoadDataEx_(myModule,image,numOptions,c_loc(options), &
        optionValues__p)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipLinkAddData_assumed_rank(state,myType,myData,mySize,name,numOptions,options, &
        optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddData_assumed_rank
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: myData
      integer(c_size_t) :: mySize
      type(c_ptr), value :: name
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(..) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddData_assumed_rank = hipLinkAddData_(state,myType,myData,mySize,name,numOptions, &
        c_loc(options),optionValues__p)
    end function

#else
    function hipLinkAddData_rank_0(state,myType,myData,mySize,name,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddData_rank_0
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: myData
      integer(c_size_t) :: mySize
      type(c_ptr), value :: name
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddData_rank_0 = hipLinkAddData_(state,myType,myData,mySize,name,numOptions, &
        c_loc(options),optionValues__p)
    end function

    function hipLinkAddData_rank_1(state,myType,myData,mySize,name,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddData_rank_1
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: myData
      integer(c_size_t) :: mySize
      type(c_ptr), value :: name
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(:) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddData_rank_1 = hipLinkAddData_(state,myType,myData,mySize,name,numOptions, &
        c_loc(options),optionValues__p)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipLinkAddFile_assumed_rank(state,myType,path,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddFile_assumed_rank
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: path
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(..) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddFile_assumed_rank = hipLinkAddFile_(state,myType,path,numOptions,c_loc(options), &
        optionValues__p)
    end function

#else
    function hipLinkAddFile_rank_0(state,myType,path,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddFile_rank_0
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: path
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddFile_rank_0 = hipLinkAddFile_(state,myType,path,numOptions,c_loc(options), &
        optionValues__p)
    end function

    function hipLinkAddFile_rank_1(state,myType,path,numOptions,options,optionValues)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkAddFile_rank_1
      type(c_ptr), value :: state
      integer(kind(hipJitInputCubin)) :: myType
      type(c_ptr), value :: path
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(:) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkAddFile_rank_1 = hipLinkAddFile_(state,myType,path,numOptions,c_loc(options), &
        optionValues__p)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipLinkCreate_assumed_rank(numOptions,options,optionValues,stateOut)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkCreate_assumed_rank
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(..) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: stateOut
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkCreate_assumed_rank = hipLinkCreate_(numOptions,c_loc(options),optionValues__p, &
        stateOut)
    end function

#else
    function hipLinkCreate_rank_0(numOptions,options,optionValues,stateOut)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkCreate_rank_0
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: stateOut
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkCreate_rank_0 = hipLinkCreate_(numOptions,c_loc(options),optionValues__p,stateOut)
    end function

    function hipLinkCreate_rank_1(numOptions,options,optionValues,stateOut)
      implicit none
      integer(kind(hipSuccess)) :: hipLinkCreate_rank_1
      integer(c_int) :: numOptions
      integer(kind(hipJitOptionMaxRegisters)),target,dimension(:) :: options
      type(c_ptr),optional,target :: optionValues(*)
      type(c_ptr) :: stateOut
      type(c_ptr) :: optionValues__p
      !
      optionValues__p = c_null_ptr
      if (present(optionValues)) optionValues__p = c_loc(optionValues(1))
      hipLinkCreate_rank_1 = hipLinkCreate_(numOptions,c_loc(options),optionValues__p,stateOut)
    end function

#endif
#ifdef USE_ASSUMED_RANK
    function hipTexRefGetBorderColor_assumed_rank(pBorderColor,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetBorderColor_assumed_rank
      real(c_float),target,dimension(..) :: pBorderColor
      type(textureReference) :: texRef
      !
      hipTexRefGetBorderColor_assumed_rank = hipTexRefGetBorderColor_(c_loc(pBorderColor),texRef)
    end function

#else
    function hipTexRefGetBorderColor_rank_0(pBorderColor,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetBorderColor_rank_0
      real(c_float),target :: pBorderColor
      type(textureReference) :: texRef
      !
      hipTexRefGetBorderColor_rank_0 = hipTexRefGetBorderColor_(c_loc(pBorderColor),texRef)
    end function

    function hipTexRefGetBorderColor_rank_1(pBorderColor,texRef)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefGetBorderColor_rank_1
      real(c_float),target,dimension(:) :: pBorderColor
      type(textureReference) :: texRef
      !
      hipTexRefGetBorderColor_rank_1 = hipTexRefGetBorderColor_(c_loc(pBorderColor),texRef)
    end function

#endif
#ifndef USE_CUDA_NAMES
#ifdef USE_ASSUMED_RANK
    function hipTexRefSetBorderColor_assumed_rank(texRef,pBorderColor)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefSetBorderColor_assumed_rank
      type(textureReference) :: texRef
      real(c_float),target,dimension(..) :: pBorderColor
      !
      hipTexRefSetBorderColor_assumed_rank = hipTexRefSetBorderColor_(texRef,c_loc(pBorderColor))
    end function

#else
    function hipTexRefSetBorderColor_rank_0(texRef,pBorderColor)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefSetBorderColor_rank_0
      type(textureReference) :: texRef
      real(c_float),target :: pBorderColor
      !
      hipTexRefSetBorderColor_rank_0 = hipTexRefSetBorderColor_(texRef,c_loc(pBorderColor))
    end function

    function hipTexRefSetBorderColor_rank_1(texRef,pBorderColor)
      implicit none
      integer(kind(hipSuccess)) :: hipTexRefSetBorderColor_rank_1
      type(textureReference) :: texRef
      real(c_float),target,dimension(:) :: pBorderColor
      !
      hipTexRefSetBorderColor_rank_1 = hipTexRefSetBorderColor_(texRef,c_loc(pBorderColor))
    end function

#endif
#endif
#ifdef USE_ASSUMED_RANK
    function hipGetDriverEntryPoint_spt_assumed_rank(symbol,funcPtr,flags,status)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDriverEntryPoint_spt_assumed_rank
      type(c_ptr), value :: symbol
      type(c_ptr) :: funcPtr
      integer(c_int64_t) :: flags
      integer(kind(hipDriverEntryPointSuccess)),target,dimension(..) :: status
      !
      hipGetDriverEntryPoint_spt_assumed_rank = hipGetDriverEntryPoint_spt_(symbol,funcPtr,flags, &
        c_loc(status))
    end function

#else
    function hipGetDriverEntryPoint_spt_rank_0(symbol,funcPtr,flags,status)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDriverEntryPoint_spt_rank_0
      type(c_ptr), value :: symbol
      type(c_ptr) :: funcPtr
      integer(c_int64_t) :: flags
      integer(kind(hipDriverEntryPointSuccess)),target :: status
      !
      hipGetDriverEntryPoint_spt_rank_0 = hipGetDriverEntryPoint_spt_(symbol,funcPtr,flags, &
        c_loc(status))
    end function

    function hipGetDriverEntryPoint_spt_rank_1(symbol,funcPtr,flags,status)
      implicit none
      integer(kind(hipSuccess)) :: hipGetDriverEntryPoint_spt_rank_1
      type(c_ptr), value :: symbol
      type(c_ptr) :: funcPtr
      integer(c_int64_t) :: flags
      integer(kind(hipDriverEntryPointSuccess)),target,dimension(:) :: status
      !
      hipGetDriverEntryPoint_spt_rank_1 = hipGetDriverEntryPoint_spt_(symbol,funcPtr,flags, &
        c_loc(status))
    end function

#endif
#endif

  !>   @defgroup API HIP API
  !>
  !>   Defines the HIP API. See the individual sections for more information.
  !>

  !>   @defgroup Driver Initialization and Version
  !>
  !>   This section describes the initialization and version functions of HIP runtime API.
  !>

  !>   @defgroup Device Device Management
  !>
  !>   This section describes the device management functions of HIP runtime API.
  !>

  !>   @defgroup Execution Execution Control
  !>
  !>   This section describes the execution control functions of HIP runtime API.
  !>

  !>   @defgroup Error Error Handling
  !>
  !>   This section describes the error handling functions of HIP runtime API.
  !>

  !>   @defgroup Event Event Management
  !>
  !>   This section describes the event management functions of HIP runtime API.
  !>

  !>   @defgroup External External Resource Interoperability
  !>
  !>   @ingroup API
  !>
  !>   This section describes the external resource interoperability functions of HIP runtime API.
  !>

  !>   @defgroup PeerToPeer PeerToPeer Device Memory Access
  !>
  !>   @ingroup API
  !>
  !>   This section describes the PeerToPeer device memory access functions of HIP runtime API.
  !>

  !>   @defgroup ExecutionContext Execution Context Management
  !>
  !>   This section describes execution context management functions of HIP runtime API.
  !>

  !>   @defgroup Module Module Management
  !>
  !>   @ingroup API
  !>
  !>   This section describes the module management functions of HIP runtime API.
  !>

  !>   @defgroup Occupancy Occupancy
  !>
  !>   This section describes the occupancy functions of HIP runtime API.
  !>

  !>   @defgroup Clang Launch API to support the triple-chevron syntax
  !>
  !>   This section describes the API to support the triple-chevron syntax.
  !>

  !>   @defgroup Callback Callback Activity APIs
  !>
  !>   This section describes the callback/Activity of HIP runtime API.
  !>

  !>   @defgroup Memory Memory Management
  !>
  !>   @ingroup API
  !>
  !>   Memory management functions of the HIP runtime API.
  !>

  !>   @defgroup MemoryD Memory Management [Deprecated]
  !>
  !>   @ingroup Memory
  !>
  !>   Deprecated memory management functions of the HIP runtime API.
  !>

  !>   @defgroup MemoryM Managed Memory
  !>
  !>   @ingroup Memory
  !>
  !>   This section describes the managed memory management functions of HIP runtime API.
  !>
  !>   @note The managed memory management APIs are implemented on Linux, under development on
  !>   Windows.
  !>
end module hipfort
