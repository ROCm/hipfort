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

module hipfort_rccl_types
  use, intrinsic :: iso_c_binding
  implicit none

  type, bind(c) :: ncclUniqueId
    character(c_char) :: internal(128) = c_null_char !< Opaque array>
  end type ncclUniqueId

  type, bind(c) :: ncclConfig_t
    integer(c_size_t) :: size = 120_c_size_t !< Should not be touched
    integer(c_int) :: magic = -889274641 !< Should not be touched
    integer(c_int) :: version = 23207 !< Should not be touched
    integer(c_int) :: blocking = -2147483647 - 1 !< Whether or not calls should block or not
    integer(c_int) :: cgaClusterSize = -2147483647 - 1 !< Cooperative group array cluster size
    integer(c_int) :: minCTAs = -2147483647 - 1 !< Minimum number of cooperative thread arrays (blocks)
    integer(c_int) :: maxCTAs = -2147483647 - 1 !< Maximum number of cooperative thread arrays (blocks)
    type(c_ptr) :: netName = c_null_ptr !< Force NCCL to use a specfic network
    integer(c_int) :: splitShare = -2147483647 - 1 !< Allow communicators to share resources
    integer(c_int) :: trafficClass = -2147483647 - 1 !< Traffic class
    type(c_ptr) :: commName = c_null_ptr !< Name of the communicator
    integer(c_int) :: collnetEnable = -2147483647 - 1 !< Check for collnet enablement
    integer(c_int) :: CTAPolicy = -2147483647 - 1 !< CTA Policy
    integer(c_int) :: shrinkShare = -2147483647 - 1 !< Shrink size
    integer(c_int) :: nvlsCTAs = -2147483647 - 1 !< Number of NVLS cooperative thread arrays (blocks)
    integer(c_int) :: nChannelsPerNetPeer = -2147483647 - 1 !< Number of channels per NET peer
    integer(c_int) :: nvlinkCentricSched = -2147483647 - 1 !< nvlinkCentricSched
    !> Graph usage mode: 0 no graphs (default), 1 one graph at a time, 2 graph mixing; see NCCL_GRAPH_MIXING_SUPPORT
    integer(c_int) :: graphUsageMode = -2147483647 - 1
    integer(c_int) :: numRmaCtx = -2147483647 - 1 !< Number of RMA contexts
    integer(c_int) :: maxP2pPeers = -2147483647 - 1 !< Maximum number of P2P peers
    integer(c_int) :: graphStreamOrdering = -2147483647 - 1 !< CUDA Graph stream ordering mode
    integer(c_int) :: launchOrderImplicit = -2147483647 - 1 !< Implicit launch order between communicators
    integer(c_int) :: numRmaSig = -2147483647 - 1 !< Number of RMA signals
    integer(c_int) :: rmaEagerInit = -2147483647 - 1 !< Eagerly initialize RMA resources
    integer(c_int) :: hostCftMode = -2147483647 - 1 !< Host collective fault tolerance mode, see ncclHostCftMode_t
    integer(c_int) :: nvlsHostMode = -2147483647 - 1
  end type ncclConfig_t

  type, bind(c) :: ncclConfigExt_t
    type(c_ptr) :: next = c_null_ptr
    integer(c_int32_t) :: key(2) = 0 !< 8-byte unnamed C struct: keeps the layout exact, fields not individually accessible
    integer(c_int64_t) :: val(1) = 0 !< 8-byte C union: keeps the layout exact, members not individually accessible
  end type ncclConfigExt_t

  type, bind(c) :: ncclCollConfig_t
    integer(c_size_t) :: size = 72_c_size_t
    integer(c_int) :: magic = -889274641
    integer(c_int) :: version = 23207
    type(c_ptr) :: ext = c_null_ptr
    integer(c_int) :: minCTAs = -2147483647 - 1
    integer(c_int) :: maxCTAs = -2147483647 - 1
    integer(c_int) :: nvlsCTAs = -2147483647 - 1
    integer(c_int) :: cgaClusterSize = -2147483647 - 1
    type(c_ptr) :: algSelection = c_null_ptr
    integer(c_int) :: forceAlgSelection = 1
    integer(c_int) :: CTAPolicy = -2147483647 - 1
    integer(c_int64_t) :: userProfilerTag = 0_c_int64_t
    type(c_ptr) :: launchCompletionEvent = c_null_ptr
  end type ncclCollConfig_t

  type, bind(c) :: ncclSimInfo_t
    integer(c_size_t) :: size = 24_c_size_t
    integer(c_int) :: magic = 1952993923
    integer(c_int) :: version = 23207
    real(c_float) :: estimatedTime = -1.0_c_float
  end type ncclSimInfo_t

  type, bind(c) :: ncclWaitSignalDesc_t
    integer(c_int) :: opCnt = 0
    integer(c_int) :: peer = 0
    integer(c_int) :: sigIdx = 0
    integer(c_int) :: ctx = 0
  end type ncclWaitSignalDesc_t

  type, bind(c) :: ncclEncryptionConfig_t
    integer(c_size_t) :: size = 32_c_size_t
    integer(c_int) :: magic = -889274641
    integer(c_int) :: version = 23207
    integer(c_int) :: mode = 0
    type(c_ptr) :: psk = c_null_ptr
  end type ncclEncryptionConfig_t

end module hipfort_rccl_types
