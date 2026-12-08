import XCTest

final class AdaptiveFocusUITests: XCTestCase {
    @MainActor
    func testLaunchAndRelaunchOpenTodayWithLegacySetupIncomplete() {
        let app = XCUIApplication()
        app.launchArguments = ["-onboardingComplete", "NO"]
        for _ in 0..<2 {
            app.launch()
            XCTAssertTrue(app.buttons["today.focusHistory"].waitForExistence(timeout: 8))
            XCTAssertFalse(app.textFields["First name or nickname"].exists)
            app.terminate()
        }
    }

    @MainActor
    func testExamplesAreAvailableFromToday() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        open("today.focusHistory", in: app)
        if !app.staticTexts["lab.exampleHistory"].exists {
            open("Show example sessions", in: app)
        }
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "30 observations"))
            .firstMatch.waitForExistence(timeout: 5))
        open("Show my sessions", in: app)
        XCTAssertTrue(app.staticTexts["lab.exampleHistory"].waitForNonExistence(timeout: 5))
        open("Back", in: app)
        open("today.smartPlanner", in: app)
        if !app.staticTexts["planner.exampleAssignments"].exists {
            open("Show example assignments", in: app)
        }
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Outline history essay"))
            .firstMatch.waitForExistence(timeout: 5))
        open("planner.compare", in: app)
        XCTAssertTrue(app.staticTexts["Plan based on example assignments"].waitForExistence(timeout: 10))
        open("Back", in: app)
        open("tab.insights", in: app)
        XCTAssertTrue(app.staticTexts["Fourteen-day picture"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testSimulationAndScheduler() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        open("study.open", in: app)
        open("study.moreTools", in: app)
        open("Focus history", in: app)
        open("lab.demo", in: app)
        for count in [0, 4, 8] { open("Advance simulated sessions (\(count)/24)", in: app) }
        XCTAssertTrue(app.staticTexts["12 observations · 12 eligible for learning"].exists)
        open("Back", in: app)
        open("study.moreTools", in: app)
        open("Smart Planner", in: app)
        if !app.staticTexts["planner.exampleAssignments"].exists {
            open("Show example assignments", in: app)
        }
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
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let study = app.buttons["study.open"]
        XCTAssertTrue(study.waitForExistence(timeout: 8))
        study.tap()
        let reason = app.buttons["Why this recommendation?"]
        XCTAssertTrue(reason.waitForExistence(timeout: 8))
        if !reason.isHittable { app.swipeUp() }
        reason.tap()
        XCTAssertTrue(app.staticTexts["Suggestion"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["What would change this"].exists)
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
        // A coached session returns to the coach, not to Today.
        XCTAssertTrue(app.staticTexts["Your next focus block"].waitForExistence(timeout: 8))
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
