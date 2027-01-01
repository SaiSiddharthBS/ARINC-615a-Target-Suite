# ARINC 615A target for VxWorks

[![tests](https://github.com/SaiSiddharthBS/ARINC-615a-Target-Suite/actions/workflows/tests.yml/badge.svg)](https://github.com/SaiSiddharthBS/ARINC-615a-Target-Suite/actions/workflows/tests.yml)
![VxWorks 24.03](https://img.shields.io/badge/VxWorks-24.03-c8102e)
![C++17](https://img.shields.io/badge/C%2B%2B-17-00599c)
![Arm Cortex-A72](https://img.shields.io/badge/Arm-Cortex--A72-0091bd)
[![MPL-2.0](https://img.shields.io/badge/licence-MPL--2.0-555)](LICENSE)

ARINC 615A is the standard way to load software into aircraft computers over a network. This is the aircraft computer's side of it: it answers the data loader, takes the load, checks it, and refuses it if anything is wrong.

It builds as a downloadable kernel module (DKM) for VxWorks 24.03 on 64-bit Arm, and as an ordinary program on macOS and Linux, so nearly all of it can be tested without a board.

## Try it

You need a C++17 compiler, CMake 3.24 or newer, and Python 3. Nothing is downloaded during the build.

```sh
git clone https://github.com/SaiSiddharthBS/ARINC-615a-Target-Suite.git
cd ARINC-615a-Target-Suite
./setup.sh
```

| Command | What it does |
| --- | --- |
| `./setup.sh` | Builds the target and runs every test |
| `./setup.sh rehearse` | Starts a target on your computer, loads it the way a board is loaded, then stops it |
| `./setup.sh run` | Keeps a target running until you press Enter |
| `./setup.sh board <ip>` | Tests a target that is already running, such as a VxWorks board |

## One upload, step by step

```mermaid
sequenceDiagram
    participant L as Data loader
    participant T as Aircraft computer (this code)
    L->>T: Find, broadcast on UDP 1001
    T-->>L: I am ARINC_1
    L->>T: Read ARINC_1.LUI
    T-->>L: Upload accepted
    T->>L: Write ARINC_1.LUS, status 0x0001
    L->>T: Write ARINC_1.LUR, please take demo.LUH
    T->>L: Read demo.LUH, the load header
    T->>L: Read payload.bin, block by block
    Note over T: Compare length, CRC and check value with the header
    alt Everything matches
        T->>L: Write ARINC_1.LUS, 0x0003 completed
    else Anything is wrong
        T->>L: Write ARINC_1.LUS, 0x1003 aborted by the target
    end
```

Everything after Find is a TFTP file transfer. The file's extension says what it means.

| Operation | Files | What happens |
| --- | --- | --- |
| Information | `LCI`, `LCL` | Reports the hardware and software part numbers |
| Upload | `LUI`, `LUR`, `LUS` | Receives an ARINC 665 load, checks it, accepts or refuses it |
| Media defined download | `LND`, `LNR`, `LNS` | Sends the files the loader asks for by name |
| Operator defined download | `LNO`, `LNL`, `LNA`, `LNS` | Sends a list, then the files the operator picks |

## How it is built

```mermaid
flowchart TB
    C["C project<br/>dkm.c"] --> API["C interface<br/>arinc615a_tha_run_file, arinc615a_tha_request_stop"]
    API --> APP["Target application<br/>one task, one event loop"]
    APP --> FIND["Find server"]
    APP --> OPS["Information, upload, downloads"]
    OPS --> H["ARINC 665 load headers<br/>CRCs and hashes"]
    OPS --> TFTP["TFTP client and server"]
    FIND --> ASIO["Boost.Asio, waiting in select()"]
    TFTP --> ASIO
    ASIO --> OS["VxWorks 24.03 kernel, macOS or Linux"]
```

The whole target runs in one task. Starting it blocks that task until another one asks it to stop, so it never takes over the shell or the start-up code.

## From a desktop library to a kernel module

The starting point is [Thomas Vogt's ARINC 615A library](https://git.thomas-vogt.de/avionics/arinc-615a), written in C++23 for desktop computers.

| The library expects | The port uses |
| --- | --- |
| C++23 | C++17, which the VxWorks 24.03 compiler and its library support |
| Qt, spdlog, an external helper library, downloads during the build | None of them. The sources and the Boost headers they need are in this repository |
| `pipe()` to wake the network loop | A loopback socket, because some VxWorks images have no POSIX pipes |
| `poll()` and `socketpair()` | `select()` and a small replacement |
| Read-write locks | Plain mutexes |
| A C++ program | A small C interface, so a C project can start and stop it |

## What it refuses

A load counts as complete only when each file's length and CRC, and its check value when there is one, match the load header. The tests send it:

- a file with one byte changed, and one with the last byte missing
- an empty load header, and a damaged one
- a file name that points outside the upload folder
- Find requests that are too short or have the wrong parameters

Each one is refused, and the next good load still goes through.

The Find check is a fix to the original: it accepted a request with the wrong number of parameters.

## Tests

| Test | What it covers |
| --- | --- |
| Self-test | Message coding and SHA-256. The same function runs on the board |
| Unit tests | The library's own test suite, plus start, stop, restart and hash tests |
| Network transfers | An independent data loader in Python runs every operation over real UDP, with lost packets and bad loads |
| Shipped configuration | The configuration file in this repository starts a working target |
| VxWorks preflight | Compiles the VxWorks-only code against stand-in headers, so a mistake shows up before Workbench |

`./setup.sh` runs them all, and so does GitHub on every push.

## Where it stands

| | |
| --- | --- |
| On macOS and Linux | Every test passes |
| Against the original library's data loader on Windows | 7 of 7 checks passed |
| In Workbench, for VxWorks 24.03 | Builds |
| On a board | The module loads, starts its task and reads its configuration |
| A complete load over a board's own network | **Not confirmed yet** |

[VALIDATION.md](VALIDATION.md) has the versions, the dates and what each check found.

This is engineering work. It is not certified software and must not be used to load real aircraft equipment.

## Build it for VxWorks

You need a licensed Wind River Workbench 4 with the VxWorks 24.03 SDK, and the VSB and BSP that match the image on your board.

1. [START_HERE.md](START_HERE.md): set up the project and run it for the first time
2. [BUILD_OPTIONS.txt](BUILD_OPTIONS.txt): compiler settings and include folders
3. [VXWORKS_TEST_PROCEDURE.md](VXWORKS_TEST_PROCEDURE.md): test it on the board, step by step

## Where things are

| Path | Contents |
| --- | --- |
| `src/lib/arinc_615a` | Protocol, operations and Find server |
| `src/lib/arinc_665` | Load headers and media set files |
| `src/lib/tftp` | TFTP client and server |
| `src/lib/arinc_checksum`, `src/lib/arinc_support` | CRCs, hashes and small utilities |
| `src/app` | The target application and its C interface |
| `src/workbench`, `dkm.c` | Entry points for the VxWorks shell and the kernel module |
| `tests` | All the tests above, and the board test |
| `include` | Boost headers |

[DEPENDENCIES.md](DEPENDENCIES.md) lists what is bundled and why.

## Credits and licence

The ARINC 615A, ARINC 665, TFTP, checksum and helper code, and most of the unit tests, are by Thomas Vogt, under the [Mozilla Public License 2.0](LICENSE). The changed files stay under the same licence. Boost is under the [Boost Software License 1.0](licenses/boost.BSL-1.0.txt). All licence texts are in [`licenses`](licenses).

Ported to VxWorks by [Sai Siddharth B S](https://saisid.me). Hitheshkaranth wrote the board test helpers and the check against the Windows data loader, and fixed several problems that stopped the module loading on VxWorks 24.03.
