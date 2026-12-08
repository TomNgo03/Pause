import XCTest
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

    func testRewardRenormalizesAndAbstains() {
        XCTAssertNil(FocusFeedback().reward)
        XCTAssertNil(FocusFeedback(suitability: 1).reward)
        XCTAssertNil(FocusFeedback(intention: .nan).reward)
        XCTAssertEqual(FocusFeedback(intention: 0.5).reward, 0.5)
        XCTAssertEqual(FocusFeedback(intention: 1, control: 0).reward ?? -1, 0.45 / 0.7, accuracy: 1e-10)
    }

    func testFeatureBoundsMissingHistoryAndTimeLeakage() throws {
        let now = Date(timeIntervalSince1970: 1000)
        let context = FocusContext(minutes: 40, energy: 2, difficulty: 3, hour: 6)
        let future = try observation(context, now: now.addingTimeInterval(10))
        let x = BehavioralFeatureEngine.vector(context, history: [future], before: now)
        XCTAssertEqual(x.count, BehavioralFeatureEngine.labels.count)
        XCTAssertEqual(x[4], 1, accuracy: 1e-9)
        XCTAssertEqual(x[5], 0, accuracy: 1e-9)
        XCTAssertEqual(x.last, 0)
        XCTAssertTrue(x.allSatisfy { abs($0) <= 1 })
        XCTAssertEqual(BehavioralFeatureEngine.vector(context, history: [future], before: now.addingTimeInterval(20)).last, 1)
    }

    func testColdStartOverrideAndPolicyEligibility() throws {
        let now = Date(timeIntervalSince1970: 5000)
        let input = FocusContext(minutes: 28, energy: 1)
        let history = try (1...12).map { try observation(input, now: now.addingTimeInterval(-Double($0))) }
        XCTAssertEqual(AdaptiveFocus.recommend(input, history: Array(history.prefix(9)), now: now)?.policy, .rules)
        XCTAssertEqual(AdaptiveFocus.recommend(input, history: history, now: now)?.policy, .linear)
        let overrides = history.map {
            FocusObservation(id: $0.id, end: $0.end, decision: $0.decision, actual: 20, followed: false,
                             hour: 12, feedback: $0.feedback, themes: [], interruption: nil, interventionHelpful: nil)
        }
        XCTAssertEqual(AdaptiveFocus.recommend(input, history: overrides, now: now)?.policy, .rules)
        XCTAssertNil(AdaptiveFocus.recommend(FocusContext(minutes: 5), history: [], now: now))
        for budget in 5...65 {
            let context = FocusContext(minutes: budget, energy: 1)
            for policy in FocusPolicy.allCases {
                let result = AdaptiveFocus.recommend(context, history: history, policy: policy, now: now, explorationSample: 0.032)
                XCTAssertEqual(result, AdaptiveFocus.recommend(context, history: history, policy: policy, now: now, explorationSample: 0.032))
                if let result {
                    XCTAssertTrue(context.actions.contains(result.minutes))
                    XCTAssertFalse(result.alternatives.contains(result.minutes))
                }
            }
        }
    }

    func testLinUCBSharedFixture() throws {
        struct Fixture: Decodable {
            struct Row: Decodable { let features: [Double]; let reward: Double }
            let context: [Double]
            let observations: [Row]
            let discount: Double
            let expectedReward: Double
            let expectedUncertainty: Double
            let expectedContributions: [Double]
        }
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "policy_fixture", withExtension: "json"))
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        let result = AdaptiveFocus.linear(fixture.context, observations: fixture.observations.map { ($0.features, $0.reward) },
                                         discount: fixture.discount)
        XCTAssertEqual(result.0, fixture.expectedReward, accuracy: 1e-9)
        XCTAssertEqual(result.1, fixture.expectedUncertainty, accuracy: 1e-9)
        for (value, expected) in zip(result.2, fixture.expectedContributions) {
            XCTAssertEqual(value, expected, accuracy: 1e-9)
        }
        let stressed = AdaptiveFocus.linear([1, 1], observations: Array(repeating: ([1, 1], 1), count: 120), discount: 0.98)
        XCTAssertTrue(stressed.0.isFinite && stressed.1.isFinite)
    }

    func testScheduleDependenciesProtectedTimeAndReplanning() throws {
        let first = StudyTask(title: "Read", deadline: 100, effort: 25)
        var second = StudyTask(title: "Write", deadline: 140, effort: 35)
        second.dependencies = [first.id]
        let constraints = StudyConstraints(windows: [0..<150], protected: [40..<60], dailyCap: 75)
        for strategy in ScheduleStrategy.allCases {
            let result = try StudyScheduler.solve([second, first], constraints: constraints, strategy: strategy)
            XCTAssertEqual(result.unscheduled.count, 0)
            try StudyScheduler.validate(result.blocks, tasks: [first, second], constraints: constraints)
            let locked = try XCTUnwrap(result.blocks.first)
            let replanned = try StudyScheduler.solve([first, second], constraints: constraints, strategy: strategy, locked: [locked])
            XCTAssertEqual(replanned.blocks.first, locked)
        }
        XCTAssertThrowsError(try StudyScheduler.validate([StudyBlock(task: second.id, start: 30, end: 65)],
                                                         tasks: [first, second], constraints: constraints))
        var cycle = first
        cycle.dependencies = [second.id]
        XCTAssertThrowsError(try StudyScheduler.solve([cycle, second], constraints: constraints, strategy: .beam))
    }

    func testInterventionsAndReflectionAbstain() {
        XCTAssertTrue(ReflectionTheme.classify("A gentle pause.").isEmpty)
        XCTAssertTrue(ReflectionTheme.classify("No notifications today.").isEmpty)
        XCTAssertEqual(Set(ReflectionTheme.classify("Noise and notifications made me feel rushed.").map(\.theme)),
                       [.environmental, .digital, .time])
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
