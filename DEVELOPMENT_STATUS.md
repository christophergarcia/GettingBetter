# Getting Better • development status

Local branch main. Original MIT license, com.cmgarcia.gettingbetter, iOS 18 minimum and iPad target retained. Baseline b94fed1 used five tabs, defaults, capped histories, a seeded goal, drops and a 2D garden. The baseline built with Combine warnings.

- [x] 1. Versioned file and verified migration. Synthetic fixtures cover all 17 defaults, corruption, repeat opening, original dates and records.
- [x] 2. Interactive RealityKit cottage. Inspected rotation, zoom and watering on simulator.
- [x] 3. Calendar growth and permanent discoveries, goal plots, photo keepsakes and remembrance. Tested thresholds, DST, leap dates, minutes, setbacks and multi-decade histories. Inspected seed through 20+ years and added anniversary lights.
- [x] 4. Four tabs, onboarding, tracking options and plans. Tested creation, cottage tap and a rose in My Plan and Garden.
- [x] 5. Skippable check-ins, chart, calendar and gated observations. Two quick ratings and history lookup took 15.3 seconds in a simulator test.
- [x] 6. Twelve exercises and one-tap support. Simulator walkthrough saved each exercise. US and Kern contacts reviewed in [Evidence](Docs/EVIDENCE.md).
- [x] 7. Celebration replay, card preview, PNG export, native sharing and local reminders. Inspected card preview with synthetic history.
- [x] 8. App lock, switcher cover, protected export source, deletion, private CloudKit option, accessibility and localization. Tested local round trip, deletion, sync revision decisions and 324 bilingual keys. Inspected Spanish Duo primary display and large-text dark mode on iPhone 16e.
- [x] 9. README, website, [CI workflow](.github/workflows/ios.yml), [release drafts](Docs/RELEASE.md), contributor and development guides. Inspected mobile and desktop website layouts and simulator screenshots.

## Verification and remaining release gates

December 19, 2026, Xcode 27.3. Generic iOS simulator and unsigned generic iOS Release builds passed without project compiler warnings. Xcode emits a skipped App Intents metadata warning. Tests/run.sh passed. All 7 UI tests passed in 134.4 seconds with synthetic data on iPhone 16e running iOS 26.5, with additional iOS 27.2 captures on iPhone 17 Pro Max and Duo.

- [ ] Sign and provision, validate the private CloudKit database between devices including conflicts and removal. Review whole-archive performance with many photos.
- [ ] Verify physical frame rate, authentication, preview concealment, notifications, full export and share destinations, iOS 18 and additional Duo configurations. Complete VoiceOver, increased contrast and Reduce Motion walkthroughs.
- [ ] Obtain qualified clinical and Spanish review and follow the [release checklist](Docs/RELEASE.md). Nothing published or pushed.

## Device follow-up • December 19, 2026

Build 3 crashed during the first journey save. Both device reports and the pre-fix optimized model test failed in Journal’s observation accessor. Replaced the reentrant revision update with a completed snapshot and one write for the goal and onboarding state. Tests/run.sh now uses Swift optimization and checks first save, edits and revision preservation. Both the original reproducer and the expanded test suite passed. A separate Release XCTest on a fresh iPhone Duo simulator selected a past date, saved, watered and relaunched. The persisted fixture matched the selected date and contained one goal and one watering. Local-only development build 4 was installed in place and verified in the device app list. Real phone save confirmation remains open. The development profile does not include CloudKit.

## Smoothness • December 21, 2026

Version 1.2, build 14. Static garden parts are merged into fewer models, the journal saves on a background queue, and long screens build their rows as they appear. The UI suite now has 8 performance tests that fail when the main thread needs more than 8.3 ms for a frame, the time available at 120 fps. They pass in Simulator with 3,000 check-ins and 120 keepsakes. The first scroll of a List can still take one or two frames of about 10 ms.

- [ ] Run `Tests/device.sh` on a ProMotion iPhone. 120 fps on a physical phone is not confirmed yet.

## Release checks for 1.2 (14) • December 22, 2026

