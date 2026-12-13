#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# The stand-alone Apple toolchain ships Swift Testing's macros in a subdirectory.
toolchain="$(xcode-select -p)"
plugin="$toolchain/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [[ -f "$plugin" ]]; then
    exec swift test -Xswiftc -load-plugin-library -Xswiftc "$plugin" "$@"
fi
exec swift test "$@"
