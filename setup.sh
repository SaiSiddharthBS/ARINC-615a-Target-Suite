#!/usr/bin/env bash
# Build, test and run the ARINC 615A target on macOS or Linux.
#
#   ./setup.sh                  build it and run every test
#   ./setup.sh rehearse         start a target here, load it like a board, stop it
#   ./setup.sh run              keep a target running here until you press Enter
#   ./setup.sh board <ip> ...   test a target that is already running, such as a VxWorks board
#
# `run` and `rehearse` listen on UDP 11001 (Find) and 10059 (TFTP), which need no
# administrator rights. A board uses the standard ports, 1001 and 59.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build="${ARINC_BUILD_DIR:-$root/build}"
runner="$build/arinc_host_runner"
find_port="${ARINC_FIND_PORT:-11001}"
tftp_port="${ARINC_TFTP_PORT:-10059}"

die() { echo "setup.sh: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null || die "$1 is missing. macOS: xcode-select --install && brew install cmake python. Ubuntu: sudo apt install g++ cmake python3"; }

compile() {
  need cmake; need python3; need c++
  cmake -S "$root" -B "$build" -DCMAKE_BUILD_TYPE="${ARINC_BUILD_TYPE:-Release}" >/dev/null
  cmake --build "$build" --parallel "${ARINC_JOBS:-$(getconf _NPROCESSORS_ONLN)}"
}

# Writes the test files and a configuration that uses the ports above.
prepare() {
  [ -x "$runner" ] || compile
  "$runner" --prepare "$1" >/dev/null
  sed -e "s/\"port\": 59,/\"port\": $tftp_port,/" -e "s/\"find_port\": 1001/\"find_port\": $find_port/" "$1/test-config.json" > "$1/local.json"
}

board() { python3 -B "$root/tests/vxworks_target_test.py" --target "$@"; }

rehearse() {
  local work pid status=0
  work="$(mktemp -d)"
  prepare "$work"
  mkfifo "$work/stop"
  "$runner" "$work/local.json" < "$work/stop" > "$work/target.log" 2>&1 &
  pid=$!
  exec 3> "$work/stop"
  board 127.0.0.1 --find-port "$find_port" --tftp-port "$tftp_port" --soak 20 || status=1
  "$runner" --verify "$work" || status=1
  echo stop >&3; exec 3>&-
  wait "$pid" || status=1
  [ "$status" = 0 ] || die "rehearsal failed; the target's log is $work/target.log"
  rm -rf "$work"
  echo "Rehearsal passed, and the target stopped cleanly."
}

run() {
  local work="${ARINC_ROOT:-$build/target}"
  prepare "$work"
  echo "Target ARINC_1 is running: Find on UDP $find_port, TFTP on UDP $tftp_port, files in $work"
  echo "From another terminal: ./setup.sh board 127.0.0.1 --find-port $find_port --tftp-port $tftp_port"
  echo "Press Enter to stop."
  "$runner" "$work/local.json"
}

case "${1:-test}" in
  test)     compile; ctest --test-dir "$build" --output-on-failure --parallel 3 ;;
  rehearse) rehearse ;;
  run)      run ;;
  board)    shift; [ $# -ge 1 ] || die "usage: ./setup.sh board <ip>"; need python3; board "$@" ;;
  *)        sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