The optimized model and catalog checks passed. With 3,000 synthetic check-ins and 40 photos, a journal update occupied the main thread for a median of 0.018 ms across nine saves, down from 12.48 ms on build 13. The measurement excludes waiting for the background write. The test flushed each save and verified the final archive.

All 18 functional UI tests passed on an iPhone 17 simulator running iOS 27.2. Settings and Check-in exceeded the frame budget during a simultaneous screen recording. With recording stopped, all eight Release performance tests passed. Of 3,722 measured frames, two exceeded 8.3 ms on the first scroll of a list, with a peak of 9.4 ms. Both were expected failures. No frames were late. The physical benchmark still needs a free development app slot for Garden Test.

The same Release scrolling tests ran on both builds with the same synthetic fixtures. Each value is mean app CPU time for three up-and-down swipe pairs in Simulator, expressed per pair. The measured gesture durations were within 1% across builds. My Plan varied the most across repetitions.

| Screen | Build 13 | Build 14 |
| --- | ---: | ---: |
| Garden | 1.765 s | 0.718 s |
| My Plan | 1.079 s | 0.752 s |
| Check-in | 0.324 s | 0.203 s |

## Release checks for 1.2.1 (15) • December 22, 2026

On the iPhone Duo simulator’s primary display, scrolling without keepsakes changed the garden height from 251.7 to 281.3 points when the navigation bar collapsed. The garden now stays at 251.7 points. The new regression test passed on both the Duo and iPhone 17 simulators. The Duo also passed the long-journal scrolling test.

The optimized model and catalog checks passed. Median main-thread save time was 0.019 ms with 3,000 check-ins and 40 photos. All 19 functional UI tests passed on the iPhone 17 simulator. Insights exceeded the 8.3 ms budget once at 9.9 ms, then peaked at 4.3, 4.6 and 4.9 ms in three reruns with the other Simulator previews stopped.

All eight Release performance tests passed together on rerun. Of 3,722 measured frames, three exceeded the budget on the first scroll of a list, one in the keepsake editor and two in Tools. Those were expected failures. The worst frame took 10.2 ms. No frames were late. Garden scrolling peaked at 4.0 ms across 359 frames.

The local-only iPhone build updated in place from 1.2 (14) and launched successfully. The free developer profile’s app limit blocked installation of the separate Garden Test app, so physical frame rates remain unverified.

## Release checks for 1.3 (16) • December 22, 2026

The optimized model tests and both language catalogs passed, including 12-hour formatting at midnight and noon. Median main-thread save time was 0.021 ms for 3,000 check-ins and 40 photos. All 29 Release UI tests passed on the iPhone 17 simulator, including the eight performance tests. The Duo also passed the holiday visitor, reminder time, long-journal scrolling and no-keepsakes tests.

The full garden stayed within budget with the rabbit, snowman and turkey. Christmas snowfall added six models and brought the scene to 100 models and 470,360 triangles. Garden scrolling peaked at 3.9 ms. Across 4,202 frames, the keepsake editor and Tools exceeded 8.3 ms on three first-scroll frames, with a peak of 8.8 ms. These were expected failures. No frames were late.

The local-only iPhone app updated from 1.2.1 (15) in place and launched successfully. The free developer profile’s app limit blocked the separate Garden Test app, so the simulator measurements do not establish a physical frame rate.

## Release checks for 1.4 (17) • December 24, 2026

The standalone model and bilingual catalog checks passed, including 100,040 randomized cases with seed 20261224. Across nine saves with 3,000 check-ins and 40 photos, median main-thread save time was 0.020 ms. The 1.3 release measured 0.021 ms.

All 37 Release tests passed on an iPhone 17 simulator running iOS 27.2, including the standard and enlarged-text accessibility audits, switching spaces across relaunch, seeded navigation and all nine frame and scene tests. Including XCTest overhead, usable content took 6.20 seconds against an 8-second limit. The first and two repeated fast swipe pairs took 5.33, 5.36 and 5.36 seconds against a 9-second limit. Peak memory was 84.9 MB against 160 MB. The longest scroll and deceleration measurement was 2.584 seconds against 3.4 seconds.

