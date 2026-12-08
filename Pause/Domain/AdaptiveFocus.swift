import Foundation

struct FocusContext: Codable, Hashable, Sendable {
    var minutes = 30
    var energy = 2
    var difficulty = 2
    var category = FocusCategory.study
    var hour = 12
    var weekday = 1

    var breakMinutes: Int { energy == 1 ? 5 : 3 }
    var actions: [Int] { [10, 15, 20, 25, 35, 45].filter { $0 + breakMinutes <= minutes } }
}

enum FocusCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case study = "Study", reading = "Reading", creative = "Creative work", other = "Other"
    var id: Self { self }
}

enum FocusPolicy: String, CaseIterable, Codable, Sendable {
    case fixed = "Fixed 25", rules = "Rule based", epsilon = "Epsilon greedy", ucb = "UCB", linear = "LinUCB"
}

struct FocusFeedback: Codable, Equatable, Sendable {
    var intention: Double?
    var control: Double?
    var suitability: Double?
    var helpfulness: Double?

    var reward: Double? {
        let weighted = [(intention, 0.45), (control, 0.25), (suitability, 0.15), (helpfulness, 0.15)]
            .compactMap { value, weight in
                value.flatMap { $0.isFinite && (0...1).contains($0) ? ($0, weight) : nil }
            }
        let mass = weighted.reduce(0) { $0 + $1.1 }
        guard mass >= 0.25 else { return nil }
        return weighted.reduce(0) { $0 + $1.0 * $1.1 } / mass
    }
}

struct FocusDecision: Codable, Equatable, Sendable {
    let minutes: Int
    let policy: FocusPolicy
    let vector: [Double]
    let uncertainty: Double?
    let contributions: [Double]
    let evidence: Int
    let alternatives: [Int]
    let reason: String
    var version: Int { 1 }
}

struct FocusObservation: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let end: Date
    let decision: FocusDecision
    let actual: Int
    let followed: Bool
    let hour: Int
    let feedback: FocusFeedback
    let themes: [ReflectionTheme]
    let interruption: String?
    let interventionHelpful: Bool?
    var learningEnabled: Bool? = nil

    var canLearn: Bool { learningEnabled != false && followed && feedback.reward != nil }
}

enum BehavioralFeatureEngine {
    static let labels = ["Baseline", "Available time", "Energy", "Difficulty", "Morning/afternoon cycle",
                         "Early/late cycle", "Week cycle (sine)", "Week cycle (cosine)",
                         "Reading", "Creative work", "Other work", "Recent feedback", "Feedback available"]
    static let version = 1

    static func vector(_ context: FocusContext, history: [FocusObservation], before: Date) -> [Double] {
        let recent = history.filter { $0.end < before && $0.learningEnabled != false }
            .sorted { $0.end < $1.end }.suffix(30)
        let rewards = recent.compactMap { $0.feedback.reward }
        let average = rewards.dropFirst().reduce(rewards.first ?? 0) { $0 * 0.8 + $1 * 0.2 }
        let hour = Double(context.hour % 24) * 2 * .pi / 24
        let day = Double((context.weekday - 1) % 7) * 2 * .pi / 7
        return [1, Double(min(120, max(0, context.minutes))) / 120,
                Double(min(3, max(1, context.energy)) - 1) / 2,
                Double(min(3, max(1, context.difficulty)) - 1) / 2,
                sin(hour), cos(hour), sin(day), cos(day),
                context.category == .reading ? 1 : 0, context.category == .creative ? 1 : 0,
                context.category == .other ? 1 : 0, rewards.isEmpty ? 0 : average, rewards.isEmpty ? 0 : 1]
    }
}

enum AdaptiveFocus {
    static let historyLimit = 120
    static let coldStart = 10

