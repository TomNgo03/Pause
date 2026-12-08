import SwiftUI
import PauseCore

/// "What helped this week": counts from reflection themes and routine choices, never a score about the person.
struct WhatHelpedCard: View {
    @EnvironmentObject private var model: AppModel

    private var personalFocus: [FocusObservation] {
        model.focusStudy.record.personalization ? model.focusStudy.record.observations : []
    }
    private var personalWeek: WeeklyReflection { ReflectionSummary.lastWeek(personalFocus, now: .now) }
    private var personalCareWeek: [PauseActivity] { Self.lastWeek(model.care.activity) }
    /// Use clearly labelled example data only when this week has nothing personal to show.
    private var isExample: Bool { personalWeek.reflectedSessions == 0 && personalCareWeek.isEmpty }
    private var week: WeeklyReflection { isExample ? ReflectionSummary.lastWeek(ExampleData.observations(), now: .now) : personalWeek }
    private var careWeek: [PauseActivity] { isExample ? Self.lastWeek(ExampleData.routineInsights().activity) : personalCareWeek }

    private static func lastWeek(_ activity: [PauseActivity]) -> [PauseActivity] {
        let start = Date.now.addingTimeInterval(-7 * 86_400)
        return activity.filter { $0.date >= start }
    }

    var body: some View {
        EditorialCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("What helped this week").font(.title3.bold())
                    Spacer()
                    if isExample {
                        Text("Example week").font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 4)
                            .background(PauseTheme.sage, in: Capsule()).accessibilityIdentifier("helped.example")
                    }
                }
                if let helped = week.helped {
                    line("sparkles", "A strategy that worked came up \(times(helped.count)).")
                }
                ForEach(week.obstacles.prefix(2), id: \.theme) { item in
                    line("exclamationmark.bubble", "\(Self.phrase(item.theme)) came up \(times(item.count)).")
                }
                let checked = careWeek.filter { $0.kind == .completed }.count
                let later = careWeek.filter { $0.kind == .postponed }.count
                if checked + later > 0 {
                    line("checkmark.circle", "Routines: checked \(times(checked)), moved to a better moment \(times(later)).")
                }
                let ownTries = careWeek.filter { $0.kind == .independent }.count
                if ownTries > 0 { line("hand.raised", "Tried a guided task on your own \(times(ownTries)).") }
                if week.reflectedSessions == 0 && checked + later + ownTries == 0 {
                    Text("Nothing to notice yet. Reflections and routine checks will show up here.").foregroundStyle(PauseTheme.muted)
                }
                Text("Patterns Pause noticed. You decide what they mean.").font(.footnote).foregroundStyle(PauseTheme.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("today.whatHelped")
    }

    private func line(_ symbol: String, _ text: String) -> some View {
        Label { Text(text) } icon: { Image(systemName: symbol).foregroundStyle(PauseTheme.orange) }
    }

    private func times(_ count: Int) -> String { count == 1 ? "once" : count == 2 ? "twice" : "\(count) times" }

    static func phrase(_ theme: ReflectionTheme) -> String {
        switch theme {
        case .environmental: "Noise or surroundings"
        case .digital: "Notifications and phones"
        case .unclear: "An unclear goal"
        case .difficult: "Hard material"
        case .energy: "Low energy"
        case .time: "Running short on time"
        case .strategy: "A strategy that worked"
        case .uncertain: "Something else"
        }
    }
}
