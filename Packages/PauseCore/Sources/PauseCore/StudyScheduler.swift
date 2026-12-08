import Foundation

public struct StudyTask: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var title: String
    public var deadline: Int
    public var effort: Int
    public var priority = 2
    public var difficulty = 2
    public var dependencies: Set<UUID> = []
    public var minimum = 10
    public var maximum = 45
    public var splittable = true
    public var completed = 0
    public var earliest = 0
    public var remaining: Int { max(0, effort - completed) }

    public init(id: UUID = UUID(), title: String, deadline: Int, effort: Int, priority: Int = 2, difficulty: Int = 2,
                dependencies: Set<UUID> = [], minimum: Int = 10, maximum: Int = 45, splittable: Bool = true,
                completed: Int = 0, earliest: Int = 0) {
        self.id = id; self.title = title; self.deadline = deadline; self.effort = effort; self.priority = priority
        self.difficulty = difficulty; self.dependencies = dependencies; self.minimum = minimum; self.maximum = maximum
        self.splittable = splittable; self.completed = completed; self.earliest = earliest
    }
}

public struct StudyBlock: Codable, Equatable, Identifiable, Sendable {
    public let task: UUID
    public var start: Int
    public var end: Int
    public var id: Int { start }
    public var duration: Int { end - start }

    public init(task: UUID, start: Int, end: Int) { self.task = task; self.start = start; self.end = end }
}

public struct StudyConstraints: Codable, Equatable, Sendable {
    public var windows: [Range<Int>]
    public var protected: [Range<Int>] = []
    public var minimumBreak = 5
    public var dailyCap = 180
    public var horizon = 1440
    public var preferredDuration = 25

    public init(windows: [Range<Int>], protected: [Range<Int>] = [], minimumBreak: Int = 5, dailyCap: Int = 180,
                horizon: Int = 1440, preferredDuration: Int = 25) {
        self.windows = windows; self.protected = protected; self.minimumBreak = minimumBreak
        self.dailyCap = dailyCap; self.horizon = horizon; self.preferredDuration = preferredDuration
    }
}

public enum ScheduleStrategy: String, CaseIterable, Identifiable, Sendable {
    case deadline = "Deadline-oriented", priority = "Gentle", beam = "Balanced"
    public var id: Self { self }
}

public enum ScheduleError: LocalizedError {
    case invalidInput, dependencyCycle, invalidBlock
    public var errorDescription: String? {
        switch self {
        case .invalidInput: "Check task durations, study windows and prerequisite links."
        case .dependencyCycle: "The prerequisites form a loop. Remove one of the links to continue."
        case .invalidBlock: "A block conflicts with a prerequisite, study window, break, or workload limit."
        }
    }
}

public struct StudySchedule: Sendable {
    public let blocks: [StudyBlock]
    public let unscheduled: [UUID: Int]
    public let cost: Double

    public init(blocks: [StudyBlock], unscheduled: [UUID: Int], cost: Double) {
        self.blocks = blocks; self.unscheduled = unscheduled; self.cost = cost
    }
}