Across 5,897 measured frames, the only overruns of the 8.3 ms budget were expected on the first scroll of the keepsake editor (8.8 ms) and Tools (9.4 ms). Neither overran on repeat. No frames were late. Garden scrolling peaked at 4.6 ms, compared with 3.9 ms in the 1.3 run. Wilderness and Minimal peaked at 4.5 and 5.4 ms respectively. With 24 loose snowflakes, the Christmas garden reached 124 models and 473,720 triangles, below the limits of 150 and 500,000.

The local-only build updated 1.3 (16) in place on the iPhone and launched. The three-app development limit blocked the separate Garden Test installation, so physical frame rate remains unmeasured. Manual VoiceOver and broader device checks remain open.

## Release checks for 1.5 (18) • December 25, 2026

All 40 Release tests passed on the iPhone 17 Simulator running iOS 27.2, including accessibility audits at standard and enlarged sizes. The model and catalog checks passed with 100,040 randomized cases using seed 20261224. Median main-thread save time was 0.040 ms for 40 photos and 3,000 check-ins against an 8.3 ms limit.

With XCTest waits, launch took 6.15 seconds against an 8-second limit. Fast swipe pairs took 5.32, 5.33 and 5.32 seconds against 9 seconds. Peak memory was 84,528 kB against 160,000 kB. Scrolling and deceleration peaked at 2.583 seconds against 3.4 seconds.

On a 9,000-day timeline with 3,000 memories, the first and repeated drags peaked at 4.2 and 2.4 ms per frame. Minimal scrolling peaked at 2.1 and 2.4 ms. The largest garden had 124 models and 473,720 triangles. Of 6,376 measured frames, three exceeded 8.3 ms on initial list row creation in the keepsake editor (9.5 ms) and Tools (10.3 ms). Repeat scrolls stayed within budget. No frames were late.

On the iPad mini (A17 Pro) Simulator running iPadOS 26.5 in dark mode with Increase Contrast, saving and reopening a memory, dragging the graph, scrolling and the large-text audit passed. The full audit reported four Dynamic Type warnings. A minimal SwiftUI control with one body text and zero, two or four native tabs reproduced zero, two and four warnings respectively. The audit remains enabled. Manual VoiceOver review remains open.

The local-only iPhone app updated in place from 1.4 (17) and launched. The three-app development limit blocked the isolated Garden Test installation, so physical frame rate remains unmeasured.

## Release checks for 1.5.1 (19) • December 26, 2026

An additional Dark Mode walkthrough with Increase Contrast exposed an unreadable Water label against the bright sky. Water and Tend fire now use a solid background. The same audit passed after the fix. The new testDaytimeSceneControlsInDarkMode regression covers both scenes.

All 42 Release tests passed on the iPhone 17 Simulator running iOS 27.2. The model and catalog checks covered 420 bilingual keys and 100,040 randomized cases with seed 20261224. Saving a journal with 40 photos and 3,000 check-ins took a median of 0.012 ms on the main thread against an 8.3 ms limit.

Including XCTest waits, launch took 6.18 seconds against an 8-second limit. The first and repeated fast swipe pairs took 4.83, 5.08 and 4.56 seconds against 9 seconds. Peak memory was 85,822 kB against 160,000 kB. Scrolling and deceleration took at most 2.551 seconds against 3.4 seconds.

A first Wilderness scroll initially exceeded the frame budget at 8.7 ms. The keepsake editor also recorded one expected overrun at 9.7 ms when creating its first rows. After closing another simulated scene, the isolated replay and full verification passed on the same code with the same limits. In the final run, none of the 6,753 measured frames were late or exceeded 8.3 ms. The slowest frame took 8.0 ms in the keepsake editor. First and repeated scrolls peaked at 6.0 and 4.3 ms in Wilderness, 6.8 and 4.3 ms in Garden and 6.4 and 2.8 ms in Tools. Drags across 3,000 memories peaked at 4.2 and 3.3 ms per frame. The Christmas garden had 124 models, 473,720 triangles and 24 loose snowflakes.

