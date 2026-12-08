import Charts
import SwiftUI
import UniformTypeIdentifiers
import PauseCore

struct StudyPage<Content: View>: View {
    @EnvironmentObject private var model: AppModel
    let title: String
    var back: AppModel.Route = .adaptiveFocus
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Button { model.route = back } label: {
                Label("Back", systemImage: "chevron.left").frame(minHeight: 44)
            }
            .frame(maxWidth: 656, alignment: .leading)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity, alignment: .center)
            .background(alignment: .top) { PauseTheme.cream.ignoresSafeArea(edges: .top) }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    content
                }
                .padding(22).frame(maxWidth: 700).frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(PauseBackground())
        .foregroundStyle(PauseTheme.ink)
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct AdaptiveFocusView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        AdaptiveFocusContent(store: model.focusStudy)
    }
}

private struct AdaptiveFocusContent: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var store: FocusStudyStore
    @State private var settings = FocusContext()
    @State private var intention = ""
    @State private var selected: Int?
    @State private var explanation: FocusDecision?
    @State private var activePrompt: StudyIntervention = .none
    @State private var promptResponse: Bool?
    @State private var promptCount = 0
    @State private var starting = false
    @State private var result: FocusDecision?
    @State private var previewExamples = false
    @State private var examples = ExampleData.observations()
    @FocusState private var editingIntention: Bool

    private struct RecommendationKey: Equatable {
        let context: FocusContext
        let revision: Int
        let preview: Bool
    }

    /// The history and policy behind the current suggestion. The explanation sheet uses the same pair,
    /// so every number it shows comes from the model that made the suggestion.
    private var modelHistory: [FocusObservation] {
        previewExamples ? examples : store.record.personalization ? store.record.observations : []
    }
    private var modelPolicy: FocusPolicy { previewExamples ? .linear : store.policy }
    private var stillLearning: Bool {
        store.record.observations.filter(\.canLearn).count < AdaptiveFocus.coldStart
    }

    var body: some View {
        StudyPage(title: "Your next focus block", back: .home) {
            TextField("What do you want to finish?", text: $intention)
                .textFieldStyle(.roundedBorder).accessibilityIdentifier("study.intention")
                .focused($editingIntention).submitLabel(.done)
                .onSubmit { editingIntention = false }
            FocusContextControls(settings: $settings)
            if stillLearning || previewExamples {
                Toggle(isOn: $previewExamples) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Preview with example sessions")
                        Text("See how Pause explains itself once it has learned. Uses labelled example data; nothing is saved.")
                            .font(.footnote).foregroundStyle(PauseTheme.muted)
                    }
                }
                .tint(PauseTheme.orange).frame(minHeight: 44)
                .accessibilityIdentifier("study.examplePreview")
            }
            if let choice = result {
                EditorialCard(color: PauseTheme.sage) {
                    VStack(alignment: .leading, spacing: 10) {
                        if previewExamples {
                            Label("Example sessions, not yours", systemImage: "flask")
                                .font(.subheadline.bold()).accessibilityIdentifier("study.exampleBadge")
                        }
                        Text("\(selected ?? choice.minutes) minutes").font(.title.bold()).accessibilityIdentifier("study.duration")
                        Text("Allow \(settings.breakMinutes) min for a break afterward.")
                        Text("\(choice.policy.rawValue) · \(choice.evidence) supporting observations")
                            .font(.subheadline)
                        if choice.policy == .rules && !previewExamples {
                            Text("Personal learning starts after \(AdaptiveFocus.coldStart) eligible reflections.").font(.footnote)
                        }
                        Button("Why this recommendation?") { explanation = choice }.frame(minHeight: 44).accessibilityIdentifier("study.why")
                        Divider().overlay(PauseTheme.forest.opacity(0.2))
                        Text("Prefer a different length? Your choice wins, and changing it is never a failure.").font(.footnote)
                        Picker("Choose my own length", selection: $selected) {
                            Text("Use suggestion · \(choice.minutes) min").tag(nil as Int?)
                            ForEach(choice.alternatives, id: \.self) { Text("\($0) minutes").tag(Optional($0)) }
                        }
                        .pickerStyle(.menu).accessibilityIdentifier("study.ownLength")
                    }.foregroundStyle(PauseTheme.forest).tint(PauseTheme.forest)
                }
                if let message = activePrompt.message {
                    EditorialCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(message)
                            Button("Helpful") { recordPrompt(true) }.frame(minHeight: 44)
                            Button("Dismiss suggestion") { recordPrompt(false) }.frame(minHeight: 44)
                        }
                    }
                } else if store.record.optionalPrompts && promptCount == 0 {
                    Button("Check for an optional suggestion") { offerPrompt() }.buttonStyle(SoftButtonStyle())
                }
                if previewExamples {
                    Text("Turn off the example preview to start a session of your own.").font(.footnote)
                        .foregroundStyle(PauseTheme.muted)
                }
                Button("Start focus") { start(choice) }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(intention.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || starting || previewExamples)
                    .accessibilityIdentifier("study.start")
            } else if settings.actions.isEmpty {
                Text("A suggested block needs at least 10 minutes plus a break.")
            } else {
                ProgressView("Finding a focus block")
            }
            if let task = store.record.tasks.filter({ $0.remaining > 0 }).min(by: { $0.deadline < $1.deadline }) {
                Button { intention = task.title } label: { Label("Use upcoming task: \(task.title)", systemImage: "list.bullet") }
                    .frame(minHeight: 44)
            }
            if let message = store.message { Text(message).foregroundStyle(PauseTheme.muted) }
            Menu {
                Button { model.openStudyPage(.studyPlanner, from: .adaptiveFocus) } label: { Label("Smart Planner", systemImage: "calendar") }
                Button { model.route = .aiPlanner } label: { Label("Break a goal into steps", systemImage: "list.number") }
                Button { model.openStudyPage(.focusLab, from: .adaptiveFocus) } label: { Label("Focus history", systemImage: "chart.bar.xaxis") }
                Button { model.route = .plan } label: { Label("Simple timer", systemImage: "timer") }
                Button { model.openStudyPage(.focusPrivacy, from: .adaptiveFocus) } label: { Label("Privacy and research", systemImage: "lock.shield") }
            } label: {
                Label("More tools", systemImage: "ellipsis.circle").frame(maxWidth: .infinity)
            }
            .buttonStyle(SoftButtonStyle())
            .accessibilityIdentifier("study.moreTools")
        }
        .onAppear {
            settings.hour = Calendar.current.component(.hour, from: .now)
            settings.weekday = Calendar.current.component(.weekday, from: .now)
        }
        .onChange(of: settings) { _, _ in selected = nil }
        .onChange(of: previewExamples) { _, _ in selected = nil }
        .task(id: RecommendationKey(context: settings, revision: store.revision, preview: previewExamples)) {
            let input = settings
            let observations = modelHistory
            let policy = modelPolicy
            result = nil
            let decision = await Task.detached(priority: .userInitiated) {
                AdaptiveFocus.recommend(input, history: observations, policy: policy)
            }.value
            guard !Task.isCancelled else { return }
            result = decision
        }
        .sheet(isPresented: Binding(get: { explanation != nil }, set: { if !$0 { explanation = nil } })) {
            if let explanation {
                FocusExplanation(decision: explanation, context: settings, history: modelHistory, policy: modelPolicy)
            }
        }
    }

    private func offerPrompt() {
        let now = Date.now
        let declined = store.record.declined.map { now.timeIntervalSince($0) < 86400 } ?? false
        activePrompt = InterventionPolicy.suggest(context: settings, enabled: store.record.optionalPrompts,
                                                   now: now, shown: store.record.shown, recentlyDeclined: declined)
        if activePrompt != .none {
            store.edit { $0.shown = Array(($0.shown + [now]).suffix(10)) }
            promptCount = 1
        }
    }

    private func recordPrompt(_ helpful: Bool) {
        promptResponse = helpful
        activePrompt = .none
        if !helpful { store.edit { $0.declined = .now } }
    }

    private func start(_ choice: FocusDecision) {
        guard !previewExamples, settings.actions.contains(choice.minutes) else { return }
        editingIntention = false
        let now = Date.now
        let minutes = selected.flatMap { choice.alternatives.contains($0) ? $0 : nil } ?? choice.minutes
        let draft = SessionDraft(intention: .learning, plannedStart: now,
                                 plannedEnd: now.addingTimeInterval(Double(minutes * 60)),
                                 task: String(intention.trimmingCharacters(in: .whitespacesAndNewlines).prefix(250)),
                                 energy: [.low, .steady, .high][settings.energy - 1],
                                 focusDecision: choice, focusHour: settings.hour, focusChosenMinutes: minutes,
                                 researchEnrollmentID: store.record.enrollment?.participant,
                                 focusPromptResponse: promptResponse, focusPromptCount: promptCount,
                                 focusLearningEnabled: store.record.personalization)
        starting = true
        Task { await model.start(draft); starting = false }
    }
}

