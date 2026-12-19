# Development guide

Open GettingBetter.xcodeproj in Xcode with an iOS 18 or newer SDK. The shared scheme builds the SwiftUI app and GardenUITests. No third-party dependencies or network connection are needed to run the app. The baseline was b94fed1. Keep the bundle ID unchanged for upgrades.

## Data flow

- A single observable Journal loads the versioned Codable Archive through Vault. The UI edits a draft and saves on confirmation. Records have stable UUIDs. Archive stores small, re-encoded JPEGs inline. This trades simple atomic updates for whole-document rewrites. Measure large histories and photo collections before raising the 1024-pixel thumbnail limit or shipping sync.
- The importer reads 17 named legacy fields, including JSON arrays and defaults-native values. It carries forward total counters even if the earlier release already truncated the corresponding logs. It cannot reconstruct previously discarded entries or a pre-reset date that was never recorded. Preserve old enum raw values when changing labels. Add optional fields or a tested migration before advancing the format. A failed open blocks normal writes.
- Growth evaluates local calendar dates for each anniversary. An explicit time uses elapsed seconds for banked time. Earlier date-only runs without seconds retain the legacy day total. Setbacks snapshot the unlocked stage, preserve the previous start, and restart only the visible consecutive clock. Streak-free goals show personal actions and landscape changes.
- Landscape maps the selected goal to one garden. Other goals are linked pots. The menu switches among any number of gardens. Visible companion plots and ornaments are bounded at six and ten respectively. The full collection remains in My Plan. Diorama caches sphere and box geometry and materials, uses collision groups for touch, and uses a display link for motion. Drag turns the island and pinch moves the camera. Low Power Mode reduces animation updates. No AR camera or location permission is used.
- Insights compares five recent ratings with the preceding five. The influence observation requires ten rated urges across at least five calendar dates, five entries per group and a mean difference of at least one. This descriptive rule is not a clinical threshold.
- Exercise guides hold prompts and sources separately from the interaction logic. PublicArt receives only a stage and a visibility flag. See PRIVACY.md for the cloud protocol.

## Reproduce verification

Run these in the repository root. The environment override is useful when the system points at standalone command line tools.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
Tests/run.sh
xcodebuild -scheme GettingBetter -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme GettingBetter -destination 'generic/platform=iOS' -configuration Release CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme GettingBetter -destination 'platform=iOS Simulator,name=iPhone 16e' -parallel-testing-enabled NO test
```

Choose an installed simulator and run UI tests in English. For screenshots set the Debug launch environment variable GARDEN_TEST_DAYS to a number of days or -1 for onboarding. This switches to volatile synthetic data. Remove the variable to resume the local journal. Never use real recovery information for tests.
