# hipfort tests

The test programs are grouped by Fortran standard in `f2003/`, `f2008/` and
`f2018/`, plus `openmp/`. Each subdirectory holds one directory per library it
tests. `f2003/` and `f2008/` also have `vecadd/`, which pairs a Fortran driver
with a HIP C++ kernel. Tests are registered in `CMakeLists.txt` and run through CTest.

Sources use the extension matching their standard, `.f03` and `.f08`, except
`f2018/` and `openmp/`, which use `.f90`. No Fortran driver recognizes a `.f18`
suffix without compiler-dependent flags.

Build and run them the usual way:

```bash
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build -j
cd build && ctest --output-on-failure
```

The `f2018/` tests are only registered when the experimental assumed-rank
interfaces are enabled with `-DHIPFORT_ASSUMED_RANK=ON`.

Besides the per-library programs, `CMakeLists.txt` also registers the
`find_package(hipfort)` install regression test (`find_package/`) and the
`check_line_length.sh` source lint.

Two more test groups are gated as well. The per-library symbol tests
(`f2003/<lib>/test_<lib>.F03`, generated files that reference every `bind(c)`
routine of a library) and the shared-link checks are enabled with
`-DHIPFORT_EXTENDED_TESTS=ON`, off by default. They need a complete ROCm install
and turn a missing symbol into a build error. `-DHIPFORT_ROCM_LIB_DIR=` and
`-DHIPFORT_CUDA_LIB_DIR=` override the runtime library directories they link
against.

The `openmp/` tests need OpenMP offload, so they are only built with LLVM Flang
(`amdflang`). Other toolchains skip them silently. The two `rocsolver_zhegvdx`
tests also need a host LAPACK for the reference result. Under LLVM Flang, a
missing GPU or LAPACK skips the tests with a message. The offload target is the
first GPU that `rocm_agent_enumerator` reports. Override it with
`-DHIPFORT_OFFLOAD_ARCH=gfxNNN`.

## check_compilers.sh

Fortran `.mod` files are not portable between compilers, and `HIPFORT_ASSUMED_RANK`
changes which interfaces are compiled, so each combination needs its own build.
`check_compilers.sh` does that for every compiler it finds, using the toolchain
files in `cmake/toolchains`:

```bash
bash test/check_compilers.sh                  # every compiler found, both variants
bash test/check_compilers.sh gnu amdflang     # only these toolchains
bash test/check_compilers.sh --build-only     # skip ctest, no GPU needed
bash test/check_compilers.sh --no-assumed-rank
BUILD_ROOT=/tmp/hf bash test/check_compilers.sh
```

Compilers that are not installed are skipped, and the run degrades to build-only
when no GPU is visible. It exits non-zero if any available configuration fails.
Builds land in `build/compilers/<label>` with a log per configuration.

This is the local equivalent of the CI compiler matrix, so a CI failure can be
reproduced without going through Jenkins.