struct FocusContextControls: View {
    @Binding var settings: FocusContext
    var body: some View {
        EditorialCard {
            VStack(alignment: .leading, spacing: 12) {
                Stepper("Available time: \(settings.minutes) min", value: $settings.minutes, in: 5...120, step: 5)
                Picker("Energy", selection: $settings.energy) {
                    Text("Low").tag(1); Text("Steady").tag(2); Text("High").tag(3)
                }.frame(minHeight: 44)
                Picker("Difficulty", selection: $settings.difficulty) {
                    Text("Light").tag(1); Text("Moderate").tag(2); Text("Challenging").tag(3)
                }.frame(minHeight: 44)
                Picker("Task category", selection: $settings.category) {
                    ForEach(FocusCategory.allCases) { Text($0.rawValue).tag($0) }
                }.frame(minHeight: 44)
            }
        }
    }
}

private struct FocusExplanation: View {
    @Environment(\.dismiss) private var dismiss
    let decision: FocusDecision
    let context: FocusContext
    /// The history and policy the decision was made with, so every number below comes from the same model.
    let history: [FocusObservation]
    let policy: FocusPolicy

    private var estimates: [FocusEstimate] {
        decision.policy == .linear ? AdaptiveFocus.estimates(context, history: history) : []
    }
    private var counterfactuals: [FocusCounterfactual] { AdaptiveFocus.counterfactuals(context, history: history, policy: policy) }
    private var learnable: Int { history.filter(\.canLearn).count }

