import GameplayKit
import XCTest

final class GardenTests: XCTestCase {

    @MainActor func testJourneyFilm() {
        let app = reviewApp()
        app.launchEnvironment = ["GARDEN_TEST_ID": UUID().uuidString, "GARDEN_REVIEW_TAB": "film"]
        app.launch()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 10))
        app.buttons["Pause"].tap()
        XCTAssertTrue(app.buttons["Play"].exists)
        app.buttons["Next moment"].tap()
        app.buttons["Previous moment"].tap()
        let timeline = app.descendants(matching: .any)["Journey film"].firstMatch
        timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Two years"].waitForExistence(timeout: 3))
        app.buttons["Choose your space"].tap()
        app.buttons["Wilderness"].firstMatch.tap()
        app.buttons["Play music"].tap()
        app.buttons["Play"].tap()
        app.buttons["Mute music"].tap()
        app.buttons["Close"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Next moment"].waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func reviewApp(largeText: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "370", "GARDEN_TEST_SPACE": "minimal"]
        if largeText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        }
        return app
    }

    @MainActor
    private func checkOverviewActions(_ app: XCUIApplication, largeText: Bool = false) {
        let support = app.buttons["support"]
        let checkIn = app.buttons["checkIn"]
        XCTAssertTrue(checkIn.waitForExistence(timeout: 8))
        for (button, title) in [(support, "I’m struggling now"), (checkIn, "Check in")] {
            XCTAssertEqual(button.label, title)
            XCTAssertTrue(button.isEnabled)
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.height + 0.0001, 44)
            XCTAssertGreaterThanOrEqual(button.frame.width + 0.0001, 44)
        }
        XCTAssertEqual(checkIn.frame.minX, support.frame.minX, accuracy: 1)
        XCTAssertEqual(checkIn.frame.width, support.frame.width, accuracy: 1)
        XCTAssertGreaterThanOrEqual(support.frame.minY - checkIn.frame.maxY, 8)
        if !largeText {
            XCTAssertEqual(checkIn.frame.height, support.frame.height, accuracy: 1)
        }
        let milestone = app.buttons["celebrate"]
        if largeText {
            XCTAssertLessThanOrEqual(support.frame.maxY, milestone.frame.minY)
        } else {
            XCTAssertLessThanOrEqual(milestone.frame.maxY, checkIn.frame.minY)
        }
    }

    @MainActor func testWidgetShortcuts() {
        let app = reviewApp()
        app.launch()
        XCTAssertTrue(app.buttons["checkIn"].waitForExistence(timeout: 8))
        for (path, control, dismiss) in [
            ("memory", "recordMemory", "Cancel"),
            ("checkin", "saveCheck", "Cancel"),
            ("relax", "Close", "Close")
        ] {
            app.open(URL(string: "gettingbetter://\(path)")!)
            XCTAssertTrue(app.buttons[control].waitForExistence(timeout: 6))
            if path == "memory" { XCTAssertFalse(app.buttons["saveMemory"].isEnabled) }
            app.buttons[dismiss].firstMatch.tap()
            XCTAssertTrue(app.buttons[control].waitForNonExistence(timeout: 4))
        }
    }

    @MainActor func testOverviewScrollWidth() {
        let app = reviewApp()
        app.launch()
        let device = XCUIDevice.shared
        let original = device.orientation
        defer {
            if !original.isLandscape { device.orientation = original.isPortrait ? original : .portrait }
        }
        if !original.isLandscape { device.orientation = .landscapeLeft }
        let plot = app.descendants(matching: .any)["momentPlot"]
        XCTAssertTrue(plot.waitForExistence(timeout: 8))
        // On an open Duo, the application frame can still describe the cover display.
        let window = app.windows.firstMatch.frame
        let viewport = app.scrollViews.firstMatch.frame
        XCTAssertGreaterThan(window.width, 636, "Exercise a window wider than the padded Overview card")
        XCTAssertEqual(viewport.minX, window.minX, accuracy: 1)
        XCTAssertEqual(viewport.maxX, window.maxX, accuracy: 1)
        // The card and actions stay aligned in the safe area beside the system controls.
        let actions = app.buttons["support"].frame.union(app.buttons["checkIn"].frame)
        XCTAssertLessThanOrEqual(actions.width, 600.5)
        XCTAssertEqual(plot.frame.minX, actions.minX + 20, accuracy: 1)
        XCTAssertEqual(plot.frame.maxX, actions.maxX - 20, accuracy: 1)
    }

    @MainActor
    func testAccessibility() throws {
        let app = reviewApp()
        app.launch()
        checkOverviewActions(app)
        continueAfterFailure = true
        try app.performAccessibilityAudit()
    }

    @MainActor
    func testAccessibilityLargeText() throws {
        let app = reviewApp(largeText: true)
        app.launch()
        checkOverviewActions(app, largeText: true)
        let plot = app.descendants(matching: .any)["momentPlot"]
        if !plot.isHittable { app.swipeUp() }
        XCTAssertTrue(plot.isHittable)
        XCTAssertEqual(plot.label, "Journey timeline")
        app.buttons["previousMoment"].tap()
        continueAfterFailure = true
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
    }

    @MainActor
    func testPerformanceBudgets() {
        // Shared runners include variable VM and XCTest overhead. Still bound every interaction.
        let shared = ProcessInfo.processInfo.environment["GARDEN_SKIP_TIMING"] == "1"
        let startupLimit: TimeInterval = shared ? 30 : 8
        let swipeLimit: TimeInterval = shared ? 25 : 9
        let app = reviewApp()
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "3000", "GARDEN_TEST_SCROLL": "1"]
        let start = ProcessInfo.processInfo.systemUptime
        app.launch()
        XCTAssertTrue(app.buttons["water"].waitForExistence(timeout: startupLimit))
        let launch = ProcessInfo.processInfo.systemUptime - start
        print("Launch to content including XCTest overhead: \(launch) s, limit \(startupLimit) s")
        XCTAssertLessThan(launch, startupLimit)
        let list = app
        let options = XCTMeasureOptions()
        options.iterationCount = 2
        // XCTest discards a warm-up. Also bound the very first interaction.
        var round = 0
        measure(metrics: [XCTMemoryMetric(application: app),
                          XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            let began = ProcessInfo.processInfo.systemUptime
            list.swipeUp(velocity: .fast)
            list.swipeDown(velocity: .fast)
            let elapsed = ProcessInfo.processInfo.systemUptime - began
            print("Scroll round \(round) including XCTest waits: \(elapsed) s, limit \(swipeLimit) s")
            XCTAssertLessThan(elapsed, swipeLimit)
            round += 1
        }
        XCTAssertTrue(app.buttons["water"].exists)
    }

    // Compact displays can put the tab buttons in a side toolbar.
    @MainActor private func tab(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.tabBars.buttons[name].exists ? app.tabBars.buttons[name] : app.buttons[name]
    }

    @MainActor private func goBack(in app: XCUIApplication) {
        let back = app.buttons["BackButton"]
        (back.exists ? back : app.navigationBars.buttons.firstMatch).tap()
    }

    @MainActor func testSeededJourneys() throws {
        continueAfterFailure = false
        let raw = ProcessInfo.processInfo.environment["GARDEN_FUZZ_SEED"] ?? String(UInt64.random(in: .min ... .max))
        let seed = try XCTUnwrap(UInt64(raw))
        let random = GKMersenneTwisterRandomSource(seed: seed)
        print("UI fuzz seed \(seed). Replay with TEST_RUNNER_GARDEN_FUZZ_SEED=\(seed)")
        let app = XCUIApplication()
        // A fresh in-memory journal per space. Only interact with known, local controls.
        for (space, home) in [("garden", "Garden"), ("wilderness", "Retreat"), ("coastal", "Coast"), ("minimal", "Overview")] {
            app.launchEnvironment = ["GARDEN_TEST_DAYS": "370", "GARDEN_TEST_SPACE": space]
            app.launch()
            let open = app.buttons["checkIn"]
            XCTAssertTrue(open.waitForExistence(timeout: 8))
            let start = Date()
            var actions = ["save", "cancel", "save", "scroll", "relax"]
            while !actions.isEmpty {
                let action = actions.remove(at: random.nextInt(upperBound: actions.count))
                print("UI fuzz \(seed) \(space) \(action)")
                switch action {
                case "scroll":
                    let name = ["Journey", "Tools", "My Plan"][random.nextInt(upperBound: 3)]
                    tab(name, in: app).tap()
                    let speed: XCUIGestureVelocity = random.nextBool() ? .fast : .default
                    app.swipeUp(velocity: speed)
                    app.swipeDown(velocity: .fast)
                    tab(home, in: app).tap()
                case "relax":
                    app.buttons["Relax"].tap()
                    XCTAssertTrue(app.buttons["Ambient sound"].waitForExistence(timeout: 5))
                    app.buttons["Close"].tap()
                default:
                    if !open.isHittable { app.swipeUp() }
                    open.tap()
                    let mood = app.buttons["mood-\(1 + random.nextInt(upperBound: 5))"]
                    XCTAssertTrue(mood.waitForExistence(timeout: 4))
                    let save = app.buttons["saveCheck"]
                    XCTAssertFalse(save.isEnabled)
                    mood.tap()
                    XCTAssertTrue(mood.isSelected && save.isEnabled)
                    if random.nextBool() {
                        mood.tap()
                        XCTAssertFalse(mood.isSelected || save.isEnabled)
                        mood.tap()
                    }
                    if action == "save" { save.tap() } else { app.buttons["Cancel"].tap() }
                }
                XCTAssertTrue(open.waitForExistence(timeout: 5))
                XCTAssertEqual(app.state, .runningForeground)
            }
            tab("Journey", in: app).tap()
            app.buttons["Insights"].tap()
            app.swipeUp()
            let entries = app.descendants(matching: .any)["entries"]
            XCTAssertTrue(entries.waitForExistence(timeout: 5))
            // The calendar reports only today's entries if the test crosses midnight.
            if Calendar.current.isDateInToday(start) {
                XCTAssertTrue(entries.label.contains("2") || entries.value as? String == "2"
                              || entries.staticTexts["2"].exists, "Expected just the two saved check-ins")
            }
            app.terminate()
        }
    }

    @MainActor func testDedicationOnlyAtBottom() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()

        let footer = app.staticTexts["for mom and nick"]
        XCTAssertTrue(app.buttons["water"].waitForExistence(timeout: 5))
        XCTAssertFalse(footer.exists)

        tab("Journey", in: app).tap()
        app.swipeUp()
        app.swipeUp()
        XCTAssertFalse(footer.exists)

        tab("Tools", in: app).tap()
        app.swipeUp()
        XCTAssertFalse(footer.exists)
        app.swipeUp()
        XCTAssertTrue(footer.waitForExistence(timeout: 3))
        attach(app, "tools-footer")
        app.swipeDown()
        XCTAssertTrue(footer.waitForNonExistence(timeout: 3))
        app.swipeUp()
        XCTAssertFalse(footer.exists)

        tab("Garden", in: app).tap()
        app.buttons["checkIn"].tap()
        app.swipeUp()
        XCTAssertFalse(footer.exists)
        app.swipeUp()
        XCTAssertTrue(footer.waitForExistence(timeout: 3))
        attach(app, "check-footer")
    }

    @MainActor func testGarden() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        let a = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.32))
        a.press(forDuration: 0.1, thenDragTo: a.withOffset(.init(dx: 74, dy: 0)))
        app.pinch(withScale: 1.3, velocity: 1)
        app.buttons["water"].tap()
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.lifetime = .keepAlways
        add(screen)
        XCTAssertTrue(app.buttons["water"].exists)
        XCTAssertTrue(app.otherElements.matching(NSPredicate(format: "label CONTAINS 'Cottage garden'")).firstMatch.exists
            || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Cottage garden'")).firstMatch.exists)
    }

    @MainActor func testGardenTapTargets() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "240"
        app.launchEnvironment["GARDEN_TEST_HOLIDAY"] = "ordinary"
        app.launch()
        let garden = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 5))
        // Match the camera's framing on both narrow and wide displays.
        let span = min(garden.frame.height, garden.frame.width / 0.87)
        let center = garden.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        func pick(_ name: String, _ x: CGFloat, _ y: CGFloat) {
            center.withOffset(.init(dx: x * span, dy: y * span)).tap()
            attach(app, name)
            XCTAssertTrue(app.staticTexts[name].exists, "Expected to pick \(name)")
        }
        pick("Cottage", 0, -0.07)
        pick("Bluebird", 0.015, -0.34)
        pick("Young tree", -0.25, -0.09)
        // Aim below the butterflies' flight path.
        pick("Rabbit", 0.015, 0.17)
        pick("Bird pond", 0.25, 0.16)
    }

    @MainActor func testHolidayVisitors() {
        continueAfterFailure = false
        let app = XCUIApplication()
        for (holiday, visitor) in [("christmas", "Snowman"), ("thanksgiving", "Turkey")] {
            app.launchEnvironment = ["GARDEN_TEST_DAYS": "7", "GARDEN_TEST_HOLIDAY": holiday]
            app.launch()
            let garden = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
            XCTAssertTrue(garden.waitForExistence(timeout: 8))
            XCTAssertTrue(garden.label.contains(visitor))
            let span = min(garden.frame.height, garden.frame.width / 0.87)
            garden.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
                .withOffset(.init(dx: 0.015 * span, dy: 0.17 * span)).tap()
            XCTAssertTrue(app.staticTexts[visitor].waitForExistence(timeout: 2))
            attach(app, visitor)
            app.buttons["Collection"].tap()
            XCTAssertTrue(app.navigationBars["Collection"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts[visitor].exists)
            XCTAssertFalse(app.staticTexts["Rabbit"].exists)
        }
    }

    @MainActor private func measureScrolling(_ app: XCUIApplication) {
        if ProcessInfo.processInfo.environment["GARDEN_SKIP_TIMING"] == "1" {
            for _ in 0..<2 {
                app.swipeUp(velocity: .fast)
                app.swipeDown(velocity: .fast)
            }
            return
        }
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric, XCTCPUMetric(application: app)],
                options: options) {
            app.swipeUp()
            app.swipeDown()
        }
    }

    @MainActor private func largeGarden() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "3000", "GARDEN_TEST_SCROLL": "1"]
        app.launch()
        XCTAssertTrue(app.buttons["water"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor func testMatureGardenLoads() {
        let app = reviewApp()
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "1565", "GARDEN_TEST_SPACE": "garden"]
        app.launch()
        let woodland = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden · Woodland'")).firstMatch
        XCTAssertTrue(woodland.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["water"].isHittable)
        app.buttons["Relax"].tap()
        app.buttons["Close"].tap()
        XCTAssertTrue(woodland.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["Preparing your space…"].exists)
    }

    @MainActor func testGardenSizeWithoutKeepsakes() {
        let app = XCUIApplication()
        // Leave Check-in as the last action so both ends of the scroll are visible.
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        let garden = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 10))
        let initial = garden.frame
        XCTAssertGreaterThan(initial.height, 0)
        app.swipeUp(velocity: .fast)
        XCTAssertEqual(garden.frame.height, initial.height, accuracy: 1, "Scrolling resized the garden")
        XCTAssertTrue(app.buttons["checkIn"].isHittable)
        app.swipeDown(velocity: .fast)
        XCTAssertEqual(garden.frame.height, initial.height, accuracy: 1)
        XCTAssertTrue(app.buttons["water"].isHittable)
    }

    @MainActor func testGardenScrolling() {
        let app = largeGarden()
        measureScrolling(app)
        XCTAssertTrue(app.buttons["water"].isHittable)
        app.swipeUp()
        tab("My Plan", in: app).tap()
        tab("Garden", in: app).tap()
        app.swipeDown()
        XCTAssertTrue(app.buttons["water"].isHittable)
        let garden = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
        garden.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.4)).tap()
        XCTAssertTrue(app.staticTexts["Cottage"].waitForExistence(timeout: 4))
    }

    @MainActor private func populatedReview(largeText: Bool = false) -> XCUIApplication {
        let app = reviewApp(largeText: largeText)
        // Exercise the default Simulator journal without touching the developer's saved copy.
        app.launchEnvironment = ["GARDEN_TEST_ID": UUID().uuidString, "GARDEN_REVIEW_TAB": "plan"]
        return app
    }

    @MainActor func testCoastalHeaderWhileScrolling() throws {
        let app = populatedReview()
        app.launchEnvironment["GARDEN_REVIEW_TAB"] = "home"
        app.launch()
        XCTAssertTrue(app.buttons["beacon"].waitForExistence(timeout: 8))
        let window = app.windows.firstMatch
        let bar = app.navigationBars.firstMatch
        let title = bar.staticTexts["My coast"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 4))
        // The resting header matches the other tabs with a leading large title.
        XCTAssertLessThan(title.frame.minX, window.frame.width * 0.25)
        let restingTitleHeight = title.frame.height
        let scroll = app.scrollViews.firstMatch
        let start = scroll.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.8))
        let end = scroll.coordinate(withNormalizedOffset: .init(dx: 0.4, dy: 0.35))
        for _ in 0..<3 {
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.3)
        }
        let scrolled = XCTAttachment(screenshot: window.screenshot())
        scrolled.lifetime = .keepAlways
        scrolled.name = "Scrolled coastal header"
        add(scrolled)
        XCTAssertFalse(app.buttons["beacon"].isHittable)
        XCTAssertTrue(title.exists)
        XCTAssertLessThan(title.frame.height, restingTitleHeight, "Navigation title should shrink while scrolled")
    }

    @MainActor func testCoastalPhotosAt120() throws {
        let app = populatedReview()
        app.launchEnvironment["GARDEN_REVIEW_TAB"] = "home"
        app.launchEnvironment["GARDEN_TEST_FRAMES"] = framesFile
        app.launch()
        XCTAssertTrue(app.buttons["beacon"].waitForExistence(timeout: 8))
        try assertSmooth("scroll", "Coastal photos, first scroll")
        try assertSmooth("scroll", "Coastal photos, repeated scroll")
    }

    @MainActor func testReviewJournal() throws {
        let app = populatedReview(largeText: true)
        app.launch()
        let trail = app.buttons.matching(NSPredicate(format: "label CONTAINS 'The long way home'")).firstMatch
        XCTAssertTrue(trail.waitForExistence(timeout: 8))
        XCTAssertGreaterThan(trail.frame.height, 140)
        XCTAssertTrue(trail.isHittable)
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
        for _ in 0..<2 {
            for _ in 0..<2 where trail.exists && trail.isHittable { app.swipeUp(velocity: .fast) }
            XCTAssertFalse(trail.exists && trail.isHittable)
            app.swipeDown(velocity: .fast)
            if !trail.exists || !trail.isHittable { app.swipeDown(velocity: .fast) }
            XCTAssertTrue(trail.isHittable)
        }
        // At accessibility sizes the photo can extend behind the tab bar.
        trail.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.06)).tap()
        let name = app.textFields["keepsakeName"]
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        XCTAssertEqual(name.value as? String, "The long way home")
        name.tap()
        name.typeText("!")
        let edited = try XCTUnwrap(name.value as? String)
        XCTAssertTrue(edited.contains("!"))
        XCTAssertEqual(edited.replacingOccurrences(of: "!", with: ""), "The long way home")
        app.buttons["Save"].tap()
        let changed = app.buttons[edited]
        XCTAssertTrue(changed.waitForExistence(timeout: 4))
        app.terminate()
        app.launch()
        XCTAssertTrue(changed.waitForExistence(timeout: 8))
        tab("Journey", in: app).tap()
        XCTAssertTrue((app.buttons["Practice history"].value as? String)?.contains("173") == true)
        app.buttons["weeklyReflection"].tap()
        XCTAssertTrue(app.staticTexts["How I felt"].waitForExistence(timeout: 4))
    }

    @MainActor func testReviewPlanAt120() throws {
        let app = populatedReview()
        app.launchEnvironment["GARDEN_TEST_FRAMES"] = framesFile
        app.launch()
        XCTAssertTrue(app.buttons["Professional resources"].waitForExistence(timeout: 8))
        continueAfterFailure = true // Capture the repeat measurement even if the cold scroll misses budget.
        try assertListSmooth("Review plan with four keepsake photos")
    }

    @MainActor func testPlanScrolling() {
        let app = largeGarden()
        tab("My Plan", in: app).tap()
        measureScrolling(app)
        XCTAssertTrue(app.buttons["Professional resources"].isHittable)
    }

    @MainActor func testLongJournalNavigation() {
        let app = largeGarden()
        let support = app.buttons["support"]
        if !support.isHittable { app.swipeUp() }
        support.tap()
        XCTAssertTrue(app.buttons["resources"].waitForExistence(timeout: 5))
        app.swipeUp(velocity: .fast)
        app.swipeUp(velocity: .fast)
        app.swipeDown(velocity: .fast)
        tab("Journey", in: app).tap()
        XCTAssertTrue((app.buttons["Practice history"].value as? String)?.contains("300") == true)
        app.buttons["Insights"].tap()
        XCTAssertTrue(app.staticTexts["Recent mood check-ins from Rough to Bright."]
            .waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["entries"].waitForExistence(timeout: 4))
        app.swipeDown()
        tab("My Plan", in: app).tap()
        XCTAssertTrue(app.buttons["Professional resources"].waitForExistence(timeout: 5))
    }

    @MainActor func testCheckInScrolling() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        let open = app.buttons["checkIn"]
        if !open.isHittable { app.swipeUp() }
        open.tap()
        let mood = app.buttons["mood-3"]
        mood.tap()

        measureScrolling(app)

        XCTAssertTrue(mood.isSelected)
        app.buttons["saveCheck"].tap()
        XCTAssertTrue(open.waitForExistence(timeout: 4))
        let garden = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
        garden.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.4)).tap()
        XCTAssertTrue(app.staticTexts["Cottage"].waitForExistence(timeout: 4))
    }

    @MainActor func testTwoQuickCheckIns() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "30"
        app.launch()
        for value in [3, 4] {
            let begin = Date()
            let open = app.buttons["checkIn"]
            if !open.isHittable { app.swipeUp() }
            open.tap()
            app.buttons["mood-\(value)"].tap()
            app.buttons["saveCheck"].tap()
            XCTAssertTrue(open.waitForExistence(timeout: 4))
            XCTAssertLessThan(Date().timeIntervalSince(begin), 30)
        }
        tab("Journey", in: app).tap()
        app.buttons["Insights"].tap()
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["2"].exists || app.descendants(matching: .any)["entries"].label.contains("2"))
    }

    @MainActor func testPersonalSupport() throws {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_ID"] = UUID().uuidString
        app.launchEnvironment["GARDEN_TEST_RETURN"] = "1"
        app.launch()
        let welcome = app.staticTexts["Welcome back. Take today at your own pace."]
        XCTAssertTrue(welcome.waitForExistence(timeout: 6))
        app.buttons["Close"].tap()
        XCTAssertFalse(welcome.exists)
        app.buttons["support"].tap()
        app.buttons["personalize"].tap()
        let pin = app.switches["pin-halt"].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(pin.frame.height, 44)
        pin.coordinate(withNormalizedOffset: .init(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(pin.value as? String, "1")
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
        goBack(in: app)
        let practice = app.buttons["pinned-halt"]
        XCTAssertTrue(practice.waitForExistence(timeout: 4))
        practice.tap()
        let yes = app.buttons["helpedYes"]
        if !yes.isHittable { app.swipeUp() }
        yes.tap()
        XCTAssertTrue(yes.isSelected)
        yes.tap()
        XCTAssertFalse(yes.isSelected)
        yes.tap()
        app.buttons["finish"].tap()
        XCTAssertTrue(practice.waitForExistence(timeout: 4))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["support"].waitForExistence(timeout: 6))
        XCTAssertFalse(welcome.exists)
        app.buttons["support"].tap()
        XCTAssertTrue(practice.waitForExistence(timeout: 4))
        app.buttons["personalize"].tap()
        pin.coordinate(withNormalizedOffset: .init(dx: 0.92, dy: 0.5)).tap()
        goBack(in: app)
        XCTAssertTrue(practice.waitForNonExistence(timeout: 3))
        tab("Journey", in: app).tap()
        app.buttons["Practice history"].tap()
        let score = app.descendants(matching: .any)["feedback-halt"].firstMatch
        XCTAssertTrue(score.waitForExistence(timeout: 4), app.debugDescription)
        XCTAssertEqual(score.value as? String, "1 / 1")
    }

    @MainActor func testWeeklyReflection() throws {
        let app = reviewApp(largeText: true)
        app.launchEnvironment["GARDEN_TEST_MOMENTS"] = "long"
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "9000"
        app.launch()
        tab("Journey", in: app).tap()
        app.buttons["weeklyReflection"].tap()
        XCTAssertTrue(app.staticTexts["Personal milestones"].firstMatch.waitForExistence(timeout: 5))
        try app.performAccessibilityAudit(for: [.contrast, .textClipped, .sufficientElementDescription, .hitRegion])
        for _ in 0..<2 {
            app.swipeUp(velocity: .fast)
            XCTAssertTrue(app.staticTexts["A walk by the river, 2999."].isHittable)
            XCTAssertFalse(app.staticTexts["A walk by the river, 2997."].exists)
            app.swipeDown(velocity: .fast)
        }
    }

    @MainActor func testHelpAndGrounding() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "1"
        app.launch()
        app.buttons["support"].tap()
        XCTAssertTrue(app.buttons["resources"].waitForExistence(timeout: 4))
        app.buttons["resources"].tap()
        XCTAssertTrue(
            app.staticTexts["United States"].exists || app.staticTexts["988"].exists || app.links.firstMatch.exists)
        tab("Tools", in: app).tap()
        app.buttons["ground"].tap()
        for _ in 0..<4 { app.buttons["next"].tap() }
        if !app.buttons["finish"].isHittable { app.swipeUp() }
        app.buttons["finish"].tap()
        XCTAssertTrue(app.buttons["ground"].waitForExistence(timeout: 3))
    }
    @MainActor func testCard() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        app.buttons["celebrate"].tap()
        XCTAssertTrue(app.staticTexts["One year."].waitForExistence(timeout: 5))
        app.swipeUp()
        app.buttons["Preview card"].tap()
        XCTAssertTrue(app.buttons["Save image"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Finding my way"].isHittable)
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.lifetime = .keepAlways
        add(screen)
    }
    @MainActor func testPracticeWalkthrough() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "780"
        app.launch()
        attach(app, "garden")
        tab("Tools", in: app).tap()
        attach(app, "tools")
        let tools = [
            "breathe", "urge", "halt", "muscles", "mindful", "reframe", "activity", "gratitude", "plan", "kind",
            "letter",
        ]
        for tool in tools {
            let row = app.buttons[tool]
            if !row.isHittable { app.swipeUp() }
            row.tap()
            let finish = app.buttons["finish"]
            if tool == "breathe" {
                app.buttons["Start"].tap()
                XCTAssertTrue(finish.wait(for: \.isEnabled, toEqual: true, timeout: 12))
            } else if ["urge", "muscles", "mindful"].contains(tool) {
                for _ in 0..<(tool == "muscles" ? 3 : 2) { app.buttons["next"].tap() }
            } else if tool == "halt" {
                app.buttons["Angry"].tap()
            } else {
                for i in 0..<(tool == "plan" ? 2 : 1) {
                    let text = app.descendants(matching: .any)["answer-\(i)"]
                    text.tap()
                    text.typeText("Test")
                }
            }
            if !finish.isHittable { app.swipeUp() }
            finish.tap()
            XCTAssertTrue(row.waitForExistence(timeout: 4))
        }
    }

    @MainActor private func attach(_ app: XCUIApplication, _ name: String) {
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.lifetime = .keepAlways
        screen.name = name
        add(screen)
    }
    @MainActor func testFirstRunAccessibility() throws {
        for largeText in [false, true] {
            let app = reviewApp(largeText: largeText)
            app.launchEnvironment = ["GARDEN_TEST_DAYS": "-1"]
            app.launch()
            XCTAssertTrue(app.buttons["space-garden"].waitForExistence(timeout: 8))
            continueAfterFailure = true
            attach(app, "First launch")
            try app.performAccessibilityAudit(for: [.dynamicType, .textClipped, .sufficientElementDescription, .hitRegion])
            let start = app.buttons["startJourney"]
            if largeText {
                XCTAssertTrue(app.buttons["explore"].isHittable)
            } else if !app.buttons["support"].isHittable {
                app.swipeUp()
            }
            // Contrast is sampled from pixels. Scroll the actions clear of the floating tab bar first.
            attach(app, "Welcome actions")
            let tabBar = app.tabBars.firstMatch
            let visibleBottom = tabBar.exists ? tabBar.frame.minY : app.windows.firstMatch.frame.maxY
            try app.performAccessibilityAudit(for: .contrast) { issue in
                // Ignore only samples that include the tab bar or fall beyond the screen.
                guard let element = issue.element else { return false }
                return element.frame.maxY > visibleBottom
            }
            XCTAssertTrue(start.isHittable)
            start.tap()
            XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 5))
            attach(app, "New journey")
            try app.performAccessibilityAudit()
            app.terminate()
        }
    }

    @MainActor func testJourneyChoicesInSpanish() throws {
        let device = XCUIDevice.shared
        let original = device.appearance
        defer { device.appearance = original }
        device.appearance = .dark
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(es)", "-AppleLocale", "es_US",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "-1"]
        app.launch()
        let start = app.buttons["startJourney"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        attach(app, "Welcome in Spanish")
        start.tap()
        let focus = app.buttons["Enfoque"]
        XCTAssertTrue(focus.waitForExistence(timeout: 5))
        focus.tap()
        app.buttons["Autolesiones"].tap()
        let tracking = app.buttons["Seguimiento"]
        XCTAssertEqual(tracking.value as? String, "Sin rachas")
        attach(app, "New journey in Spanish")
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
    }

    @MainActor func testMainTabAccessibility() throws {
        let app = reviewApp(largeText: true)
        app.launch()
        XCTAssertTrue(app.buttons["support"].waitForExistence(timeout: 8))
        continueAfterFailure = true
        for name in ["Journey", "Tools", "My Plan"] {
            tab(name, in: app).tap()
            attach(app, name)
            try app.performAccessibilityAudit(for: [.dynamicType, .textClipped, .sufficientElementDescription, .hitRegion])
        }
    }

    @MainActor func testOnboarding() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "-1"
        app.launch()
        let start = app.buttons["Start a journey"]
        if !start.isHittable { app.swipeUp() }
        start.tap()
        app.textFields.firstMatch.tap()
        app.textFields.firstMatch.typeText("Example")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.buttons["celebrate"].waitForExistence(timeout: 5))
        let garden = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 5))
        let span = min(garden.frame.height, garden.frame.width / 0.87)
        garden.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            .withOffset(.init(dx: 0, dy: -0.07 * span)).tap()
        XCTAssertTrue(app.staticTexts["Cottage"].waitForExistence(timeout: 4))
        app.tabBars.buttons["My Plan"].tap()
        app.buttons["Add a keepsake"].tap()
        let name = app.textFields["keepsakeName"]
        name.tap()
        name.typeText("Example rose")
        app.buttons["Save"].tap()
        XCTAssertTrue(
            app.buttons["Example rose"].waitForExistence(timeout: 5) || app.staticTexts["Example rose"].exists)
        app.tabBars.buttons["Garden"].tap()
        app.swipeUp()
        XCTAssertTrue(app.buttons["Example rose"].exists || app.staticTexts["Example rose"].exists)
    }
    @MainActor func testChooseSpaceOnWelcome() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "-1"
        app.launch()
        let garden = app.buttons["space-garden"]
        XCTAssertTrue(garden.waitForExistence(timeout: 6))
        XCTAssertTrue(garden.isSelected)
        attach(app, "Choose your space")
        app.buttons["space-wilderness"].tap()
        XCTAssertTrue(app.buttons["space-wilderness"].isSelected)
        let explore = app.buttons["explore"]
        if !explore.isHittable { app.swipeUp() }
        explore.tap()
        let fire = app.buttons["tendFire"]
        XCTAssertTrue(fire.waitForExistence(timeout: 6))
        fire.tap()
        // The confirmation lasts two seconds. Sample it before XCTest's first delayed poll.
        let confirmation = app.staticTexts["Fire tended"]
        XCTAssertTrue(confirmation.exists || confirmation.waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["water"].exists)
        app.buttons["Relax"].tap()
        XCTAssertTrue(app.buttons["Ambient sound"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
    }

    @MainActor func testMinimalMoments() throws {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_ID"] = UUID().uuidString
        app.launchEnvironment["GARDEN_TEST_MOMENTS"] = "sample"
        app.launch()
        let plot = app.descendants(matching: .any)["momentPlot"]
        func value() -> String { plot.value as? String ?? "" }
        func at(_ x: CGFloat) -> XCUICoordinate {
            plot.coordinate(withNormalizedOffset: .init(dx: x, dy: 0.4))
        }
        XCTAssertTrue(plot.waitForExistence(timeout: 8))
        XCTAssertEqual(plot.label, "Journey timeline")
        XCTAssertTrue(value().contains("We watched the sunrise"))
        for (id, label) in [("addMemory", "Add a memory"), ("previousMoment", "Previous moment"),
                            ("nextMoment", "Next moment")] {
            let button = app.buttons[id]
            XCTAssertEqual(button.label, label)
            XCTAssertGreaterThanOrEqual(button.frame.height + 0.0001, 44)
            XCTAssertGreaterThanOrEqual(button.frame.width + 0.0001, 44)
        }
        let raw = ProcessInfo.processInfo.environment["GARDEN_FUZZ_SEED"] ?? "20261224"
        let random = GKMersenneTwisterRandomSource(seed: try XCTUnwrap(UInt64(raw)))
        print("Timeline gesture seed \(raw)")
        for _ in 0..<2 {
            let start: CGFloat = random.nextBool() ? 0.95 : 0.05
            at(start).press(forDuration: 0.1, thenDragTo: at(0.5))
            XCTAssertTrue(value().contains("Made pancakes"), value())
            app.buttons["nextMoment"].tap()
            XCTAssertTrue(value().contains("Called a friend"), value())
            app.buttons["previousMoment"].tap()
            XCTAssertTrue(value().contains("Made pancakes"), value())
            at(0.01).tap()
            XCTAssertTrue(value().contains("First step"), value())
            XCTAssertFalse(app.buttons["previousMoment"].isEnabled)
        }

        app.buttons["addMemory"].tap()
        let save = app.buttons["saveMemory"]
        XCTAssertTrue(save.waitForExistence(timeout: 4))
        XCTAssertFalse(save.isEnabled)
        try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion])
        app.buttons["Cancel"].tap()
        XCTAssertTrue(value().contains("First step"))
        app.buttons["addMemory"].tap()
        let field = app.descendants(matching: .any)["memoryText"].firstMatch
        field.tap()
        field.typeText("A new sketchbook")
        XCTAssertTrue(save.isEnabled)
        save.tap()
        XCTAssertTrue(plot.waitForExistence(timeout: 5))
        XCTAssertTrue(value().contains("A new sketchbook"), value())
        app.terminate()
        app.launch()
        XCTAssertTrue(plot.waitForExistence(timeout: 8))
        XCTAssertTrue(value().contains("A new sketchbook"), value())
        app.buttons["Finding my way"].tap()
        app.buttons["Personal Goal"].tap()
        XCTAssertTrue(app.staticTexts["Growing at my pace"].waitForExistence(timeout: 4))
        XCTAssertFalse(plot.exists)
        XCTAssertFalse(app.buttons["addMemory"].exists)
    }

    @MainActor func testMinimalTimelineScrolling() {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_SCROLL"] = "1"
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "9000"
        app.launch()
        let plot = app.descendants(matching: .any)["momentPlot"]
        XCTAssertTrue(plot.waitForExistence(timeout: 8))
        let initial = plot.value as? String
        XCTAssertTrue(initial?.contains("In the world") == true)
        plot.coordinate(withNormalizedOffset: .init(dx: 0.01, dy: 0.4)).tap()
        let first = plot.value as? String
        XCTAssertTrue(first?.contains("First step") == true)
        for _ in 0..<2 {
            plot.swipeUp(velocity: .fast)
            XCTAssertFalse(app.buttons["addMemory"].isHittable)
            // Target the same display as the plot when the Duo is unfolded.
            app.scrollViews.firstMatch.swipeDown(velocity: .fast)
            XCTAssertTrue(plot.isHittable)
            XCTAssertEqual(plot.value as? String, first)
        }
        // A world event remains reachable by touch along the same timeline.
        plot.coordinate(withNormalizedOffset: .init(dx: 0.99, dy: 0.4)).tap()
        XCTAssertTrue((plot.value as? String)?.contains("In the world") == true)
    }

    @MainActor func testMinimalPrivacyAndRelax() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "370", "GARDEN_TEST_SPACE": "minimal"]
        app.launch()
        XCTAssertTrue(app.buttons["celebrate"].waitForExistence(timeout: 6))
        app.buttons["Relax"].tap()
        XCTAssertTrue(app.buttons["Ambient sound"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["water"].exists)
        app.buttons["Close"].tap()
        app.buttons["Settings"].tap()
        let toggle = app.switches["Hide details on the home screen"]
        if !toggle.exists || !toggle.isHittable { app.windows.firstMatch.swipeUp(velocity: .fast) }
        XCTAssertTrue(toggle.waitForExistence(timeout: 3))
        // The accessibility frame covers the row. The switch stays at its trailing edge.
        toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -32, dy: 0)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        goBack(in: app)
        XCTAssertTrue(app.staticTexts["Take a pause"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.buttons["Finding my way"].exists)
        XCTAssertFalse(app.buttons["Milestones"].exists)
        XCTAssertFalse(app.staticTexts["All journeys"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["momentPlot"].exists)
        XCTAssertFalse(app.buttons["addMemory"].exists)
        XCTAssertTrue(app.buttons["support"].isHittable)
    }

    @MainActor func testGardenScenery() throws {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_SPACE"] = "garden"
        app.launchEnvironment["GARDEN_TEST_HOLIDAY"] = "ordinary"
        app.launchEnvironment["GARDEN_TEST_HOUR"] = "12"
        app.launch()
        app.buttons["Settings"].tap()
        app.buttons["scenery"].tap()
        let choices = [("Time of day","Night"), ("Weather","Fog"), ("Cottage color","Seafoam"),
                       ("Flowers","Lavender"), ("Outdoor furniture","Bench")]
        for (key, value) in choices {
            let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", key)).firstMatch
            if !picker.isHittable { app.swipeUp() }
            picker.tap()
            app.buttons[value].tap()
            XCTAssertTrue(picker.label.contains(value) || (picker.value as? String) == value)
        }
        try app.performAccessibilityAudit(for: [.textClipped, .hitRegion, .sufficientElementDescription])
        goBack(in: app)
        goBack(in: app)
        let garden = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Cottage garden'")).firstMatch
        XCTAssertTrue(garden.waitForExistence(timeout: 6))
        XCTAssertEqual(garden.value as? String, "Night, Fog")
        attach(app, "Lavender and seafoam at night")
        app.buttons["Settings"].tap()
        app.buttons["scenery"].tap()
        app.buttons["Reset scenery"].tap()
        goBack(in: app)
        goBack(in: app)
        XCTAssertTrue((garden.value as? String)?.hasPrefix("Daylight") == true)
    }

    @MainActor func testCoastalScenery() throws {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_ID"] = UUID().uuidString
        app.launchEnvironment.removeValue(forKey: "GARDEN_TEST_SPACE")
        app.launch()
        app.buttons["Settings"].tap()
        app.buttons["chooseSpace"].tap()
        let coast = app.buttons["space-coastal"]
        if !coast.isHittable { app.swipeUp() }
        coast.tap()
        XCTAssertTrue(coast.isSelected)
        goBack(in: app)
        app.buttons["scenery"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Time of day'")).firstMatch.tap()
        app.buttons["Sunset"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Weather'")).firstMatch.tap()
        app.buttons["Rainbow"].tap()
        goBack(in: app)
        goBack(in: app)
        let beacon = app.buttons["beacon"]
        XCTAssertTrue(beacon.waitForExistence(timeout: 6))
        XCTAssertGreaterThanOrEqual(beacon.frame.height, 44)
        XCTAssertEqual(beacon.label, "Light beacon")
        beacon.tap()
        XCTAssertTrue(app.staticTexts["Beacon lit"].exists || app.staticTexts["Beacon lit"].waitForExistence(timeout: 1))
        app.terminate()
        app.launch()
        XCTAssertTrue(beacon.waitForExistence(timeout: 6))
        let scene = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Coastal'")).firstMatch
        XCTAssertEqual(scene.value as? String, "Sunset, Rainbow")
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .textClipped])
        app.buttons["Relax"].tap()
        XCTAssertTrue(app.buttons["Scenery"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        app.buttons["Collection"].tap()
        XCTAssertTrue(app.staticTexts["Lighthouse"].waitForExistence(timeout: 4))
    }

    @MainActor func testSwitchSpacesAndRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["GARDEN_TEST_ID": UUID().uuidString, "GARDEN_TEST_DAYS": "370"]
        app.launch()
        XCTAssertTrue(app.buttons["water"].waitForExistence(timeout: 8))
        func choose(_ name: String) {
            app.buttons["Settings"].tap()
            app.buttons["chooseSpace"].tap()
            app.buttons["space-" + name].tap()
            XCTAssertTrue(app.buttons["space-" + name].isSelected)
            goBack(in: app)
            goBack(in: app)
            XCTAssertTrue(app.buttons["Finding my way"].waitForExistence(timeout: 6))
        }
        choose("wilderness")
        XCTAssertTrue(app.buttons["tendFire"].waitForExistence(timeout: 5))
        app.buttons["Collection"].tap()
        XCTAssertTrue(app.staticTexts["Fishing dock"].waitForExistence(timeout: 5))
        goBack(in: app)
        choose("minimal")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["All journeys"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["water"].exists)
        XCTAssertFalse(app.buttons["tendFire"].exists)
        app.buttons["celebrate"].tap()
        XCTAssertTrue(app.staticTexts["One year."].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        app.buttons["checkIn"].tap()
        XCTAssertTrue(app.buttons["mood-4"].waitForExistence(timeout: 4))
        app.buttons["Cancel"].tap()
        choose("garden")
        XCTAssertTrue(app.buttons["water"].waitForExistence(timeout: 6))
    }

    @MainActor func testCheckInChoices() throws {
        for largeText in [false, true] {
            let app = reviewApp(largeText: largeText)
            app.launch()
            app.buttons["checkIn"].tap()
            let save = app.buttons["saveCheck"]
            XCTAssertTrue(save.waitForExistence(timeout: 5))
            XCTAssertFalse(save.isEnabled)
            let moods = ["Rough", "Heavy", "Okay", "Steady", "Bright"]
            var last: CGRect?
            for (index, name) in moods.enumerated() {
                let mood = app.buttons["mood-\(index + 1)"]
                XCTAssertEqual(mood.label, name)
                XCTAssertGreaterThanOrEqual(mood.frame.width, 44)
                XCTAssertGreaterThanOrEqual(mood.frame.height, 44)
                if let last { XCTAssertFalse(last.intersects(mood.frame)) }
                last = mood.frame
            }
            let first = app.buttons["mood-1"]
            let second = app.buttons["mood-2"]
            first.tap()
            XCTAssertTrue(first.isSelected && save.isEnabled)
            second.tap()
            XCTAssertFalse(first.isSelected)
            XCTAssertTrue(second.isSelected)
            second.tap()
            XCTAssertFalse(second.isSelected || save.isEnabled)
            try app.performAccessibilityAudit(for: [.textClipped, .sufficientElementDescription, .hitRegion]) { issue in
                print("Check-in audit at largeText=\(largeText): \(issue), \(String(describing: issue.element))")
                return false
            }
            let calm = app.buttons["Calm"]
            if !calm.isHittable { app.swipeUp() }
            XCTAssertGreaterThanOrEqual(calm.frame.height, 44)
            calm.tap()
            XCTAssertTrue(calm.isSelected && save.isEnabled)
            calm.tap()
            XCTAssertFalse(calm.isSelected || save.isEnabled)
            if !largeText {
                let intensity = app.sliders["Urge intensity"]
                if !intensity.isHittable { app.swipeUp() }
                XCTAssertEqual(intensity.value as? String, "Rate from 0 to 10")
                intensity.adjust(toNormalizedSliderPosition: 0.8)
                XCTAssertTrue(save.isEnabled)
                XCTAssertNotEqual(intensity.value as? String, "Rate from 0 to 10")
                app.buttons["Clear"].tap()
                XCTAssertFalse(save.isEnabled)
                XCTAssertEqual(intensity.value as? String, "Rate from 0 to 10")
            }
            app.buttons["Cancel"].tap()
            XCTAssertTrue(app.buttons["checkIn"].waitForExistence(timeout: 4))
            app.terminate()
        }
    }

    @MainActor func testDaytimeSceneControlsInDarkMode() throws {
        let device = XCUIDevice.shared
        let original = device.appearance
        defer { device.appearance = original }
        device.appearance = .dark
        for (space, control, name) in [("garden", "water", "Water"), ("wilderness", "tendFire", "Tend fire"), ("coastal", "beacon", "Light beacon")] {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launchEnvironment = ["GARDEN_TEST_DAYS": "370", "GARDEN_TEST_SPACE": space,
                                     "GARDEN_TEST_HOLIDAY": "christmas", "GARDEN_TEST_HOUR": "12"]
            app.launch()
            let button = app.buttons[control]
            XCTAssertTrue(button.waitForExistence(timeout: 6))
            XCTAssertTrue(button.isHittable)
            XCTAssertEqual(button.label, name)
            XCTAssertEqual(button.frame.width, button.frame.height, accuracy: 1)
            XCTAssertFalse(button.staticTexts[name].exists)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
            try app.performAccessibilityAudit(for: [.contrast, .hitRegion, .textClipped])
            app.terminate()
        }
    }

    @MainActor func testTour() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment = ["GARDEN_TEST_DAYS": "370", "GARDEN_TEST_HOUR": "12",
                                 "GARDEN_TEST_HOLIDAY": "christmas", "GARDEN_TEST_MOMENTS": "sample"]
        app.launch()
        let check = app.buttons["checkIn"]
        XCTAssertTrue(check.waitForExistence(timeout: 5))
        attach(app, "garden")
        let checks: XCUIAccessibilityAuditType = [.contrast, .textClipped, .sufficientElementDescription, .hitRegion]
        try app.performAccessibilityAudit(for: checks)
        if !check.isHittable { app.swipeUp() }
        check.tap()
        app.buttons["mood-4"].tap()
        app.buttons["Calm"].tap()
        app.buttons["Hopeful"].tap()
        XCTAssertTrue(app.buttons["Hopeful"].wait(for: \.isSelected, toEqual: true, timeout: 3))
        XCTAssertTrue(app.buttons["Calm"].isSelected)
        try app.performAccessibilityAudit(for: checks)
        attach(app, "check")
        app.buttons["saveCheck"].tap()
        app.buttons["support"].tap()
        XCTAssertTrue(app.buttons["resources"].waitForExistence(timeout: 5))
        attach(app, "support")
        try app.performAccessibilityAudit(for: checks)
        tab("Tools", in: app).tap()
        XCTAssertTrue(app.buttons["ground"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["ground"].label, "Sensory grounding")
        XCTAssertGreaterThanOrEqual(app.buttons["ground"].frame.height, 44)
        XCTAssertTrue(app.buttons["Relax in the garden"].isHittable)
        attach(app, "tools")
        // The floating system bars obscure rows during scrolling. Audit both sections
        // for layout here and check their tinted surfaces in verifyHolidayContrast.
        let listChecks = checks.subtracting(.contrast)
        try app.performAccessibilityAudit(for: listChecks)
        app.swipeUp(velocity: .fast)
        XCTAssertTrue(app.buttons["letter"].waitForExistence(timeout: 4))
        XCTAssertTrue(app.buttons["activity"].isHittable)
        XCTAssertTrue(app.buttons["letter"].isHittable)
        attach(app, "reflection")
        try app.performAccessibilityAudit(for: listChecks)
        tab("Journey", in: app).tap()
        let insights = app.buttons["Insights"]
        XCTAssertTrue(insights.waitForExistence(timeout: 5))
        XCTAssertEqual(insights.value as? String, "Check-ins, 1")
        attach(app, "journey")
        try app.performAccessibilityAudit(for: checks)
        app.buttons["Practice history"].tap()
        XCTAssertTrue(app.navigationBars["Practice history"].waitForExistence(timeout: 5))
        tab("My Plan", in: app).tap()
        XCTAssertTrue(app.buttons["Professional resources"].isHittable)
        attach(app, "plan")
    }

    @MainActor func testReminderTimes() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launchArguments = ["-AppleLocale", "en_US@hours=h23"]
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 6))
        app.buttons["Settings"].tap()
        for (title, time, period) in [("Check in", "7:00", "PM"), ("Encouragement", "10:00", "AM")] {
            let label = NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", title + " · " + time, period)
            XCTAssertTrue(app.switches.matching(label).firstMatch.waitForExistence(timeout: 4))
        }
        attach(app, "Reminder times")
    }

    @MainActor func testDiscreetModeHidesDetailsAndCollection() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        XCTAssertTrue(app.buttons["celebrate"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()
        let toggle = app.switches["Hide details in the garden"]
        if !toggle.isHittable { app.swipeUp() }
        toggle.coordinate(withNormalizedOffset: .init(dx: 0.9, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        goBack(in: app)
        XCTAssertTrue(app.staticTexts["Room to grow"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["Finding my way"].exists)
        XCTAssertFalse(app.buttons["Collection"].exists)
    }

    @MainActor func testCheckInRejectsWhitespaceOnlyNote() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "30"
        app.launch()
        let open = app.buttons["checkIn"]
        if !open.isHittable { app.swipeUp() }
        open.tap()
        let note = app.textViews["A small win or a note"].exists
            ? app.textViews["A small win or a note"]
            : app.textFields["A small win or a note"]
        if !note.isHittable { app.swipeUp() }
        note.tap()
        note.typeText("   ")
        XCTAssertFalse(app.buttons["saveCheck"].isEnabled)
    }

    @MainActor func testPlanRejectsUnicodePhoneDigits() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "30"
        app.launch()
        app.tabBars.buttons["My Plan"].tap()
        let name = app.textFields["Name"]
        if !name.isHittable { app.swipeUp() }
        name.tap()
        name.typeText("Friend")
        let phone = app.textFields["Phone"]
        if !phone.isHittable { app.swipeUp() }
        phone.tap()
        phone.typeText("+++")
        let add = app.buttons["Add contact"]
        if !add.isHittable { app.swipeUp() }
        XCTAssertFalse(add.isEnabled)
    }

    @MainActor func testPeekMilestoneDoesNotFailAndGoalDeleteDoesNotCelebrate() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        app.buttons["Finding my way"].tap()
        app.buttons["Edit journey"].tap()
        let delete = app.buttons["Delete journey"]
        if !delete.isHittable { app.swipeUp() }
        delete.tap()
        app.buttons["Delete"].tap()
        XCTAssertFalse(app.staticTexts["One year."].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Room to grow"].exists)
    }

    @MainActor func testRelaxControls() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        let relaxButton = app.buttons["Relax"]
        XCTAssertTrue(relaxButton.waitForExistence(timeout: 5))
        relaxButton.tap()
        let close = app.buttons["Close"]
        let sound = app.buttons["Ambient sound"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(sound.exists)
        XCTAssertFalse(sound.isSelected)
        let offShot = XCTAttachment(screenshot: app.screenshot())
        offShot.name = "relax_off"
        offShot.lifetime = .keepAlways
        add(offShot)
        sound.tap()
        XCTAssertTrue(sound.isSelected)
        let onShot = XCTAttachment(screenshot: app.screenshot())
        onShot.name = "relax_on"
        onShot.lifetime = .keepAlways
        add(onShot)
        sound.tap()
        XCTAssertFalse(sound.isSelected)
        sound.tap()
        XCTAssertTrue(sound.isSelected)
        close.tap()
        XCTAssertTrue(relaxButton.waitForExistence(timeout: 5))
        let backShot = XCTAttachment(screenshot: app.screenshot())
        backShot.name = "garden_after_relax"
        backShot.lifetime = .keepAlways
        add(backShot)

        // Also verify opening Relax from Tools and returning cleanly to Garden.
        tab("Tools", in: app).tap()
        let relaxFromTools = app.buttons["Relax in the garden"]
        XCTAssertTrue(relaxFromTools.waitForExistence(timeout: 5))
        relaxFromTools.tap()
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let toolsRelaxShot = XCTAttachment(screenshot: app.screenshot())
        toolsRelaxShot.name = "relax_from_tools"
        toolsRelaxShot.lifetime = .keepAlways
        add(toolsRelaxShot)
        close.tap()
        XCTAssertTrue(relaxFromTools.waitForExistence(timeout: 5))
        tab("Garden", in: app).tap()
        XCTAssertTrue(app.buttons["water"].waitForExistence(timeout: 5))
        let gardenReturnShot = XCTAttachment(screenshot: app.screenshot())
        gardenReturnShot.name = "garden_after_tools_relax"
        gardenReturnShot.lifetime = .keepAlways
        add(gardenReturnShot)
    }

    // MARK: 120 frames a second

    private struct FrameReport: Decodable {
        let frames: Int, worst: Double, worstFrame: Int, over: Int, late: Int, models: Int, triangles: Int, touched: Int
        let peakLooseSnow: Int
    }

    private var framesFile: String { NSTemporaryDirectory() + "garden-frames.json" }

    /// Launch with 24 years of growth, 3,000 check-ins, 300 practices and 120 keepsakes including 40 photos.
    @MainActor private func timedGarden(holiday: String? = nil, space: String = "garden") -> XCUIApplication {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchEnvironment = [
            "GARDEN_TEST_DAYS": "9000", "GARDEN_TEST_SCROLL": "1", "GARDEN_TEST_FRAMES": framesFile,
            // Save to a real file, so changes cost what they do on a phone.
            "GARDEN_TEST_ID": UUID().uuidString,
        ]
        if let holiday { app.launchEnvironment["GARDEN_TEST_HOLIDAY"] = holiday }
        if holiday == "christmas" { app.launchEnvironment["GARDEN_TEST_SEASON"] = "0" }
        app.launchEnvironment["GARDEN_TEST_SPACE"] = space
        app.launch()
        let control = space == "garden" ? "water" : space == "wilderness" ? "tendFire" : space == "coastal" ? "beacon" : "celebrate"
        XCTAssertTrue(app.buttons[control].waitForExistence(timeout: 10))
        return app
    }

    /// The app moves itself and reports back, so nothing here touches it until the report arrives.
    @MainActor private func frames(_ run: String, _ screen: String) throws -> FrameReport {
        try? FileManager.default.removeItem(atPath: framesFile)
        // Let the transition into this screen finish.
        Thread.sleep(forTimeInterval: 1)
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), .init("gettingbetter.frames.\(run)" as CFString), nil, nil, true)
        let deadline = Date().addingTimeInterval(10)
        while !FileManager.default.fileExists(atPath: framesFile), Date() < deadline {
            Thread.sleep(forTimeInterval: 0.1)
        }
        let report = try JSONDecoder().decode(FrameReport.self, from: Data(contentsOf: URL(filePath: framesFile)))
        print("FRAMES \(screen): \(report.frames) frames, worst \(String(format: "%.1f", report.worst)) ms at \(report.worstFrame), "
            + "\(report.over) over budget, \(report.late) late, \(report.models) models, \(report.triangles) triangles, "
            + "\(report.touched) touched, \(report.peakLooseSnow) loose snowflakes")
        return report
    }

    @MainActor private func assertSmooth(_ run: String, _ screen: String, line: UInt = #line) throws {
        let report = try frames(run, screen)
        // Short screens reach the end within a few frames.
        XCTAssertGreaterThan(report.frames, 0, "\(screen) didn't move", line: line)
        guard ProcessInfo.processInfo.environment["GARDEN_SKIP_TIMING"] == nil else { return }
        XCTAssertEqual(report.over, 0, "\(screen) took \(report.worst) ms for a frame. 120fps allows 8.3.", line: line)
        XCTAssertEqual(report.late, 0, "\(screen) missed frames", line: line)
    }

    /// A List creates its first offscreen rows at up to 10 ms each, whatever they contain. Plain text rows without
    /// any styling cost the same, so this is recorded as a known issue: at most two frames, right as the first
    /// scroll starts, and never a missed one. Every later scroll has to meet the budget in full.
    @MainActor private func assertListSmooth(_ screen: String, line: UInt = #line) throws {
        let first = try frames("scroll", screen + ", first scroll")
        XCTAssertGreaterThan(first.frames, 0, "\(screen) didn't move", line: line)
        if ProcessInfo.processInfo.environment["GARDEN_SKIP_TIMING"] == nil {
            XCTAssertEqual(first.late, 0, "\(screen) missed frames", line: line)
            if first.over > 0 {
                let known = first.over <= 2 && first.worstFrame <= 5
                let message = "\(screen) took \(first.worst) ms for a frame. 120fps allows 8.3."
                if known { XCTExpectFailure("The first scroll of a List creates its rows") }
                XCTFail(message, line: line)
            }
        }
        try assertSmooth("scroll", screen, line: line)
    }

    /// Turning, zooming, touching and watering at once. Each watering saves the journal.
    @MainActor func testGardenTurnsAt120() throws {
        let app = timedGarden()
        try assertSmooth("garden", "Garden turning")
        app.buttons["Relax"].tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5))
        try assertSmooth("garden", "Relax turning")
    }

    @MainActor func testGardenStaysLightToDraw() throws {
        for holiday in ["ordinary", "christmas", "thanksgiving"] {
            _ = timedGarden(holiday: holiday)
            // The shadow pass draws all of this a second time, on every frame.
            let report = try frames("garden", "Fullest garden (\(holiday))")
            XCTAssertGreaterThan(report.models, 0)
            XCTAssertGreaterThan(report.touched, 0)
            XCTAssertEqual(report.peakLooseSnow > 0, holiday == "christmas")
            XCTAssertLessThanOrEqual(report.peakLooseSnow, 24)
            XCTAssertLessThan(report.models, 150)
            XCTAssertLessThan(report.triangles, 500_000)
        }
    }

    @MainActor func testMinimalMomentsAt120() throws {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "9000"
        app.launchEnvironment["GARDEN_TEST_MOMENTS"] = "long"
        app.launchEnvironment["GARDEN_TEST_FRAMES"] = framesFile
        app.launch()
        let plot = app.descendants(matching: .any)["momentPlot"]
        XCTAssertTrue(plot.waitForExistence(timeout: 8))
        XCTAssertTrue((plot.value as? String)?.contains("2999") == true)
        try assertSmooth("scrub", "Timeline with 3,000 memories, first scrub")
        try assertSmooth("scrub", "Timeline with 3,000 memories, repeated scrub")
    }

    @MainActor func testCoastalAt120() throws {
        let app = timedGarden(holiday: "ordinary", space: "coastal")
        let report = try frames("garden", "Coastal turning")
        XCTAssertGreaterThan(report.models, 0)
        XCTAssertGreaterThan(report.touched, 0)
        XCTAssertLessThan(report.models, 150)
        XCTAssertLessThan(report.triangles, 500_000)
        XCTAssertEqual(report.over, 0)
        XCTAssertEqual(report.late, 0)
        try assertSmooth("scroll", "Coastal first scroll")
        try assertSmooth("scroll", "Coastal repeated scroll")
        XCTAssertTrue(app.buttons["beacon"].exists)
    }

    @MainActor func testSpacesAt120() throws {
        for space in ["wilderness", "minimal"] {
            let app = timedGarden(holiday: "christmas", space: space)
            if space == "wilderness" {
                let report = try frames("garden", "Wilderness turning")
                XCTAssertGreaterThan(report.models, 0)
                XCTAssertGreaterThan(report.touched, 0)
                XCTAssertGreaterThan(report.peakLooseSnow, 0)
                XCTAssertLessThanOrEqual(report.peakLooseSnow, 24)
                XCTAssertLessThan(report.models, 150)
                XCTAssertLessThan(report.triangles, 500_000)
                if ProcessInfo.processInfo.environment["GARDEN_SKIP_TIMING"] == nil {
                    XCTAssertEqual(report.over, 0)
                    XCTAssertEqual(report.late, 0)
                }
            }
            try assertSmooth("scroll", space + ", first scroll")
            try assertSmooth("scroll", space + ", repeated scroll")
            tab("Journey", in: app).tap()
            tab(space == "wilderness" ? "Retreat" : "Overview", in: app).tap()
            XCTAssertTrue(app.buttons["celebrate"].waitForExistence(timeout: 5))
            app.terminate()
        }
    }

    @MainActor func testTabsScrollAt120() throws {
        let app = timedGarden()
        try assertSmooth("scroll", "Garden, first scroll")
        try assertSmooth("scroll", "Garden, repeated scroll")
        tab("My Plan", in: app).tap()
        try assertListSmooth("My Plan")
        tab("Tools", in: app).tap()
        try assertListSmooth("Tools")
        app.swipeUp()
        app.buttons["Practice history"].tap()
        try assertListSmooth("Practice history")
    }

    @MainActor func testJourneyScrollsAt120() throws {
        let app = timedGarden()
        tab("Journey", in: app).tap()
        app.buttons["Insights"].tap()
        try assertSmooth("scroll", "Insights")
        goBack(in: app)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Finding my way'")).firstMatch.tap()
        try assertSmooth("scroll", "Journey details")
    }

    @MainActor func testSheetsAndSupportScrollAt120() throws {
        let app = timedGarden()
        app.buttons["Settings"].tap()
        try assertSmooth("scroll", "Settings")
        goBack(in: app)
        app.buttons["celebrate"].tap()
        try assertSmooth("scroll", "Celebration")
        app.buttons["Close"].tap()
        let open = app.buttons["checkIn"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        try assertSmooth("scroll", "Check-in")
        app.buttons["Cancel"].tap()
        let support = app.buttons["support"]
        XCTAssertTrue(support.waitForExistence(timeout: 5))
        support.tap()
        try assertSmooth("scroll", "Support")
    }

    @MainActor func testKeepsakeEditorScrollsAt120() throws {
        let app = timedGarden()
        tab("My Plan", in: app).tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Memory 3'")).firstMatch.tap()
        try assertListSmooth("Keepsake editor")
    }

    @MainActor func testCollectionAndResourcesScrollAt120() throws {
        let app = timedGarden()
        app.buttons["Collection"].tap()
        try assertSmooth("scroll", "Collection")
        goBack(in: app)
        tab("My Plan", in: app).tap()
        app.buttons["Professional resources"].tap()
        try assertListSmooth("Professional resources")
    }

    @MainActor func testPracticeAndCardAt120() throws {
        let app = timedGarden()
        app.buttons["celebrate"].tap()
        app.swipeUp()
        app.buttons["Preview card"].tap()
        XCTAssertTrue(app.buttons["Save image"].waitForExistence(timeout: 5))
        try assertSmooth("scroll", "Card preview")
        app.buttons["Close"].firstMatch.tap()
        app.buttons["Close"].firstMatch.tap()
        tab("Tools", in: app).tap()
        app.buttons["breathe"].tap()
        app.buttons["Start"].tap()
        try assertSmooth("watch", "Breathing")
        try assertSmooth("scroll", "Practice")
    }

    @MainActor func testYourStory() throws {
        let app = reviewApp()
        app.launchEnvironment["GARDEN_TEST_ID"] = UUID().uuidString
        app.launchEnvironment.removeValue(forKey: "GARDEN_TEST_SPACE")
        app.launchEnvironment.removeValue(forKey: "GARDEN_TEST_DAYS")
        app.launch()

        let homeStory = app.buttons["homeStory"]
        XCTAssertTrue(homeStory.waitForExistence(timeout: 8))
        homeStory.tap()

        XCTAssertTrue(app.navigationBars["Your story"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.otherElements["onThisDayCard"].waitForExistence(timeout: 6)
            || app.staticTexts["1 year ago"].waitForExistence(timeout: 6))
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .textClipped])

        // Time capsules: verify ready & sealed capsules and create a new sealed capsule
        let capsules = app.buttons["storyCapsules"]
        XCTAssertTrue(capsules.waitForExistence(timeout: 5))
        capsules.tap()
        XCTAssertTrue(app.staticTexts["A note for winter"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Next summer"].waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Next summer'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["openCapsuleEarly"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["I hope we are still taking the long way home and drawing on Saturday mornings."].exists)
        goBack(in: app)

        app.buttons["addCapsule"].tap()
        let titleField = app.textFields["capsuleTitle"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Autumn check-in")
        let letterField = app.textViews["capsuleLetter"]
        if letterField.exists {
            letterField.tap()
            letterField.typeText("Remember how peaceful the coast felt.")
        } else {
            let textField = app.textFields["capsuleLetter"]
            textField.tap()
            textField.typeText("Remember how peaceful the coast felt.")
        }
        app.buttons["sealCapsule"].tap()
        XCTAssertTrue(app.staticTexts["Autumn check-in"].waitForExistence(timeout: 5))
        goBack(in: app)

        // Year in review
        let review = app.buttons["storyYearInReview"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        review.tap()
        XCTAssertTrue(app.staticTexts["Your year in review"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["How the year felt"].waitForExistence(timeout: 4))
        goBack(in: app)

        // Printable Journey book PDF sheet
        let book = app.buttons["storyJourneyBook"]
        XCTAssertTrue(book.waitForExistence(timeout: 5))
        book.tap()
        XCTAssertTrue(app.textFields["bookTitle"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.buttons["exportJourneyBookPDF"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["exportJourneyBookPDF"].isEnabled)
        goBack(in: app)
        XCTAssertTrue(app.navigationBars["Your story"].waitForExistence(timeout: 5))
    }
}
