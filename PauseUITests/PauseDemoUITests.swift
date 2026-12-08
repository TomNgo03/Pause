import XCTest

final class PauseDemoUITests: XCTestCase {
    @MainActor
    func testAdmissionsDemo() throws {
        try exerciseDemo(timed: true)
    }

    @MainActor
    func testCareDemoRegression() throws {
        try exerciseDemo(timed: false)
    }

    @MainActor
    private func exerciseDemo(timed: Bool) throws {
        continueAfterFailure = false
        func beat(_ seconds: UInt32) { if timed { sleep(seconds) } }
        let app = XCUIApplication()
        app.launchArguments = ["-ui-demo"]
        app.launch()

        // Let the essay-led opening establish the problem and design process.
        beat(53)
        let closeStory = app.buttons["demo.close"]
        XCTAssertTrue(closeStory.waitForExistence(timeout: 4))
        closeStory.tap()
        beat(4)

        // Use the real decision flow and deliberately choose a better moment.
        let choose = app.buttons["today.choose"]
        XCTAssertTrue(choose.waitForExistence(timeout: 4))
        choose.tap()
        beat(3)
        app.buttons["routine.later"].tap()
        beat(2)
        app.buttons["In 10 minutes"].tap()
        beat(4)

        // Inspect the routine and the rationale behind its supportive wording.
        app.buttons["tab.routines"].tap()
        beat(4)
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Check inhaler")).firstMatch.tap()
        beat(5)
        app.buttons["routine.detail.close"].tap()
        beat(3)

        // Practice a real guide whose support intentionally fades.
        app.buttons["tab.guides"].tap()
        beat(4)
        app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Attach a document")).firstMatch.tap()
        beat(4)
        let reveal = app.buttons["guide.reveal"]
        if reveal.waitForExistence(timeout: 3) { reveal.tap() }
        beat(3)
        for _ in 0..<4 {
            let next = app.buttons["guide.next"]
            guard next.waitForExistence(timeout: 2) else { break }
            next.tap()
            beat(3)
        }
        beat(3)

        // Show that each insight is derived from the local interaction history.
        app.buttons["tab.insights"].tap()
        beat(5)
        app.swipeUp(velocity: .slow)
        beat(5)
        app.swipeUp(velocity: .slow)
        beat(5)
        app.swipeDown(velocity: .slow)
        beat(4)

        // Close on the local profile and its ethical design commitments.
        app.buttons["tab.you"].tap()
        beat(8)
    }
}