    var body: some View {
        NavigationStack {
            List {
                Section("Suggestion") {
                    Text("\(decision.minutes) minutes").font(.title2.bold())
                    Text(decision.policy == .linear
                         ? "Pause learned this from your own reflections, on this phone."
                         : "Pause is still using its starter rule: \(learnable) of \(AdaptiveFocus.coldStart) sessions with a reflection so far. After that it learns from you.")
                }
                if !estimates.isEmpty {
                    Section {
                        fitChart
                    } header: {
                        Text("How well each length is likely to fit")
                    } footer: {
                        Text("Bars: expected fit from 0 to 1, learned from your reflections. Lines: how unsure the model is, cut to the 0–1 range; a long line means little evidence for that length. Pause weighs both, so it sometimes tries a length it knows less about.")
                    }
                }
                if !topReasons.isEmpty {
                    Section("Top reasons") {
                        ForEach(topReasons, id: \.index) { reason in
                            Label(reason.text, systemImage: reason.value >= 0 ? "arrow.up.right" : "arrow.down.right")
                        }
                    }
                }
                Section("What would change this") {
                    if counterfactuals.isEmpty {
                        Text("A different energy level or time of day would not change this suggestion.")
                    } else {
                        ForEach(counterfactuals, id: \.change.rawValue) { Text($0.sentence) }
                    }
                }
                .accessibilityIdentifier("explain.counterfactual")
                Section("Details") {
                    Text(decision.reason)
                    Text("Available time: \(context.minutes) min, including \(context.breakMinutes) min for a break.")
                    Text("Sessions like this one: \(decision.evidence)")
                    Text("Other lengths that fit: " + (decision.alternatives.isEmpty ? "none." : decision.alternatives.map { "\($0) min" }.joined(separator: ", ")))
                    if let uncertainty = decision.uncertainty {
                        Text("Model uncertainty: \(uncertainty, format: .number.precision(.fractionLength(2)))")
                    }
                    Text("Computed on this phone by the same model that made the suggestion. No text here is AI-generated.")
                        .font(.footnote).foregroundStyle(PauseTheme.muted)
                }
            }
            .navigationTitle("Why this block?")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var fitChart: some View {
        Chart(estimates, id: \.minutes) { estimate in
            BarMark(x: .value("Length", "\(estimate.minutes)m"), y: .value("Expected fit", estimate.expected))
                .foregroundStyle(estimate.minutes == decision.minutes ? PauseTheme.orange : PauseTheme.sage)
            RuleMark(x: .value("Length", "\(estimate.minutes)m"),
                     yStart: .value("Low", max(0, estimate.expected - estimate.uncertainty)),
                     yEnd: .value("High", min(1, estimate.expected + estimate.uncertainty)))
                .foregroundStyle(PauseTheme.ink.opacity(0.45)).lineStyle(StrokeStyle(lineWidth: 2))
        }
        .chartYScale(domain: 0...1)
        .chartYAxis { AxisMarks(values: [0, 0.5, 1]) }
        .frame(height: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Expected fit by session length")
        .accessibilityValue(estimates.map {
            "\($0.minutes) minutes: \($0.expected.formatted(.number.precision(.fractionLength(2)))), uncertainty \($0.uncertainty.formatted(.number.precision(.fractionLength(2))))"
        }.joined(separator: "; "))
        .accessibilityIdentifier("explain.chart")
    }

    /// Plain words for each model input, aligned with `BehavioralFeatureEngine.labels`. The two parts of each
    /// cycle (sine and cosine) share a phrase and are added together, so the total is still the model's own number.
    private static let plainInputs = ["", "How much time you have", "Your energy", "How hard the task is",
                                      "Time of day", "Time of day", "Day of the week", "Day of the week",
                                      "Reading as the task type", "Creative work as the task type", "Other work as the task type",
                                      "How your recent sessions went", "Having past reflections"]

    /// The three largest contributions to the chosen length's estimate, in plain words. The baseline term is left out.
    private var topReasons: [(index: Int, value: Double, text: String)] {
        guard decision.contributions.count == Self.plainInputs.count else { return [] }
        var totals: [String: (first: Int, value: Double)] = [:]
        for index in decision.contributions.indices.dropFirst() {
            let phrase = Self.plainInputs[index]
            let current = totals[phrase] ?? (index, 0)
            totals[phrase] = (current.first, current.value + decision.contributions[index])
        }
        return totals.sorted { abs($0.value.value) > abs($1.value.value) }.prefix(3)
            .filter { abs($0.value.value) >= 0.005 }
            .map { phrase, item in
                (item.first, item.value, "\(phrase) \(item.value >= 0 ? "raised" : "lowered") the expected fit by \(abs(item.value).formatted(.number.precision(.fractionLength(2)))).")
            }
    }
}

struct FocusLaboratoryView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View { FocusLaboratoryContent(store: model.focusStudy, backRoute: model.studyBackRoute) }
}

private struct FocusLaboratoryContent: View {
    @ObservedObject var store: FocusStudyStore
    let backRoute: AppModel.Route
    @State private var hypothetical = FocusContext()
    @State private var simulation = false
    @State private var decision: FocusDecision?
    @State private var step = 0
    @State private var historyExamples = ExampleData.observations()
    @State private var showExamples: Bool?

    private var showingExamples: Bool { !simulation && (showExamples ?? store.record.observations.isEmpty) }
    private var history: [FocusObservation] {
        if simulation { return synthetic }
        return showingExamples ? historyExamples : store.record.observations
    }

    var body: some View {
        StudyPage(title: "Focus Laboratory", back: backRoute) {
            if !simulation {
                if showingExamples {
                    Label("Example focus sessions", systemImage: "flask").font(.headline)
                        .accessibilityIdentifier("lab.exampleHistory")
                }
                Button(showingExamples ? "Show my sessions" : "Show example sessions") {
                    showExamples = !showingExamples
                }.frame(minHeight: 44)
            }
            Button(simulation ? "Return to focus history" : "Open focus simulation") { simulation.toggle() }
                .buttonStyle(SoftButtonStyle()).accessibilityIdentifier("lab.demo")
            if simulation {
                Text("Simulation / Demonstration Data").font(.headline)
                Button("Advance simulated sessions (\(step)/24)") { step = min(24, step + 4) }
                    .buttonStyle(PrimaryButtonStyle()).disabled(step == 24)
                Button("Reset simulation") { step = 0 }.buttonStyle(SoftButtonStyle())
                SyntheticPolicyComparison()
            }
            Text("\(history.count) observations · \(history.filter(\.canLearn).count) eligible for learning")
            if history.count < 3 { Text("Patterns appear after enough observations have been recorded.") }
            else {
                if let profile = focusProfile {
                    EditorialCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(showingExamples || simulation ? "Example focus profile" : "Personal focus profile").font(.headline)
                            ForEach(profile, id: \.self) { Text($0).font(.subheadline) }
                            Text("A summary of answered sessions. Patterns can change with your schedule or task.").font(.footnote)
                        }
                    }
                }
                rates("Intention completion by duration", groups: Dictionary(grouping: history) { "\($0.decision.minutes) min" })
                rates("Intention completion by time", groups: Dictionary(grouping: history) { $0.hour < 12 ? "Morning" : $0.hour < 18 ? "Afternoon" : "Evening" })
                rates("Observed outcomes by policy", groups: Dictionary(grouping: history) { $0.decision.policy.rawValue })
                let prompts = history.compactMap(\.interventionHelpful)
                if prompts.count >= 3 { Text("Suggestions marked helpful: \(prompts.filter { $0 }.count) of \(prompts.count) responses") }
                let overrides = history.filter { !$0.followed }.count
                Text("Recommendation kept unchanged in \(history.count - overrides) of \(history.count) recorded sessions.")
                let recentThemes = history.filter { Date.now.timeIntervalSince($0.end) < 7 * 86400 }.flatMap(\.themes)
                if let recurring = Dictionary(grouping: recentThemes, by: { $0 }).sorted(by: { $0.value.count > $1.value.count }).first,
                   recurring.value.count >= 3 {
                    Text(showingExamples || simulation
                         ? "The example reflections tagged “\(recurring.key.rawValue)” \(recurring.value.count) times this week."
                         : "This week, your reflections tagged “\(recurring.key.rawValue)” \(recurring.value.count) times.")
                    if recurring.key == .unclear { Text("You could define a smaller outcome before the next block.") }
                }
                DisclosureGroup("Explore the supporting sessions") {
                    ForEach(Array(history.suffix(20).reversed())) { observation in
                        Text("\(observation.decision.minutes) min suggested · \(observation.actual) min elapsed · \(observation.decision.policy.rawValue)")
                            .font(.subheadline)
                    }
                }
            }
            Text("Explore a recommendation").font(.title2.bold())
            Text("Changing these hypothetical inputs leaves your learning history intact.")
            FocusContextControls(settings: $hypothetical)
            Stepper("Time of day: \(hypothetical.hour):00", value: $hypothetical.hour, in: 0...23)
            if let choice = AdaptiveFocus.recommend(hypothetical, history: history, policy: .linear) {
                Text("\(choice.minutes) min · \(choice.policy.rawValue)").font(.headline)
                Button("Inspect model evidence") { decision = choice }.frame(minHeight: 44)
            }
        }
        .sheet(isPresented: Binding(get: { decision != nil }, set: { if !$0 { decision = nil } })) {
            if let decision { FocusExplanation(decision: decision, context: hypothetical, history: history, policy: .linear) }
        }
    }