public enum StudyScheduler {
    public static func solve(_ tasks: [StudyTask], constraints: StudyConstraints, strategy: ScheduleStrategy, locked: [StudyBlock] = []) throws -> StudySchedule {
        try checkInputs(tasks, constraints)
        try validate(locked, tasks: tasks, constraints: constraints)
        let order = tasks.sorted {
            if strategy == .priority && $0.priority != $1.priority { return $0.priority > $1.priority }
            if $0.deadline != $1.deadline { return $0.deadline < $1.deadline }
            return $0.id.uuidString < $1.id.uuidString
        }
        var current = [locked.sorted { $0.start < $1.start }]
        var best = summarize(current[0], tasks, constraints)
        for _ in 0..<min(200, tasks.reduce(0) { $0 + $1.remaining }) {
            var next: [StudySchedule] = []
            for blocks in current {
                let done = minutesByTask(blocks)
                let cursor = blocks.last.map { $0.end + constraints.minimumBreak } ?? 0
                for task in order where task.dependencies.allSatisfy({ id in
                    tasks.contains { $0.id == id && $0.remaining <= done[id, default: 0] }
                }) {
                    let remaining = task.remaining - done[task.id, default: 0]
                    guard remaining > 0 else { continue }
                    let preferred = strategy == .priority ? min(20, constraints.preferredDuration) : constraints.preferredDuration
                    let durations = durationChoices(task, remaining: remaining, preferred: preferred, varied: strategy == .beam)
                    for duration in durations {
                        guard let block = firstFit(task, duration, after: cursor, blocks: blocks, rules: constraints) else { continue }
                        next.append(summarize(blocks + [block], tasks, constraints))
                    }
                    if strategy != .beam && !next.isEmpty { break }
                }
            }
            guard !next.isEmpty else { break }
            if strategy == .beam { next.sort(by: precedes) }
            let candidate = next[0]
            if precedes(candidate, best) { best = candidate }
            if strategy != .beam { best = candidate }
            current = Array(next.prefix(strategy == .beam ? 12 : 1).map(\.blocks))
        }
        try validate(best.blocks, tasks: tasks, constraints: constraints)
        return best
    }

    public static func score(_ blocks: [StudyBlock], tasks: [StudyTask], constraints: StudyConstraints) throws -> Double {
        try validate(blocks, tasks: tasks, constraints: constraints)
        return summarize(blocks.sorted { $0.start < $1.start }, tasks, constraints).cost
    }

    public static func validate(_ blocks: [StudyBlock], tasks: [StudyTask], constraints: StudyConstraints) throws {
        try checkInputs(tasks, constraints)
        let table = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        var done: [UUID: Int] = [:]
        var daily: [Int: Int] = [:]
        var previous: StudyBlock?
        for block in blocks.sorted(by: { $0.start < $1.start }) {
            guard let task = table[block.task], block.start >= task.earliest, block.start >= 0,
                  block.end <= constraints.horizon, block.end > block.start else { throw ScheduleError.invalidBlock }
            let length = block.duration
            let remaining = task.remaining - done[task.id, default: 0]
            let day = block.start / 1440
            guard day == (block.end - 1) / 1440,
                  length >= min(task.minimum, remaining), length <= task.maximum, length <= remaining,
                  task.splittable || length == remaining,
                  task.dependencies.allSatisfy({ table[$0]?.remaining == done[$0, default: 0] }),
                  constraints.windows.contains(where: { $0.lowerBound <= block.start && $0.upperBound >= block.end }),
                  !constraints.protected.contains(where: { $0.overlaps(block.start..<block.end) }),
                  daily[day, default: 0] + length <= constraints.dailyCap,
                  previous.map({ $0.end + constraints.minimumBreak <= block.start }) ?? true
            else { throw ScheduleError.invalidBlock }
            done[task.id, default: 0] += length
            daily[day, default: 0] += length
            previous = block
        }
    }

