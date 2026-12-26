#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
case "${1:---release}" in
    --quick)   flags=(-Onone -whole-module-optimization) ;;
    --push|--release) flags=(-Onone -whole-module-optimization -D GARDEN_FUZZ Tests/Fuzz.swift) ;;
    --full)    export GARDEN_FUZZ_FULL=1; flags=(-O -D GARDEN_FUZZ -D GARDEN_BENCHMARK Tests/Fuzz.swift) ;;
    *) echo "Usage: $0 [--quick|--push|--release|--full]" >&2; exit 2 ;;
esac
if [[ $# -gt 1 ]]; then echo "Expected one test mode" >&2; exit 2; fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A build phase inherits the iOS SDK. The standalone checks run on the Mac.
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
xcrun --sdk macosx swiftc "${flags[@]}" -D GARDEN_MODEL_TESTS -target "$(uname -m)-apple-macosx15.0" \
    GettingBetter/Models/*.swift GettingBetter/Theme/PlayfulTheme.swift Tests/main.swift -o "$work/check"
TZ=America/Los_Angeles "$work/check"
python3 Tests/catalog.py