The iPhone SE (3rd generation) Simulator on iOS 26.5 passed the standard and enlarged-text audits, check-in selections and two consecutive saves in Dark Mode with Increase Contrast. A manual visual check on the iPhone Duo Simulator covered the Spanish garden in Dark Mode. The Tools list has layout and touch audits plus separate contrast checks for its icon and banner colors. Whole-screen contrast readings for that list remain inconclusive when rows move behind system bars. Manual VoiceOver, Switch Control and broader device review remain open.

The three-app development limit blocked the separate Garden Test installation, so physical frame rate remains unmeasured.

Getting Better 1.5.1 (19) updated 1.5 (18) in place on the iPhone using the existing local-only configuration without iCloud sync. The installed version and launch of the corrected build were verified.

The [product page](https://cmgarcia.com/gettingbetter/) now has ten new light and dark recordings with matching stills. Chrome 159 passed the local and live interaction and accessibility checks at 390 × 844 and 1366 × 900 in both appearances, including reduced motion and 200% text. Local startup peaked at 79 ms against 2,500 ms and sampled JavaScript heap at 4.81 MiB against 32 MiB. First and repeated scrolls took at most 70.4 ms against 500 ms. All 24 live HTTPS checks passed.

## Release checks for 1.5.2 (20) • December 26, 2026

Overview now uses the full window for scrolling and keeps the card and actions centered. A solid navigation background removes the rectangular strip above the card on wide screens. The timeline dates and drag hint use higher contrast. The push suite now checks both scroll edges against the window, the card alignment, repeated swipes and enlarged text.

All 43 Release tests passed on the iPhone 17 Simulator on iOS 27.2. The model and catalog checks covered 100,040 randomized cases with seed 20261224 and 420 English and Spanish keys. For a journal with 3,000 check-ins and 40 photos, a save used a median of 0.027 ms on the main thread against 8.3 ms.

With XCTest waits, launch took 7.34 seconds against 8 seconds. Fast swipe pairs took 4.83, 4.86 and 5.31 seconds against 9 seconds. Peak memory was 84,888 kB against 160,000 kB. Scrolling and deceleration peaked at 2.583 seconds against 3.4 seconds. All 6,739 frames met the 8.3 ms budget with no late frames. The slowest took 7.9 ms. The first and repeated Overview scrolls peaked at 7.5 and 4.3 ms, and drags across 3,000 memories peaked at 3.4 and 2.1 ms.

The iPhone SE (3rd generation) Simulator on iOS 26.5 passed the four focused Overview checks in Dark Mode with Increase Contrast. A visual check of the Spanish screen confirmed the long duration wraps above the milestone. The 11-inch iPad Air Simulator on iPadOS 27.2 passed the wide layout, fast scrolling and enlarged-text checks.

The full iPad accessibility audit reported partial Dynamic Type support for four labels on both 1.5.1 and 1.5.2. In a separate test, Overview alone passed the full audit and two standard SwiftUI tabs with empty content produced two warnings. The system tab label limitation remains visible in the audit.

On the unfolded iPhone Duo Simulator running iOS 27.2, all six focused Release tests passed. In Dark Mode, the first and repeated Overview scrolls peaked at 3.1 and 2.7 ms per frame. The first and repeated drags across 3,000 memories peaked at 6.9 and 3.7 ms. All 2,160 measured frames stayed within 8.3 ms. A visual check confirmed the header blends into the surrounding background in landscape.

The device has three development apps installed, which leaves no slot for the separate Garden Test app. Physical frame rate, manual VoiceOver and Switch Control remain unverified.

Getting Better 1.5.2 (20) updated 1.5.1 (19) in place on the iPhone with the existing local-only configuration. The installed version and launch were verified.

The [product page](https://cmgarcia.com/gettingbetter/) has updated Garden and Overview stills in both appearances. All 22 live HTTPS checks passed. Chrome 159 passed the local and live tests at 390 × 844 and 1366 × 900 in light and dark mode, including reduced motion, keyboard navigation, accessibility audits and 200% text. Local startup peaked at 67 ms against 2,500 ms. Sampled JavaScript heap reached 3.87 MiB against 32 MiB. The slowest scroll response took 66.3 ms against 500 ms.
