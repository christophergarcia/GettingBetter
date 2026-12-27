#!/bin/bash
# Build, install in place and open Getting Better with its existing Simulator journal.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
device=${1:-}
if [[ -z "$device" ]]; then
    device=$(xcrun simctl list devices booted -j | python3 -c '
import json, sys
phones = [d["udid"] for devices in json.load(sys.stdin)["devices"].values() for d in devices
          if "iPhone" in d.get("deviceTypeIdentifier", "")]
if len(phones) != 1:
    sys.exit("Pass a Simulator UDID to Tests/review.sh when there is not one booted iPhone.")
print(phones[0])')
fi
xcrun simctl bootstatus "$device" -b
bundle=com.cmgarcia.gettingbetter
derived="$HOME/Library/Caches/app-checks/DerivedData/GettingBetter-Release"
xcodebuild -quiet -scheme GettingBetter -configuration Release -destination "platform=iOS Simulator,id=$device" \
    -derivedDataPath "$derived" ONLY_ACTIVE_ARCH=YES build
app="$derived/Build/Products/Release-iphonesimulator/GettingBetter.app"
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" == "$bundle" ]]
[[ "$(plutil -extract CFBundleDisplayName raw "$app/Info.plist")" == "Getting Better" ]]
[[ -s "$app/ReviewJournal.json" ]]
xcrun simctl install "$device" "$app"
SIMCTL_CHILD_GARDEN_REVIEW_TAB="${REVIEW_TAB:-home}" xcrun simctl launch --terminate-running-process "$device" "$bundle"
if [[ -d "$DEVELOPER_DIR/../Applications/DeviceHub.app" ]]; then
    open "$DEVELOPER_DIR/../Applications/DeviceHub.app"
else
    open "$DEVELOPER_DIR/Applications/Simulator.app"
fi
