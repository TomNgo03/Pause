import XCTest
import PauseCore

final class FocusModelTests: XCTestCase {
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

    /// The same fixture is checked by `research/test_research.py`, so Swift and Python must agree to 1e-9.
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
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("research/policy_fixture.json")
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
        let result = AdaptiveFocus.linear(fixture.context, observations: fixture.observations.map { ($0.features, $0.reward) },
                                         discount: fixture.discount)
        XCTAssertEqual(result.0, fixture.expectedReward, accuracy: 1e-9)
        XCTAssertEqual(result.1, fixture.expectedUncertainty, accuracy: 1e-9)
        XCTAssertEqual(result.2.count, fixture.expectedContributions.count)
        for (value, expected) in zip(result.2, fixture.expectedContributions) {
            XCTAssertEqual(value, expected, accuracy: 1e-9)
        }
        let stressed = AdaptiveFocus.linear([1, 1], observations: Array(repeating: ([1, 1], 1), count: 120), discount: 0.98)
        XCTAssertTrue(stressed.0.isFinite && stressed.1.isFinite)
    }

    func testReflectionLexiconAbstains() {
        XCTAssertTrue(ReflectionTheme.classify("A gentle pause.").isEmpty)
        XCTAssertTrue(ReflectionTheme.classify("No notifications today.").isEmpty)
        XCTAssertEqual(Set(ReflectionTheme.classify("Noise and notifications made me feel rushed.").map(\.theme)),
                       [.environmental, .digital, .time])
    }

    private func observation(_ context: FocusContext, now: Date) throws -> FocusObservation {
        let choice = try XCTUnwrap(AdaptiveFocus.recommend(context, history: [], now: now))
        return FocusObservation(id: UUID(), end: now, decision: choice, actual: choice.minutes, followed: true,
                                hour: context.hour, feedback: FocusFeedback(intention: 1), themes: [],
                                interruption: nil, interventionHelpful: nil)
    }
}
