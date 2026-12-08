import Foundation
import Combine
import PauseCore

enum StudyIntervention: String, Codable, Sendable {
    case none, clarify, breakSuggestion
    var message: String? {
        switch self {
        case .none: nil
        case .clarify: "Would a smaller outcome make this task easier to start?"
        case .breakSuggestion: "Would a short break help before you begin?"
        }
    }
}

enum InterventionPolicy {
    static func suggest(context: FocusContext, enabled: Bool, now: Date, shown: [Date],
                        recentlyDeclined: Bool) -> StudyIntervention {
        guard enabled, !recentlyDeclined,
              shown.filter({ Calendar.current.isDate($0, inSameDayAs: now) }).count < 2,
              shown.max().map({ now.timeIntervalSince($0) >= 3600 }) ?? true else { return .none }
        if context.energy == 1 { return .breakSuggestion }
        return context.difficulty == 3 ? .clarify : .none
    }
}

struct StudyEnrollment: Codable {
    let participant: UUID
    let started: Date
    let condition: FocusPolicy
    let consentVersion: Int

    init(participant: UUID = UUID(), started: Date = .now) {
        self.participant = participant
        self.started = started
        self.condition = [.fixed, .rules, .linear][Int(participant.uuid.0) % 3]
        self.consentVersion = 1
    }
}

struct StudyEvent: Codable {
    let relativeDay: Int
    let duration: Int
    let completed: Bool
    let intention: Double?
    let perceivedControl: Double?
    let accepted: Bool
    let overridden: Bool
    let interventionCount: Int
    let technicalError: Bool
}

struct StudyExport: Codable {
    let schema = 1
    let participant: UUID
    let condition: FocusPolicy
    let withdrawn: Bool
    let events: [StudyEvent]
    private enum CodingKeys: String, CodingKey { case schema, participant, condition, withdrawn, events }
}

struct FocusStudyRecord: Codable {
    var observations: [FocusObservation] = []
    var personalization = true
    var optionalPrompts = false
    var retentionDays = 90
    var shown: [Date] = []
    var declined: Date?
    var enrollment: StudyEnrollment?
    var withdrawn = false
    var events: [StudyEvent] = []
    var tasks: [StudyTask] = []
}

@MainActor
final class FocusStudyStore: ObservableObject {
    @Published private(set) var record = FocusStudyRecord()
    @Published private(set) var message: String?
    private(set) var revision = 0
    private let url: URL

    private struct DiskState: Codable {
        let version: Int
        let record: FocusStudyRecord
    }

    init(url: URL? = nil) {
        self.url = url ?? URL.applicationSupportDirectory.appending(path: "PauseFocus/study-v1.json")
        if FileManager.default.fileExists(atPath: self.url.path) {
            do {
                let decoded = try JSONDecoder().decode(DiskState.self, from: Data(contentsOf: self.url))
                guard decoded.version == 1 else {
                    message = "This learning file needs a newer version of Pause."
                    return
                }
                record = decoded.record
                let filtered = retained(record.observations, days: record.retentionDays, now: .now)
                if filtered != record.observations { edit { $0.observations = filtered } }
            } catch {
                message = "Focus history could not be opened. The timer still works. You can explicitly delete the local learning file in Privacy."
            }
        }
    }

    var policy: FocusPolicy {
        if let enrollment = record.enrollment, [.fixed, .rules].contains(enrollment.condition) { return enrollment.condition }
        return record.personalization ? .linear : .fixed
    }

    func edit(_ update: (inout FocusStudyRecord) -> Void) {
        guard readIssueAllowsWrite else { return }
        var updated = record
        update(&updated)
        updated.observations = retained(updated.observations, days: updated.retentionDays, now: .now)
        do {
            var parent = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try parent.setResourceValues(values)
            let data = try JSONEncoder().encode(DiskState(version: 1, record: updated))
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            revision += 1
            record = updated
            message = nil
        } catch {
            message = "Focus changes could not be saved. Try again when device storage is available."
        }
    }

    private var readIssueAllowsWrite: Bool {
        guard let message else { return true }
        return !message.hasPrefix("Focus history could not") && !message.hasPrefix("This learning file")
    }

    func save(_ observation: FocusObservation, enrollmentID: UUID?, completed: Bool, override: Bool,
              interventionCount: Int) {
        edit { state in
            guard !state.observations.contains(where: { $0.id == observation.id }) else { return }
            state.observations.append(observation)
            guard let enrollment = state.enrollment, enrollment.participant == enrollmentID,
                  state.events.count < 300 else { return }
            state.events.append(StudyEvent(relativeDay: max(0, Int(observation.end.timeIntervalSince(enrollment.started) / 86400)),
                                           duration: observation.actual, completed: completed,
                                           intention: observation.feedback.intention, perceivedControl: observation.feedback.control,
                                           accepted: !override, overridden: override, interventionCount: interventionCount,
                                           technicalError: false))
        }
    }

    func withdraw() {
        edit { $0.events = []; $0.enrollment = nil; $0.withdrawn = true }
    }

    func recordStartFailure(enrollmentID: UUID?, promptCount: Int, now: Date = .now) {
        guard let enrollment = record.enrollment, enrollment.participant == enrollmentID else { return }
        edit { state in
            guard state.events.count < 300 else { return }
            let day = max(0, Int(now.timeIntervalSince(enrollment.started) / 86400))
            state.events.append(StudyEvent(relativeDay: day, duration: 0, completed: false, intention: nil,
                                           perceivedControl: nil, accepted: false, overridden: false,
                                           interventionCount: promptCount, technicalError: true))
        }
    }

    func exportResearch() throws -> Data? {
        guard let enrollment = record.enrollment, !record.withdrawn else { return nil }
        let payload = StudyExport(participant: enrollment.participant, condition: enrollment.condition,
                                  withdrawn: false, events: record.events)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(payload)
    }

    func delete() {
        do {
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
            revision += 1
            record = FocusStudyRecord()
            message = nil
        } catch {
            message = "Focus data could not be deleted. Try again when the device is unlocked."
        }
    }

    private func retained(_ history: [FocusObservation], days: Int, now: Date) -> [FocusObservation] {
        Array(history.filter {
            now.timeIntervalSince($0.end) < Double(min(365, max(1, days))) * 86400
                && $0.decision.vector.count == BehavioralFeatureEngine.labels.count
                && $0.decision.vector.allSatisfy { $0.isFinite && abs($0) <= 1 }
        }.suffix(AdaptiveFocus.historyLimit))
    }
}
