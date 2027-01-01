# Validation record

What was checked, where, and what is still open. A result holds only for the
versions named beside it.

## Still open

A complete load over a board's own network. On a board, the module has loaded,
started its task and read its configuration. Until the procedure in
[VXWORKS_TEST_PROCEDURE.md](VXWORKS_TEST_PROCEDURE.md) has been run from end to
end, do not call the port board validated.

## 1 January 2027: computer tests

Run from a clean copy of this repository.

| Check | macOS 15.7, Apple clang 17 | Ubuntu 24.04, GCC 13.3 |
| --- | --- | --- |
| Self-test: codecs and SHA-256 | pass | pass |
| Unit tests | 229 of 229 cases, 1,706 assertions | pass |
| Network transfers | pass | pass |
| Shipped configuration, Find and Information | pass | pass |
| VxWorks preflight | 129 of 129 files clean | pass |
| `./setup.sh rehearse`, with 20 repeated uploads and downloads | 9 of 9 checks | 9 of 9 checks |

The first four also pass on macOS in a build with AddressSanitizer and
UndefinedBehaviorSanitizer, which stop the program at the first memory error or
undefined operation.

The preflight compiles the VxWorks-only code against stand-in headers. It finds
mistakes early, but it is not a Workbench build. See
[its README](tests/vxworks_preflight/README.md).

## September 2026: against another data loader

`tests/cli_acceptance.ps1` drives `arinc_615a_operation`, the Windows data
loader from the original library, against the target running on Linux (WSL). All
7 checks passed: Find, Information, both kinds of download with the payload
compared byte for byte, and an upload of an ARINC 665 media set that the target
then verified.

A debug build of that loader could hang when it exits.
`tests/cli/arinc_615a_operation-exit-hang.patch` fixes it. Without the patch 5
of 5 runs hung, and with it none of 5 did.

## What the tests found and fixed

- A Find request with the wrong number of parameters was accepted, and so was
  one whose parameter was not empty. Each is now refused, and the next valid
  request is answered.
- An upload no longer continues after an empty load header.
- File names that would leave the upload folder are refused before the file
  system is touched.
- The length, the CRC and the optional check value of a stored file are compared
  with the load header.
- A status message is no longer replaced while it is being sent. An upload that
  was refused quickly could trip an assertion there.
- A finished operation cancels its timer before it calls code that may release
  it.
- A missing configuration file returns an error. It used to start a target with
  nothing enabled.
- Asio no longer needs `pipe()`, `poll()` or `socketpair()`, and the statistics
  use `std::mutex`, because some VxWorks images have none of these or no
  `pthread_rwlock`.
