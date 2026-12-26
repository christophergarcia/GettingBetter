# Getting Better

A free, open-source recovery companion for iPhone. Choose a cottage garden, a mountain retreat or a simple progress overview. Start today or enter a date from your past. Your milestones stay with you through setbacks and time away.

<p align="center">
<img src="Screenshots/garden.png" width="30%" alt="Snowman and blossom tree beside a snowy cottage with a bluebird on its roof">
<img src="Screenshots/wilderness.png" width="30%" alt="A snowy lakeside retreat with a cabin, a canoe and a campfire">
<img src="Screenshots/minimal.png" width="30%" alt="Minimal overview showing a sunrise memory on the journey timeline">
</p>

## Choose your space

Choose a home screen when you first open the app or go to **Settings → Choose your space**. Existing installations start in Garden. Switching spaces on this device keeps the same journeys, check-ins and keepsakes.

- **Garden** — Turn the island, zoom in, water your plants or take a quiet break. Tap a tree to shake loose leaves or petals, or tap the rabbit for one of four reactions. A turkey takes the rabbit’s place during U.S. Thanksgiving week. During Christmas week, a snowman visits and snow falls around the cottage. Tap the visitors to discover a wing flap or a wave. The bluebird, pond and cottage respond to taps too. Open the collection without gestures. Tap the milestone below your journey to revisit a celebration or preview an anonymous card.
- **Wilderness** — Turn the mountain landscape, tend the campfire and watch for wildlife. Your milestones add details like a fishing dock, a canoe and a lookout tower. Winter brings snow to the peaks and pines.
- **Minimal** — Drag across **Moments** to revisit dated memories, milestones and [good news from around the world](Docs/WORLD_MOMENTS.md). The line spans your journey through today and rises once per date with a moment. Tap **+** to save a memory. The arrows reach every entry, even on the same day. Hiding home details or choosing streak-free tracking hides the graph. Relax offers a stationary point of focus with optional ambient sound.

During Christmas week, tap an object in Garden or Wilderness to shake loose a little snow. Reduce Motion and Reduce stimulation turn this effect off.

[Check-in example](Screenshots/check.png) · [Support screen](Screenshots/support.png) · [Tools](Screenshots/tools.png) · [Try the tour](https://cmgarcia.com/gettingbetter/#tour)

## Other tabs

- **Journey** — Choose consecutive time, cumulative time or a streak-free approach for each goal. Remember a personal victory. Open Insights for the check-in calendar, chart and comparisons, or revisit past sessions in Practice history.
- **Tools** — Try twelve optional practices, including breathing, grounding, urge surfing and a letter to your future self.
- **My Plan** — Keep reasons, private memories, a remembrance tree, coping responses and trusted contacts close by.

Built in SwiftUI and RealityKit for iOS 18 or later. Available in English and Spanish. No ads, purchases, tracking, developer accounts or external AI. Works offline. Optional private iCloud sync, user-directed exports and sharing can move data off-device. Calls, texts and reference pages need service.

Getting Better offers self-guided support. It cannot diagnose, provide treatment or respond to an emergency. In an emergency contact local emergency services. The in-app directory covers the US and an optional Kern County, California section.

## Build and review

### Test schedule

| When | What runs | Local command |
| --- | --- | --- |
| Each app build, including rebuilds | Model, persistence and translation checks | `Tests/run.sh --quick` |
| Local commit | No additional suite | |
| Push or pull request | 100,040 seeded cases, app UI and accessibility, browser interactions and audits | `Tests/verify.sh --push && python Tests/check_web.py --push` |
| Before shipping | All checks plus optimized save, startup, memory, scroll, frame, scene and browser performance budgets | `Tests/verify.sh && python Tests/check_web.py` |

[GitHub Actions](.github/workflows/ios.yml) also builds the unsigned device target on push. The standalone host command `Tests/run.sh --push` omits the save benchmark. Running `Tests/run.sh` without options includes it.

### Full review

Run [`Tests/verify.sh`](Tests/verify.sh) from the project root with a single iPhone Simulator booted. With multiple devices, pass the desired Simulator UDID as the first argument. The command runs the full host tests, builds for Release testing, runs the UI, accessibility and performance tests, then checks the metrics in the new Xcode result bundle. Tested with Xcode 27 and Python 3.

The review opens a 370-day overview at standard and accessibility text sizes, checks the Check In target, and runs the scrolling workload against a 3,000-day garden. The rendering tests use an 8.3 ms frame budget. The Minimal test sweeps across 3,000 memories over 9,000 days and back, twice, with no overruns or missed frames allowed. A list may record up to two expected overruns when creating the first offscreen rows. A missed frame or a repeat-scroll overrun still fails the list test. The scene complexity check limits models and triangles and logs timing separately. Use `GARDEN_FUZZ_SEED` to replay both logic and UI journeys.

The Simulator limits are 8 seconds to usable content and 9 seconds for the first and each repeated fast swipe pair, including XCTest waits. The check also requires at least two recorded measurements of each metric. Peak physical memory must stay at or below 160 MB and scroll plus deceleration at or below 3.4 seconds. These regression limits depend on the fixture and device. Screen-reader review and physical-device profiling remain separate.

For the app and product page together, follow the [Chrome test setup](Tests/check_web.py) in a Python 3.12 virtual environment, then run the following on a Mac with one iPhone Simulator booted.

```sh
GARDEN_FUZZ_SEED=20261224 Tests/verify.sh && python Tests/check_web.py --seed 20261224
```

The browser checks use the local page at its production path. They cover phone and desktop layouts, both color schemes, video controls, reduced motion, keyboard navigation, accessibility audits and 200% text. Limits are 2.5 seconds to the heading and controls, 32 MiB of sampled JavaScript heap and 500 ms to respond to the first and repeated fast scrolls.

### Individual checks

Open GettingBetter.xcodeproj, choose the shared GettingBetter scheme and run on an iPhone simulator. Run `Tests/run.sh` for the model and catalog checks, then use Product → Test for simulator workflows. No external packages are needed. Release review is still open.

[Development guide](Docs/ARCHITECTURE.md) · [Status](DEVELOPMENT_STATUS.md) · [Privacy and security](Docs/PRIVACY.md) · [Evidence and resources](Docs/EVIDENCE.md) · [Accessibility](Docs/ACCESSIBILITY.md) · [Assets](Docs/ASSETS.md) · [Contributing](CONTRIBUTING.md) · [Roadmap](ROADMAP.md) · [Draft release](Docs/RELEASE.md) · [Website source](Website/index.html)

[MIT license](LICENSE)
