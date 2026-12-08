import Foundation
import PauseCore

enum ExampleData {
    static func routineInsights(now: Date = .now) -> (activity: [PauseActivity], responses: [RoutineResponse]) {
        let calendar = Calendar.current
        let samples: [(PauseActivity.Kind, String, String, Int?)] = [
            (.completed, "Pack for tomorrow", "Checked the bag before dinner", nil),
            (.independent, "Attach a document to an email", "Tried without step-by-step help", nil),
            (.postponed, "Evening medication check", "Waited until homework was finished", 10),
            (.completed, "Pack for tomorrow", "Checked the notebook and charger", nil),
            (.guided, "Attach a document to an email", "Used two hints", nil),
            (.postponed, "Evening medication check", "Picked a quieter moment", 10),
            (.skipped, "Pack for tomorrow", "No classes the next day", nil)
        ]
        let activity = (1...14).map { offset in
            let sample = samples[(offset - 1) % samples.count]
            let date = calendar.date(byAdding: .day, value: -offset, to: now) ?? now
            return PauseActivity(date: date, kind: sample.0, title: sample.1, note: sample.2, delayMinutes: sample.3)
        }
        let responses = zip([12, 10, 8, 5, 3, 1], [RoutineResponse.Feeling.stillUnsure, .aboutTheSame,
                                                     .morePrepared, .aboutTheSame, .morePrepared, .morePrepared]).map { offset, feeling in
            RoutineResponse(date: calendar.date(byAdding: .day, value: -offset, to: now) ?? now, feeling: feeling)
        }
        return (activity, responses)
    }

    static func assignments() -> [StudyTask] {
        let outline = StudyTask(title: "Outline history essay", deadline: 690, effort: 30, priority: 4)
        return [
            outline,
            StudyTask(title: "Draft history essay", deadline: 1030, effort: 45, priority: 5,
                      dependencies: [outline.id]),
            StudyTask(title: "Practice algebra", deadline: 930, effort: 40, priority: 3,
                      difficulty: 3, completed: 10),
            StudyTask(title: "Review biology flashcards", deadline: 890, effort: 25),
            StudyTask(title: "Read a chapter and annotate it", deadline: 1050, effort: 30,
                      priority: 2, earliest: 785)
        ]
    }

    static func observations(now: Date = .now) -> [FocusObservation] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let times = [(hour: 8, minutes: 50, energy: 3), (hour: 14, minutes: 38, energy: 2),
                     (hour: 19, minutes: 28, energy: 1)]
        let categories: [FocusCategory] = [.study, .reading, .creative, .other]
        var history: [FocusObservation] = []
        for daysAgo in (1...10).reversed() {
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
            for time in times {
                let end = calendar.date(bySettingHour: time.hour, minute: 15, second: 0, of: date) ?? date
                let index = history.count
                let input = FocusContext(minutes: time.minutes, energy: time.energy, difficulty: 1 + index % 3,
                                         category: categories[index % categories.count], hour: time.hour,
                                         weekday: calendar.component(.weekday, from: date))
                guard let decision = AdaptiveFocus.recommend(input, history: history, now: end) else { continue }
                let followed = index % 7 != 3
                let actual = followed ? decision.minutes : decision.alternatives.first ?? decision.minutes
                let fit = abs(actual - (time.energy == 3 ? 35 : time.energy == 2 ? 25 : 15))
                let partial = fit > 10 ? 0.0 : 0.5
                let intention = fit <= 5 && !index.isMultiple(of: 5) ? 1 : partial
                let obstacle: ReflectionTheme = index.isMultiple(of: 4) ? .unclear : .digital
                let feedback = index.isMultiple(of: 11) ? FocusFeedback()
                    : FocusFeedback(intention: intention, control: fit <= 5 ? 1 : 0.5,
                                    suitability: max(0, 1 - Double(fit) / 20), helpfulness: followed ? 1 : 0.5)
                history.append(FocusObservation(id: UUID(), end: end, decision: decision, actual: actual,
                                                followed: followed, hour: time.hour, feedback: feedback,
                                                themes: feedback.reward == nil ? [] : [intention == 1 ? .strategy : obstacle],
                                                interruption: intention == 1 ? nil : SessionDistraction.notifications.rawValue,
                                                interventionHelpful: index.isMultiple(of: 4) ? followed : nil))
            }
        }
        return history
    }
}
