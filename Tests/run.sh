#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Exercise the same optimized save accessors as device builds.
xcrun swiftc -O -D GARDEN_MODEL_TESTS -target "$(uname -m)-apple-macosx15.0" GettingBetter/Models/*.swift GettingBetter/Theme/PlayfulTheme.swift Tests/main.swift -o "$work/check"
"$work/check"
python3 Tests/catalog.py
