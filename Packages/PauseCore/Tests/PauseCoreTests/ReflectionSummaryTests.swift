import XCTest
import PauseCore

final class ReflectionSummaryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000)

    func testCountsOnlyTheLastSevenDaysAndSeparatesWhatHelped() {
        let rows = [
            row(daysAgo: 1, [.digital, .environmental]),
            row(daysAgo: 2, [.digital]),
            row(daysAgo: 3, [.strategy]),
            row(daysAgo: 4, [.uncertain]),
            row(daysAgo: 8, [.digital]),              // too old
            row(daysAgo: 1, [.energy], learning: false), // kept out of learning
            row(daysAgo: -1, [.time]),                // after now
            row(daysAgo: 2, []),                      // no reflection
        ]
        let week = ReflectionSummary.lastWeek(rows, now: now)
        XCTAssertEqual(week.reflectedSessions, 4)
        XCTAssertEqual(week.helped, ThemeCount(theme: .strategy, count: 1))
        XCTAssertEqual(week.obstacles, [ThemeCount(theme: .digital, count: 2), ThemeCount(theme: .environmental, count: 1)])
    }

    func testEmptyHistoryAbstains() {
        let week = ReflectionSummary.lastWeek([], now: now)
        XCTAssertEqual(week.reflectedSessions, 0)
        XCTAssertNil(week.helped)
        XCTAssertTrue(week.obstacles.isEmpty)
    }

    private func row(daysAgo: Double, _ themes: [ReflectionTheme], learning: Bool? = nil) -> FocusObservation {
        let decision = FocusDecision(minutes: 25, policy: .rules, vector: [], uncertainty: nil, contributions: [],
                                     evidence: 0, alternatives: [], reason: "")
        return FocusObservation(id: UUID(), end: now.addingTimeInterval(-daysAgo * 86_400), decision: decision, actual: 25,
                                followed: true, hour: 10, feedback: FocusFeedback(intention: 1), themes: themes,
                                interruption: nil, interventionHelpful: nil, learningEnabled: learning)
    }
}