    private static func checkInputs(_ tasks: [StudyTask], _ constraints: StudyConstraints) throws {
        let ids = Set(tasks.map(\.id))
        guard (1...10080).contains(constraints.horizon), (1...1440).contains(constraints.dailyCap),
              (0...120).contains(constraints.minimumBreak), (1...120).contains(constraints.preferredDuration),
              tasks.count <= 40, constraints.windows.count + constraints.protected.count <= 64,
              ids.count == tasks.count,
              (constraints.windows + constraints.protected).allSatisfy({ $0.lowerBound >= 0 && $0.upperBound <= constraints.horizon && !$0.isEmpty }),
              tasks.allSatisfy({ (1...10080).contains($0.effort) && (0...$0.effort).contains($0.completed)
                && (1...120).contains($0.maximum) && (1...$0.maximum).contains($0.minimum)
                && (0...10080).contains($0.deadline) && (0...10080).contains($0.earliest)
                && (1...5).contains($0.priority) && $0.dependencies.isSubset(of: ids) })
        else { throw ScheduleError.invalidInput }
        var unresolved = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0.dependencies) })
        while !unresolved.isEmpty {
            let roots = Set(unresolved.filter { $0.value.isEmpty }.keys)
            guard !roots.isEmpty else { throw ScheduleError.dependencyCycle }
            unresolved = unresolved.filter { !roots.contains($0.key) }.mapValues { $0.subtracting(roots) }
        }
    }

    private static func durationChoices(_ task: StudyTask, remaining: Int, preferred: Int, varied: Bool) -> [Int] {
        if !task.splittable { return remaining <= task.maximum ? [remaining] : [] }
        let possible = [preferred, task.minimum, task.maximum].map { min(remaining, max(task.minimum, min(task.maximum, $0))) }
        return varied ? Array(Set(possible)).sorted() : [possible[0]]
    }

    private static func firstFit(_ task: StudyTask, _ length: Int, after cursor: Int, blocks: [StudyBlock], rules: StudyConstraints) -> StudyBlock? {
        for window in rules.windows.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            var start = max(cursor, task.earliest, window.lowerBound)
            while start + length <= window.upperBound {
                let day = start / 1440
                let dayEnd = (day + 1) * 1440
                let used = blocks.filter { $0.start / 1440 == day }.reduce(0) { $0 + $1.duration }
                if start + length > dayEnd || used + length > rules.dailyCap { start = dayEnd; continue }
                if let conflict = rules.protected.filter({ $0.overlaps(start..<(start + length)) }).max(by: { $0.upperBound < $1.upperBound }) {
                    start = conflict.upperBound
                } else {
                    return StudyBlock(task: task.id, start: start, end: start + length)
                }
            }
        }
        return nil
    }

    private static func minutesByTask(_ blocks: [StudyBlock]) -> [UUID: Int] {
        Dictionary(grouping: blocks, by: \.task).mapValues { $0.reduce(0) { $0 + $1.duration } }
    }

    private static func summarize(_ blocks: [StudyBlock], _ tasks: [StudyTask], _ rules: StudyConstraints) -> StudySchedule {
        let totals = minutesByTask(blocks)
        let missing = Dictionary(uniqueKeysWithValues: tasks.compactMap { task -> (UUID, Int)? in
            let left = task.remaining - totals[task.id, default: 0]
            return left > 0 ? (task.id, left) : nil
        })
        let stops = Dictionary(grouping: blocks, by: \.task).compactMapValues { $0.last?.end }
        let effort = Double(max(1, tasks.reduce(0) { $0 + $1.remaining * $1.priority }))
        let unscheduled = Double(tasks.reduce(0) { $0 + missing[$1.id, default: 0] * $1.priority }) / effort
        let lateness = Double(tasks.reduce(0) { $0 + max(0, (stops[$1.id] ?? 0) - $1.deadline) * $1.priority })
            / Double(max(1, rules.horizon * tasks.count * 5))
        let switches = Double(zip(blocks, blocks.dropFirst()).filter { $0.task != $1.task }.count) / Double(max(1, blocks.count))
        let mismatch = Double(blocks.reduce(0) { $0 + abs($1.duration - rules.preferredDuration) }) / Double(max(1, 120 * blocks.count))
        let fragmentation = Double(max(0, blocks.count - totals.count)) / Double(max(1, blocks.count))
        return StudySchedule(blocks: blocks, unscheduled: missing,
                             cost: 10 * unscheduled + 3 * lateness + 0.15 * switches + 0.15 * mismatch + 0.1 * fragmentation)
    }

    private static func precedes(_ lhs: StudySchedule, _ rhs: StudySchedule) -> Bool {
        if lhs.cost != rhs.cost { return lhs.cost < rhs.cost }
        return (lhs.blocks.last?.end ?? 0) < (rhs.blocks.last?.end ?? 0)
    }
}
