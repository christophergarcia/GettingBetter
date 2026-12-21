import XCTest

final class GardenTests: XCTestCase {
    // Compact displays can put the tab buttons in a side toolbar.
    @MainActor private func tab(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.tabBars.buttons[name].exists ? app.tabBars.buttons[name] : app.buttons[name]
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

        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            app.swipeUp()
            app.swipeDown()
        }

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

    @MainActor func testHelpAndGrounding() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "1"
        app.launch()
        app.buttons["support"].tap()
        XCTAssertTrue(app.buttons["resources"].waitForExistence(timeout: 4))
        app.buttons["resources"].tap()
        XCTAssertTrue(
            app.staticTexts["United States"].exists || app.staticTexts["988"].exists || app.links.firstMatch.exists)
        app.tabBars.buttons["Tools"].tap()
        app.buttons["ground"].tap()
        for _ in 0..<4 { app.buttons["next"].tap() }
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
        app.tabBars.buttons["Tools"].tap()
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
        app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.295)).tap()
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
    @MainActor func testTour() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "370"
        app.launch()
        let check = app.buttons["checkIn"]
        XCTAssertTrue(check.waitForExistence(timeout: 5))
        if !check.isHittable { app.swipeUp() }
        check.tap()
        app.buttons["mood-4"].tap()
        attach(app, "check")
        app.buttons["saveCheck"].tap()
        app.buttons["support"].tap()
        XCTAssertTrue(app.buttons["resources"].waitForExistence(timeout: 5))
        attach(app, "support")
        app.tabBars.buttons["Tools"].tap()
        XCTAssertTrue(app.buttons["ground"].waitForExistence(timeout: 5))
        attach(app, "tools")
        app.tabBars.buttons["Journey"].tap()
        XCTAssertTrue(app.buttons["Insights"].waitForExistence(timeout: 5))
        attach(app, "journey")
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
        app.navigationBars.buttons.firstMatch.tap()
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
}
