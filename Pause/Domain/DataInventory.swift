import Foundation

/// Everything Pause stores, in plain words. The Promises screen is generated from this list,
/// so a new stored field should be added here (and to docs/REPRODUCIBILITY.md).
struct StoredData: Identifiable, Equatable {
    let id: String
    let name: String
    let contents: String
    let location: String
    let kept: String
}

enum DataInventory {
    static let items: [StoredData] = [
        StoredData(id: "focusJournal", name: "Focus learning journal",
                   contents: "Suggested and chosen lengths, your energy and difficulty choices, time of day, and your reflection answers and theme tags.",
                   location: "A file in Pause's private storage on this phone.",
                   kept: "30, 90 (default) or 365 days, set in Focus privacy. Older entries are removed automatically."),
        StoredData(id: "sessions", name: "Focus session history",
                   contents: "When each session started and ended, its intention, and optional reflection.",
                   location: "Pause's database on this phone.",
                   kept: "Until you delete it."),
        StoredData(id: "routines", name: "Routines, checks and guides",
                   contents: "Routine titles and times, whether you checked, postponed or skipped, and guide practice counts.",
                   location: "Pause's settings storage on this phone.",
                   kept: "Until you delete it."),
        StoredData(id: "preferences", name: "Preferences",
                   contents: "Optional nickname and app settings.",
                   location: "Pause's settings storage on this phone.",
                   kept: "Until you change or delete it."),
        StoredData(id: "activeSession", name: "Running timer",
                   contents: "The session in progress, so the timer survives the app closing.",
                   location: "Pause's settings storage on this phone.",
                   kept: "Cleared when the session ends."),
        StoredData(id: "researchExport", name: "Research export",
                   contents: "Only in an approved pilot build, and only when you export it yourself: a random ID and relative days, no names or text.",
                   location: "A file you choose to share.",
                   kept: "Not available in this build."),
    ]

    static let promises: [(symbol: String, text: String)] = [
        ("iphone", "Your data stays on this phone. No account, no cloud, no ads, no tracking."),
        ("text.bubble", "Every suggestion comes with its reasons, computed by the same model that made it."),
        ("hand.raised", "Your choice always wins. Changing or skipping a suggestion is never a failure."),
        ("flame", "No streaks, scores or guilt. Gaps are information, not failure."),
        ("cross.case", "Pause is not medical advice and never diagnoses anything."),
    ]
}
