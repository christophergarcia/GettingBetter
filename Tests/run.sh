#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A build phase inherits the iOS SDK. The standalone checks run on the Mac.
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
xcrun --sdk macosx swiftc -O -D GARDEN_MODEL_TESTS -target "$(uname -m)-apple-macosx15.0" \
    GettingBetter/Models/*.swift GettingBetter/Theme/PlayfulTheme.swift Tests/Fuzz.swift Tests/main.swift -o "$work/check"
TZ=America/Los_Angeles "$work/check"
python3 Tests/catalog.py
