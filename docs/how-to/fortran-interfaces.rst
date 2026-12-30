.. meta::
  :description: The Fortran interfaces hipFORT generates for each C routine and how to call them
  :keywords: hipFORT, ROCm, Fortran, interfaces, hipMalloc, assumed-rank, f2003, f2008, f2018, c_loc, pointer mode

**************************
Fortran interface variants
**************************

hipFORT generates several Fortran interfaces for each C routine. Which ones you
get depends on the Fortran compiler that built hipFORT and on two CMake options.
This page shows how they differ at the call site.

The list of wrapped libraries and the link instructions are in
:doc:`using-hipfort`.

The three variants
==================

The Fortran 2003 C bindings are always there. They hold device memory in a
``type(c_ptr)``, give sizes in bytes, and only need the ``iso_c_binding``
module.

When the compiler supports Fortran 2008, hipFORT adds array overloads, one per
rank. You pass a Fortran array and a number of elements instead of a
``type(c_ptr)`` and a byte count. The compiler then catches more mistakes, and
the calls are easier to read.

The Fortran 2018 assumed-rank overloads are experimental and off by default. A
single ``dimension(..)`` overload replaces the per-rank ones. See
`Assumed-rank interfaces (Fortran 2018)`_.

By convention, sources that use the array overloads have the ``.f08``
extension, as in ``test/f2008``, and Fortran 2003 sources have ``.f03``.

In all three variants, a routine that takes a scalar through a pointer usually
accepts either the Fortran variable or its address. The exception is a generic
that only has the ``X_opt`` specific. See `Scalar arguments passed by pointer`_.

How a variant is selected
-------------------------

Each C routine ``X`` becomes a generic interface ``X``. You always call ``X``,
and the compiler picks the specific procedure that matches your arguments. The
preprocessor compiles the Fortran 2008 and Fortran 2018 specifics in or out,
which is why the binding sources are ``.F90`` files:

.. code-block:: fortran

   interface rocblas_dscal
     function rocblas_dscal_(handle, n, alpha, x, incx) bind(c, name="rocblas_dscal")
       ...
     end function
     module procedure rocblas_dscal_typed
   #ifdef USE_ASSUMED_RANK
     module procedure rocblas_dscal_assumed_rank, rocblas_dscal_assumed_rank_devptr
   #else
   #ifdef USE_ASSUMED_SHAPE
     module procedure rocblas_dscal_rank_0, rocblas_dscal_rank_0_devptr, &
                      rocblas_dscal_rank_1, rocblas_dscal_rank_1_devptr
   #endif
   #endif
   end interface

``-DHIPFORT_USE_FPOINTER_INTERFACES=ON``, the default when the compiler supports
Fortran 2008, defines ``USE_ASSUMED_SHAPE``. ``-DHIPFORT_ASSUMED_RANK=ON``
defines ``USE_ASSUMED_RANK`` instead. If you compile the binding sources
yourself, define the same macro.

Specific procedure names
------------------------

The API reference lists the specific procedures under the names below. It
documents the Fortran 2008 build, so it has no ``X_assumed_rank`` specifics. The
supported-API tables list them by suffix and show ``X_`` as "C binding". Call
them through the generic name ``X``.

