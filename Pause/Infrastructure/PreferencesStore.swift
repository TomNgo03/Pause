import Foundation

final class PreferencesStore {
    private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var participantCode: String {
        get {
            if let existing = defaults.string(forKey: "participantCode") { return existing }
            let code = "P-" + String(UUID().uuidString.prefix(6)).uppercased()
            defaults.set(code, forKey: "participantCode")
            return code
        }
        set { defaults.set(newValue, forKey: "participantCode") }
    }

    // Use the existing key so nicknames saved by earlier builds carry forward.
    var nickname: String {
        get { (defaults.string(forKey: "displayName") ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set {
            let name = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty { defaults.removeObject(forKey: "displayName") }
            else { defaults.set(name, forKey: "displayName") }
        }
    }

    var focusStatement: String {
        get { defaults.string(forKey: "focusStatement") ?? "I want technology to support what matters to me." }
        set { defaults.set(newValue, forKey: "focusStatement") }
    }

    var demoDataEnabled: Bool {
        get { defaults.bool(forKey: "demoDataEnabled") }
        set { defaults.set(newValue, forKey: "demoDataEnabled") }
    }

    func reset() {
        ["onboardingComplete", "participantCode", "displayName", "primaryGoal", "preferredMinutes", "initialAttention", "focusStatement", "demoDataEnabled"].forEach { defaults.removeObject(forKey: $0) }
    }
}

enum SessionRecoveryStore {
    private static let key = "activeSession"
    static func save(_ session: SessionDraft) {
        UserDefaults.standard.set(try? JSONEncoder().encode(session), forKey: key)
    }
    static func load() -> SessionDraft? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SessionDraft.self, from: data)
    }
    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
