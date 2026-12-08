import SwiftUI
import PauseCore

struct StudyPlannerView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View { StudyPlannerContent(store: model.focusStudy, backRoute: model.studyBackRoute) }
}

private struct StudyPlannerContent: View {
    @ObservedObject var store: FocusStudyStore
    let backRoute: AppModel.Route
    @State private var options: [ScheduleStrategy: StudySchedule] = [:]
    @State private var strategy: ScheduleStrategy = .beam
    @State private var constraints = StudyConstraints(windows: [540..<720, 780..<1080])
    @State private var baseDate = Calendar.current.startOfDay(for: .now)
    @State private var editor: StudyTask?
    @State private var editingExample = false
    @State private var blockEditor: StudyBlock?
    @State private var editedStart = 0
    @State private var locked: [StudyBlock] = []
    @State private var message: String?
    @State private var running = false
    @State private var exampleTasks = ExampleData.assignments()
    @State private var showExamples: Bool?
    @State private var comparisonRevision = 0

    private var showingExamples: Bool { showExamples ?? store.record.tasks.isEmpty }
    private var tasks: [StudyTask] { showingExamples ? exampleTasks : store.record.tasks }
    private var schedule: StudySchedule? { options[strategy] }

    var body: some View {
        ScrollViewReader { proxy in
        StudyPage(title: "Smart Planner", back: backRoute) {
            Text("Add assignments and available windows. Pause checks every proposed block against your constraints.")
            DatePicker("Planning day", selection: $baseDate, displayedComponents: .date)
            if showingExamples {
                Label("Example assignments", systemImage: "flask").font(.headline)
                    .accessibilityIdentifier("planner.exampleAssignments")
            }
            Button(showingExamples ? "Show my assignments" : "Show example assignments") {
                showExamples = !showingExamples
                locked = []; options = [:]; message = nil
            }.frame(minHeight: 44)
            DisclosureGroup("Study windows and protected time") {
                ranges("Study window", values: $constraints.windows)
                ranges("Protected time", values: $constraints.protected)
                Stepper("Breaks: \(constraints.minimumBreak) minutes", value: $constraints.minimumBreak, in: 0...30, step: 5)
                Stepper("Daily limit: \(constraints.dailyCap) minutes", value: $constraints.dailyCap, in: 15...480, step: 15)
                Stepper("Preferred duration: \(constraints.preferredDuration) minutes", value: $constraints.preferredDuration,
                        in: 10...60, step: 5)
            }
            Text("Assignments").font(.title2.bold())
            ForEach(tasks) { task in
                Button { editingExample = showingExamples; editor = task } label: {
                    VStack(alignment: .leading) {
                        Text(task.title).font(.headline)
                        Text("\(task.remaining) min left · due \(clock(task.deadline)) · priority \(task.priority)")
                            .font(.subheadline).foregroundStyle(PauseTheme.muted)
                    }.frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44)
                }.buttonStyle(.plain)
            }
            Button("Add assignment") {
                editingExample = false
                editor = StudyTask(title: "", deadline: 1080, effort: 45)
            }.buttonStyle(SoftButtonStyle()).disabled(store.record.tasks.count >= 40)
            Button(locked.isEmpty ? "Compare plans" : "Replan remaining work") { optimize() }
                .buttonStyle(PrimaryButtonStyle()).disabled(tasks.isEmpty || running).accessibilityIdentifier("planner.compare")
            if running { ProgressView("Checking constraints") }
            if let message { Text(message).font(.footnote).accessibilityIdentifier("planner.message") }
            if let schedule {
                Text("Plan timeline").font(.title2.bold()).id("study.timeline")
                if showingExamples { Text("Plan based on example assignments").font(.footnote.weight(.semibold)) }
                Picker("Schedule option", selection: $strategy) {
                    ForEach(ScheduleStrategy.allCases.filter { options[$0] != nil }) { Text($0.rawValue).tag($0) }
                }
                ForEach(schedule.blocks) { block in
                    let title = tasks.first { $0.id == block.task }?.title ?? "Assignment"
                    HStack {
                        VStack(alignment: .leading) {
                            Text(title).font(.headline)
                            Text("\(clock(block.start))–\(clock(block.end))").font(.subheadline)
                        }
                        Spacer()
                        if locked.contains(block) { Label("Done", systemImage: "checkmark") }
                        else {
                            Menu("Actions") {
                                Button("Move block") { editedStart = block.start; blockEditor = block }
                                if schedule.blocks.first(where: { !locked.contains($0) }) == block {
                                    Button("Keep as completed") {
                                        locked.append(block)
                                        options = [strategy: schedule]
                                        message = "This block will keep its time when you replan."
                                    }
                                }
                            }.frame(minHeight: 44)
                        }
                    }.padding(12).background(PauseTheme.paper, in: RoundedRectangle(cornerRadius: 12))
                }
                if schedule.unscheduled.isEmpty {
                    Label("All work fits checked constraints", systemImage: "checkmark.circle")
                } else {
                    Text("Work that could not fit").font(.headline)
                    ForEach(tasks.filter { schedule.unscheduled[$0.id] != nil }) { task in
                        Text("\(task.title) · \(schedule.unscheduled[task.id, default: 0]) min unscheduled")
                    }
                }
                let late = schedule.blocks.filter { block in tasks.contains { $0.id == block.task && block.end > $0.deadline } }
                if !late.isEmpty { Text("\(late.count) blocks end after an assignment deadline.").font(.footnote) }
            }
            if !locked.isEmpty {
                Button("Clear this planning run") { locked = []; options = [:]; message = nil }.frame(minHeight: 44)
            }
        }
        .onChange(of: comparisonRevision) { _, _ in proxy.scrollTo("study.timeline", anchor: .top) }
        }
        .onChange(of: constraints) { _, _ in options = [:] }
        .onChange(of: baseDate) { _, _ in locked = []; options = [:] }
        .sheet(item: $editor) { task in
            let source = editingExample ? exampleTasks : store.record.tasks
            StudyTaskEditor(task: task, otherTasks: source.filter { $0.id != task.id }, anchor: baseDate) { updated in
                guard !locked.contains(where: { $0.task == task.id }) || updated != nil else { return }
                if editingExample {
                    revise(updated, replacing: task, in: &exampleTasks)
                } else {
                    store.edit { state in revise(updated, replacing: task, in: &state.tasks) }
                    if showingExamples { showExamples = false; locked = [] }
                }
                options = [:]
            }
        }
        .sheet(item: $blockEditor) { block in
            NavigationStack {
                Form {
                    DatePicker("New start", selection: dateBinding(Binding(get: { editedStart }, set: { editedStart = $0 })), displayedComponents: .hourAndMinute)
                    Button("Validate move") { move(block); blockEditor = nil }
                }.navigationTitle("Move study block")
            }
        }
    }

    private func revise(_ updated: StudyTask?, replacing task: StudyTask, in tasks: inout [StudyTask]) {
        if let updated {
            if let index = tasks.firstIndex(where: { $0.id == updated.id }) { tasks[index] = updated }
            else { tasks.append(updated) }
        } else {
            tasks.removeAll { $0.id == task.id }
            for index in tasks.indices { tasks[index].dependencies.remove(task.id) }
        }
    }

    private func ranges(_ label: String, values: Binding<[Range<Int>]>) -> some View {
        VStack(alignment: .leading) {
            ForEach(values.wrappedValue.indices, id: \.self) { index in
                DatePicker("\(label) start", selection: dateBinding(Binding(get: { values.wrappedValue[index].lowerBound }, set: {
                    let end = values.wrappedValue[index].upperBound
                    values.wrappedValue[index] = min($0, end - 1)..<end
                })), displayedComponents: .hourAndMinute)
                DatePicker("\(label) end", selection: dateBinding(Binding(get: { values.wrappedValue[index].upperBound }, set: {
                    let start = values.wrappedValue[index].lowerBound
                    values.wrappedValue[index] = start..<max($0, start + 1)
                })), displayedComponents: .hourAndMinute)
                Button("Remove \(label.lowercased())", role: .destructive) { values.wrappedValue.remove(at: index) }
                    .frame(minHeight: 44)
            }
            Button("Add \(label.lowercased())") { values.wrappedValue.append(720..<780) }.frame(minHeight: 44)
        }
    }

    private func clock(_ minute: Int) -> String { baseDate.addingTimeInterval(Double(minute) * 60).formatted(date: .omitted, time: .shortened) }

    private func dateBinding(_ offset: Binding<Int>) -> Binding<Date> {
        Binding(get: { baseDate.addingTimeInterval(Double(offset.wrappedValue) * 60) },
                set: { offset.wrappedValue = min(1439, max(0, Int($0.timeIntervalSince(baseDate) / 60))) })
    }

    private func optimize() {
        let inputs = tasks
        let rules = constraints
        let held = locked
        let date = baseDate
        running = true
        message = nil
        Task {
            defer { running = false }
            do {
                let generated = try await Task.detached(priority: .userInitiated) {
                    try Dictionary(uniqueKeysWithValues: ScheduleStrategy.allCases.map {
                        ($0, try StudyScheduler.solve(inputs, constraints: rules, strategy: $0, locked: held))
                    })
                }.value
                guard inputs == tasks, rules == constraints, held == locked, date == baseDate else {
                    message = "Inputs changed during planning. Generate a new comparison."
                    return
                }
                options = generated
                comparisonRevision += 1
                if !held.isEmpty { message = "Completed blocks kept their times. Remaining work was recalculated with your current constraints." }
            } catch { options = [:]; message = error.localizedDescription }
        }
    }

    private func move(_ block: StudyBlock) {
        guard let schedule else { return }
        let edited = StudyBlock(task: block.task, start: editedStart, end: editedStart + block.duration)
        let blocks = schedule.blocks.map { $0 == block ? edited : $0 }.sorted { $0.start < $1.start }
        do {
            try StudyScheduler.validate(blocks, tasks: tasks, constraints: constraints)
            options[strategy] = StudySchedule(blocks: blocks, unscheduled: schedule.unscheduled, cost: schedule.cost)
            message = "Moved the block and rechecked constraints."
        } catch { message = error.localizedDescription }
    }
}

