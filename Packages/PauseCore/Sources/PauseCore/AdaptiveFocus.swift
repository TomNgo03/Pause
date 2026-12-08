import Foundation

public struct FocusContext: Codable, Hashable, Sendable {
    public var minutes = 30
    public var energy = 2
    public var difficulty = 2
    public var category = FocusCategory.study
    public var hour = 12
    public var weekday = 1

    public init(minutes: Int = 30, energy: Int = 2, difficulty: Int = 2, category: FocusCategory = .study, hour: Int = 12, weekday: Int = 1) {
        self.minutes = minutes; self.energy = energy; self.difficulty = difficulty
        self.category = category; self.hour = hour; self.weekday = weekday
    }

    public var breakMinutes: Int { energy == 1 ? 5 : 3 }
    public var actions: [Int] { [10, 15, 20, 25, 35, 45].filter { $0 + breakMinutes <= minutes } }
}

public enum FocusCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case study = "Study", reading = "Reading", creative = "Creative work", other = "Other"
    public var id: Self { self }
}

public enum FocusPolicy: String, CaseIterable, Codable, Sendable {
    case fixed = "Fixed 25", rules = "Rule based", epsilon = "Epsilon greedy", ucb = "UCB", linear = "LinUCB"
}

public struct FocusFeedback: Codable, Equatable, Sendable {
    public var intention: Double?
    public var control: Double?
    public var suitability: Double?
    public var helpfulness: Double?

    public init(intention: Double? = nil, control: Double? = nil, suitability: Double? = nil, helpfulness: Double? = nil) {
        self.intention = intention; self.control = control; self.suitability = suitability; self.helpfulness = helpfulness
    }

    public var reward: Double? {
        let weighted = [(intention, 0.45), (control, 0.25), (suitability, 0.15), (helpfulness, 0.15)]
            .compactMap { value, weight in
                value.flatMap { $0.isFinite && (0...1).contains($0) ? ($0, weight) : nil }
            }
        let mass = weighted.reduce(0) { $0 + $1.1 }
        guard mass >= 0.25 else { return nil }
        return weighted.reduce(0) { $0 + $1.0 * $1.1 } / mass
    }
}

public struct FocusDecision: Codable, Equatable, Sendable {
    public let minutes: Int
    public let policy: FocusPolicy
    public let vector: [Double]
    public let uncertainty: Double?
    public let contributions: [Double]
    public let evidence: Int
    public let alternatives: [Int]
    public let reason: String
    public var version: Int { 1 }

    public init(minutes: Int, policy: FocusPolicy, vector: [Double], uncertainty: Double?, contributions: [Double],
                evidence: Int, alternatives: [Int], reason: String) {
        self.minutes = minutes; self.policy = policy; self.vector = vector; self.uncertainty = uncertainty
        self.contributions = contributions; self.evidence = evidence; self.alternatives = alternatives; self.reason = reason
    }
}

public struct FocusObservation: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let end: Date
    public let decision: FocusDecision
    public let actual: Int
    public let followed: Bool
    public let hour: Int
    public let feedback: FocusFeedback
    public let themes: [ReflectionTheme]
    public let interruption: String?
    public let interventionHelpful: Bool?
    public var learningEnabled: Bool? = nil

    public init(id: UUID, end: Date, decision: FocusDecision, actual: Int, followed: Bool, hour: Int, feedback: FocusFeedback,
                themes: [ReflectionTheme], interruption: String?, interventionHelpful: Bool?, learningEnabled: Bool? = nil) {
        self.id = id; self.end = end; self.decision = decision; self.actual = actual; self.followed = followed; self.hour = hour
        self.feedback = feedback; self.themes = themes; self.interruption = interruption
        self.interventionHelpful = interventionHelpful; self.learningEnabled = learningEnabled
    }

    public var canLearn: Bool { learningEnabled != false && followed && feedback.reward != nil }
}

public enum BehavioralFeatureEngine {
    public static let labels = ["Baseline", "Available time", "Energy", "Difficulty", "Morning/afternoon cycle",
                         "Early/late cycle", "Week cycle (sine)", "Week cycle (cosine)",
                         "Reading", "Creative work", "Other work", "Recent feedback", "Feedback available"]
    public static let version = 1