    private func rates(_ title: String, groups: [String: [FocusObservation]]) -> some View {
        let values = groups.keys.sorted().compactMap { key -> FocusRate? in
            let feedback = groups[key, default: []].compactMap(\.feedback.intention)
            guard feedback.count >= 3 else { return nil }
            return FocusRate(label: key, values: feedback)
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            if values.isEmpty { Text("Three answered reflections per group are needed.").font(.footnote) }
            else {
                Chart(values) { value in
                    BarMark(x: .value("Group", value.label), y: .value("Full completion", value.rate))
                    RuleMark(x: .value("Group", value.label), yStart: .value("Lower", value.low), yEnd: .value("Upper", value.high))
                }.chartYScale(domain: 0...1).frame(height: 140)
                ForEach(values) { row in
                    Text("\(row.label): \(row.successes) of \(row.count) complete · likely range \(row.low.formatted(.percent.precision(.fractionLength(0))))–\(row.high.formatted(.percent.precision(.fractionLength(0))))").font(.footnote)
                }
            }
        }
    }

    private var focusProfile: [String]? {
        var lines: [String] = []
        let completed = history.filter { $0.feedback.intention == 1 }.map(\.actual).sorted()
        if completed.count >= 3 {
            lines.append("Typical successful block: \(completed[completed.count / 2]) elapsed minutes (\(completed.count) answered sessions).")
        }
        let controls = history.suffix(15).compactMap(\.feedback.control)
        if controls.count >= 3, let first = controls.first {
            let recent = controls.dropFirst().reduce(first) { $0 * 0.8 + $1 * 0.2 }
            lines.append("Recent weighted control: \(recent.formatted(.percent.precision(.fractionLength(0)))) of the response scale (\(controls.count) answers).")
        }
        let interruptions = history.compactMap(\.interruption).filter { $0 != SessionDistraction.none.rawValue }
        if let mostCommon = Dictionary(grouping: interruptions, by: { $0 }).sorted(by: {
            $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count
        }).first, mostCommon.value.count >= 3 {
            lines.append("Most frequently reported interruption: \(mostCommon.key), mentioned in \(mostCommon.value.count) sessions.")
        }
        return lines.isEmpty ? nil : lines
    }

