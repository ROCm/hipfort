# HIP API Support

\# | API Name | Variants
----|---------------|---------
1 | [hipMalloc](interfacehipfort__hipmalloc_1_1hipmalloc.html "Interface documentation") | C binding
2 | [hipMallocManaged](interfacehipfort__hipmalloc_1_1hipmallocmanaged.html "Interface documentation") | C binding
3 | [hipHostMalloc](interfacehipfort__hipmalloc_1_1hiphostmalloc.html "Interface documentation") | C binding
4 | [hipFree](interfacehipfort__hipmalloc_1_1hipfree.html "Interface documentation") | C binding
5 | [hipHostFree](interfacehipfort__hipmalloc_1_1hiphostfree.html "Interface documentation") | C binding
6 | [hipMemcpy](interfacehipfort__hipmemcpy_1_1hipmemcpy.html "Interface documentation") | C binding, assumed_rank
7 | [hipMemcpyAsync](interfacehipfort__hipmemcpy_1_1hipmemcpyasync.html "Interface documentation") | C binding, assumed_rank
8 | [hipMemcpy2D](interfacehipfort__hipmemcpy_1_1hipmemcpy2d.html "Interface documentation") | C binding
9 | [hipMemcpy2DAsync](interfacehipfort__hipmemcpy_1_1hipmemcpy2dasync.html "Interface documentation") | C binding
10 | [hipHostRegister](interfacehipfort__hiphostregister_1_1hiphostregister.html "Interface documentation") | C binding
11 | [hipHostUnregister](interfacehipfort__hiphostregister_1_1hiphostunregister.html "Interface documentation") | C binding
12 | [hipHostGetDevicePointer](interfacehipfort__hiphostregister_1_1hiphostgetdevicepointer.html "Interface documentation") | C binding
13 | [hipHostGetFlags](interfacehipfort__hiphostregister_1_1hiphostgetflags.html "Interface documentation") | C binding
14 | [hipGetDeviceProperties](interfacehipfort__auxiliary_1_1hipgetdeviceproperties.html "Interface documentation") | C binding
15 | [hipCreateChannelDesc](interfacehipfort_1_1hipcreatechanneldesc.html "Interface documentation") | C binding
16 | [hipInit](interfacehipfort_1_1hipinit.html "Interface documentation") | C binding
17 | [hipDriverGetVersion](interfacehipfort_1_1hipdrivergetversion.html "Interface documentation") | C binding, typed
18 | [hipRuntimeGetVersion](interfacehipfort_1_1hipruntimegetversion.html "Interface documentation") | C binding, typed
19 | [hipDeviceGet](interfacehipfort_1_1hipdeviceget.html "Interface documentation") | C binding, typed
20 | [hipDeviceComputeCapability](interfacehipfort_1_1hipdevicecomputecapability.html "Interface documentation") | C binding, typed
21 | [hipDeviceGetName](interfacehipfort_1_1hipdevicegetname.html "Interface documentation") | C binding
22 | [hipDeviceGetUuid](interfacehipfort_1_1hipdevicegetuuid.html "Interface documentation") | C binding
23 | [hipDeviceGetLuid](interfacehipfort_1_1hipdevicegetluid.html "Interface documentation") | C binding, typed
24 | [hipDeviceGetP2PAttribute](interfacehipfort_1_1hipdevicegetp2pattribute.html "Interface documentation") | C binding, typed
25 | [hipDeviceGetPCIBusId](interfacehipfort_1_1hipdevicegetpcibusid.html "Interface documentation") | C binding
26 | [hipDeviceGetByPCIBusId](interfacehipfort_1_1hipdevicegetbypcibusid.html "Interface documentation") | C binding, typed
27 | [hipDeviceTotalMem](interfacehipfort_1_1hipdevicetotalmem.html "Interface documentation") | C binding, typed
28 | [hipDeviceSynchronize](interfacehipfort_1_1hipdevicesynchronize.html "Interface documentation") | C binding
29 | [hipDeviceReset](interfacehipfort_1_1hipdevicereset.html "Interface documentation") | C binding
30 | [hipSetDevice](interfacehipfort_1_1hipsetdevice.html "Interface documentation") | C binding
31 | [hipSetValidDevices](interfacehipfort_1_1hipsetvaliddevices.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
32 | [hipGetDevice](interfacehipfort_1_1hipgetdevice.html "Interface documentation") | C binding, typed
33 | [hipGetDeviceCount](interfacehipfort_1_1hipgetdevicecount.html "Interface documentation") | C binding, typed
34 | [hipDeviceGetAttribute](interfacehipfort_1_1hipdevicegetattribute.html "Interface documentation") | C binding, typed
35 | [hipDeviceFlushGPUDirectRDMAWrites](interfacehipfort_1_1hipdeviceflushgpudirectrdmawrites.html "Interface documentation") | C binding
36 | [hipDeviceGetExecAffinitySupport](interfacehipfort_1_1hipdevicegetexecaffinitysupport.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
37 | [hipDeviceGetDefaultMemPool](interfacehipfort_1_1hipdevicegetdefaultmempool.html "Interface documentation") | C binding
38 | [hipDeviceSetMemPool](interfacehipfort_1_1hipdevicesetmempool.html "Interface documentation") | C binding
39 | [hipDeviceGetMemPool](interfacehipfort_1_1hipdevicegetmempool.html "Interface documentation") | C binding
40 | [hipDeviceGetTexture1DLinearMaxWidth](interfacehipfort_1_1hipdevicegettexture1dlinearmaxwidth.html "Interface documentation") | C binding, typed
41 | [hipDeviceSetCacheConfig](interfacehipfort_1_1hipdevicesetcacheconfig.html "Interface documentation") | C binding
42 | [hipDeviceGetCacheConfig](interfacehipfort_1_1hipdevicegetcacheconfig.html "Interface documentation") | C binding, typed
43 | [hipDeviceGetLimit](interfacehipfort_1_1hipdevicegetlimit.html "Interface documentation") | C binding, typed
44 | [hipDeviceSetLimit](interfacehipfort_1_1hipdevicesetlimit.html "Interface documentation") | C binding
45 | [hipDeviceGetSharedMemConfig](interfacehipfort_1_1hipdevicegetsharedmemconfig.html "Interface documentation") | C binding, typed
46 | [hipGetDeviceFlags](interfacehipfort_1_1hipgetdeviceflags.html "Interface documentation") | C binding, typed
47 | [hipDeviceSetSharedMemConfig](interfacehipfort_1_1hipdevicesetsharedmemconfig.html "Interface documentation") | C binding
48 | [hipSetDeviceFlags](interfacehipfort_1_1hipsetdeviceflags.html "Interface documentation") | C binding
49 | [hipChooseDeviceR0600](interfacehipfort_1_1hipchoosedevicer0600.html "Interface documentation") | C binding, typed
50 | [hipInitDevice](interfacehipfort_1_1hipinitdevice.html "Interface documentation") | C binding
51 | [hipExtGetLinkTypeAndHopCount](interfacehipfort_1_1hipextgetlinktypeandhopcount.html "Interface documentation") | C binding, typed
52 | [hipIpcGetMemHandle](interfacehipfort_1_1hipipcgetmemhandle.html "Interface documentation") | C binding
53 | [hipIpcOpenMemHandle](interfacehipfort_1_1hipipcopenmemhandle.html "Interface documentation") | C binding
54 | [hipIpcCloseMemHandle](interfacehipfort_1_1hipipcclosememhandle.html "Interface documentation") | C binding
55 | [hipIpcGetEventHandle](interfacehipfort_1_1hipipcgeteventhandle.html "Interface documentation") | C binding
56 | [hipIpcOpenEventHandle](interfacehipfort_1_1hipipcopeneventhandle.html "Interface documentation") | C binding
57 | [hipFuncSetAttribute](interfacehipfort_1_1hipfuncsetattribute.html "Interface documentation") | C binding
58 | [hipKernelSetAttribute](interfacehipfort_1_1hipkernelsetattribute.html "Interface documentation") | C binding
59 | [hipKernelSetAttributeForDevice](interfacehipfort_1_1hipkernelsetattributefordevice.html "Interface documentation") | C binding
60 | [hipKernelGetFunction](interfacehipfort_1_1hipkernelgetfunction.html "Interface documentation") | C binding
61 | [hipKernelSetCacheConfig](interfacehipfort_1_1hipkernelsetcacheconfig.html "Interface documentation") | C binding
62 | [hipFuncSetCacheConfig](interfacehipfort_1_1hipfuncsetcacheconfig.html "Interface documentation") | C binding
63 | [hipFuncSetSharedMemConfig](interfacehipfort_1_1hipfuncsetsharedmemconfig.html "Interface documentation") | C binding
64 | [hipGetLastError](interfacehipfort_1_1hipgetlasterror.html "Interface documentation") | C binding
65 | [hipExtGetLastError](interfacehipfort_1_1hipextgetlasterror.html "Interface documentation") | C binding
66 | [hipPeekAtLastError](interfacehipfort_1_1hippeekatlasterror.html "Interface documentation") | C binding
67 | [hipGetErrorName](interfacehipfort_1_1hipgeterrorname.html "Interface documentation") | C binding
68 | [hipGetErrorString](interfacehipfort_1_1hipgeterrorstring.html "Interface documentation") | C binding
69 | [hipDrvGetErrorName](interfacehipfort_1_1hipdrvgeterrorname.html "Interface documentation") | C binding
70 | [hipDrvGetErrorString](interfacehipfort_1_1hipdrvgeterrorstring.html "Interface documentation") | C binding
71 | [hipStreamCreate](interfacehipfort_1_1hipstreamcreate.html "Interface documentation") | C binding
72 | [hipStreamCreateWithFlags](interfacehipfort_1_1hipstreamcreatewithflags.html "Interface documentation") | C binding
73 | [hipStreamCreateWithPriority](interfacehipfort_1_1hipstreamcreatewithpriority.html "Interface documentation") | C binding
74 | [hipDeviceGetStreamPriorityRange](interfacehipfort_1_1hipdevicegetstreampriorityrange.html "Interface documentation") | C binding, typed
75 | [hipStreamDestroy](interfacehipfort_1_1hipstreamdestroy.html "Interface documentation") | C binding
76 | [hipStreamQuery](interfacehipfort_1_1hipstreamquery.html "Interface documentation") | C binding
77 | [hipStreamSynchronize](interfacehipfort_1_1hipstreamsynchronize.html "Interface documentation") | C binding
78 | [hipStreamWaitEvent](interfacehipfort_1_1hipstreamwaitevent.html "Interface documentation") | C binding
79 | [hipStreamGetFlags](interfacehipfort_1_1hipstreamgetflags.html "Interface documentation") | C binding, typed
80 | [hipStreamGetId](interfacehipfort_1_1hipstreamgetid.html "Interface documentation") | C binding, typed
81 | [hipStreamGetPriority](interfacehipfort_1_1hipstreamgetpriority.html "Interface documentation") | C binding, typed
82 | [hipStreamGetDevice](interfacehipfort_1_1hipstreamgetdevice.html "Interface documentation") | C binding, typed
83 | [hipExtStreamCreateWithCUMask](interfacehipfort_1_1hipextstreamcreatewithcumask.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
84 | [hipExtStreamGetCUMask](interfacehipfort_1_1hipextstreamgetcumask.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
85 | [hipStreamAddCallback](interfacehipfort_1_1hipstreamaddcallback.html "Interface documentation") | C binding
86 | [hipStreamSetAttribute](interfacehipfort_1_1hipstreamsetattribute.html "Interface documentation") | C binding
87 | [hipStreamGetAttribute](interfacehipfort_1_1hipstreamgetattribute.html "Interface documentation") | C binding
88 | [hipStreamCopyAttributes](interfacehipfort_1_1hipstreamcopyattributes.html "Interface documentation") | C binding
89 | [hipStreamWaitValue32](interfacehipfort_1_1hipstreamwaitvalue32.html "Interface documentation") | C binding
90 | [hipStreamWaitValue64](interfacehipfort_1_1hipstreamwaitvalue64.html "Interface documentation") | C binding
91 | [hipStreamWriteValue32](interfacehipfort_1_1hipstreamwritevalue32.html "Interface documentation") | C binding
92 | [hipStreamWriteValue64](interfacehipfort_1_1hipstreamwritevalue64.html "Interface documentation") | C binding
93 | [hipStreamBatchMemOp](interfacehipfort_1_1hipstreambatchmemop.html "Interface documentation") | C binding
94 | [hipGraphAddBatchMemOpNode](interfacehipfort_1_1hipgraphaddbatchmemopnode.html "Interface documentation") | C binding
95 | [hipGraphBatchMemOpNodeGetParams](interfacehipfort_1_1hipgraphbatchmemopnodegetparams.html "Interface documentation") | C binding
96 | [hipGraphBatchMemOpNodeSetParams](interfacehipfort_1_1hipgraphbatchmemopnodesetparams.html "Interface documentation") | C binding
97 | [hipGraphExecBatchMemOpNodeSetParams](interfacehipfort_1_1hipgraphexecbatchmemopnodesetparams.html "Interface documentation") | C binding
98 | [hipEventCreateWithFlags](interfacehipfort_1_1hipeventcreatewithflags.html "Interface documentation") | C binding
99 | [hipEventCreate](interfacehipfort_1_1hipeventcreate.html "Interface documentation") | C binding
100 | [hipEventRecordWithFlags](interfacehipfort_1_1hipeventrecordwithflags.html "Interface documentation") | C binding
101 | [hipEventRecord](interfacehipfort_1_1hipeventrecord.html "Interface documentation") | C binding
102 | [hipEventDestroy](interfacehipfort_1_1hipeventdestroy.html "Interface documentation") | C binding
103 | [hipEventSynchronize](interfacehipfort_1_1hipeventsynchronize.html "Interface documentation") | C binding
104 | [hipEventElapsedTime](interfacehipfort_1_1hipeventelapsedtime.html "Interface documentation") | C binding, typed
105 | [hipEventQuery](interfacehipfort_1_1hipeventquery.html "Interface documentation") | C binding
106 | [hipPointerSetAttribute](interfacehipfort_1_1hippointersetattribute.html "Interface documentation") | C binding
107 | [hipPointerGetAttributes](interfacehipfort_1_1hippointergetattributes.html "Interface documentation") | C binding
108 | [hipPointerGetAttribute](interfacehipfort_1_1hippointergetattribute.html "Interface documentation") | C binding
109 | [hipDrvPointerGetAttributes](interfacehipfort_1_1hipdrvpointergetattributes.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
110 | [hipImportExternalSemaphore](interfacehipfort_1_1hipimportexternalsemaphore.html "Interface documentation") | C binding
111 | [hipSignalExternalSemaphoresAsync](interfacehipfort_1_1hipsignalexternalsemaphoresasync.html "Interface documentation") | C binding
112 | [hipWaitExternalSemaphoresAsync](interfacehipfort_1_1hipwaitexternalsemaphoresasync.html "Interface documentation") | C binding
113 | [hipDestroyExternalSemaphore](interfacehipfort_1_1hipdestroyexternalsemaphore.html "Interface documentation") | C binding
114 | [hipImportExternalMemory](interfacehipfort_1_1hipimportexternalmemory.html "Interface documentation") | C binding
115 | [hipExternalMemoryGetMappedBuffer](interfacehipfort_1_1hipexternalmemorygetmappedbuffer.html "Interface documentation") | C binding
116 | [hipDestroyExternalMemory](interfacehipfort_1_1hipdestroyexternalmemory.html "Interface documentation") | C binding
117 | [hipExternalMemoryGetMappedMipmappedArray](interfacehipfort_1_1hipexternalmemorygetmappedmipmappedarray.html "Interface documentation") | C binding
118 | [hipExtMallocWithFlags](interfacehipfort_1_1hipextmallocwithflags.html "Interface documentation") | C binding
119 | [hipMallocHost](interfacehipfort_1_1hipmallochost.html "Interface documentation") | C binding
120 | [hipMemAllocHost](interfacehipfort_1_1hipmemallochost.html "Interface documentation") | C binding
121 | [hipMemPrefetchAsync](interfacehipfort_1_1hipmemprefetchasync.html "Interface documentation") | C binding
122 | [hipMemPrefetchAsync_v2](interfacehipfort_1_1hipmemprefetchasync__v2.html "Interface documentation") | C binding
123 | [hipMemPrefetchBatchAsync](interfacehipfort_1_1hipmemprefetchbatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
124 | [hipMemDiscardBatchAsync](interfacehipfort_1_1hipmemdiscardbatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
125 | [hipDrvMemDiscardBatchAsync](interfacehipfort_1_1hipdrvmemdiscardbatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
126 | [hipMemDiscardAndPrefetchBatchAsync](interfacehipfort_1_1hipmemdiscardandprefetchbatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
127 | [hipDrvMemDiscardAndPrefetchBatchAsync](interfacehipfort_1_1hipdrvmemdiscardandprefetchbatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
128 | [hipMemAdvise_v2](interfacehipfort_1_1hipmemadvise__v2.html "Interface documentation") | C binding
129 | [hipMemAdvise](interfacehipfort_1_1hipmemadvise.html "Interface documentation") | C binding
130 | [hipMemRangeGetAttribute](interfacehipfort_1_1hipmemrangegetattribute.html "Interface documentation") | C binding
131 | [hipMemRangeGetAttributes](interfacehipfort_1_1hipmemrangegetattributes.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
132 | [hipStreamAttachMemAsync](interfacehipfort_1_1hipstreamattachmemasync.html "Interface documentation") | C binding
133 | [hipMallocAsync](interfacehipfort_1_1hipmallocasync.html "Interface documentation") | C binding
134 | [hipFreeAsync](interfacehipfort_1_1hipfreeasync.html "Interface documentation") | C binding
135 | [hipMemPoolTrimTo](interfacehipfort_1_1hipmempooltrimto.html "Interface documentation") | C binding
136 | [hipMemPoolSetAttribute](interfacehipfort_1_1hipmempoolsetattribute.html "Interface documentation") | C binding
137 | [hipMemPoolGetAttribute](interfacehipfort_1_1hipmempoolgetattribute.html "Interface documentation") | C binding
138 | [hipMemPoolSetAccess](interfacehipfort_1_1hipmempoolsetaccess.html "Interface documentation") | C binding
139 | [hipMemPoolGetAccess](interfacehipfort_1_1hipmempoolgetaccess.html "Interface documentation") | C binding, typed
140 | [hipMemPoolCreate](interfacehipfort_1_1hipmempoolcreate.html "Interface documentation") | C binding
141 | [hipMemPoolDestroy](interfacehipfort_1_1hipmempooldestroy.html "Interface documentation") | C binding
142 | [hipMallocFromPoolAsync](interfacehipfort_1_1hipmallocfrompoolasync.html "Interface documentation") | C binding
143 | [hipMemPoolExportToShareableHandle](interfacehipfort_1_1hipmempoolexporttoshareablehandle.html "Interface documentation") | C binding
144 | [hipMemPoolImportFromShareableHandle](interfacehipfort_1_1hipmempoolimportfromshareablehandle.html "Interface documentation") | C binding
145 | [hipMemPoolExportPointer](interfacehipfort_1_1hipmempoolexportpointer.html "Interface documentation") | C binding
146 | [hipMemPoolImportPointer](interfacehipfort_1_1hipmempoolimportpointer.html "Interface documentation") | C binding
147 | [hipMemSetMemPool](interfacehipfort_1_1hipmemsetmempool.html "Interface documentation") | C binding
148 | [hipMemGetMemPool](interfacehipfort_1_1hipmemgetmempool.html "Interface documentation") | C binding
149 | [hipMemGetDefaultMemPool](interfacehipfort_1_1hipmemgetdefaultmempool.html "Interface documentation") | C binding
150 | [hipHostAlloc](interfacehipfort_1_1hiphostalloc.html "Interface documentation") | C binding
151 | [hipMallocPitch](interfacehipfort_1_1hipmallocpitch.html "Interface documentation") | C binding, typed
152 | [hipMemAllocPitch](interfacehipfort_1_1hipmemallocpitch.html "Interface documentation") | C binding, typed
153 | [hipFreeHost](interfacehipfort_1_1hipfreehost.html "Interface documentation") | C binding
154 | [hipMemcpyWithStream](interfacehipfort_1_1hipmemcpywithstream.html "Interface documentation") | C binding
155 | [hipMemcpyHtoD](interfacehipfort_1_1hipmemcpyhtod.html "Interface documentation") | C binding
156 | [hipMemcpyDtoH](interfacehipfort_1_1hipmemcpydtoh.html "Interface documentation") | C binding
157 | [hipMemcpyDtoD](interfacehipfort_1_1hipmemcpydtod.html "Interface documentation") | C binding
158 | [hipMemcpyAtoD](interfacehipfort_1_1hipmemcpyatod.html "Interface documentation") | C binding
159 | [hipMemcpyDtoA](interfacehipfort_1_1hipmemcpydtoa.html "Interface documentation") | C binding
160 | [hipMemcpyAtoA](interfacehipfort_1_1hipmemcpyatoa.html "Interface documentation") | C binding
161 | [hipMemcpyHtoDAsync](interfacehipfort_1_1hipmemcpyhtodasync.html "Interface documentation") | C binding
162 | [hipMemcpyDtoHAsync](interfacehipfort_1_1hipmemcpydtohasync.html "Interface documentation") | C binding
163 | [hipMemcpyDtoDAsync](interfacehipfort_1_1hipmemcpydtodasync.html "Interface documentation") | C binding
164 | [hipMemcpyAtoHAsync](interfacehipfort_1_1hipmemcpyatohasync.html "Interface documentation") | C binding
165 | [hipMemcpyHtoAAsync](interfacehipfort_1_1hipmemcpyhtoaasync.html "Interface documentation") | C binding
166 | [hipModuleGetGlobal](interfacehipfort_1_1hipmodulegetglobal.html "Interface documentation") | C binding, typed
167 | [hipGetSymbolAddress](interfacehipfort_1_1hipgetsymboladdress.html "Interface documentation") | C binding
168 | [hipGetSymbolSize](interfacehipfort_1_1hipgetsymbolsize.html "Interface documentation") | C binding, typed
169 | [hipGetProcAddress](interfacehipfort_1_1hipgetprocaddress.html "Interface documentation") | C binding, typed
170 | [hipMemcpyToSymbol](interfacehipfort_1_1hipmemcpytosymbol.html "Interface documentation") | C binding
171 | [hipMemcpyToSymbolAsync](interfacehipfort_1_1hipmemcpytosymbolasync.html "Interface documentation") | C binding
172 | [hipMemcpyFromSymbol](interfacehipfort_1_1hipmemcpyfromsymbol.html "Interface documentation") | C binding
173 | [hipMemcpyFromSymbolAsync](interfacehipfort_1_1hipmemcpyfromsymbolasync.html "Interface documentation") | C binding
174 | [hipMemset](interfacehipfort_1_1hipmemset.html "Interface documentation") | C binding
175 | [hipMemsetD8](interfacehipfort_1_1hipmemsetd8.html "Interface documentation") | C binding
176 | [hipMemsetD8Async](interfacehipfort_1_1hipmemsetd8async.html "Interface documentation") | C binding
177 | [hipMemsetD16](interfacehipfort_1_1hipmemsetd16.html "Interface documentation") | C binding
178 | [hipMemsetD16Async](interfacehipfort_1_1hipmemsetd16async.html "Interface documentation") | C binding
179 | [hipMemsetD32](interfacehipfort_1_1hipmemsetd32.html "Interface documentation") | C binding
180 | [hipMemsetAsync](interfacehipfort_1_1hipmemsetasync.html "Interface documentation") | C binding
181 | [hipMemsetD32Async](interfacehipfort_1_1hipmemsetd32async.html "Interface documentation") | C binding
182 | [hipMemset2D](interfacehipfort_1_1hipmemset2d.html "Interface documentation") | C binding
183 | [hipMemset2DAsync](interfacehipfort_1_1hipmemset2dasync.html "Interface documentation") | C binding
184 | [hipMemset3D](interfacehipfort_1_1hipmemset3d.html "Interface documentation") | C binding
185 | [hipMemset3DAsync](interfacehipfort_1_1hipmemset3dasync.html "Interface documentation") | C binding
186 | [hipMemsetD2D8](interfacehipfort_1_1hipmemsetd2d8.html "Interface documentation") | C binding
187 | [hipMemsetD2D8Async](interfacehipfort_1_1hipmemsetd2d8async.html "Interface documentation") | C binding
188 | [hipMemsetD2D16](interfacehipfort_1_1hipmemsetd2d16.html "Interface documentation") | C binding
189 | [hipMemsetD2D16Async](interfacehipfort_1_1hipmemsetd2d16async.html "Interface documentation") | C binding
190 | [hipMemsetD2D32](interfacehipfort_1_1hipmemsetd2d32.html "Interface documentation") | C binding
191 | [hipMemsetD2D32Async](interfacehipfort_1_1hipmemsetd2d32async.html "Interface documentation") | C binding
192 | [hipMemGetInfo](interfacehipfort_1_1hipmemgetinfo.html "Interface documentation") | C binding, typed
193 | [hipMemPtrGetInfo](interfacehipfort_1_1hipmemptrgetinfo.html "Interface documentation") | C binding, typed
194 | [hipMallocArray](interfacehipfort_1_1hipmallocarray.html "Interface documentation") | C binding
195 | [hipArrayCreate](interfacehipfort_1_1hiparraycreate.html "Interface documentation") | C binding
196 | [hipArrayDestroy](interfacehipfort_1_1hiparraydestroy.html "Interface documentation") | C binding
197 | [hipArray3DCreate](interfacehipfort_1_1hiparray3dcreate.html "Interface documentation") | C binding
198 | [hipMalloc3D](interfacehipfort_1_1hipmalloc3d.html "Interface documentation") | C binding
199 | [hipFreeArray](interfacehipfort_1_1hipfreearray.html "Interface documentation") | C binding
200 | [hipMalloc3DArray](interfacehipfort_1_1hipmalloc3darray.html "Interface documentation") | C binding
201 | [hipArrayGetInfo](interfacehipfort_1_1hiparraygetinfo.html "Interface documentation") | C binding, typed
202 | [hipArrayGetDescriptor](interfacehipfort_1_1hiparraygetdescriptor.html "Interface documentation") | C binding
203 | [hipArray3DGetDescriptor](interfacehipfort_1_1hiparray3dgetdescriptor.html "Interface documentation") | C binding
204 | [hipArrayGetPlane](interfacehipfort_1_1hiparraygetplane.html "Interface documentation") | C binding
205 | [hipMemcpyParam2D](interfacehipfort_1_1hipmemcpyparam2d.html "Interface documentation") | C binding
206 | [hipMemcpyParam2DAsync](interfacehipfort_1_1hipmemcpyparam2dasync.html "Interface documentation") | C binding
207 | [hipMemcpy2DToArray](interfacehipfort_1_1hipmemcpy2dtoarray.html "Interface documentation") | C binding
208 | [hipMemcpy2DToArrayAsync](interfacehipfort_1_1hipmemcpy2dtoarrayasync.html "Interface documentation") | C binding
209 | [hipMemcpy2DArrayToArray](interfacehipfort_1_1hipmemcpy2darraytoarray.html "Interface documentation") | C binding
210 | [hipMemcpyToArray](interfacehipfort_1_1hipmemcpytoarray.html "Interface documentation") | C binding
211 | [hipMemcpyFromArray](interfacehipfort_1_1hipmemcpyfromarray.html "Interface documentation") | C binding
212 | [hipMemcpy2DFromArray](interfacehipfort_1_1hipmemcpy2dfromarray.html "Interface documentation") | C binding
213 | [hipMemcpy2DFromArrayAsync](interfacehipfort_1_1hipmemcpy2dfromarrayasync.html "Interface documentation") | C binding
214 | [hipMemcpyAtoH](interfacehipfort_1_1hipmemcpyatoh.html "Interface documentation") | C binding
215 | [hipMemcpyHtoA](interfacehipfort_1_1hipmemcpyhtoa.html "Interface documentation") | C binding
216 | [hipMemcpy3D](interfacehipfort_1_1hipmemcpy3d.html "Interface documentation") | C binding
217 | [hipMemcpy3DAsync](interfacehipfort_1_1hipmemcpy3dasync.html "Interface documentation") | C binding
218 | [hipDrvMemcpy3D](interfacehipfort_1_1hipdrvmemcpy3d.html "Interface documentation") | C binding
219 | [hipDrvMemcpy3DAsync](interfacehipfort_1_1hipdrvmemcpy3dasync.html "Interface documentation") | C binding
220 | [hipMemGetAddressRange](interfacehipfort_1_1hipmemgetaddressrange.html "Interface documentation") | C binding, typed
221 | [hipMemcpyBatchAsync](interfacehipfort_1_1hipmemcpybatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank, typed
222 | [hipExtMemcpyBatchAsync](interfacehipfort_1_1hipextmemcpybatchasync.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
223 | [hipMemcpy3DBatchAsync](interfacehipfort_1_1hipmemcpy3dbatchasync.html "Interface documentation") | C binding, typed
224 | [hipMemcpyWithAttributesAsync](interfacehipfort_1_1hipmemcpywithattributesasync.html "Interface documentation") | C binding
225 | [hipMemcpy3DWithAttributesAsync](interfacehipfort_1_1hipmemcpy3dwithattributesasync.html "Interface documentation") | C binding
226 | [hipMemcpy3DPeer](interfacehipfort_1_1hipmemcpy3dpeer.html "Interface documentation") | C binding
227 | [hipMemcpy3DPeerAsync](interfacehipfort_1_1hipmemcpy3dpeerasync.html "Interface documentation") | C binding
228 | [hipMipmappedArrayGetMemoryRequirements](interfacehipfort_1_1hipmipmappedarraygetmemoryrequirements.html "Interface documentation") | C binding
229 | [hipArrayGetSparseProperties](interfacehipfort_1_1hiparraygetsparseproperties.html "Interface documentation") | C binding
230 | [hipArrayGetMemoryRequirements](interfacehipfort_1_1hiparraygetmemoryrequirements.html "Interface documentation") | C binding
231 | [hipDeviceCanAccessPeer](interfacehipfort_1_1hipdevicecanaccesspeer.html "Interface documentation") | C binding, typed
232 | [hipDeviceEnablePeerAccess](interfacehipfort_1_1hipdeviceenablepeeraccess.html "Interface documentation") | C binding
233 | [hipDeviceDisablePeerAccess](interfacehipfort_1_1hipdevicedisablepeeraccess.html "Interface documentation") | C binding
234 | [hipMemcpyPeer](interfacehipfort_1_1hipmemcpypeer.html "Interface documentation") | C binding
235 | [hipMemcpyPeerAsync](interfacehipfort_1_1hipmemcpypeerasync.html "Interface documentation") | C binding
236 | [hipDeviceGetDevResource](interfacehipfort_1_1hipdevicegetdevresource.html "Interface documentation") | C binding
237 | [hipDevSmResourceSplitByCount](interfacehipfort_1_1hipdevsmresourcesplitbycount.html "Interface documentation") | C binding, typed
238 | [hipDevSmResourceSplit](interfacehipfort_1_1hipdevsmresourcesplit.html "Interface documentation") | C binding
239 | [hipDevResourceGenerateDesc](interfacehipfort_1_1hipdevresourcegeneratedesc.html "Interface documentation") | C binding
240 | [hipGreenCtxCreate](interfacehipfort_1_1hipgreenctxcreate.html "Interface documentation") | C binding
241 | [hipExecutionCtxDestroy](interfacehipfort_1_1hipexecutionctxdestroy.html "Interface documentation") | C binding
242 | [hipDeviceGetExecutionCtx](interfacehipfort_1_1hipdevicegetexecutionctx.html "Interface documentation") | C binding
243 | [hipExecutionCtxStreamCreate](interfacehipfort_1_1hipexecutionctxstreamcreate.html "Interface documentation") | C binding
244 | [hipExecutionCtxGetDevResource](interfacehipfort_1_1hipexecutionctxgetdevresource.html "Interface documentation") | C binding
245 | [hipExecutionCtxGetDevice](interfacehipfort_1_1hipexecutionctxgetdevice.html "Interface documentation") | C binding, typed
246 | [hipExecutionCtxGetId](interfacehipfort_1_1hipexecutionctxgetid.html "Interface documentation") | C binding, typed
247 | [hipStreamGetDevResource](interfacehipfort_1_1hipstreamgetdevresource.html "Interface documentation") | C binding
248 | [hipExecutionCtxRecordEvent](interfacehipfort_1_1hipexecutionctxrecordevent.html "Interface documentation") | C binding
249 | [hipExecutionCtxSynchronize](interfacehipfort_1_1hipexecutionctxsynchronize.html "Interface documentation") | C binding
250 | [hipExecutionCtxWaitEvent](interfacehipfort_1_1hipexecutionctxwaitevent.html "Interface documentation") | C binding
251 | [hipCtxCreate](interfacehipfort_1_1hipctxcreate.html "Interface documentation") | C binding
252 | [hipCtxDestroy](interfacehipfort_1_1hipctxdestroy.html "Interface documentation") | C binding
253 | [hipCtxPopCurrent](interfacehipfort_1_1hipctxpopcurrent.html "Interface documentation") | C binding
254 | [hipCtxPushCurrent](interfacehipfort_1_1hipctxpushcurrent.html "Interface documentation") | C binding
255 | [hipCtxSetCurrent](interfacehipfort_1_1hipctxsetcurrent.html "Interface documentation") | C binding
256 | [hipCtxGetCurrent](interfacehipfort_1_1hipctxgetcurrent.html "Interface documentation") | C binding
257 | [hipCtxGetDevice](interfacehipfort_1_1hipctxgetdevice.html "Interface documentation") | C binding, typed
258 | [hipCtxGetApiVersion](interfacehipfort_1_1hipctxgetapiversion.html "Interface documentation") | C binding, typed
259 | [hipCtxGetCacheConfig](interfacehipfort_1_1hipctxgetcacheconfig.html "Interface documentation") | C binding, typed
260 | [hipCtxSetCacheConfig](interfacehipfort_1_1hipctxsetcacheconfig.html "Interface documentation") | C binding
261 | [hipCtxSetSharedMemConfig](interfacehipfort_1_1hipctxsetsharedmemconfig.html "Interface documentation") | C binding
262 | [hipCtxGetSharedMemConfig](interfacehipfort_1_1hipctxgetsharedmemconfig.html "Interface documentation") | C binding, typed
263 | [hipCtxSynchronize](interfacehipfort_1_1hipctxsynchronize.html "Interface documentation") | C binding
264 | [hipCtxGetFlags](interfacehipfort_1_1hipctxgetflags.html "Interface documentation") | C binding, typed
265 | [hipCtxEnablePeerAccess](interfacehipfort_1_1hipctxenablepeeraccess.html "Interface documentation") | C binding
266 | [hipCtxDisablePeerAccess](interfacehipfort_1_1hipctxdisablepeeraccess.html "Interface documentation") | C binding
267 | [hipDevicePrimaryCtxGetState](interfacehipfort_1_1hipdeviceprimaryctxgetstate.html "Interface documentation") | C binding, typed
268 | [hipDevicePrimaryCtxRelease](interfacehipfort_1_1hipdeviceprimaryctxrelease.html "Interface documentation") | C binding
269 | [hipDevicePrimaryCtxRetain](interfacehipfort_1_1hipdeviceprimaryctxretain.html "Interface documentation") | C binding
270 | [hipDevicePrimaryCtxReset](interfacehipfort_1_1hipdeviceprimaryctxreset.html "Interface documentation") | C binding
271 | [hipDevicePrimaryCtxSetFlags](interfacehipfort_1_1hipdeviceprimaryctxsetflags.html "Interface documentation") | C binding
272 | [hipModuleLoadFatBinary](interfacehipfort_1_1hipmoduleloadfatbinary.html "Interface documentation") | C binding
273 | [hipModuleLoad](interfacehipfort_1_1hipmoduleload.html "Interface documentation") | C binding
274 | [hipModuleUnload](interfacehipfort_1_1hipmoduleunload.html "Interface documentation") | C binding
275 | [hipModuleGetFunction](interfacehipfort_1_1hipmodulegetfunction.html "Interface documentation") | C binding
276 | [hipModuleGetFunctionCount](interfacehipfort_1_1hipmodulegetfunctioncount.html "Interface documentation") | C binding, typed
277 | [hipModuleEnumerateFunctions](interfacehipfort_1_1hipmoduleenumeratefunctions.html "Interface documentation") | C binding
278 | [hipKernelGetAttribute](interfacehipfort_1_1hipkernelgetattribute.html "Interface documentation") | C binding, typed
279 | [hipLibraryLoadData](interfacehipfort_1_1hiplibraryloaddata.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
280 | [hipLibraryLoadFromFile](interfacehipfort_1_1hiplibraryloadfromfile.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
281 | [hipLibraryUnload](interfacehipfort_1_1hiplibraryunload.html "Interface documentation") | C binding
282 | [hipLibraryGetKernel](interfacehipfort_1_1hiplibrarygetkernel.html "Interface documentation") | C binding
283 | [hipLibraryGetKernelCount](interfacehipfort_1_1hiplibrarygetkernelcount.html "Interface documentation") | C binding, typed
284 | [hipLibraryGetGlobal](interfacehipfort_1_1hiplibrarygetglobal.html "Interface documentation") | C binding, typed
285 | [hipLibraryGetManaged](interfacehipfort_1_1hiplibrarygetmanaged.html "Interface documentation") | C binding, typed
286 | [hipLibraryGetModule](interfacehipfort_1_1hiplibrarygetmodule.html "Interface documentation") | C binding
287 | [hipLibraryEnumerateKernels](interfacehipfort_1_1hiplibraryenumeratekernels.html "Interface documentation") | C binding
288 | [hipKernelGetLibrary](interfacehipfort_1_1hipkernelgetlibrary.html "Interface documentation") | C binding
289 | [hipKernelGetName](interfacehipfort_1_1hipkernelgetname.html "Interface documentation") | C binding
290 | [hipKernelGetParamInfo](interfacehipfort_1_1hipkernelgetparaminfo.html "Interface documentation") | C binding, typed
291 | [hipFuncGetAttributes](interfacehipfort_1_1hipfuncgetattributes.html "Interface documentation") | C binding
292 | [hipFuncGetAttribute](interfacehipfort_1_1hipfuncgetattribute.html "Interface documentation") | C binding, typed
293 | [hipGetFuncBySymbol](interfacehipfort_1_1hipgetfuncbysymbol.html "Interface documentation") | C binding
294 | [hipGetDriverEntryPoint](interfacehipfort_1_1hipgetdriverentrypoint.html "Interface documentation") | C binding, typed
295 | [hipModuleGetTexRef](interfacehipfort_1_1hipmodulegettexref.html "Interface documentation") | C binding
296 | [hipModuleLoadData](interfacehipfort_1_1hipmoduleloaddata.html "Interface documentation") | C binding
297 | [hipModuleLoadDataEx](interfacehipfort_1_1hipmoduleloaddataex.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
298 | [hipLinkAddData](interfacehipfort_1_1hiplinkadddata.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
299 | [hipLinkAddFile](interfacehipfort_1_1hiplinkaddfile.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
300 | [hipLinkComplete](interfacehipfort_1_1hiplinkcomplete.html "Interface documentation") | C binding, typed
301 | [hipLinkCreate](interfacehipfort_1_1hiplinkcreate.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
302 | [hipLinkDestroy](interfacehipfort_1_1hiplinkdestroy.html "Interface documentation") | C binding
303 | [hipModuleLaunchKernel](interfacehipfort_1_1hipmodulelaunchkernel.html "Interface documentation") | C binding
304 | [hipModuleLaunchCooperativeKernel](interfacehipfort_1_1hipmodulelaunchcooperativekernel.html "Interface documentation") | C binding
305 | [hipModuleLaunchCooperativeKernelMultiDevice](interfacehipfort_1_1hipmodulelaunchcooperativekernelmultidevice.html "Interface documentation") | C binding
306 | [hipLaunchCooperativeKernel](interfacehipfort_1_1hiplaunchcooperativekernel.html "Interface documentation") | C binding
307 | [hipLaunchCooperativeKernelMultiDevice](interfacehipfort_1_1hiplaunchcooperativekernelmultidevice.html "Interface documentation") | C binding
308 | [hipExtLaunchMultiKernelMultiDevice](interfacehipfort_1_1hipextlaunchmultikernelmultidevice.html "Interface documentation") | C binding
309 | [hipLaunchKernelExC](interfacehipfort_1_1hiplaunchkernelexc.html "Interface documentation") | C binding
310 | [hipDrvLaunchKernelEx](interfacehipfort_1_1hipdrvlaunchkernelex.html "Interface documentation") | C binding
311 | [hipMemGetHandleForAddressRange](interfacehipfort_1_1hipmemgethandleforaddressrange.html "Interface documentation") | C binding
312 | [hipModuleOccupancyMaxPotentialBlockSize](interfacehipfort_1_1hipmoduleoccupancymaxpotentialblocksize.html "Interface documentation") | C binding, typed
313 | [hipModuleOccupancyMaxPotentialBlockSizeWithFlags](interfacehipfort_1_1hipmoduleoccupancymaxpotentialblocksizewithflags.html "Interface documentation") | C binding, typed
314 | [hipModuleOccupancyMaxActiveBlocksPerMultiprocessor](interfacehipfort_1_1hipmoduleoccupancymaxactiveblockspermultiprocessor.html "Interface documentation") | C binding, typed
315 | [hipModuleOccupancyMaxActiveBlocksPerMultiprocessorWithFlags](interfacehipfort_1_1hipmoduleoccupancymaxactiveblockspermultiprocessorwithflags.html "Interface documentation") | C binding, typed
316 | [hipOccupancyMaxActiveBlocksPerMultiprocessor](interfacehipfort_1_1hipoccupancymaxactiveblockspermultiprocessor.html "Interface documentation") | C binding, typed
317 | [hipOccupancyMaxActiveBlocksPerMultiprocessorWithFlags](interfacehipfort_1_1hipoccupancymaxactiveblockspermultiprocessorwithflags.html "Interface documentation") | C binding, typed
318 | [hipOccupancyMaxPotentialBlockSize](interfacehipfort_1_1hipoccupancymaxpotentialblocksize.html "Interface documentation") | C binding, typed
319 | [hipOccupancyAvailableDynamicSMemPerBlock](interfacehipfort_1_1hipoccupancyavailabledynamicsmemperblock.html "Interface documentation") | C binding, typed
320 | [hipOccupancyMaxActiveClusters](interfacehipfort_1_1hipoccupancymaxactiveclusters.html "Interface documentation") | C binding, typed
321 | [hipOccupancyMaxPotentialClusterSize](interfacehipfort_1_1hipoccupancymaxpotentialclustersize.html "Interface documentation") | C binding, typed
322 | [hipProfilerStart](interfacehipfort_1_1hipprofilerstart.html "Interface documentation") | C binding
323 | [hipProfilerStop](interfacehipfort_1_1hipprofilerstop.html "Interface documentation") | C binding
324 | [hipConfigureCall](interfacehipfort_1_1hipconfigurecall.html "Interface documentation") | C binding
325 | [hipSetupArgument](interfacehipfort_1_1hipsetupargument.html "Interface documentation") | C binding
326 | [hipLaunchByPtr](interfacehipfort_1_1hiplaunchbyptr.html "Interface documentation") | C binding
327 | [hipLaunchKernel](interfacehipfort_1_1hiplaunchkernel.html "Interface documentation") | C binding
328 | [hipLaunchHostFunc](interfacehipfort_1_1hiplaunchhostfunc.html "Interface documentation") | C binding
329 | [hipDrvMemcpy2DUnaligned](interfacehipfort_1_1hipdrvmemcpy2dunaligned.html "Interface documentation") | C binding
330 | [hipExtLaunchKernel](interfacehipfort_1_1hipextlaunchkernel.html "Interface documentation") | C binding
331 | [hipCreateTextureObject](interfacehipfort_1_1hipcreatetextureobject.html "Interface documentation") | C binding
332 | [hipDestroyTextureObject](interfacehipfort_1_1hipdestroytextureobject.html "Interface documentation") | C binding
333 | [hipGetChannelDesc](interfacehipfort_1_1hipgetchanneldesc.html "Interface documentation") | C binding
334 | [hipGetTextureObjectResourceDesc](interfacehipfort_1_1hipgettextureobjectresourcedesc.html "Interface documentation") | C binding
335 | [hipGetTextureObjectResourceViewDesc](interfacehipfort_1_1hipgettextureobjectresourceviewdesc.html "Interface documentation") | C binding
336 | [hipGetTextureObjectTextureDesc](interfacehipfort_1_1hipgettextureobjecttexturedesc.html "Interface documentation") | C binding
337 | [hipTexObjectCreate](interfacehipfort_1_1hiptexobjectcreate.html "Interface documentation") | C binding
338 | [hipTexObjectDestroy](interfacehipfort_1_1hiptexobjectdestroy.html "Interface documentation") | C binding
339 | [hipTexObjectGetResourceDesc](interfacehipfort_1_1hiptexobjectgetresourcedesc.html "Interface documentation") | C binding
340 | [hipTexObjectGetResourceViewDesc](interfacehipfort_1_1hiptexobjectgetresourceviewdesc.html "Interface documentation") | C binding
341 | [hipTexObjectGetTextureDesc](interfacehipfort_1_1hiptexobjectgettexturedesc.html "Interface documentation") | C binding
342 | [hipMallocMipmappedArray](interfacehipfort_1_1hipmallocmipmappedarray.html "Interface documentation") | C binding
343 | [hipFreeMipmappedArray](interfacehipfort_1_1hipfreemipmappedarray.html "Interface documentation") | C binding
344 | [hipGetMipmappedArrayLevel](interfacehipfort_1_1hipgetmipmappedarraylevel.html "Interface documentation") | C binding
345 | [hipMipmappedArrayCreate](interfacehipfort_1_1hipmipmappedarraycreate.html "Interface documentation") | C binding
346 | [hipMipmappedArrayDestroy](interfacehipfort_1_1hipmipmappedarraydestroy.html "Interface documentation") | C binding
347 | [hipMipmappedArrayGetLevel](interfacehipfort_1_1hipmipmappedarraygetlevel.html "Interface documentation") | C binding
348 | [hipBindTextureToMipmappedArray](interfacehipfort_1_1hipbindtexturetomipmappedarray.html "Interface documentation") | C binding
349 | [hipGetTextureReference](interfacehipfort_1_1hipgettexturereference.html "Interface documentation") | C binding
350 | [hipTexRefGetBorderColor](interfacehipfort_1_1hiptexrefgetbordercolor.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
351 | [hipTexRefGetArray](interfacehipfort_1_1hiptexrefgetarray.html "Interface documentation") | C binding
352 | [hipTexRefSetAddressMode](interfacehipfort_1_1hiptexrefsetaddressmode.html "Interface documentation") | C binding
353 | [hipTexRefSetArray](interfacehipfort_1_1hiptexrefsetarray.html "Interface documentation") | C binding
354 | [hipTexRefSetFilterMode](interfacehipfort_1_1hiptexrefsetfiltermode.html "Interface documentation") | C binding
355 | [hipTexRefSetFlags](interfacehipfort_1_1hiptexrefsetflags.html "Interface documentation") | C binding
356 | [hipTexRefSetFormat](interfacehipfort_1_1hiptexrefsetformat.html "Interface documentation") | C binding
357 | [hipBindTexture](interfacehipfort_1_1hipbindtexture.html "Interface documentation") | C binding, typed
358 | [hipBindTexture2D](interfacehipfort_1_1hipbindtexture2d.html "Interface documentation") | C binding, typed
359 | [hipBindTextureToArray](interfacehipfort_1_1hipbindtexturetoarray.html "Interface documentation") | C binding
360 | [hipGetTextureAlignmentOffset](interfacehipfort_1_1hipgettexturealignmentoffset.html "Interface documentation") | C binding, typed
361 | [hipUnbindTexture](interfacehipfort_1_1hipunbindtexture.html "Interface documentation") | C binding
362 | [hipTexRefGetAddress](interfacehipfort_1_1hiptexrefgetaddress.html "Interface documentation") | C binding
363 | [hipTexRefGetAddressMode](interfacehipfort_1_1hiptexrefgetaddressmode.html "Interface documentation") | C binding, typed
364 | [hipTexRefGetFilterMode](interfacehipfort_1_1hiptexrefgetfiltermode.html "Interface documentation") | C binding, typed
365 | [hipTexRefGetFlags](interfacehipfort_1_1hiptexrefgetflags.html "Interface documentation") | C binding, typed
366 | [hipTexRefGetFormat](interfacehipfort_1_1hiptexrefgetformat.html "Interface documentation") | C binding, typed
367 | [hipTexRefGetMaxAnisotropy](interfacehipfort_1_1hiptexrefgetmaxanisotropy.html "Interface documentation") | C binding, typed
368 | [hipTexRefGetMipmapFilterMode](interfacehipfort_1_1hiptexrefgetmipmapfiltermode.html "Interface documentation") | C binding, typed
369 | [hipTexRefGetMipmapLevelBias](interfacehipfort_1_1hiptexrefgetmipmaplevelbias.html "Interface documentation") | C binding, typed
370 | [hipTexRefGetMipmapLevelClamp](interfacehipfort_1_1hiptexrefgetmipmaplevelclamp.html "Interface documentation") | C binding, typed
371 | [hipTexRefGetMipMappedArray](interfacehipfort_1_1hiptexrefgetmipmappedarray.html "Interface documentation") | C binding
372 | [hipTexRefSetAddress](interfacehipfort_1_1hiptexrefsetaddress.html "Interface documentation") | C binding, typed
373 | [hipTexRefSetAddress2D](interfacehipfort_1_1hiptexrefsetaddress2d.html "Interface documentation") | C binding
374 | [hipTexRefSetMaxAnisotropy](interfacehipfort_1_1hiptexrefsetmaxanisotropy.html "Interface documentation") | C binding
375 | [hipTexRefSetBorderColor](interfacehipfort_1_1hiptexrefsetbordercolor.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
376 | [hipTexRefSetMipmapFilterMode](interfacehipfort_1_1hiptexrefsetmipmapfiltermode.html "Interface documentation") | C binding
377 | [hipTexRefSetMipmapLevelBias](interfacehipfort_1_1hiptexrefsetmipmaplevelbias.html "Interface documentation") | C binding
378 | [hipTexRefSetMipmapLevelClamp](interfacehipfort_1_1hiptexrefsetmipmaplevelclamp.html "Interface documentation") | C binding
379 | [hipTexRefSetMipmappedArray](interfacehipfort_1_1hiptexrefsetmipmappedarray.html "Interface documentation") | C binding
380 | [hipApiName](interfacehipfort_1_1hipapiname.html "Interface documentation") | C binding
381 | [hipKernelNameRef](interfacehipfort_1_1hipkernelnameref.html "Interface documentation") | C binding
382 | [hipKernelNameRefByPtr](interfacehipfort_1_1hipkernelnamerefbyptr.html "Interface documentation") | C binding
383 | [hipGetStreamDeviceId](interfacehipfort_1_1hipgetstreamdeviceid.html "Interface documentation") | C binding
384 | [hipStreamBeginCapture](interfacehipfort_1_1hipstreambegincapture.html "Interface documentation") | C binding
385 | [hipStreamBeginCaptureToGraph](interfacehipfort_1_1hipstreambegincapturetograph.html "Interface documentation") | C binding
386 | [hipStreamEndCapture](interfacehipfort_1_1hipstreamendcapture.html "Interface documentation") | C binding
387 | [hipStreamGetCaptureInfo](interfacehipfort_1_1hipstreamgetcaptureinfo.html "Interface documentation") | C binding, typed
388 | [hipStreamGetCaptureInfo_v2](interfacehipfort_1_1hipstreamgetcaptureinfo__v2.html "Interface documentation") | C binding, typed
389 | [hipStreamIsCapturing](interfacehipfort_1_1hipstreamiscapturing.html "Interface documentation") | C binding, typed
390 | [hipStreamUpdateCaptureDependencies](interfacehipfort_1_1hipstreamupdatecapturedependencies.html "Interface documentation") | C binding
391 | [hipThreadExchangeStreamCaptureMode](interfacehipfort_1_1hipthreadexchangestreamcapturemode.html "Interface documentation") | C binding, typed
392 | [hipGraphCreate](interfacehipfort_1_1hipgraphcreate.html "Interface documentation") | C binding
393 | [hipGraphDestroy](interfacehipfort_1_1hipgraphdestroy.html "Interface documentation") | C binding
394 | [hipGraphAddDependencies](interfacehipfort_1_1hipgraphadddependencies.html "Interface documentation") | C binding
395 | [hipGraphRemoveDependencies](interfacehipfort_1_1hipgraphremovedependencies.html "Interface documentation") | C binding
396 | [hipGraphGetEdges](interfacehipfort_1_1hipgraphgetedges.html "Interface documentation") | C binding, typed
397 | [hipGraphGetNodes](interfacehipfort_1_1hipgraphgetnodes.html "Interface documentation") | C binding, typed
398 | [hipGraphGetRootNodes](interfacehipfort_1_1hipgraphgetrootnodes.html "Interface documentation") | C binding, typed
399 | [hipGraphNodeGetDependencies](interfacehipfort_1_1hipgraphnodegetdependencies.html "Interface documentation") | C binding, typed
400 | [hipGraphNodeGetDependentNodes](interfacehipfort_1_1hipgraphnodegetdependentnodes.html "Interface documentation") | C binding, typed
401 | [hipGraphNodeGetType](interfacehipfort_1_1hipgraphnodegettype.html "Interface documentation") | C binding, typed
402 | [hipGraphNodeGetLocalId](interfacehipfort_1_1hipgraphnodegetlocalid.html "Interface documentation") | C binding, typed
403 | [hipGraphNodeGetToolsId](interfacehipfort_1_1hipgraphnodegettoolsid.html "Interface documentation") | C binding, typed
404 | [hipGraphGetId](interfacehipfort_1_1hipgraphgetid.html "Interface documentation") | C binding, typed
405 | [hipGraphExecGetId](interfacehipfort_1_1hipgraphexecgetid.html "Interface documentation") | C binding, typed
406 | [hipGraphDestroyNode](interfacehipfort_1_1hipgraphdestroynode.html "Interface documentation") | C binding
407 | [hipGraphClone](interfacehipfort_1_1hipgraphclone.html "Interface documentation") | C binding
408 | [hipGraphNodeFindInClone](interfacehipfort_1_1hipgraphnodefindinclone.html "Interface documentation") | C binding
409 | [hipGraphInstantiate](interfacehipfort_1_1hipgraphinstantiate.html "Interface documentation") | C binding
410 | [hipGraphInstantiateWithFlags](interfacehipfort_1_1hipgraphinstantiatewithflags.html "Interface documentation") | C binding
411 | [hipGraphInstantiateWithParams](interfacehipfort_1_1hipgraphinstantiatewithparams.html "Interface documentation") | C binding
412 | [hipGraphLaunch](interfacehipfort_1_1hipgraphlaunch.html "Interface documentation") | C binding
413 | [hipGraphUpload](interfacehipfort_1_1hipgraphupload.html "Interface documentation") | C binding
414 | [hipGraphAddNode](interfacehipfort_1_1hipgraphaddnode.html "Interface documentation") | C binding
415 | [hipGraphExecGetFlags](interfacehipfort_1_1hipgraphexecgetflags.html "Interface documentation") | C binding, typed
416 | [hipGraphNodeSetParams](interfacehipfort_1_1hipgraphnodesetparams.html "Interface documentation") | C binding
417 | [hipGraphExecNodeSetParams](interfacehipfort_1_1hipgraphexecnodesetparams.html "Interface documentation") | C binding
418 | [hipGraphExecDestroy](interfacehipfort_1_1hipgraphexecdestroy.html "Interface documentation") | C binding
419 | [hipGraphExecUpdate](interfacehipfort_1_1hipgraphexecupdate.html "Interface documentation") | C binding, typed
420 | [hipGraphAddKernelNode](interfacehipfort_1_1hipgraphaddkernelnode.html "Interface documentation") | C binding
421 | [hipGraphKernelNodeGetParams](interfacehipfort_1_1hipgraphkernelnodegetparams.html "Interface documentation") | C binding
422 | [hipGraphKernelNodeSetParams](interfacehipfort_1_1hipgraphkernelnodesetparams.html "Interface documentation") | C binding
423 | [hipGraphExecKernelNodeSetParams](interfacehipfort_1_1hipgraphexeckernelnodesetparams.html "Interface documentation") | C binding
424 | [hipDrvGraphAddMemcpyNode](interfacehipfort_1_1hipdrvgraphaddmemcpynode.html "Interface documentation") | C binding
425 | [hipGraphAddMemcpyNode](interfacehipfort_1_1hipgraphaddmemcpynode.html "Interface documentation") | C binding
426 | [hipGraphMemcpyNodeGetParams](interfacehipfort_1_1hipgraphmemcpynodegetparams.html "Interface documentation") | C binding
427 | [hipGraphMemcpyNodeSetParams](interfacehipfort_1_1hipgraphmemcpynodesetparams.html "Interface documentation") | C binding
428 | [hipGraphKernelNodeSetAttribute](interfacehipfort_1_1hipgraphkernelnodesetattribute.html "Interface documentation") | C binding
429 | [hipGraphKernelNodeGetAttribute](interfacehipfort_1_1hipgraphkernelnodegetattribute.html "Interface documentation") | C binding
430 | [hipGraphExecMemcpyNodeSetParams](interfacehipfort_1_1hipgraphexecmemcpynodesetparams.html "Interface documentation") | C binding
431 | [hipGraphAddMemcpyNode1D](interfacehipfort_1_1hipgraphaddmemcpynode1d.html "Interface documentation") | C binding
432 | [hipGraphMemcpyNodeSetParams1D](interfacehipfort_1_1hipgraphmemcpynodesetparams1d.html "Interface documentation") | C binding
433 | [hipGraphExecMemcpyNodeSetParams1D](interfacehipfort_1_1hipgraphexecmemcpynodesetparams1d.html "Interface documentation") | C binding
434 | [hipGraphAddMemcpyNodeFromSymbol](interfacehipfort_1_1hipgraphaddmemcpynodefromsymbol.html "Interface documentation") | C binding
435 | [hipGraphMemcpyNodeSetParamsFromSymbol](interfacehipfort_1_1hipgraphmemcpynodesetparamsfromsymbol.html "Interface documentation") | C binding
436 | [hipGraphExecMemcpyNodeSetParamsFromSymbol](interfacehipfort_1_1hipgraphexecmemcpynodesetparamsfromsymbol.html "Interface documentation") | C binding
437 | [hipGraphAddMemcpyNodeToSymbol](interfacehipfort_1_1hipgraphaddmemcpynodetosymbol.html "Interface documentation") | C binding
438 | [hipGraphMemcpyNodeSetParamsToSymbol](interfacehipfort_1_1hipgraphmemcpynodesetparamstosymbol.html "Interface documentation") | C binding
439 | [hipGraphExecMemcpyNodeSetParamsToSymbol](interfacehipfort_1_1hipgraphexecmemcpynodesetparamstosymbol.html "Interface documentation") | C binding
440 | [hipGraphAddMemsetNode](interfacehipfort_1_1hipgraphaddmemsetnode.html "Interface documentation") | C binding
441 | [hipGraphMemsetNodeGetParams](interfacehipfort_1_1hipgraphmemsetnodegetparams.html "Interface documentation") | C binding
442 | [hipGraphMemsetNodeSetParams](interfacehipfort_1_1hipgraphmemsetnodesetparams.html "Interface documentation") | C binding
443 | [hipGraphExecMemsetNodeSetParams](interfacehipfort_1_1hipgraphexecmemsetnodesetparams.html "Interface documentation") | C binding
444 | [hipGraphAddHostNode](interfacehipfort_1_1hipgraphaddhostnode.html "Interface documentation") | C binding
445 | [hipGraphHostNodeGetParams](interfacehipfort_1_1hipgraphhostnodegetparams.html "Interface documentation") | C binding
446 | [hipGraphHostNodeSetParams](interfacehipfort_1_1hipgraphhostnodesetparams.html "Interface documentation") | C binding
447 | [hipGraphExecHostNodeSetParams](interfacehipfort_1_1hipgraphexechostnodesetparams.html "Interface documentation") | C binding
448 | [hipGraphAddChildGraphNode](interfacehipfort_1_1hipgraphaddchildgraphnode.html "Interface documentation") | C binding
449 | [hipGraphChildGraphNodeGetGraph](interfacehipfort_1_1hipgraphchildgraphnodegetgraph.html "Interface documentation") | C binding
450 | [hipGraphExecChildGraphNodeSetParams](interfacehipfort_1_1hipgraphexecchildgraphnodesetparams.html "Interface documentation") | C binding
451 | [hipGraphAddEmptyNode](interfacehipfort_1_1hipgraphaddemptynode.html "Interface documentation") | C binding
452 | [hipGraphAddEventRecordNode](interfacehipfort_1_1hipgraphaddeventrecordnode.html "Interface documentation") | C binding
453 | [hipGraphEventRecordNodeGetEvent](interfacehipfort_1_1hipgrapheventrecordnodegetevent.html "Interface documentation") | C binding
454 | [hipGraphEventRecordNodeSetEvent](interfacehipfort_1_1hipgrapheventrecordnodesetevent.html "Interface documentation") | C binding
455 | [hipGraphExecEventRecordNodeSetEvent](interfacehipfort_1_1hipgraphexeceventrecordnodesetevent.html "Interface documentation") | C binding
456 | [hipGraphAddEventWaitNode](interfacehipfort_1_1hipgraphaddeventwaitnode.html "Interface documentation") | C binding
457 | [hipGraphEventWaitNodeGetEvent](interfacehipfort_1_1hipgrapheventwaitnodegetevent.html "Interface documentation") | C binding
458 | [hipGraphEventWaitNodeSetEvent](interfacehipfort_1_1hipgrapheventwaitnodesetevent.html "Interface documentation") | C binding
459 | [hipGraphExecEventWaitNodeSetEvent](interfacehipfort_1_1hipgraphexeceventwaitnodesetevent.html "Interface documentation") | C binding
460 | [hipGraphAddMemAllocNode](interfacehipfort_1_1hipgraphaddmemallocnode.html "Interface documentation") | C binding
461 | [hipGraphMemAllocNodeGetParams](interfacehipfort_1_1hipgraphmemallocnodegetparams.html "Interface documentation") | C binding
462 | [hipGraphAddMemFreeNode](interfacehipfort_1_1hipgraphaddmemfreenode.html "Interface documentation") | C binding
463 | [hipGraphMemFreeNodeGetParams](interfacehipfort_1_1hipgraphmemfreenodegetparams.html "Interface documentation") | C binding
464 | [hipDeviceGetGraphMemAttribute](interfacehipfort_1_1hipdevicegetgraphmemattribute.html "Interface documentation") | C binding
465 | [hipDeviceSetGraphMemAttribute](interfacehipfort_1_1hipdevicesetgraphmemattribute.html "Interface documentation") | C binding
466 | [hipDeviceGraphMemTrim](interfacehipfort_1_1hipdevicegraphmemtrim.html "Interface documentation") | C binding
467 | [hipUserObjectCreate](interfacehipfort_1_1hipuserobjectcreate.html "Interface documentation") | C binding
468 | [hipUserObjectRelease](interfacehipfort_1_1hipuserobjectrelease.html "Interface documentation") | C binding
469 | [hipUserObjectRetain](interfacehipfort_1_1hipuserobjectretain.html "Interface documentation") | C binding
470 | [hipGraphRetainUserObject](interfacehipfort_1_1hipgraphretainuserobject.html "Interface documentation") | C binding
471 | [hipGraphReleaseUserObject](interfacehipfort_1_1hipgraphreleaseuserobject.html "Interface documentation") | C binding
472 | [hipGraphDebugDotPrint](interfacehipfort_1_1hipgraphdebugdotprint.html "Interface documentation") | C binding
473 | [hipGraphKernelNodeCopyAttributes](interfacehipfort_1_1hipgraphkernelnodecopyattributes.html "Interface documentation") | C binding
474 | [hipGraphNodeSetEnabled](interfacehipfort_1_1hipgraphnodesetenabled.html "Interface documentation") | C binding
475 | [hipGraphNodeGetEnabled](interfacehipfort_1_1hipgraphnodegetenabled.html "Interface documentation") | C binding, typed
476 | [hipGraphAddExternalSemaphoresWaitNode](interfacehipfort_1_1hipgraphaddexternalsemaphoreswaitnode.html "Interface documentation") | C binding
477 | [hipGraphAddExternalSemaphoresSignalNode](interfacehipfort_1_1hipgraphaddexternalsemaphoressignalnode.html "Interface documentation") | C binding
478 | [hipGraphExternalSemaphoresSignalNodeSetParams](interfacehipfort_1_1hipgraphexternalsemaphoressignalnodesetparams.html "Interface documentation") | C binding
479 | [hipGraphExternalSemaphoresWaitNodeSetParams](interfacehipfort_1_1hipgraphexternalsemaphoreswaitnodesetparams.html "Interface documentation") | C binding
480 | [hipGraphExternalSemaphoresSignalNodeGetParams](interfacehipfort_1_1hipgraphexternalsemaphoressignalnodegetparams.html "Interface documentation") | C binding
481 | [hipGraphExternalSemaphoresWaitNodeGetParams](interfacehipfort_1_1hipgraphexternalsemaphoreswaitnodegetparams.html "Interface documentation") | C binding
482 | [hipGraphExecExternalSemaphoresSignalNodeSetParams](interfacehipfort_1_1hipgraphexecexternalsemaphoressignalnodesetparams.html "Interface documentation") | C binding
483 | [hipGraphExecExternalSemaphoresWaitNodeSetParams](interfacehipfort_1_1hipgraphexecexternalsemaphoreswaitnodesetparams.html "Interface documentation") | C binding
484 | [hipDrvGraphMemcpyNodeGetParams](interfacehipfort_1_1hipdrvgraphmemcpynodegetparams.html "Interface documentation") | C binding
485 | [hipDrvGraphMemcpyNodeSetParams](interfacehipfort_1_1hipdrvgraphmemcpynodesetparams.html "Interface documentation") | C binding
486 | [hipDrvGraphAddMemsetNode](interfacehipfort_1_1hipdrvgraphaddmemsetnode.html "Interface documentation") | C binding
487 | [hipDrvGraphAddMemFreeNode](interfacehipfort_1_1hipdrvgraphaddmemfreenode.html "Interface documentation") | C binding
488 | [hipDrvGraphExecMemcpyNodeSetParams](interfacehipfort_1_1hipdrvgraphexecmemcpynodesetparams.html "Interface documentation") | C binding
489 | [hipDrvGraphExecMemsetNodeSetParams](interfacehipfort_1_1hipdrvgraphexecmemsetnodesetparams.html "Interface documentation") | C binding
490 | [hipMemAddressFree](interfacehipfort_1_1hipmemaddressfree.html "Interface documentation") | C binding
491 | [hipMemAddressReserve](interfacehipfort_1_1hipmemaddressreserve.html "Interface documentation") | C binding
492 | [hipMemCreate](interfacehipfort_1_1hipmemcreate.html "Interface documentation") | C binding
493 | [hipMemExportToShareableHandle](interfacehipfort_1_1hipmemexporttoshareablehandle.html "Interface documentation") | C binding
494 | [hipMemGetAccess](interfacehipfort_1_1hipmemgetaccess.html "Interface documentation") | C binding, typed
495 | [hipMemGetAllocationGranularity](interfacehipfort_1_1hipmemgetallocationgranularity.html "Interface documentation") | C binding, typed
496 | [hipMemGetAllocationPropertiesFromHandle](interfacehipfort_1_1hipmemgetallocationpropertiesfromhandle.html "Interface documentation") | C binding
497 | [hipMemImportFromShareableHandle](interfacehipfort_1_1hipmemimportfromshareablehandle.html "Interface documentation") | C binding
498 | [hipMemMap](interfacehipfort_1_1hipmemmap.html "Interface documentation") | C binding
499 | [hipMemMapArrayAsync](interfacehipfort_1_1hipmemmaparrayasync.html "Interface documentation") | C binding
500 | [hipMemRelease](interfacehipfort_1_1hipmemrelease.html "Interface documentation") | C binding
501 | [hipMemRetainAllocationHandle](interfacehipfort_1_1hipmemretainallocationhandle.html "Interface documentation") | C binding
502 | [hipMemSetAccess](interfacehipfort_1_1hipmemsetaccess.html "Interface documentation") | C binding
503 | [hipMemUnmap](interfacehipfort_1_1hipmemunmap.html "Interface documentation") | C binding
504 | [hipGraphicsMapResources](interfacehipfort_1_1hipgraphicsmapresources.html "Interface documentation") | C binding
505 | [hipGraphicsSubResourceGetMappedArray](interfacehipfort_1_1hipgraphicssubresourcegetmappedarray.html "Interface documentation") | C binding
506 | [hipGraphicsResourceGetMappedPointer](interfacehipfort_1_1hipgraphicsresourcegetmappedpointer.html "Interface documentation") | C binding, typed
507 | [hipGraphicsUnmapResources](interfacehipfort_1_1hipgraphicsunmapresources.html "Interface documentation") | C binding
508 | [hipGraphicsUnregisterResource](interfacehipfort_1_1hipgraphicsunregisterresource.html "Interface documentation") | C binding
509 | [hipCreateSurfaceObject](interfacehipfort_1_1hipcreatesurfaceobject.html "Interface documentation") | C binding
510 | [hipDestroySurfaceObject](interfacehipfort_1_1hipdestroysurfaceobject.html "Interface documentation") | C binding
511 | [hipExtEnableLogging](interfacehipfort_1_1hipextenablelogging.html "Interface documentation") | C binding
512 | [hipExtDisableLogging](interfacehipfort_1_1hipextdisablelogging.html "Interface documentation") | C binding
513 | [hipExtSetLoggingParams](interfacehipfort_1_1hipextsetloggingparams.html "Interface documentation") | C binding
514 | [hipMemcpy_spt](interfacehipfort_1_1hipmemcpy__spt.html "Interface documentation") | C binding
515 | [hipMemcpyToSymbol_spt](interfacehipfort_1_1hipmemcpytosymbol__spt.html "Interface documentation") | C binding
516 | [hipMemcpyFromSymbol_spt](interfacehipfort_1_1hipmemcpyfromsymbol__spt.html "Interface documentation") | C binding
517 | [hipMemcpy2D_spt](interfacehipfort_1_1hipmemcpy2d__spt.html "Interface documentation") | C binding
518 | [hipMemcpy2DFromArray_spt](interfacehipfort_1_1hipmemcpy2dfromarray__spt.html "Interface documentation") | C binding
519 | [hipMemcpy3D_spt](interfacehipfort_1_1hipmemcpy3d__spt.html "Interface documentation") | C binding
520 | [hipMemset_spt](interfacehipfort_1_1hipmemset__spt.html "Interface documentation") | C binding
521 | [hipMemsetAsync_spt](interfacehipfort_1_1hipmemsetasync__spt.html "Interface documentation") | C binding
522 | [hipMemset2D_spt](interfacehipfort_1_1hipmemset2d__spt.html "Interface documentation") | C binding
523 | [hipMemset2DAsync_spt](interfacehipfort_1_1hipmemset2dasync__spt.html "Interface documentation") | C binding
524 | [hipMemset3DAsync_spt](interfacehipfort_1_1hipmemset3dasync__spt.html "Interface documentation") | C binding
525 | [hipMemset3D_spt](interfacehipfort_1_1hipmemset3d__spt.html "Interface documentation") | C binding
526 | [hipMemcpyAsync_spt](interfacehipfort_1_1hipmemcpyasync__spt.html "Interface documentation") | C binding
527 | [hipMemcpy3DAsync_spt](interfacehipfort_1_1hipmemcpy3dasync__spt.html "Interface documentation") | C binding
528 | [hipMemcpy2DAsync_spt](interfacehipfort_1_1hipmemcpy2dasync__spt.html "Interface documentation") | C binding
529 | [hipMemcpyFromSymbolAsync_spt](interfacehipfort_1_1hipmemcpyfromsymbolasync__spt.html "Interface documentation") | C binding
530 | [hipMemcpyToSymbolAsync_spt](interfacehipfort_1_1hipmemcpytosymbolasync__spt.html "Interface documentation") | C binding
531 | [hipMemcpyFromArray_spt](interfacehipfort_1_1hipmemcpyfromarray__spt.html "Interface documentation") | C binding
532 | [hipMemcpy2DToArray_spt](interfacehipfort_1_1hipmemcpy2dtoarray__spt.html "Interface documentation") | C binding
533 | [hipMemcpy2DFromArrayAsync_spt](interfacehipfort_1_1hipmemcpy2dfromarrayasync__spt.html "Interface documentation") | C binding
534 | [hipMemcpy2DToArrayAsync_spt](interfacehipfort_1_1hipmemcpy2dtoarrayasync__spt.html "Interface documentation") | C binding
535 | [hipStreamQuery_spt](interfacehipfort_1_1hipstreamquery__spt.html "Interface documentation") | C binding
536 | [hipStreamSynchronize_spt](interfacehipfort_1_1hipstreamsynchronize__spt.html "Interface documentation") | C binding
537 | [hipStreamGetPriority_spt](interfacehipfort_1_1hipstreamgetpriority__spt.html "Interface documentation") | C binding, typed
538 | [hipStreamWaitEvent_spt](interfacehipfort_1_1hipstreamwaitevent__spt.html "Interface documentation") | C binding
539 | [hipStreamGetFlags_spt](interfacehipfort_1_1hipstreamgetflags__spt.html "Interface documentation") | C binding, typed
540 | [hipStreamAddCallback_spt](interfacehipfort_1_1hipstreamaddcallback__spt.html "Interface documentation") | C binding
541 | [hipEventRecord_spt](interfacehipfort_1_1hipeventrecord__spt.html "Interface documentation") | C binding
542 | [hipLaunchCooperativeKernel_spt](interfacehipfort_1_1hiplaunchcooperativekernel__spt.html "Interface documentation") | C binding
543 | [hipLaunchKernel_spt](interfacehipfort_1_1hiplaunchkernel__spt.html "Interface documentation") | C binding
544 | [hipGraphLaunch_spt](interfacehipfort_1_1hipgraphlaunch__spt.html "Interface documentation") | C binding
545 | [hipStreamBeginCapture_spt](interfacehipfort_1_1hipstreambegincapture__spt.html "Interface documentation") | C binding
546 | [hipStreamEndCapture_spt](interfacehipfort_1_1hipstreamendcapture__spt.html "Interface documentation") | C binding
547 | [hipStreamIsCapturing_spt](interfacehipfort_1_1hipstreamiscapturing__spt.html "Interface documentation") | C binding, typed
548 | [hipStreamGetCaptureInfo_spt](interfacehipfort_1_1hipstreamgetcaptureinfo__spt.html "Interface documentation") | C binding, typed
549 | [hipStreamGetCaptureInfo_v2_spt](interfacehipfort_1_1hipstreamgetcaptureinfo__v2__spt.html "Interface documentation") | C binding, typed
550 | [hipLaunchHostFunc_spt](interfacehipfort_1_1hiplaunchhostfunc__spt.html "Interface documentation") | C binding
551 | [hipGetDriverEntryPoint_spt](interfacehipfort_1_1hipgetdriverentrypoint__spt.html "Interface documentation") | C binding, rank_0, rank_1, assumed_rank
552 | [hipGetProcAddress_spt](interfacehipfort_1_1hipgetprocaddress__spt.html "Interface documentation") | C binding, typed
553 | [hipChooseDevice](interfacehipfort_1_1hipchoosedevice.html "Interface documentation") | C binding, typed
