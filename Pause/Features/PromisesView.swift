import SwiftUI

/// "Pause's promises": the ethics a judge or user can check inside the app.
struct PromisesView: View {
    @EnvironmentObject private var model: AppModel
    @State private var requests = NetworkAudit.requestCount

    var body: some View {
        StudyPage(title: "Pause's promises", back: model.studyBackRoute) {
            EditorialCard(color: PauseTheme.forest) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("LIVE PRIVACY CHECK").font(.caption.bold()).tracking(1.4).foregroundStyle(PauseTheme.sage)
                    Text("\(requests)").font(.system(size: 56, weight: .bold, design: .serif)).monospacedDigit()
                        .accessibilityIdentifier("promises.requestCount")
                    Text(requests == 1 ? "web request made by Pause since it opened" : "web requests made by Pause since it opened")
                        .font(.headline)
                    Text("Counted on this phone for every request sent through iOS's standard web connection. Pause only counts; it never blocks or changes anything.")
                        .font(.footnote).foregroundStyle(.white.opacity(0.75))
                    Button("Check again") { requests = NetworkAudit.requestCount }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(PauseTheme.sage).frame(minHeight: 44)
                }
                .foregroundStyle(.white)
            }
            .accessibilityElement(children: .contain)

            Text("What Pause will never do").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            EditorialCard {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(DataInventory.promises, id: \.text) { promise in
                        Label { Text(promise.text) } icon: { Image(systemName: promise.symbol).foregroundStyle(PauseTheme.orange) }
                    }
                }
            }

            Text("What Pause stores").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            ForEach(DataInventory.items) { item in
                EditorialCard {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.name).font(.headline)
                        Text(item.contents).font(.subheadline)
                        Label(item.location, systemImage: "lock.iphone").font(.footnote).foregroundStyle(PauseTheme.muted)
                        Label(item.kept, systemImage: "clock").font(.footnote).foregroundStyle(PauseTheme.muted)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            Text("Your controls").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Button { model.openStudyPage(.focusPrivacy, from: .promises) } label: {
                Label("Learning, retention and research settings", systemImage: "slider.horizontal.3")
            }.buttonStyle(SoftButtonStyle())
            Button { model.route = .settings } label: {
                Label("Delete all data in Settings", systemImage: "trash")
            }.buttonStyle(SoftButtonStyle())
        }
        .onAppear { requests = NetworkAudit.requestCount }
    }
}
