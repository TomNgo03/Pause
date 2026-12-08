import XCTest
import PauseCore

final class StudySchedulerTests: XCTestCase {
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
}