private struct StudyTaskEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var task: StudyTask
    let otherTasks: [StudyTask]
    let anchor: Date
    let save: (StudyTask?) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Assignment title", text: $task.title)
                DatePicker("Deadline", selection: Binding(get: { anchor.addingTimeInterval(Double(task.deadline) * 60) },
                    set: { task.deadline = min(10080, max(0, Int($0.timeIntervalSince(anchor) / 60))) }))
                Stepper("Estimated effort: \(task.effort) min", value: $task.effort, in: 5...480, step: 5)
                Stepper("Minutes done: \(min(task.completed, task.effort))", value: $task.completed, in: 0...task.effort, step: 5)
                Stepper("Priority: \(task.priority)", value: $task.priority, in: 1...5)
                Stepper("Difficulty: \(task.difficulty)", value: $task.difficulty, in: 1...3)
                DatePicker("Earliest start", selection: Binding(get: { anchor.addingTimeInterval(Double(task.earliest) * 60) },
                    set: { task.earliest = min(1439, max(0, Int($0.timeIntervalSince(anchor) / 60))) }),
                           displayedComponents: .hourAndMinute)
                Toggle("Allow smaller blocks", isOn: $task.splittable)
                Stepper("Minimum block: \(task.minimum) min", value: $task.minimum, in: 5...task.maximum, step: 5)
                Stepper("Maximum block: \(task.maximum) min", value: $task.maximum, in: task.minimum...120, step: 5)
                Section("Prerequisites") {
                    ForEach(otherTasks) { other in
                        Toggle(other.title, isOn: Binding(get: { task.dependencies.contains(other.id) }, set: { enabled in
                            if enabled { task.dependencies.insert(other.id) } else { task.dependencies.remove(other.id) }
                        }))
                    }
                }
                Button("Delete assignment", role: .destructive) { save(nil); dismiss() }
            }
            .navigationTitle("Assignment")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        task.completed = min(task.completed, task.effort)
                        task.title = String(task.title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))
                        save(task); dismiss()
                    }.disabled(task.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
