#!/bin/zsh
# Command Line Tools ship the test macros, but `swift test` doesn't look for them without Xcode.
set -euo pipefail
cd "${0:A:h}/.."
tools="$(xcode-select -p)"
flags=()
[[ -d "$tools/usr/lib/swift/host/plugins/testing" ]] && flags=(-Xswiftc -plugin-path -Xswiftc "$tools/usr/lib/swift/host/plugins/testing")
swift test "${flags[@]}" "$@"
