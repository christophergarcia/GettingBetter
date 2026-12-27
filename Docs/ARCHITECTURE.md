# Development guide

Open GettingBetter.xcodeproj in Xcode with an iOS 18 or newer SDK. The shared scheme builds the SwiftUI app and GardenUITests. No third-party dependencies or network connection are needed to run the app. The baseline was b94fed1. Keep the bundle ID unchanged for upgrades.

## Data flow

- A single observable Journal loads the versioned Codable Archive through Vault. The UI edits a draft and saves on confirmation. Records have stable UUIDs. Archive stores small, re-encoded JPEGs inline. This trades simple atomic updates for whole-document rewrites. Measure large histories and photo collections before raising the 1024-pixel thumbnail limit or shipping sync. Encoding and writing happen on a background queue, one write at a time, always with the newest snapshot. Call Journal.flush() wherever the file must be up to date before continuing. The app does this when it leaves the foreground, before sync, and before another journal replaces this one.
- The importer reads 17 named legacy fields, including JSON arrays and defaults-native values. It carries forward total counters even if the earlier release already truncated the corresponding logs. It cannot reconstruct previously discarded entries or a pre-reset date that was never recorded. Preserve old enum raw values when changing labels. Add optional fields or a tested migration before advancing the format. A failed open blocks normal writes.
- Growth evaluates local calendar dates for each anniversary. An explicit time uses elapsed seconds for banked time. Earlier date-only runs without seconds retain the legacy day total. Setbacks snapshot the unlocked stage, preserve the previous start, and restart only the visible consecutive clock. Streak-free goals show personal actions and landscape changes.
- HomeSpace is a device preference stored in the vault’s UserDefaults. Garden and Wilderness use the same stage and tending count. Minimal skips the 3D scene and hides timed milestones for streak-free goals. Switching spaces never updates the journal revision.
- Minimal builds a RecoveryTimeline snapshot off the main thread. Its range uses the same start as the milestone collection, retaining banked progress through restarts. It groups the active goal’s memories, reached milestones and [offline world events](WORLD_MOMENTS.md) by local calendar day. The horizontal scale counts calendar days across clock changes. The line rises once per marked day. Scrubbing chooses the nearest marked day, preferring memories on shared dates. Previous and next visit every entry. The graph and selection stay out of the saved journal and share cards.
- Landscape maps the selected goal to one scene. Other goals are linked pots in Garden and pines in Wilderness. The menu switches among any number of journeys. Visible companion plots and ornaments are bounded at six and ten respectively. The full collection remains in My Plan. Diorama merges every part that never moves into one mesh per parent, colored from a small palette texture. Use `part` for those and `piece` for anything that animates, appears or disappears on its own. Create the pieces for a reaction with the garden, because making them during a tap drops a frame. Diorama uses collision groups for touch and a display link for motion. Drag turns the island and pinch moves the camera. Low Power Mode reduces animation updates. No AR camera or location permission is used.
- Insights compares mood ratings from the last seven calendar days with the preceding seven calendar days. The influence observation requires ten rated urges across at least five calendar dates, five entries per group and a mean difference of at least one. This descriptive rule is not a clinical threshold.
- Exercise guides hold prompts and sources separately from the interaction logic. PublicArt receives only a space, a stage and a visibility flag. See PRIVACY.md for the cloud protocol.

## Reproduce verification

