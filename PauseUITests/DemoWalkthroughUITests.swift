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

        tap("study.open", in: app)
        XCTAssertTrue(element("study.ownLength", in: app).waitForExistence(timeout: 8))
        snap("4-coach", app)
        let preview = element("study.examplePreview", in: app)
        scrollTo(preview, in: app)
        preview.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(element("study.exampleBadge", in: app).waitForExistence(timeout: 8), "Example data is labelled")
        XCTAssertFalse(element("study.start", in: app).isEnabled, "Example previews can't start a real session")
        tap("study.why", in: app)
        XCTAssertTrue(element("explain.chart", in: app).waitForExistence(timeout: 5), "A learned model shows the fit chart")
        XCTAssertTrue(app.staticTexts["Top reasons"].exists || app.staticTexts["TOP REASONS"].exists)
        snap("5-why-learned", app)
        app.swipeUp()
        snap("6-why-what-would-change", app)
        app.buttons["Done"].tap()
        scrollTo(preview, in: app)
        preview.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertTrue(element("study.exampleBadge", in: app).waitForNonExistence(timeout: 5))
        tap("study.moreTools", in: app)
        tap("Break a goal into steps", in: app)
        tap("coach.back", in: app)
        XCTAssertTrue(app.staticTexts["Your next focus block"].waitForExistence(timeout: 5), "Coach screen has a way back")
    }

    /// The demo path still works at the largest accessibility text size.
    @MainActor
    func testLargestTextSize() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(element("today.mission", in: app).waitForExistence(timeout: 8))
        snap("large-1-today", app)
        tap("today.promises", in: app)
        let count = element("promises.requestCount", in: app)
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertEqual(count.label, "0")
        snap("large-2-promises", app)
        tap("Back", in: app)
        tap("study.open", in: app)
        XCTAssertTrue(element("study.examplePreview", in: app).waitForExistence(timeout: 8))
        snap("large-3-coach", app)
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
