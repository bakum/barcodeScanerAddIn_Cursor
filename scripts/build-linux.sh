#!/usr/bin/env bash
# Build barcodeScanerAddIn .so on Linux (or WSL). Requires: cmake, ninja, g++, uuid-dev, Boost headers.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${1:-$ROOT/build/linux-release}"
: "${BOOST_ROOT:?Set BOOST_ROOT to the directory that contains boost/version.hpp (e.g. /usr/include on Debian/Ubuntu)}"
cmake -S "$ROOT" -B "$BUILD_DIR" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DBOOST_ROOT="$BOOST_ROOT" \
  "${@:2}"
cmake --build "$BUILD_DIR" --parallel "$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)"
echo "Output: $BUILD_DIR/barcodeScanerAddInLin64.so (for Lin32 use a 32-bit toolchain/build image)"
