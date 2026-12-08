import XCTest
@testable import Pause

final class SessionLogicTests: XCTestCase {
    func testNicknameIsOptionalAndUsesTheExistingNamePreference() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let preferences = PreferencesStore(defaults: defaults)
        XCTAssertEqual(preferences.nickname, "")
        defaults.set("Huy", forKey: "displayName")
        XCTAssertEqual(preferences.nickname, "Huy")
        preferences.nickname = "  Huy Tran \n"
        XCTAssertEqual(PreferencesStore(defaults: defaults).nickname, "Huy Tran")
        preferences.nickname = " "
        XCTAssertNil(defaults.string(forKey: "displayName"))
    }

    func testPlannedMinutesUsesAbsoluteDates() {
        let start = Date(timeIntervalSince1970: 1_000)
        let draft = SessionDraft(intention: .learning, plannedStart: start, plannedEnd: start.addingTimeInterval(600))
        XCTAssertEqual(draft.plannedMinutes, 10)
    }

    @MainActor
    func testPrototypeServiceStartsSession() async {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        let model = AppModel(screenTime: PrototypeScreenTimeService())
        let now = Date.now
        await model.start(SessionDraft(intention: .message, plannedStart: now, plannedEnd: now.addingTimeInterval(300)))
        XCTAssertEqual(model.route, .active)
        XCTAssertNotNil(model.activeSession)
        await model.cancelSession()
    }

    func testOfflineAIPlanStaysWithinAvailableTime() throws {
        let request = AIPlanRequest(task: "Review biology", deadline: .now.addingTimeInterval(86_400), availableMinutes: 45, energy: .medium, style: .short)
        let plan = AIPlanningService().offlinePlan(request)
        let validated = try PlanValidator.validate(plan, availableMinutes: 45)
        XCTAssertLessThanOrEqual(validated.totalMinutes, 45)
        XCTAssertFalse(validated.steps.isEmpty)
    }

    func testCoachProvidesThreePlanOptionsWithoutModel() async throws {
        let result = try await AIPlanningService().createPlanOptions(
            for: "Learn enough coding to begin LeetCode",
            availableMinutes: 90
        )
        XCTAssertEqual(result.plans.count, 3)
        XCTAssertTrue(result.plans.allSatisfy { !$0.steps.isEmpty && $0.totalMinutes <= 90 })
    }

    func testValidatorRejectsOversizedPlan() {
        let steps = (0..<3).map { _ in AIPlanStep(title: "Work", durationMinutes: 60, breakMinutes: 20, intention: .learning) }
        let invalid = AIPlan(title: "Too long", summary: "", totalMinutes: 240, steps: steps, safetyNote: nil)
        XCTAssertThrowsError(try PlanValidator.validate(invalid, availableMinutes: 30))
    }

    func testAnalyticsKeepsSkippedReflectionsOutOfCompletionRate() {
        let start = Date.now.addingTimeInterval(-3_600)
        var draft = SessionDraft(
            intention: .learning,
            plannedStart: start,
            plannedEnd: start.addingTimeInterval(2_400),
            actualEnd: start.addingTimeInterval(2_400),
            task: "Finish one chapter"
        )
        draft.actualEnd = draft.plannedEnd
        let session = IntentionalSession(draft: draft, outcome: .yes, control: .inControl)
        let skipped = IntentionalSession(draft: draft, outcome: .skipped, control: .skipped)
        let summary = SessionAnalytics.summarize([session, skipped])
        XCTAssertEqual(summary.totalSessions, 2)
        XCTAssertEqual(summary.reflectedSessions, 1)
        XCTAssertEqual(summary.completionRate, 1)
    }
}