    private var synthetic: [FocusObservation] {
        let anchor = Date(timeIntervalSince1970: 1_767_225_600)
        var rows: [FocusObservation] = []
        for index in 0..<step {
            let end = anchor.addingTimeInterval(Double(index * 3600))
            let hour = index.isMultiple(of: 2) ? 10 : 16
            let context = FocusContext(minutes: 45, energy: hour == 10 ? 3 : 1, difficulty: 2, hour: hour)
            guard let choice = AdaptiveFocus.recommend(context, history: rows, now: end) else { continue }
            let outcome = abs(choice.minutes - (hour == 10 ? 35 : 15)) <= 5 ? 1.0 : 0.0
            rows.append(FocusObservation(id: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,UInt8(index))),
                                         end: end, decision: choice, actual: choice.minutes, followed: true, hour: hour,
                                         feedback: FocusFeedback(intention: outcome), themes: [], interruption: nil, interventionHelpful: nil))
        }
        return rows
    }
}

private struct SyntheticPolicyComparison: View {
    private struct Benchmark: Decodable {
        struct PolicyResult: Decodable {
            struct Interval: Decodable { let mean: Double }
            let averageReward: Interval
        }
        let policies: [String: PolicyResult]
    }

    private let benchmark: Benchmark? = {
        guard let url = Bundle.main.url(forResource: "summary", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try? decoder.decode(Benchmark.self, from: data)
    }()

    var body: some View {
        if let benchmark {
            DisclosureGroup("Compare policies in the synthetic benchmark") {
                ForEach(Array(zip(["fixed", "rules", "epsilon", "ucb", "linear"], FocusPolicy.allCases)), id: \.0) { key, policy in
                    if let result = benchmark.policies[key] {
                        LabeledContent(policy.rawValue, value: result.averageReward.mean.formatted(.number.precision(.fractionLength(3))))
                            .padding(.vertical, 4)
                    }
                }
                Text("Average fit score (0–1) per decision in a computer simulation, not real people. See repository results for the settings.").font(.footnote)
            }
        }
    }
}

private struct FocusRate: Identifiable {
    let label: String
    let values: [Double]
    var id: String { label }
    var count: Int { values.count }
    var successes: Int { values.filter { $0 == 1 }.count }
    var rate: Double { Double(successes) / Double(count) }
    var low: Double { max(0, center - margin) }
    var high: Double { min(1, center + margin) }
    private var denominator: Double { 1 + 3.8416 / Double(count) }
    private var center: Double { (rate + 3.8416 / (2 * Double(count))) / denominator }
    private var margin: Double {
        let n = Double(count)
        return 1.96 * sqrt(rate * (1 - rate) / n + 3.8416 / (4 * n * n)) / denominator
    }
}

struct FocusPrivacyView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View { FocusPrivacyContent(store: model.focusStudy, backRoute: model.studyBackRoute) }
}

