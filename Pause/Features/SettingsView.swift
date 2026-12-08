import SwiftUI
import SwiftData

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.modelContext) private var context
    @Query private var sessions: [IntentionalSession]
    @State private var showingDelete = false
    @State private var nickname = ""

    var body: some View {
        Form {
            Section("Profile") {
                TextField("Nickname (optional)", text: $nickname)
                    .textContentType(.nickname)
                    .accessibilityIdentifier("settings.nickname")
                Text("Used in your greeting and profile on this device.").font(.footnote)
            }
            if ProcessInfo.processInfo.arguments.contains("-ui-demo") { Section("Demo studio") {
                if model.care.isPresentationMode {
                    Button("Refresh illustrative journey") { model.care.loadPresentationDemo() }
                    Button("Restore personal starter data", role: .destructive) { model.care.reset() }
                } else {
                    Button("Load illustrative journey") { model.care.loadPresentationDemo() }
                }
                Button("Play self-running product story") { model.route = .demoStory }
                Text("Illustrative information stays local and never represents real users or clinical outcomes.").font(.footnote).foregroundStyle(PauseTheme.muted)
            } }
            Section("Reminders") {
                Button("Enable gentle notifications") { Task { _ = await model.notifications.requestAuthorization() } }
                Text("Notifications use supportive language and always leave the decision with you.").font(.footnote).foregroundStyle(PauseTheme.muted)
            }
            Section("Privacy") {
                Button("Pause's promises and live privacy check") { model.openStudyPage(.promises, from: .settings) }
                Button("Focus privacy and research") { model.openStudyPage(.focusPrivacy, from: .settings) }
                Text("Your name, routines, checks, and personal guides stay on this device. Pause does not collect contacts, location, diagnoses, or medical records.")
                Label("Pause is a memory aid, not medical advice.", systemImage: "checkmark.shield")
            }
            Section("Start over") { Button("Delete all local data", role: .destructive) { showingDelete = true } }
        }.scrollContentBackground(.hidden).background(PauseBackground()).navigationTitle("Settings").foregroundStyle(PauseTheme.ink)
        .onAppear { nickname = model.preferences.nickname }
        .onChange(of: nickname) { _, value in model.updateNickname(value) }
        .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Done") { model.route = .profile } } }
        .confirmationDialog("Permanently delete all Pause data?", isPresented: $showingDelete) { Button("Delete all data", role: .destructive) { deleteAll() }; Button("Cancel", role: .cancel) {} }
    }

    private func deleteAll() {
        sessions.forEach(context.delete)
        do { try context.save() }
        catch {
            context.rollback()
            model.presentError("The local session records could not be deleted.")
            return
        }
        model.care.reset()
        Task { await model.clearPrivateState() }
    }
}
