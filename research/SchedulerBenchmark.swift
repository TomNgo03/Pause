import Foundation

@main
enum SchedulerBenchmark {
    static func main() throws {
        var random = Generator()
        print("source,scenario,strategy,unscheduled_tasks,weighted_tardiness,switches,fragments,cost,exact_gap,runtime_us,violations")
        for scenario in 0..<48 {
            let small = scenario < 12
            let count = small ? 3 : (scenario.isMultiple(of: 2) ? 6 : 12)
            let horizon = small ? 55 : (scenario.isMultiple(of: 3) ? 110 : 180)
            let constraints = StudyConstraints(windows: scenario.isMultiple(of: 2) ? [0..<horizon] : [0..<25, 30..<horizon],
                                               protected: scenario.isMultiple(of: 3) ? [20..<25] : [],
                                               dailyCap: horizon - 5, horizon: horizon)
            var tasks: [StudyTask] = []
            for index in 0..<count {
                let dependencies: Set<UUID> = index > 0 && random.next(3) == 0 ? [tasks[random.next(index)].id] : []
                tasks.append(StudyTask(id: identifier(scenario, index), title: "Task \(index)",
                                       deadline: 15 + random.next(horizon / 5 - 2) * 5,
                                       effort: 10 + random.next(small ? 3 : 9) * 5,
                                       priority: 1 + random.next(5), dependencies: dependencies,
                                       maximum: small ? 25 : 45, splittable: !small))
            }
            let optimum = small ? try exact(tasks, constraints: constraints) : nil
            for strategy in ScheduleStrategy.allCases {
                let start = DispatchTime.now().uptimeNanoseconds
                let plan = try StudyScheduler.solve(tasks, constraints: constraints, strategy: strategy)
                let micros = Double(DispatchTime.now().uptimeNanoseconds - start) / 1000
                try StudyScheduler.validate(plan.blocks, tasks: tasks, constraints: constraints)
                let groups = Dictionary(grouping: plan.blocks, by: \.task)
                let tardiness = tasks.reduce(0) { result, task in
                    result + max(0, (groups[task.id]?.last?.end ?? 0) - task.deadline) * task.priority
                }
                let switches = zip(plan.blocks, plan.blocks.dropFirst()).filter { $0.task != $1.task }.count
                let fragments = plan.blocks.count - groups.count
                let gap = optimum.map { String(max(0, plan.cost - $0)) } ?? ""
                print("synthetic,\(scenario),\(strategy.rawValue),\(plan.unscheduled.count),\(tardiness),\(switches),\(fragments),\(plan.cost),\(gap),\(micros),0")
            }
        }
    }

    // Exact only for unsplittable instances on the fixed five-minute grid.
    static func exact(_ tasks: [StudyTask], constraints: StudyConstraints) throws -> Double {
        var best = try StudyScheduler.score([], tasks: tasks, constraints: constraints)
        func visit(_ blocks: [StudyBlock], pending: [StudyTask], from cursor: Int) {
            for task in pending {
                for start in stride(from: cursor, to: constraints.horizon, by: 5) {
                    let next = blocks + [StudyBlock(task: task.id, start: start, end: start + task.remaining)]
                    guard let cost = try? StudyScheduler.score(next, tasks: tasks, constraints: constraints) else { continue }
                    best = min(best, cost)
                    visit(next, pending: pending.filter { $0.id != task.id }, from: start + task.remaining + constraints.minimumBreak)
                }
            }
        }
        visit([], pending: tasks, from: 0)
        return best
    }

    private static func identifier(_ scenario: Int, _ index: Int) -> UUID {
        UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,UInt8(scenario),UInt8(index)))
    }

    private struct Generator {
        var state: UInt64 = 42
        mutating func next(_ limit: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1
            return Int((state >> 32) % UInt64(limit))
        }
    }
}