private struct FocusPrivacyContent: View {
    @ObservedObject var store: FocusStudyStore
    let backRoute: AppModel.Route
    @State private var consent = false
    @State private var confirmation: String?
    @State private var export: ResearchDocument?
    @State private var exporting = false
    @State private var failure: String?
    // Set only for a separately approved pilot build. The public app contains no enrollment authority.
    private let enrollmentEnabled = Bundle.main.object(forInfoDictionaryKey: "PauseApprovedStudyEnrollment") as? Bool == true

    var body: some View {
        StudyPage(title: "Focus privacy", back: backRoute) {
            Text("Focus recommendations and reflection tags run on this device. Personal focus records and the learning history never leave this phone. Research exports contain a random ID and reduce dates to relative study days.")
            Toggle("Personalized recommendations", isOn: Binding(get: { store.record.personalization }, set: { value in store.edit { $0.personalization = value } }))
            Toggle("Optional in-app suggestions", isOn: Binding(get: { store.record.optionalPrompts }, set: { value in store.edit { $0.optionalPrompts = value } }))
            Picker("Learning history retention", selection: Binding(get: { store.record.retentionDays }, set: { value in store.edit { $0.retentionDays = value } })) {
                ForEach([30, 90, 365], id: \.self) { Text("\($0) days").tag($0) }
            }
            Text("\(store.record.observations.filter(\.canLearn).count) feedback records can inform recommendations.")
            Button("Reset focus learning", role: .destructive) { confirmation = "Reset focus learning" }.frame(minHeight: 44)
            Button("Delete learning, plans, and study events", role: .destructive) { confirmation = "Delete local study data" }.frame(minHeight: 44)
            Text("Use Delete all local data in Settings to remove timer records and private reflection notes as well.").font(.footnote)
            Divider()
            Text("Research participation").font(.title2.bold())
            if let enrollment = store.record.enrollment {
                Text("Enrolled · \(enrollment.condition.rawValue) · \(store.record.events.count) events")
                Button("Export research data") {
                    do {
                        if let data = try store.exportResearch() { export = ResearchDocument(data: data); exporting = true }
                    } catch { failure = error.localizedDescription }
                }.frame(minHeight: 44)
                Button("Withdraw and delete local study events", role: .destructive) { confirmation = "Withdraw from research" }.frame(minHeight: 44)
                Text("For copies you already shared, contact the study team to request removal.").font(.footnote)
            } else {
                Text(store.record.withdrawn ? "Withdrawn" : "Off by default")
                if enrollmentEnabled { Button("Read research consent") { consent = true }.frame(minHeight: 44) }
                else { Text("Enrollment opens in an approved pilot build.").font(.footnote) }
            }
            Text("Account and local data use separate stores. Local deletion does not remove previously shared exports or remote accounts.").font(.footnote)
            if let message = store.message ?? failure { Text(message) }
        }
        .confirmationDialog(confirmation ?? "Confirm", isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } })) {
            Button(confirmation ?? "Confirm", role: .destructive) {
                switch confirmation {
                case "Withdraw from research": store.withdraw()
                case "Reset focus learning": store.edit { $0.observations = [] }
                case "Delete local study data": store.delete()
                default: break
                }
                confirmation = nil
            }
        }
        .fileExporter(isPresented: $exporting, document: export, contentType: .json, defaultFilename: "Pause-research") {
            if case .failure(let error) = $0 { failure = error.localizedDescription }
            export = nil
        }
        .sheet(isPresented: $consent) {
            NavigationStack {
                List {
                    Text("This voluntary pilot compares three focus recommendation policies. Pause stores study day, minutes, completion, optional answers, and interaction flags under a random identifier. Export is a separate action. You can withdraw and delete local events at any time. Follow the approved study information and obtain any required guardian permission before joining.")
                    Button("I have the required approvals and consent to join") {
                        store.edit { $0.enrollment = StudyEnrollment(); $0.withdrawn = false; $0.events = [] }
                        consent = false
                    }
                    Button("Decline") { consent = false }
                }.navigationTitle("Research consent")
            }
        }
    }
}

private struct ResearchDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