Run these in the repository root. The environment override is useful when the system points at standalone command line tools.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
Tests/run.sh
xcodebuild -scheme GettingBetter -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme GettingBetter -destination 'generic/platform=iOS' -configuration Release CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme GettingBetter -configuration Release -destination 'platform=iOS Simulator,name=iPhone 16e' -parallel-testing-enabled NO test
```

Choose an installed simulator and run UI tests in English. For screenshots set the Debug launch environment variable GARDEN_TEST_DAYS to a number of days or -1 for onboarding. This switches to volatile synthetic data. On Simulator, add `GARDEN_TEST_SPACE` with `garden`, `wilderness` or `minimal` to preview the home screen. With these previews you can set `GARDEN_TEST_SEASON` to 0 through 3 for winter through fall and `GARDEN_TEST_HOUR` to a local hour to preview the sky. Remove the variable to resume the local journal. Never use real recovery information for tests.

## Replaying randomized tests

Each build runs `Tests/run.sh --quick` before Sources. The independent macOS harness compiles just the regular model checks and validates both translation catalogs. The optimized push suite adds 100,000 randomized logic cases and 40 sequences of 25 journal operations in temporary storage.

Each pass prints a seed. Replay a model failure with the reported seed, for example

    GARDEN_FUZZ_SEED=20261224 Tests/run.sh --push

The model tests exercise milestone boundaries in six time zones, restarts, reminders, Insights, counters and archive round trips. A subset of reminder cases combines tracking modes and duplicate goals, then checks that the merged schedule keeps the earliest 60 distinct dates from the individual schedules. The journal sequences compare edits, deletions and reloads against an independent list of goals. Test directories and record IDs stay unique on replay.

The UI suite shuffles navigation, swipes, mood selection, saves and cancellations in each of the three spaces. Each space uses a separate in-memory journal. Set `GARDEN_TEST_SPACE=minimal`, `GARDEN_TEST_DAYS=370` and `GARDEN_TEST_MOMENTS=sample` to preview dated memories and a second, streak-free goal. To replay a UI seed on an available iPhone simulator, replace DEVICE_ID with its UDID and run

    TEST_RUNNER_GARDEN_FUZZ_SEED=20261224 xcodebuild -scheme GettingBetter -configuration Release \
      -destination 'platform=iOS Simulator,id=DEVICE_ID' -parallel-testing-enabled NO \
      -only-testing:GardenUITests/GardenTests/testSeededJourneys test

When a case fails, keep its seed and reduce the inputs to the smallest repeatable example. Add that example to the fixed tests before correcting the app, then rerun the original seed and a fresh one.

## Scrolling checks

The Release UI suite measures scroll and deceleration intervals and app CPU time for repeated up and down swipes. To run just the scrolling and navigation checks on a booted iPhone simulator, use its UDID in place of DEVICE_ID.

```sh
xcodebuild -scheme GettingBetter -configuration Release \
  -destination 'platform=iOS Simulator,id=DEVICE_ID' -parallel-testing-enabled NO test \
  -only-testing:GardenUITests/GardenTests/testGardenSizeWithoutKeepsakes \
  -only-testing:GardenUITests/GardenTests/testGardenScrolling \
  -only-testing:GardenUITests/GardenTests/testPlanScrolling \
  -only-testing:GardenUITests/GardenTests/testCheckInScrolling \
  -only-testing:GardenUITests/GardenTests/testLongJournalNavigation \
  -only-testing:GardenUITests/GardenTests/testDedicationOnlyAtBottom
```

Run `testGardenSizeWithoutKeepsakes` on the iPhone Duo primary display on iOS 27. With Check-in as the last action, minimizing the navigation bar used to resize the garden during a swipe. The standard iPhone 17 simulator kept the same height even before the fix.

Use the same simulator, runtime and build configuration on both revisions. Compare CPU per swipe pair in the test reports and check that the gestures cover a similar distance. The scroll signpost measures elapsed time. Use Instruments on a physical device for actual animation hitches and display cadence.

### GitHub Actions

The [iOS workflow](../.github/workflows/ios.yml) runs on pushes and pull requests. [Tests/ci.py](../Tests/ci.py) splits the functional UI and accessibility tests across two Macs. Each runner checks its count against the compiled test list. New tests join automatically unless named as a benchmark. One Mac also runs 100,040 seeded cases and builds for an unsigned device. A separate job checks the product page in Chrome. Failed simulator bundles are available for seven days.

For a local replay use `Tests/verify.sh --push` and `python Tests/check_web.py --push`. Both use seed 20261224 by default. The push suite retains repeated gestures and checks their results. Before shipping, run both commands without `--push` to add the optimized journal save workload, startup and memory budgets, scroll measurements, scene complexity, frame times and browser performance checks. The local release command clears timing overrides.

### 120 frames a second

120 fps leaves 8.3 ms for each frame. The tests ending in `At120` fail if the main thread needs longer while a screen scrolls or an animation plays, and `testGardenStaysLightToDraw` limits how much the garden draws. `testSpacesAt120` rotates and zooms the full retreat, checks its model and triangle limits, and measures first and repeated scrolling in Wilderness and Minimal. These checks run with the rest of the UI suite. Run them in Release, one at a time, with the Mac otherwise idle.

`FrameBudget` moves the screen from inside the app, because XCUITest reads the whole screen on the main thread around each gesture and that costs more than the work being measured. It is only compiled for Simulator and for the iPhone test below. Push checks exclude dedicated benchmarks. Set `TEST_RUNNER_GARDEN_SKIP_TIMING=1` for functional gestures without timing in individual test runs on a shared Mac.

The first scroll of a List can take one or two frames of about 10 ms while SwiftUI creates its rows, even with plain text rows. The tests record that as an expected failure and hold every later scroll to 8.3 ms.

Simulator draws 60 frames a second with the Mac's processor, so passing here doesn't prove 120 fps on an iPhone. Confirm that on a ProMotion iPhone, unlocked and with Low Power Mode off:

```sh
DEVELOPMENT_TEAM=TEAM_ID Tests/device.sh DEVICE_UDID
```

This installs a separate app called Garden Test, which opens each screen, moves it, prints the frame rates and is then removed. It has its own bundle ID, no iCloud and only synthetic data, so it can't reach a real journal. The script stops if the build isn't isolated. A free developer account allows three installed apps, so one slot has to be free.

For manual review in Simulator, set both `GARDEN_TEST_DAYS=3000` and `GARDEN_TEST_SCROLL=1`. This loads 3,000 synthetic check-ins and 120 keepsakes including 40 photos. Try the first fast swipe, repeated reversals, returning from other tabs, and a tap on the cottage after stopping. Check that photos keep their space as they load, the garden stays visible during the drag, and the dedication still takes a second swipe at the end.
