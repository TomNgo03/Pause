import SwiftUI
import SwiftData

@main
struct PauseApp: App {
    @StateObject private var appModel = AppModel()

    init() { NetworkAudit.start() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appModel)
                .task {
                    await appModel.reconcileSession()
                }
                .onOpenURL { url in
                    if url.host == "reflect" { appModel.route = .reflection }
                    if url.host == "demo" { appModel.route = .demoStory }
                }
        }
        .modelContainer(for: IntentionalSession.self)
    }
}
