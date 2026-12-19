import XCTest

final class GardenTests: XCTestCase {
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
    }

    @MainActor func testTwoQuickCheckIns() {
        let app = XCUIApplication()
        app.launchEnvironment["GARDEN_TEST_DAYS"] = "30"
        app.launch()
        for value in [3,4] {
            let begin = Date()
            let open = app.buttons["checkIn"]
            if !open.isHittable { app.swipeUp() }
            open.tap()
            app.buttons["mood-\(value)"].tap()
            app.buttons["saveCheck"].tap()
            XCTAssertTrue(open.waitForExistence(timeout:4))
            XCTAssertLessThan(Date().timeIntervalSince(begin),30)
        }
        app.tabBars.buttons["Journey"].tap()
        app.buttons["Insights"].tap()
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["2"].exists || app.descendants(matching:.any)["entries"].label.contains("2"))
    }
}
