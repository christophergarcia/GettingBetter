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
- [x] 9. README, website, CI workflow, [release drafts](Docs/RELEASE.md), contributor and development guides. Inspected mobile and desktop website layouts and simulator screenshots. CI has not run remotely.

## Verification and remaining release gates

December 19, 2026, Xcode 27.3. Generic iOS simulator and unsigned generic iOS Release builds passed without project compiler warnings. Xcode emits a skipped App Intents metadata warning. Tests/run.sh passed. All 7 UI tests passed in 134.4 seconds with synthetic data on iPhone 16e running iOS 26.5, with additional iOS 27.2 captures on iPhone 17 Pro Max and Duo.

- [ ] Sign and provision, validate the private CloudKit database between devices including conflicts and removal. Review whole-archive performance with many photos.
- [ ] Verify physical frame rate, authentication, preview concealment, notifications, full export and share destinations, iOS 18 and additional Duo configurations. Complete VoiceOver, increased contrast and Reduce Motion walkthroughs.
- [ ] Obtain qualified clinical and Spanish review and follow the [release checklist](Docs/RELEASE.md). Nothing published or pushed.

## Device follow-up • December 19, 2026

Build 3 crashed during the first journey save. Both device reports and the pre-fix optimized model test failed in Journal’s observation accessor. Replaced the reentrant revision update with a completed snapshot and one write for the goal and onboarding state. Tests/run.sh now uses Swift optimization and checks first save, edits and revision preservation. Both the original reproducer and the expanded test suite passed. A separate Release XCTest on a fresh iPhone Duo simulator selected a past date, saved, watered and relaunched. The persisted fixture matched the selected date and contained one goal and one watering. Local-only development build 4 was installed in place and verified in the device app list. Real phone save confirmation remains open. The development profile does not include CloudKit.
