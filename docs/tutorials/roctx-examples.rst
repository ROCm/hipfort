.. meta::
  :description: ROCTx examples written with the hipFORT Fortran interfaces, with marks, nested ranges, start/stop ranges and thread names
  :keywords: hipFORT, ROCm, ROCTx, rocprofiler-sdk, rocprofv3, profiling, markers, ranges, tracing, Fortran, examples, tutorials

**************
ROCTx examples
**************

ROCTx is the annotation API of the ROCm profiler, rocprofiler-sdk. A program
calls it to mark events and to open and close named ranges around parts of the
code. A profiler records these annotations next to the HIP calls and kernels it
traces. This page walks through one program that uses each kind of annotation.

Using ROCTx from hipFORT
========================

The interfaces are in the ``hipfort_roctx`` module, and the library to link is
``-lrocprofiler-sdk-roctx``. The example program of this page is the Fortran
2003 ``test/f2003/roctx/main.f03``. It calls a small HIP C++ file that launches
a kernel, so it is only built when CMake finds a HIP compiler.
:ref:`hipfort-examples` covers the rest of the build.

With rocprofv3, the ``--marker-trace`` option collects the ROCTx annotations:

.. code-block:: shell

   rocprofv3 --marker-trace -- ./my_program

Passing strings
===============

The routines that take a message or a name accept it in two forms. The first is
a ``type(c_ptr)``, as in the C API, for example ``c_loc`` of a
``character(kind=c_char)`` array. The second is a ``character(kind=c_char)``
string, which hipFORT passes by address without copying it. In both cases the
string goes to C as is, so you append ``c_null_char`` yourself:

.. code-block:: fortran

   character(kind=c_char, len=*), parameter :: zone = c_char_"zone"//c_null_char
   character(kind=c_char), target :: msg(5) = ["h", "o", "s", "t", c_null_char]

   ret = roctxRangePush(c_loc(msg))
   ret = roctxRangePush("launch"//c_null_char)
   ret = roctxRangePush(zone)

A string without the terminating ``c_null_char`` makes ROCTx read past its end.

Marks
=====

``roctxMark`` records a single event with a message. It is a subroutine and
returns nothing. The program marks its start:

.. code-block:: fortran

   call roctxMark("start"//c_null_char)

Nested ranges
=============

``roctxRangePush`` opens a range and ``roctxRangePop`` closes the most recent
one. The ranges form a stack that belongs to the calling CPU thread. The push
returns the level of the new range, counted from 0, and the pop returns the
level of the range it closed, or a negative value when no range is open.

The program opens three nested ranges, one with each string form above, and
checks that they start at levels 0, 1 and 2. It launches the kernel and
synchronizes inside the innermost range, then pops the three ranges and checks
that the levels come back as 2, 1 and 0. These checks do not need a profiler,
so the program also runs as a plain test.

Start/stop ranges
=================

``roctxRangeStart`` opens a range that is not tied to the stack. It returns an
identifier of kind ``c_int64_t``, which you give to ``roctxRangeStop`` to close
the range. Such a range can be started in one thread and stopped in another.
The program opens the range ``zone`` before the nested ranges and closes it at
the end:

.. code-block:: fortran

   integer(c_int64_t) :: id

   id = roctxRangeStart(zone)
   ! ...
   call roctxRangeStop(id)

Naming the thread
=================

``roctxNameOsThread`` asks the profiler to show the current CPU thread under a
given name. ROCTx does not rename the thread itself, and support depends on the
tool. A nonzero return value means that the tool failed or does not support the
request. The program names its thread ``main`` and does not check the result.

``roctxNameHipDevice``, ``roctxNameHipStream`` and ``roctxNameHsaAgent`` name a
device, a stream and an HSA agent the same way. The module also has
``roctxProfilerPause``, ``roctxProfilerResume`` and ``roctxGetThreadId``.
``main.f03`` calls none of these six routines. They are all called in
``test/f2003/roctx/roctx_variants.f03``, which needs no HIP compiler.

The full program
================

.. literalinclude:: ../../test/f2003/roctx/main.f03
   :language: fortran
   :start-at: program fortran_hip

The kernel launched by ``launch`` is empty. It is in
``test/f2003/roctx/hip_implementation.cpp``:

.. literalinclude:: ../../test/f2003/roctx/hip_implementation.cpp
   :language: cpp
   :start-at: #include <hip/hip_runtime.h>
