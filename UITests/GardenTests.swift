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
}
