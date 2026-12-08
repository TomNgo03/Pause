import XCTest
import PauseCore
@testable import Pause

final class AdaptiveStudyTests: XCTestCase {
    func testExampleDataFeedsLearningAndSchedulingWithoutSavingRecords() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let history = ExampleData.observations(now: now)
        XCTAssertEqual(history.count, 30)
        XCTAssertTrue(history.allSatisfy { $0.end < now })
        XCTAssertEqual(AdaptiveFocus.recommend(FocusContext(), history: history, now: now)?.policy, .linear)
        XCTAssertEqual(ExampleData.routineInsights(now: now).activity.count, 14)

        let assignments = ExampleData.assignments()
        XCTAssertEqual(assignments.count, 5)
        let constraints = StudyConstraints(windows: [540..<720, 780..<1080])
        for strategy in ScheduleStrategy.allCases {
            let schedule = try StudyScheduler.solve(assignments, constraints: constraints, strategy: strategy)
            XCTAssertFalse(schedule.blocks.isEmpty)
            try StudyScheduler.validate(schedule.blocks, tasks: assignments, constraints: constraints)
        }
    }

    // Model, scheduler and reflection-lexicon tests live in Packages/PauseCore/Tests.
    func testInterventionsAbstain() {
        let now = Date.now
        let context = FocusContext(energy: 1)
        XCTAssertEqual(InterventionPolicy.suggest(context: context, enabled: false, now: now, shown: [], recentlyDeclined: false), .none)
        XCTAssertEqual(InterventionPolicy.suggest(context: context, enabled: true, now: now, shown: [now], recentlyDeclined: false), .none)
        XCTAssertEqual(InterventionPolicy.suggest(context: context, enabled: true, now: now, shown: [], recentlyDeclined: true), .none)
        XCTAssertEqual(InterventionPolicy.suggest(context: context, enabled: true, now: now, shown: [], recentlyDeclined: false), .breakSuggestion)
    }

    @MainActor
    func testPersistenceConsentExportAndWithdrawal() throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let url = directory.appending(path: "study.json")
        let store = FocusStudyStore(url: url)
        defer { try? FileManager.default.removeItem(at: directory) }
        let enrollment = StudyEnrollment()
        XCTAssertNil(try store.exportResearch())
        store.edit { $0.enrollment = enrollment }
        let row = try observation(FocusContext(), now: .now)
        store.save(row, enrollmentID: nil, completed: false, override: false, interventionCount: 0)
        XCTAssertEqual(store.record.events.count, 0)
        let eligible = try observation(FocusContext(), now: .now)
        store.save(eligible, enrollmentID: enrollment.participant, completed: true, override: false, interventionCount: 0)
        store.save(eligible, enrollmentID: enrollment.participant, completed: true, override: false, interventionCount: 0)
        let reopened = FocusStudyStore(url: url)
        XCTAssertEqual(reopened.record.observations.count, 2)
        let data = try XCTUnwrap(reopened.exportResearch())
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["schema", "participant", "condition", "withdrawn", "events"])
        let events = try XCTUnwrap(json["events"] as? [[String: Any]])
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(Set(events[0].keys), ["relativeDay", "duration", "completed", "intention", "accepted",
                                           "overridden", "interventionCount", "technicalError"])
        reopened.withdraw()
        XCTAssertNil(try reopened.exportResearch())
        XCTAssertTrue(reopened.record.events.isEmpty)
        reopened.delete()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testLegacyDraftDecodes() throws {
        let data = Data(#"{"id":"A9A59B66-1E1A-4527-AB15-B1816C111878","intention":"Learn something","plannedStart":0,"plannedEnd":900,"extensionMinutes":0,"task":"","energy":"Steady","expectedDistraction":"Nothing specific","successStatement":""}"#.utf8)
        let parsed = try JSONDecoder().decode(SessionDraft.self, from: data)
        XCTAssertNil(parsed.focusDecision)
        XCTAssertNil(parsed.timerPausedAt)
        XCTAssertEqual(parsed.plannedMinutes, 15)
    }

    private func observation(_ context: FocusContext, now: Date) throws -> FocusObservation {
        let choice = try XCTUnwrap(AdaptiveFocus.recommend(context, history: [], now: now))
        return FocusObservation(id: UUID(), end: now, decision: choice, actual: choice.minutes, followed: true,
                                hour: context.hour, feedback: FocusFeedback(intention: 1), themes: [],
                                interruption: nil, interventionHelpful: nil)
    }
}
