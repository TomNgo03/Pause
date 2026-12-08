import SwiftUI
import SwiftData
import PauseCore

struct ReflectionView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.modelContext) private var context
    @State private var outcome: IntentionOutcome = .skipped
    @State private var rating = 0
    @State private var distraction: SessionDistraction?
    @State private var note = ""
    @State private var nextStep = ""
    @State private var feltControl: ControlFeeling = .skipped
    @State private var suitability: Int?
    @State private var helpfulness: Int?
    @State private var reviewedThemes: Set<ReflectionTheme>?

    var body: some View {
        ZStack { PauseBackground(); ScrollView { VStack(alignment: .leading, spacing: 24) {
            Text("Notice, don’t\njudge.").font(.system(size: 40, weight: .bold, design: .serif))
            Text("A short reflection helps the next session fit you better.").foregroundStyle(PauseTheme.muted)
            block("Did you complete what you planned?") { Picker("Outcome", selection: $outcome) { ForEach(IntentionOutcome.allCases) { Text($0.rawValue).tag($0) } } }
            if model.activeSession?.focusDecision != nil {
                block("How much control did you feel?") {
                    Picker("Perceived control", selection: $feltControl) {
                        ForEach(ControlFeeling.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                block("How well did the duration fit?") { feedbackPicker("Duration fit", value: $suitability) }
                block("How helpful was the recommendation?") { feedbackPicker("Helpfulness", value: $helpfulness) }
            }
            block("How focused did you feel?") { HStack { ForEach(1...5, id: \.self) { value in Button { rating = value } label: { Image(systemName: value <= rating ? "circle.fill" : "circle").font(.title3).foregroundStyle(value <= rating ? PauseTheme.orange : PauseTheme.muted) }.accessibilityLabel("Focus rating \(value)") } } }
            block("What pulled your attention most?") { Picker("Distraction", selection: $distraction) {
                Text("Skip").tag(nil as SessionDistraction?)
                ForEach(SessionDistraction.allCases) { Text($0.rawValue).tag(Optional($0)) }
            }.pickerStyle(.menu) }
            block("Anything worth remembering? (optional)") {
                TextField("A short, private note", text: $note, axis: .vertical).lineLimit(2...4)
                if model.activeSession?.focusDecision != nil {
                    let suggestions = ReflectionTheme.classify(note)
                    if !note.isEmpty {
                        DisclosureGroup("Review reflection themes") {
                            Text(suggestions.isEmpty ? "No clear themes found. You can add one manually." :
                                    "Suggested from on-device phrase matches. You can correct these tags.")
                                .font(.footnote)
                            ForEach(suggestions, id: \.theme) { suggestion in
                                Text("\(suggestion.theme.rawValue): \(suggestion.matches) matching cues").font(.caption)
                            }
                            ForEach(ReflectionTheme.allCases) { theme in
                                Toggle(theme.rawValue, isOn: Binding(get: { themes.contains(theme) }, set: { selected in
                                    var edited = themes
                                    if selected { edited.insert(theme) } else { edited.remove(theme) }
                                    reviewedThemes = edited
                                }))
                            }
                        }
                    }
                }
            }
            block("What is the next small step?") { TextField("Make tomorrow easier", text: $nextStep, axis: .vertical) }
            Button("Save reflection") { save() }.buttonStyle(PrimaryButtonStyle())
            Button("Skip for now") { save(skipped: true) }.font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).foregroundStyle(PauseTheme.muted)
        }.padding(22).frame(maxWidth: 650) } }.foregroundStyle(PauseTheme.ink).toolbar(.hidden, for: .navigationBar)
    }

    private func block<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View { EditorialCard { VStack(alignment: .leading, spacing: 13) { Text(title).font(.headline); content() } } }
    private var themes: Set<ReflectionTheme> { reviewedThemes ?? Set(ReflectionTheme.classify(note).map(\.theme)) }

    private func feedbackPicker(_ label: String, value: Binding<Int?>) -> some View {
        Picker(label, selection: value) {
            Text("Skip").tag(nil as Int?)
            Text("Low").tag(Optional(0))
            Text("Somewhat").tag(Optional(1))
            Text("High").tag(Optional(2))
        }
    }

    private func save(skipped: Bool = false) {
        guard let draft = model.activeSession else { model.completeReflection(); return }
        let item = IntentionalSession(draft: draft, outcome: skipped ? .skipped : outcome, control: skipped ? .skipped : feltControl)
        item.focusRating = skipped ? 0 : rating
        item.mainDistraction = skipped ? "" : distraction?.rawValue ?? ""
        item.reflectionNote = skipped ? "" : note
        item.nextStep = skipped ? "" : nextStep
        var descriptor = FetchDescriptor<IntentionalSession>(predicate: #Predicate { $0.id == draft.id })
        descriptor.fetchLimit = 1
        do {
            if try context.fetch(descriptor).isEmpty { context.insert(item); try context.save() }
        } catch {
            context.rollback()
            model.presentError("Your session could not be saved. You can try again.")
            return
        }
        if let decision = draft.focusDecision {
            let intention: [IntentionOutcome: Double] = [.yes: 1, .partly: 0.5, .no: 0]
            let control: [ControlFeeling: Double] = [.inControl: 1, .neutral: 0.5, .distracted: 0]
            let feedback = skipped ? FocusFeedback() : FocusFeedback(intention: intention[outcome], control: control[feltControl],
                                                                     suitability: suitability.map { Double($0) / 2 },
                                                                     helpfulness: helpfulness.map { Double($0) / 2 })
            let changed = draft.focusChosenMinutes != decision.minutes || draft.extensionMinutes > 0
            let elapsed = max(0, Int((item.actualEnd.timeIntervalSince(draft.plannedStart) - (draft.accumulatedPauseSeconds ?? 0)) / 60))
            let observation = FocusObservation(id: draft.id, end: item.actualEnd, decision: decision, actual: elapsed,
                                               followed: !changed, hour: draft.focusHour ?? 12, feedback: feedback,
                                               themes: skipped ? [] : ReflectionTheme.allCases.filter(themes.contains),
                                               interruption: skipped ? nil : distraction?.rawValue,
                                               interventionHelpful: draft.focusPromptResponse,
                                               learningEnabled: draft.focusLearningEnabled == true && model.focusStudy.record.personalization)
            model.focusStudy.save(observation, enrollmentID: draft.researchEnrollmentID,
                                  completed: item.actualEnd >= draft.plannedEnd, override: changed,
                                  interventionCount: draft.focusPromptCount ?? 0)
        }
        model.completeReflection()
    }
}
