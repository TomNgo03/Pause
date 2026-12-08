import Foundation

/// How often a reflection theme came up. A count only: Pause never turns themes into a score about the person.
public struct ThemeCount: Equatable, Sendable {
    public let theme: ReflectionTheme
    public let count: Int
    public init(theme: ReflectionTheme, count: Int) { self.theme = theme; self.count = count }
}

public struct WeeklyReflection: Equatable, Sendable {
    /// Sessions in the window that had at least one theme.
    public let reflectedSessions: Int
    /// `.strategy` tags: what the person said helped.
    public let helped: ThemeCount?
    /// Every other named theme, most frequent first. `.uncertain` is left out.
    public let obstacles: [ThemeCount]
}

public enum ReflectionSummary {
    /// Counts reflection themes from the seven days before `now`, excluding sessions the person kept out of learning.
    public static func lastWeek(_ observations: [FocusObservation], now: Date) -> WeeklyReflection {
        let start = now.addingTimeInterval(-7 * 86_400)
        let recent = observations.filter { $0.end >= start && $0.end < now && $0.learningEnabled != false && !$0.themes.isEmpty }
        let counts = Dictionary(grouping: recent.flatMap(\.themes), by: { $0 }).mapValues(\.count)
        let obstacles = counts.filter { $0.key != .strategy && $0.key != .uncertain }
            .map { ThemeCount(theme: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.theme.rawValue < $1.theme.rawValue }
        return WeeklyReflection(reflectedSessions: recent.count,
                                helped: counts[.strategy].map { ThemeCount(theme: .strategy, count: $0) },
                                obstacles: obstacles)
    }
}
