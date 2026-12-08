import XCTest

/// Walks the live-demo path (docs/DEMO_SCRIPT.md) and keeps a screenshot of each step.
final class DemoWalkthroughUITests: XCTestCase {
    @MainActor
    func testDemoPath() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(element("today.mission", in: app).waitForExistence(timeout: 8))
        snap("1-today-mission", app)

        scrollTo(element("today.whatHelped", in: app), in: app)
        snap("2-today-reflect", app)

        app.swipeDown(); app.swipeDown(); app.swipeDown()
        tap("today.promises", in: app)
        let count = element("promises.requestCount", in: app)
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, "0", "The default build should make no web requests")
        snap("3-promises", app)
        tap("Back", in: app)

        tap("today.focusHistory", in: app)
        XCTAssertTrue(app.staticTexts["Focus Laboratory"].waitForExistence(timeout: 5))
        if !app.staticTexts["lab.exampleHistory"].waitForExistence(timeout: 2) { tap("Show example sessions", in: app) }
        tap("Inspect model evidence", in: app)
        XCTAssertTrue(element("explain.chart", in: app).waitForExistence(timeout: 5), "A learned model shows the fit chart")
        XCTAssertTrue(app.staticTexts["Top reasons"].exists || app.staticTexts["TOP REASONS"].exists)
        snap("4-why-learned", app)
        app.swipeUp()
        snap("5-why-what-would-change", app)
        app.buttons["Done"].tap()
        tap("Back", in: app)

        tap("study.open", in: app)
        XCTAssertTrue(element("study.ownLength", in: app).waitForExistence(timeout: 8))
        snap("6-coach", app)
        tap("study.moreTools", in: app)
        tap("Break a goal into steps", in: app)
        tap("coach.back", in: app)
        XCTAssertTrue(app.staticTexts["Your next focus block"].waitForExistence(timeout: 5), "Coach screen has a way back")
    }

    @MainActor
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func scrollTo(_ target: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !(target.exists && target.isHittable) { app.swipeUp() }
    }

    @MainActor
    private func tap(_ label: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let control = app.buttons[label]
        XCTAssertTrue(control.waitForExistence(timeout: 8), label, file: file, line: line)
        // Keep the control clear of the tab bar at the bottom of Today.
        for _ in 0..<6 where !control.isHittable || control.frame.maxY > app.frame.maxY - 130 { app.swipeUp() }
        control.tap()
    }

    @MainActor
    private func snap(_ name: String, _ app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