    public static func vector(_ context: FocusContext, history: [FocusObservation], before: Date) -> [Double] {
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

/// The linear model's view of one eligible duration. Shown on the explanation sheet, so it must come from the same
/// computation that `AdaptiveFocus.recommend` uses for LinUCB.
public struct FocusEstimate: Equatable, Sendable {
    public let minutes: Int
    /// Expected feedback on the 0–1 reward scale.
    public let expected: Double
    /// Uncertainty on the model's own scale (the LinUCB confidence width).
    public let uncertainty: Double
    /// `expected + exploration × uncertainty`: the score LinUCB ranks by.
    public let score: Double
    /// Per-feature contributions to `expected`, aligned with `BehavioralFeatureEngine.labels`.
    public let contributions: [Double]
}

/// "If X were different, Pause would suggest Y minutes", found by re-running `recommend` on a changed context.
public struct FocusCounterfactual: Equatable, Sendable {
    public enum Change: String, Sendable { case higherEnergy, lowerEnergy, twoHoursLater }
    public let change: Change
    public let minutes: Int

    public init(change: Change, minutes: Int) { self.change = change; self.minutes = minutes }

    public var sentence: String {
        switch change {
        case .higherEnergy: "If your energy were higher, Pause would suggest \(minutes) minutes."
        case .lowerEnergy: "If your energy were lower, Pause would suggest \(minutes) minutes."
        case .twoHoursLater: "Two hours from now, Pause would suggest \(minutes) minutes."
        }
    }
}

public enum AdaptiveFocus {
    public static let historyLimit = 120
    public static let coldStart = 10

    /// LinUCB estimates for every eligible duration, or `[]` while the starter rule is still in charge
    /// (fewer than `minimumEvidence` learnable observations).
    public static func estimates(_ context: FocusContext, history: [FocusObservation], now: Date = .now,
                                 exploration: Double = 0.65, minimumEvidence: Int = coldStart,
                                 discount: Double = 0.98) -> [FocusEstimate] {
        let past = history.filter { $0.end < now && $0.learningEnabled != false }.sorted { $0.end < $1.end }.suffix(historyLimit)
        let observed = past.filter(\.canLearn)
        guard observed.count >= minimumEvidence, !context.actions.isEmpty else { return [] }
        let x = BehavioralFeatureEngine.vector(context, history: Array(past), before: now)
        return linearEstimates(context.actions, x: x, observed: Array(observed), exploration: exploration, discount: discount)
    }

    /// Re-runs `recommend` with one input changed and keeps the changes that would alter the suggestion.
    public static func counterfactuals(_ context: FocusContext, history: [FocusObservation], policy: FocusPolicy = .linear,
                                       now: Date = .now) -> [FocusCounterfactual] {
        guard let base = recommend(context, history: history, policy: policy, now: now) else { return [] }
        var variants: [(FocusCounterfactual.Change, FocusContext)] = []
        if context.energy < 3 { var c = context; c.energy += 1; variants.append((.higherEnergy, c)) }
        if context.energy > 1 { var c = context; c.energy -= 1; variants.append((.lowerEnergy, c)) }
        var later = context; later.hour = (context.hour + 2) % 24; variants.append((.twoHoursLater, later))
        return variants.compactMap { change, changed in
            guard let other = recommend(changed, history: history, policy: policy, now: now), other.minutes != base.minutes else { return nil }
            return FocusCounterfactual(change: change, minutes: other.minutes)
        }
    }

    private static func linearEstimates(_ eligible: [Int], x: [Double], observed: [FocusObservation],
                                        exploration: Double, discount: Double) -> [FocusEstimate] {
        eligible.map { duration in
            let arm = observed.filter { $0.decision.minutes == duration }
            let (expected, width, parts) = linear(x, observations: arm.map { ($0.decision.vector, $0.feedback.reward ?? 0) }, discount: discount)
            return FocusEstimate(minutes: duration, expected: expected, uncertainty: width,
                                 score: expected + exploration * width, contributions: parts)
        }
    }

    public static func recommend(_ context: FocusContext, history: [FocusObservation], policy: FocusPolicy = .linear,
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
        if policy == .linear {
            // Strictly greater keeps the first duration on ties, as before.
            var highest = -Double.infinity
            for estimate in linearEstimates(eligible, x: x, observed: observed, exploration: exploration, discount: discount)
            where estimate.score > highest {
                highest = estimate.score
                best = estimate.minutes
                uncertainty = estimate.uncertainty
                contributions = estimate.contributions
            }
            evidence = observed.filter { $0.decision.minutes == best }.count
            reason = "Balances estimated feedback with uncertainty in this context. The uncertainty score is on the model’s scale."
        } else if policy == .epsilon || policy == .ucb {
            var highest = -Double.infinity
            for duration in eligible {
                let arm = observed.filter { $0.decision.minutes == duration }
                let mean = arm.compactMap { $0.feedback.reward }.reduce(0, +) / Double(max(1, arm.count))
                let bonus = policy == .ucb ? sqrt(2 * log(Double(observed.count + 2)) / Double(max(1, arm.count))) : 0
                if mean + bonus > highest {
                    highest = mean + bonus
                    best = duration
                }
            }
            if policy == .epsilon && (0..<0.1).contains(explorationSample) {
                best = eligible[min(eligible.count - 1, Int(explorationSample * 10 * Double(eligible.count)))]
            }
            evidence = observed.filter { $0.decision.minutes == best }.count
            reason = "Uses previous feedback for this duration and an exploration policy."
        }
        return FocusDecision(minutes: best, policy: policy, vector: x, uncertainty: uncertainty,
                             contributions: contributions, evidence: evidence, alternatives: eligible.filter { $0 != best }, reason: reason)
    }

    // Ridge-regularized normal equations solved by Cholesky factorization.
    public static func linear(_ x: [Double], observations: [([Double], Double)], discount: Double) -> (Double, Double, [Double]) {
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

public enum ReflectionTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case environmental = "Environment", digital = "Digital interruptions", unclear = "Unclear goal"
    case difficult = "Difficult material", energy = "Low energy", time = "Time constraint"
    case strategy = "Helpful strategy", uncertain = "Other or uncertain"
    public var id: Self { self }

    public static let lexiconVersion = 1
    private static let phrases: [Self: [String]] = [
        .environmental: ["noise", "noisy", "people talking"],
        .digital: ["notification", "notifications", "social media", "scrolling", "phone buzzed"],
        .unclear: ["unclear", "didn't know where to start", "what to do"],
        .difficult: ["confusing", "too hard", "difficult", "stuck"],
        .energy: ["tired", "low energy", "sleepy"], .time: ["ran out of time", "rushed", "too little time"],
        .strategy: ["worked well", "helped me", "small steps"]
    ]

    public static func classify(_ text: String) -> [(theme: Self, matches: Int)] {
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