.. list-table::
   :header-rows: 1
   :widths: 22 12 66

   * - Specific
     - Standard
     - What it takes
   * - ``X_``
     - Fortran 2003
     - The ``bind(C)`` interface of the C routine. Every pointer is a
       ``type(c_ptr), value``, and buffer sizes are in bytes.
   * - ``X_typed``
     - Fortran 2003
     - A scalar the C routine takes through a pointer (``alpha``, an output
       size, ...) as a Fortran variable. Buffers stay ``type(c_ptr)``. See
       `Scalar arguments passed by pointer`_.
   * - ``X_devptr``
     - Fortran 2003
     - For routines that mix scalars read per the pointer mode and host-only
       scalars. The former are ``type(c_ptr)``, the latter are variables. See
       `Device pointer mode`_.
   * - ``X_opt``
     - Fortran 2003
     - An argument the C API allows to be ``NULL`` as an ``optional`` argument,
       passed as ``c_null_ptr`` when absent. It takes the place of ``X_`` in the
       generic.
   * - ``X_rank_N``
     - Fortran 2008
     - Buffers as Fortran arrays of rank ``N``, ``dimension(:,...)``, and their
       sizes in elements. ``N`` goes from 0 (a scalar) up to the highest rank
       the routine supports.
   * - ``X_full_rank``
     - Fortran 2008
     - A buffer followed by its leading dimension (``A``, ``lda``) as a 2-D
       array, ``dimension(:,:)``. You still pass the leading dimension. In a
       strided-batched routine the batch stays packed in the last dimension.
       The rocBLAS and hipBLAS transfer helpers differ: their matrix form takes
       no leading dimension and uses the distance between the first two
       columns, and their vector form is rank 1.
   * - ``X_strided_rank``
     - Fortran 2008
     - For a strided-batched routine, each operand with the batch as one more
       dimension: a matrix followed by its leading dimension and batch stride as
       ``dimension(:,:,:)`` (``A(lda, n, batch_count)``), a vector followed by its
       batch stride as ``dimension(:,:)``. You still pass the strides.
   * - ``X_rank_N_devptr``, ``X_full_rank_devptr``, ``X_strided_rank_devptr``
     - Fortran 2008
     - As above, but the arguments that ``X_rank_N`` takes as Fortran variables
       or arrays are ``type(c_ptr)`` when they are scalars read or written per
       the pointer mode (``alpha`` and ``beta``, ``rocblas_sdot``'s ``result``,
       ``rocblas_drot``'s ``c`` and ``s``), scalars the GPU writes
       (``rocsolver_dgetrf``'s ``info``, hipSOLVER's ``devInfo``), or arrays of
       one value per batch entry that you may hold as a device pointer
       (``rocsolver_dgetrf_batched``'s ``info``,
       ``rocblas_sdot_strided_batched``'s ``result``). See
       `Device pointer mode`_ and `Device-only scalars`_.
   * - ``X_assumed_rank``, ``X_assumed_rank_devptr``
     - Fortran 2018
     - Buffers as ``dimension(..)`` arrays of any rank, replacing the
       ``X_rank_N``, ``X_full_rank`` and ``X_strided_rank`` specifics. See
       `Assumed-rank interfaces (Fortran 2018)`_.

Other kinds of arguments
------------------------

* Handles (``rocblas_handle``, ``hipStream_t``, plan and descriptor handles)
  are ``type(c_ptr)``, passed by value.
* Arguments keep their C names, which you can use as keywords, with a few
  exceptions. ``info``, ``kind``, ``result``, ``type``, ``value``, ``size``,
  ``data``, ``direct``, ``precision``, ``module``, ``format``, ``stop`` and
  ``function`` get a ``my`` prefix, as in ``myInfo``, ``myKind`` and
  ``myResult``. A ``kind`` argument would hide the ``kind`` intrinsic that the
  interfaces use to declare enumerations, and ``type`` would clash with the
  ``type(...)`` declarations. The other names are kept from earlier hipFORT
  releases. For example, write ``rocsolver_dgetrf(..., myInfo=dinfo)`` or
  ``hipMemcpy(a_d, a_h, size(a_h), myKind=hipMemcpyHostToDevice)``.
* Enumerations are named constants of ``enum, bind(c)`` blocks, in the
  ``hipfort_<lib>_enums`` modules (``hipfort_enums`` for HIP). Pass the
  constants, such as ``rocblas_operation_none``. Their kind is that of a C
  ``int``.
* Structures of the C API (``hipDeviceProp_t``, ...) are ``bind(c)`` derived
  types in ``hipfort_types`` and the ``hipfort_<lib>_types`` modules. On the
  AMD backend, every component has a default value, the one ``= {}`` gives it
  in C++: zero, ``c_null_ptr``, ``c_null_funptr`` or ``c_null_char``, and 1
  for the components of ``dim3``. A declared variable has its reserved fields
  at zero, and a structure constructor can omit components, as in
  ``dim3(256)``. Such a variable cannot be in a ``common`` block or an
  ``equivalence``. On the CUDA backend, the types that follow a CUDA layout
  (``hipDeviceProp_t``, ``hipKernelNodeParams``, ...) have no default values. The RCCL configuration types (``ncclConfig_t``,
  ``ncclCollConfig_t``, ``ncclSimInfo_t``, ``ncclEncryptionConfig_t``) default
  to their ``NCCL_*_INITIALIZER``, so a declared ``ncclConfig_t`` can be passed
  to ``ncclCommInitRankConfig`` as is. Set ``NCCL_CONFIG_UNDEF_INT`` to give a
  field back to the library default.
* A HIP or RCCL argument that is an array, with its count in another argument
  (the dependencies of a graph node, the kernel arguments of a launch, the unique
  ids of ``ncclCommInitRankScalable``, ...), is an array in the generic
  interface. Pass the whole array, not its first element. Where the library
  accepts ``NULL``, it is ``optional``: omit it, for example to only query a
  count with ``hipGraphGetNodes(graph, numNodes=n)``, to add a node without
  dependencies, or to give ``ncclCommSplit`` the configuration of its parent.
  Do not pass ``c_null_ptr`` in its place.
* A ``const char*`` input is a ``type(c_ptr)`` in ``X_``.
  Where the library takes a name or a message (ROCTx), ``X_typed`` takes a
  ``character(kind=c_char, len=*)``. End the string with ``c_null_char``, as C
  expects: ``ierr = roctxRangePush("solve"//c_null_char)``.
* Callbacks (``hipStreamAddCallback``, ``hipLaunchHostFunc``, ...) are
  ``type(c_funptr)``. Pass ``c_funloc`` of a ``bind(c)`` procedure.
* Batched routines (``*_batched``) take ``A`` as a device array of device
  pointers, one per matrix. Pass the ``type(c_ptr)`` of that array, which you
  fill with the ``type(c_ptr)`` of each matrix. The ``*_strided_batched`` forms
  take one array and a stride instead. ``X_strided_rank`` takes that array with
  the batch as its last dimension.
* 64-bit routines (``*_64`` in rocBLAS, hipBLAS and rocSOLVER) take their
  sizes, increments and leading dimensions as ``integer(c_int64_t)``, and have
  the same variants as the 32-bit ones. The exception is rocBLAS's
  ``rocblas_set_vector_64``, ``rocblas_get_matrix_64`` and the other transfer
  helpers, which only have the ``type(c_ptr)`` form.

Most routines return their library's status. ROCTx and hipFFTW follow their C
APIs. The ``hipfort_check`` module has a helper for each library that returns a
status (``hipCheck``, ``rocblasCheck``, ``hipsolverCheck``, ``ncclCheck`` for
RCCL, ...). It prints the status and stops the program when a call fails. On
the AMD backend it prints the status by name, on the CUDA backend its code.
``ncclCheck`` and the ``roc*Check`` helpers exist only on the AMD backend.
``ncclCheck`` does not stop on ``ncclInProgress``, which a non-blocking RCCL
communicator returns until the operation completes.

Passing arrays to the array overloads
-------------------------------------

The array overloads give the C library the address of the first element of the
array, without a copy. The library then reads the elements that its other
arguments describe. Pass a whole array, a contiguous section such as
``a(:, j)`` or ``a(i:j)``, or a section whose layout these arguments describe:

* a submatrix ``a(i1:i2, j1:j2)``, with the leading dimension (``lda``,
  ``ldb``, ...) of the whole array ``a``, not of the section,
* a strided vector ``x(1:n:k)``, with the increment (``incx``, ...) ``k``.

A leading dimension cannot describe a section with a stride in its first
dimension, such as ``a(::2, :)``. Such a section is not rejected, but the library
reads the wrong elements. The rocBLAS and hipBLAS matrix transfer helpers are
the exception, see below. Passing a section relies on the compiler giving the
address of its first element, which ``amdflang`` and ``gfortran`` do.

No overload, Fortran 2008 or Fortran 2018, declares its arrays ``contiguous``.
With ``contiguous``, the compiler would pass a contiguous copy of a section,
made on the host, and that copy breaks three things. A device array faults on a
GPU without XNACK enabled. An asynchronous routine would read the copy after it
is freed. The leading dimension of the whole array no longer applies to it.

The address is that of your array and stays valid as long as the array does.
For an asynchronous routine, such as ``hipMemcpyAsync`` from a host array, keep
the array alive and unchanged until the stream has completed, and give it the
``target`` attribute. Do not pass an expression. The compiler would pass a
temporary copy of it, which disappears when the call returns while the transfer
may still be running.

Allocating and copying device memory
====================================

The Fortran 2003 form holds the device pointer in a ``type(c_ptr)`` and counts
bytes:

.. code-block:: fortran

   use iso_c_binding
   use hipfort
   integer      :: ierr       ! error code
   real, target :: a_h(5,6)   ! host array ('target' is required by c_loc)
   type(c_ptr)  :: a_d        ! device array pointer
   !
   ! real has 4 bytes; the '_c_size_t' suffix writes 4 as an integer(c_size_t)
   ierr = hipMalloc(a_d, size(a_h)*4_c_size_t)
   ierr = hipMemcpy(a_d, c_loc(a_h), size(a_h)*4_c_size_t, &
                    hipMemcpyHostToDevice)

The array overloads take a Fortran array pointer and a shape, and count
elements:

.. code-block:: fortran

   use hipfort
   integer       :: ierr      ! error code
   real          :: a_h(5,6)  ! host array
   real, pointer :: a_d(:,:)  ! device array pointer
   !
   ierr = hipMalloc(a_d, shape(a_h))   ! or hipMalloc(a_d, [5,6])
                                       ! or hipMalloc(a_d, 5, 6)
   ierr = hipMemcpy(a_d, a_h, size(a_h), hipMemcpyHostToDevice)

``hipMalloc`` also has ``mold``, ``source`` and ``dsource`` arguments, like the
``ALLOCATE`` statement. ``mold`` takes the shape of another array and copies
nothing. ``source`` also does a blocking copy to the device:

.. code-block:: fortran

   ierr = hipMalloc(a_d, mold=a_h)     ! shape of a_h, no copy
   ierr = hipMalloc(a_d, source=a_h)   ! shape of a_h, plus a copy from the host

Use ``dsource`` instead of ``source`` when the source array is already on the
device. The pointer starts at 1 in every dimension, whatever the bounds of the
array. Add ``lbounds=lbound(a_h)`` to give it the bounds of ``a_h``.

A few more forms cover explicit lengths, lower bounds, managed and pinned
memory, and freeing:

* ``hipMalloc(a_d, n1, n2, ...)`` takes one length per dimension, as
  ``integer(c_int)`` or ``integer(c_size_t)``.
* ``hipMalloc(a_d, dims=[n1, n2], lbounds=[0, 0])`` sets the lower bounds of the
  pointer. ``dims8`` and ``lbounds8`` are the ``integer(c_int64_t)`` versions.
  ``lbounds`` and ``lbounds8`` also apply to ``mold``, ``source`` and
  ``dsource``.
  Pass exactly one of ``dims``, ``dims8``, ``mold``, ``source`` or ``dsource``.
  Passing none or two of them, or both ``lbounds`` and ``lbounds8``, stops the
  program with ``error stop``.
* ``hipMallocManaged`` and ``hipHostMalloc`` take the same forms, followed by the
  HIP ``flags``. In the forms with lengths, ``flags`` is optional and defaults to
  ``hipMemAttachGlobal`` and ``hipHostMallocDefault``. In the ``dims``,
  ``mold``, ``source`` and ``dsource`` forms it is required, as ``flags=``.
* ``hipFree(a_d)`` and ``hipHostFree(a_d)`` free the memory and nullify the
  pointer. ``hipFree(a_d, only_if_allocated=.true.)`` does nothing when ``a_d``
  is not associated.

A negative length, or a byte count that does not fit a ``c_size_t``, makes
``hipMalloc``, ``hipMallocManaged`` and ``hipHostMalloc`` return
``hipErrorInvalidValue``. When an allocation fails, the pointer is left
unassociated. ``associated(a_d)`` then tells whether the memory exists, and
``hipFree(a_d, only_if_allocated=.true.)`` is safe in a cleanup path. A
zero-size allocation succeeds without allocating memory, so do not rely on
``associated`` for it.

The copy routines count elements, not bytes. This applies to the ``length`` of
``hipMemcpy`` and ``hipMemcpyAsync``, and to the pitches and ``width`` of
``hipMemcpy2D`` and ``hipMemcpy2DAsync`` (``height`` stays a number of rows).
Both sides must have the same element type. Without ``length``, ``hipMemcpy``
and ``hipMemcpyAsync`` copy ``size(dest)`` elements.

``hipHostRegister(a, flags)`` registers a whole host array, and a form with
lengths registers its first elements. ``hipHostGetDevicePointer`` and
``hipHostGetFlags`` take the host array itself.

These array overloads exist for ``logical(c_bool)``, ``integer(c_int)``,
``integer(c_int64_t)``, ``real(c_float)``, ``real(c_double)``,
``complex(c_float_complex)`` and ``complex(c_double_complex)`` arrays of rank 0
to 7.

The vector and matrix transfer helpers of rocBLAS and hipBLAS
(``rocblas_set_vector``, ``hipblasGetMatrix``, their asynchronous forms, ...)
have the same element types. A vector is a scalar or a rank-1 array. A matrix
is a scalar or a rank-1 array, each with an explicit leading dimension, or a
rank-2 array, whose leading dimension is then the distance between its first
two columns. A submatrix such as ``h(1:4, 1:3)`` of ``h(10, 10)`` therefore
has leading dimension 10, and a Get writes only into the section. A section
whose rows are not next to each other, such as ``h(1:8:2, :)``, has no leading
dimension: with more than one row, the helper returns an invalid-size error
instead of copying the wrong elements. The element size that the C routine
takes comes from the array type.

Like the array interfaces of the math libraries, these ``hipMalloc`` and
``hipMemcpy`` overloads only exist when the Fortran 2008 interfaces are enabled.
A build with ``-DHIPFORT_USE_FPOINTER_INTERFACES=OFF`` only has the
``type(c_ptr)`` forms. The allocation routines (``hipMalloc``,
``hipMallocManaged``, ``hipHostMalloc``, ``hipFree``, ``hipHostFree``) and the
``hipHostRegister`` family (``hipHostUnregister``, ``hipHostGetDevicePointer``,
``hipHostGetFlags``) have no assumed-rank form. Their per-rank overloads stay
available with ``-DHIPFORT_ASSUMED_RANK=ON``.

Scalar arguments passed by pointer
==================================

Many C routines take a scalar through a pointer: ``alpha`` and ``beta`` in the
BLAS and sparse libraries, or an output such as a buffer size, a version or a
count. hipFORT has two forms of each such routine under the same name, and the
compiler picks one from the type of the argument.

For a scalar on the host, the usual call passes the Fortran variable, and
hipFORT gives its address to the library:

.. code-block:: fortran

   real(c_double)    :: alpha, beta
   integer(c_size_t) :: buffer_size
   !
   ierr = rocblas_dgemm(handle, transa, transb, m, n, k, alpha, &
                        dA, lda, dB, ldb, beta, dC, ldc)
   ierr = rocsparse_dgemvi_buffer_size(handle, trans, m, n, nnz, buffer_size)

The other form takes the address itself as a ``type(c_ptr)``, as the C API
does. Use it to pass a device address, to pass ``c_null_ptr`` for an output the
C API lets you skip, or to keep calling with ``c_loc``:

.. code-block:: fortran

   real(c_double), target :: alpha, beta
   !
   ierr = rocblas_dgemm(handle, transa, transb, m, n, k, c_loc(alpha), &
                        dA, lda, dB, ldb, c_loc(beta), dC, ldc)

An output the C API lets you skip is an ``optional`` argument of the first form.
For a routine that has such an argument (an ``X_opt`` specific), ``X_`` is not
part of the generic. Omit the argument to skip it instead of passing
``c_null_ptr``, and do not pass ``c_loc`` of it.

When ``X_opt`` is the only specific of the generic, each argument has a single
form. ``hipGraphAddKernelNode``, for example, only takes ``pNodeParams`` as a
``type(hipKernelNodeParams)`` variable, and ``c_loc(params)`` or ``c_null_ptr``
does not compile.

.. _hipfort-device-pointer-mode:

Device pointer mode
-------------------

``alpha``, ``beta`` and a few other scalars are read from host or device memory
depending on the pointer mode of the handle (``rocblas_set_pointer_mode``,
``hipblasSetPointerMode``, ``rocsparse_set_pointer_mode``,
``hipsparseSetPointerMode``). The Fortran-variable form passes the address of the
variable, which is normally in host memory. It is therefore meant for the host
pointer mode, the default. In device pointer mode, pass the device address as a
``type(c_ptr)``:

.. code-block:: fortran

   type(c_ptr) :: d_alpha, d_beta   ! device memory, from hipMalloc
   !
   ierr = rocblas_set_pointer_mode(handle, rocblas_pointer_mode_device)
   ierr = rocblas_dgemm(handle, transa, transb, m, n, k, d_alpha, &
                        dA, lda, dB, ldb, d_beta, dC, ldc)

A few rocSPARSE and hipSPARSE routines take both kinds of scalar, for example
``rocsparse_dcsrgemm_buffer_size``, which reads ``alpha`` and ``beta`` per the
pointer mode but always writes ``buffer_size`` on the host. In device pointer
mode, pass ``alpha`` and ``beta`` as ``type(c_ptr)`` and ``buffer_size`` as the
variable.

The Fortran 2008 array overloads also take ``alpha`` and ``beta`` as
``type(c_ptr)``, through their ``_devptr`` specifics. In device pointer mode,
pass the device addresses and keep the buffers as arrays:

.. code-block:: fortran

   real(c_double), pointer :: dA(:,:), dB(:,:), dC(:,:)   ! from hipMalloc
   !
   ierr = rocblas_dgemm(handle, transa, transb, m, n, k, d_alpha, &
                        dA, lda, dB, ldb, d_beta, dC, ldc)

Device-only scalars
-------------------

hipSOLVER's ``devInfo`` is written by the GPU, so it is always device memory.
So are rocSOLVER's ``info`` and the other single values it writes, such as the
``n_sweeps`` and ``residual`` of the Jacobi solvers or the ``nev`` of the
selective eigensolvers.

* With ``type(c_ptr)`` buffers, pass it as a ``type(c_ptr)``, for example the
  one ``hipMalloc`` returned. There is no Fortran-variable form here, because
  the GPU would write to a host integer.
* With the Fortran 2008 array overloads, pass either an integer on the device,
  such as an ``integer(c_int), pointer`` allocated with ``hipMalloc`` like the
  arrays beside it, or a ``type(c_ptr)``.
* A batched routine writes one ``info`` per batch entry. Pass an
  ``integer(c_int)`` array of ``batch_count`` entries on the device, or its
  ``type(c_ptr)``.

.. note::

   These forms appear as the ``X_typed`` and ``X_devptr`` specifics in the API
   reference. See `Specific procedure names`_.

Assumed-rank interfaces (Fortran 2018)
======================================

The Fortran 2008 array interfaces exist once per rank, so each generic has a
fixed set of ranks. Building hipFORT with ``-DHIPFORT_ASSUMED_RANK=ON`` replaces
those per-rank overloads with a single Fortran 2018 ``dimension(..)`` overload,
which accepts an actual argument of any rank. You can then pass a rank-3 array
to a routine whose per-rank overloads stop at rank 1, such as
``rocblas_saxpy``.

The option is experimental and ``OFF`` by default. It replaces the per-rank
interfaces, and the two cannot be combined. It needs a Fortran 2018 compiler
(hipFORT checks that it accepts ``c_loc()`` of a ``dimension(..)`` argument) and
the Fortran 2008 interfaces. If either is missing, hipFORT warns and falls back
to the per-rank interfaces, or to the ``type(c_ptr)`` interfaces only if the
Fortran 2008 interfaces are off. The build does not fail.

Arrays and sections are passed as with the per-rank interfaces. See
`Passing arrays to the array overloads`_. ``hipMalloc`` keeps its per-rank
overloads either way. ``hipMemcpy``, ``hipMemcpyAsync``, ``hipMemcpy2D`` and
``hipMemcpy2DAsync`` gain assumed-rank forms. The matrix transfer helpers of
rocBLAS and hipBLAS have no rank-2 form without a leading dimension in this
mode. Pass ``lda`` and ``ldb``.

``test/f2018/rocblas/saxpy.f90`` is the one test written for this mode. It
passes a rank-3 array, and it is only registered when the option is on. The
``test/f2008`` programs then also go through the assumed-rank specifics, except
in their calls to the allocation routines and the ``hipHostRegister`` family,
which keep their per-rank overloads. The two ``set_get_matrix_section`` tests
call the rank-2 matrix transfer helpers, so they are not built in this mode.
See the :doc:`rocBLAS examples <../tutorials/rocblas-examples>` for a walkthrough.