    static func recommend(_ context: FocusContext, history: [FocusObservation], policy: FocusPolicy = .linear,
                          now: Date = .now, explorationSample: Double = 1, exploration: Double = 0.65,
                          minimumEvidence: Int = coldStart, discount: Double = 0.98) -> FocusDecision? {
        let eligible = context.actions
        guard !eligible.isEmpty else { return nil }
        let past = history.filter { $0.end < now && $0.learningEnabled != false }
            .sorted { $0.end < $1.end }.suffix(historyLimit)
        let observed = past.filter(\.canLearn)
        let policy = policy == .linear && observed.count < minimumEvidence ? .rules : policy
        let x = BehavioralFeatureEngine.vector(context, history: Array(past), before: now)
        let durations = past.filter { $0.feedback.intention == 1 }.map { $0.decision.minutes }.sorted()
        let median = durations.count >= 3 ? durations[durations.count / 2] : nil
        let ruleTarget = context.energy == 1 ? 15 : context.energy == 3 ? 35 : 25
        let ruleAdjusted = ruleTarget - (context.difficulty == 3 ? 5 : 0)
        let target = policy == .fixed ? 25 : median.map { (ruleAdjusted * 2 + $0) / 3 } ?? ruleAdjusted
        var best = eligible.min { abs($0 - target) < abs($1 - target) } ?? eligible[0]
        var uncertainty: Double?
        var contributions: [Double] = []
        var evidence = policy == .rules && median != nil ? durations.count : 0
        var reason = policy == .fixed ? "Closest available duration to 25 minutes." :
            "Uses your available time, energy and task difficulty." +
            (median == nil ? "" : " Also considers your typical successful duration.")
        if policy == .linear || policy == .epsilon || policy == .ucb {
            var highest = -Double.infinity
            for duration in eligible {
                let arm = observed.filter { $0.decision.minutes == duration }
                let estimate: (Double, Double, [Double])
                if policy == .linear {
                    estimate = linear(x, observations: arm.map { ($0.decision.vector, $0.feedback.reward ?? 0) }, discount: discount)
                } else {
                    let mean = arm.compactMap { $0.feedback.reward }.reduce(0, +) / Double(max(1, arm.count))
                    let bonus = policy == .ucb ? sqrt(2 * log(Double(observed.count + 2)) / Double(max(1, arm.count))) : 0
                    estimate = (mean, bonus, [])
                }
                let score = estimate.0 + (policy == .linear ? exploration : 1) * estimate.1
                if score > highest {
                    highest = score
                    best = duration
                    uncertainty = policy == .linear ? estimate.1 : nil
                    contributions = estimate.2
                }
            }
            if policy == .epsilon && (0..<0.1).contains(explorationSample) {
                best = eligible[min(eligible.count - 1, Int(explorationSample * 10 * Double(eligible.count)))]
            }
            evidence = observed.filter { $0.decision.minutes == best }.count
            reason = policy == .linear
                ? "Balances estimated feedback with uncertainty in this context. The uncertainty score is on the model’s scale."
                : "Uses previous feedback for this duration and an exploration policy."
        }
        return FocusDecision(minutes: best, policy: policy, vector: x, uncertainty: uncertainty,
                             contributions: contributions, evidence: evidence, alternatives: eligible.filter { $0 != best }, reason: reason)
    }

    // Ridge-regularized normal equations solved by Cholesky factorization.
    static func linear(_ x: [Double], observations: [([Double], Double)], discount: Double) -> (Double, Double, [Double]) {
        let size = x.count
        var lower = Array(repeating: Array(repeating: 0.0, count: size), count: size)
        var b = Array(repeating: 0.0, count: size)
        for i in x.indices { lower[i][i] = 1 }
        for (age, observation) in observations.reversed().enumerated() {
            let (vector, reward) = observation
            guard vector.count == size, vector.allSatisfy({ $0.isFinite && abs($0) <= 1 }), reward.isFinite else { continue }
            let weight = pow(min(1, max(0, discount)), Double(age))
            for i in x.indices {
                b[i] += weight * reward * vector[i]
                for j in 0...i { lower[i][j] += weight * vector[i] * vector[j] }
            }
        }
        for i in x.indices {
            for j in 0...i {
                let inner = (0..<j).reduce(0.0) { $0 + lower[i][$1] * lower[j][$1] }
                let value = lower[i][j] - inner
                lower[i][j] = i == j ? sqrt(max(value, 1e-12)) : value / lower[j][j]
            }
        }
        func forward(_ input: [Double]) -> [Double] {
            var y = input
            for i in x.indices {
                y[i] = (input[i] - (0..<i).reduce(0.0) { $0 + lower[i][$1] * y[$1] }) / lower[i][i]
            }
            return y
        }
        let projected = forward(x)
        let y = forward(b)
        var theta = y
        for i in x.indices.reversed() {
            theta[i] = (y[i] - ((i + 1)..<size).reduce(0.0) { $0 + lower[$1][i] * theta[$1] }) / lower[i][i]
        }
        let parts = zip(theta, x).map(*)
        return (parts.reduce(0, +), sqrt(projected.reduce(0) { $0 + $1 * $1 }), parts)
    }
}

enum ReflectionTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case environmental = "Environment", digital = "Digital interruptions", unclear = "Unclear goal"
    case difficult = "Difficult material", energy = "Low energy", time = "Time constraint"
    case strategy = "Helpful strategy", uncertain = "Other or uncertain"
    var id: Self { self }

    static let lexiconVersion = 1
    private static let phrases: [Self: [String]] = [
        .environmental: ["noise", "noisy", "people talking"],
        .digital: ["notification", "notifications", "social media", "scrolling", "phone buzzed"],
        .unclear: ["unclear", "didn't know where to start", "what to do"],
        .difficult: ["confusing", "too hard", "difficult", "stuck"],
        .energy: ["tired", "low energy", "sleepy"], .time: ["ran out of time", "rushed", "too little time"],
        .strategy: ["worked well", "helped me", "small steps"]
    ]

    static func classify(_ text: String) -> [(theme: Self, matches: Int)] {
        let words = text.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
        return allCases.compactMap { theme in
            let hits = phrases[theme, default: []].filter { phrase in
                let target = phrase.split(separator: " ").map(String.init)
                return words.indices.contains { index in
                    guard index + target.count <= words.count else { return false }
                    let prefix = words[max(0, index - 3)..<index]
                    return words[index..<(index + target.count)].elementsEqual(target)
                    && !prefix.contains(where: ["not", "no", "never", "without", "didn't"].contains)
                }
            }.count
            return hits > 0 ? (theme, hits) : nil
        }
    }
}
