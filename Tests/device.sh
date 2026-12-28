#!/bin/bash
# Measure real frame rates on an iPhone: DEVELOPMENT_TEAM=TEAM_ID Tests/device.sh DEVICE_UDID
#
# Installs a separate app, "Garden Test", with its own bundle ID and no iCloud. iOS keeps its storage apart
# from Getting Better's, and it only ever shows synthetic data. It's removed again afterwards.
# A free developer account needs one of its three app slots free. BUILD_ONLY=1 stops before installing.
set -eu
device=${1:?Usage: DEVELOPMENT_TEAM=TEAM_ID Tests/device.sh DEVICE_UDID}
team=${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to your Apple developer team ID}
real=com.cmgarcia.gettingbetter
test=$real.smoothtest
cd "$(dirname "$0")/.."
work=${WORK:-$(mktemp -d)}
[ -n "${WORK:-}" ] || trap 'rm -rf "$work"' EXIT

# Work on a copy, so the real project can never build or install the test app.
rsync -a --delete --exclude build --exclude build-device --exclude .git ./ "$work/source/"
project="$work/source/GettingBetter.xcodeproj/project.pbxproj"
sed -i '' -e "s/PRODUCT_BUNDLE_IDENTIFIER = $real;/PRODUCT_BUNDLE_IDENTIFIER = $test;/" \
    -e "s/PRODUCT_BUNDLE_IDENTIFIER = $real.GardenWidget;/PRODUCT_BUNDLE_IDENTIFIER = $test.GardenWidget;/" \
    -e '/CODE_SIGN_ENTITLEMENTS/d' "$project"
plutil -replace CFBundleDisplayName -string "Garden Test" "$work/source/GettingBetter/Info.plist"

if ! (cd "$work/source" && xcodebuild -project GettingBetter.xcodeproj -scheme GettingBetter -configuration Release \
    -destination "${DESTINATION:-id=$device}" -derivedDataPath "$work/derived" -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="$team" SWIFT_ACTIVE_COMPILATION_CONDITIONS="LOCAL_ONLY GARDEN_DEVICE_TEST" build) > "$work/build.log" 2>&1
then
    grep -E "error:" "$work/build.log" | sort -u
    exit 1
fi
app=$(find "$work/derived/Build/Products" -maxdepth 2 -name GettingBetter.app)

# Refuse to install anything that could replace the real app or reach its data.
stop() { echo "Not installing: $1"; exit 1; }
[ "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$test" ] || stop "wrong bundle ID"
codesign -d --entitlements - --xml "$app" > "$work/entitlements" 2>/dev/null
if grep -qiE "icloud|ubiquity|application-groups" "$work/entitlements"; then stop "it has shared storage"; fi
if strings - "$app/GettingBetter" | grep -q "iCloud.$real"; then stop "it knows the iCloud container"; fi
if otool -L "$app/GettingBetter" | grep -q CloudKit; then stop "it links CloudKit"; fi
strings - "$app/GettingBetter" | grep -q "Garden drew\|garden drew" || stop "it isn't the test build"
echo "Isolated: $test, no iCloud, no shared storage"
[ -z "${BUILD_ONLY:-}" ] || exit 0

xcrun devicectl device install app --device "$device" "$app"
trap 'xcrun devicectl device uninstall app --device "$device" "$test" || true; [ -n "${WORK:-}" ] || rm -rf "$work"' EXIT
xcrun devicectl device process launch --device "$device" --terminate-existing --console "$test" > "$work/run.log" 2>&1 &
launch=$!
for _ in $(seq 1 180); do
    if grep -q "^DONE" "$work/run.log" || ! kill -0 $launch 2>/dev/null; then break; fi
    sleep 1
done
kill $launch 2>/dev/null || true
grep -E "^(START|FRAMES|DONE)" "$work/run.log" || cat "$work/run.log"
grep -q "^DONE" "$work/run.log" || { echo "The run didn't finish"; exit 1; }
if grep "^FRAMES" "$work/run.log" | grep -vq " 0 late"; then echo "Some screens missed frames"; exit 1; fi
