# hipfort: Fortran interfaces to HIP and the ROCm libraries

> [!WARNING]
> hipFORT is deprecated. It is maintained through the ROCm 10.x series and removed no earlier than ROCm 11.0.
> From the tech preview of its Fortran bindings (currently targeted for ROCm 10.4), ROCm has its own bindings for HIP, ROCTx and the math libraries
> in `rocm-systems` and `rocm-libraries`, built from source with TheRock,
> one module and one CMake package per library (`use hip`, `use rocblas`, `find_package(rocblas-fortran)`).
> The tarballs and the OS packages carry them from production.
> See the [migration guide](https://rocm.docs.amd.com/projects/hipfort/en/latest/how-to/migration-guide.html).

hipfort provides Fortran interfaces to the HIP runtime and the ROCm libraries:

* **HIP runtime and tooling:** HIP runtime, ROCTx
* **HIP math libraries (`hip*`):** hipBLAS, hipFFT, hipFFTXt, hipRAND, hipSOLVER, hipSPARSE
* **FFTW3-compatible interface:** hipFFTW
* **ROCm math libraries (`roc*`):** rocBLAS, rocFFT, rocRAND, rocSOLVER, rocSPARSE
* **Communication:** RCCL

The interfaces are derived from ROCm 10.2.0. They take `type(c_ptr)` arguments, and
with a Fortran 2008 compiler, hipfort also provides interfaces that take Fortran
arrays directly.

## Documentation

> [!NOTE]
> The documentation is published at [hipfort](https://rocm.docs.amd.com/projects/hipfort/en/latest/index.html), and its sources are in the `docs` folder. To contribute, see [Contribute to ROCm documentation](https://rocm.docs.amd.com/en/latest/contribute/contributing.html).

The main pages:

* [Installing hipfort](https://rocm.docs.amd.com/projects/hipfort/en/develop/install/install.html), including the CMake options, the toolchain files and the tests
* [Using hipfort](https://rocm.docs.amd.com/projects/hipfort/en/develop/how-to/using-hipfort.html): linking with and without CMake, and the supported API of each library
* [The Fortran interfaces](https://rocm.docs.amd.com/projects/hipfort/en/develop/how-to/fortran-interfaces.html): Fortran 2003, Fortran 2008 and the experimental assumed-rank interfaces
* [Using hipfort with OpenMP offload](https://rocm.docs.amd.com/projects/hipfort/en/develop/how-to/openmp-offload.html)

## Build and test hipfort from source

You need `git`, `cmake`, HIP, a Fortran compiler and the matching C compiler. The
recommended compilers are `amdflang` and `amdclang`, the LLVM Flang and Clang shipped
with ROCm. `gfortran` and `gcc`, and the HPE Cray compiler wrappers `ftn` and `cc`,
are also supported. To build, install and test hipfort:

```shell
git clone https://github.com/ROCm/hipfort.git
cd hipfort
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/tmp/hipfort -DHIPFORT_BUILD_NVPTX=OFF -DBUILD_TESTING=ON
cmake --build build
cmake --install build
ctest --test-dir build
```

The tests need an AMD GPU and the libraries listed above, from your ROCm installation.

## Using hipfort with CMake

hipfort exports one CMake target per library, such as `hipfort::hip`, `hipfort::rocblas`
and `hipfort::hipblas`:

```cmake
# C is required by the CMake package of HIP, which finds Threads.
project(my_app LANGUAGES Fortran C)

find_package(hipfort REQUIRED COMPONENTS hip hipblas)
add_executable(my_app main.f08)
target_link_libraries(my_app PRIVATE hipfort::hipblas hipfort::hip)
```

List each library you use as a `COMPONENTS` entry. On Linux, also link with
`-Wl,--gc-sections` to keep only the wrappers you call. See
[Using hipfort](https://rocm.docs.amd.com/projects/hipfort/en/develop/how-to/using-hipfort.html) for the details and for building without CMake.

If you run into problems, [open an issue](https://github.com/ROCm/hipfort/issues).

## License

hipfort is licensed under the MIT license. See [LICENSE](LICENSE).
