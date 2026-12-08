import XCTest

final class AdaptiveFocusUITests: XCTestCase {
    @MainActor
    func testSimulationAndScheduler() {
        let app = XCUIApplication()
        app.launchArguments = ["-onboardingComplete", "YES"]
        app.launch()
        open("study.open", in: app)
        open("Focus Laboratory", in: app)
        let toggle = app.switches["lab.demo"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        for count in [0, 4, 8] { open("Advance simulated sessions (\(count)/24)", in: app) }
        XCTAssertTrue(app.staticTexts["12 observations · 12 eligible for learning"].exists)
        open("Back", in: app)
        open("Smart Planner", in: app)
        open("Try a sample workload", in: app)
        open("Compare plans", in: app)
        XCTAssertTrue(app.staticTexts["All work fits checked constraints"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Plan timeline"].isHittable)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "adaptive-study-schedule"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testExplanationAndOptionalReflection() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-onboardingComplete", "YES"]
        app.launch()
        let study = app.buttons["study.open"]
        XCTAssertTrue(study.waitForExistence(timeout: 8))
        study.tap()
        let reason = app.buttons["Why this recommendation?"]
        XCTAssertTrue(reason.waitForExistence(timeout: 8))
        if !reason.isHittable { app.swipeUp() }
        reason.tap()
        XCTAssertTrue(app.staticTexts["Decision"].waitForExistence(timeout: 5))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "adaptive-focus-explanation"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        app.buttons["Done"].tap()
        let intention = app.textFields["study.intention"]
        if !intention.isHittable { app.swipeDown() }
        intention.tap()
        intention.typeText("Review notes\n")
        let start = app.buttons["study.start"]
        for _ in 0..<4 where !start.isHittable { app.swipeUp() }
        start.tap()
        XCTAssertTrue(app.buttons["endSession"].waitForExistence(timeout: 8))
        app.buttons["endSession"].tap()
        app.buttons["Finish and reflect"].tap()
        let skip = app.buttons["Skip for now"]
        for _ in 0..<5 where !skip.isHittable { app.swipeUp() }
        XCTAssertTrue(skip.isHittable)
        skip.tap()
        XCTAssertTrue(study.waitForExistence(timeout: 8))
    }

    @MainActor
    private func open(_ label: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let control = app.buttons[label]
        XCTAssertTrue(control.waitForExistence(timeout: 8), label, file: file, line: line)
        for _ in 0..<5 where !control.isHittable { app.swipeUp() }
        XCTAssertTrue(control.isHittable, label, file: file, line: line)
        control.tap()
    }
}
