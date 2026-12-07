#!/usr/bin/env bash
# Configure, build and test the project (Linux / macOS / Git Bash).
set -euo pipefail

cd "$(dirname "$0")"

BUILD_DIR="${BUILD_DIR:-build}"
CONFIG="${CONFIG:-Release}"

echo "== Configure =="
cmake -S . -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE="$CONFIG"

echo "== Build =="
cmake --build "$BUILD_DIR" --config "$CONFIG" --parallel

echo "== Test =="
ctest --test-dir "$BUILD_DIR" -C "$CONFIG" --output-on-failure

echo "== Run hello =="
HELLO="$BUILD_DIR/bin/hello"
[ -x "$HELLO" ] || HELLO="$BUILD_DIR/bin/hello.exe"
"$HELLO"

echo "CI PASSED"
