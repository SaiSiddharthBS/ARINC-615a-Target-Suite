# Bundled dependencies

The target builds without Git, network access, Qt, spdlog, libxml++, an
external Helper library, or a separate ARINC 645/649 library.

* `src/lib/arinc_665`: the binary file core of Thomas Vogt's ARINC 665 library;
  its tests are in `tests/unit/arinc_665`. MPL-2.0 license included.
* `include/boost`: the Boost 1.88 header tree and license; no compiled Boost
  runtime libraries. All platform branches are retained, including
  Windows/VxWorks. Two Asio headers carry fixes for VxWorks.
* `src/lib/arinc_support` and `src/lib/arinc_checksum`: local sources; required utility
  and CRC/hash functionality is compiled into the project. Historical ARINC
  645 names describe the checksum algorithms, not an external library.

Boost source origin:
https://archives.boost.io/release/1.88.0/source/boost_1_88_0.tar.bz2

Official source SHA256:
`46d9d2c06637b219270877c9e16155cbd015b6dc84349af064c088e9b5b12f7b`

Required development platform: licensed Wind River Workbench 4, VxWorks 24.03
VSB/BSP and its LLVM 17.0.6.1 C++ compiler/library in C++17 mode. The target
source no longer requires `std::format`, `std::span`, concepts, or ranges.
These proprietary components are supplied by the Wind River installation and are
not bundled.
The target image also supplies C++ initialization/exceptions/RTTI, POSIX
threads, sockets, clocks, and file-system services used by the application.
