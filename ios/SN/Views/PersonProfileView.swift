import SwiftUI

struct PersonProfileView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var timeline = PersonTimeline()
    let id: String

    var body: some View {
        List {
            if let profile = timeline.profile {
                Section {
                    Text(profile.display_name.isEmpty ? profile.username : profile.display_name)
                        .font(.title2.bold()).textSelection(.enabled)
                    Text("@\(profile.username)")
                    if !profile.bio.isEmpty { Text(profile.bio).textSelection(.enabled) }
                    if profile.is_private { Label("Profilo privato", systemImage: "lock") }
                }
                Section {
                    if timeline.posts.isEmpty {
                        Text("Nessun post visibile. I post privati sono riservati ai follower approvati.")
                    }
                    ForEach(timeline.posts) { post in PostRow(post: post, author: nil) }
                    if timeline.cursor != nil {
                        Button("Carica i post precedenti") { Task { await load(refresh: false) } }
                            .disabled(timeline.loading)
                    } else if !timeline.posts.isEmpty {
                        Label("Hai caricato tutti i post visibili", systemImage: "checkmark")
                    }
                } header: {
                    Text("Post").foregroundStyle(Color(uiColor: .label))
                }
            }
            if timeline.loading { ProgressView("Caricamento del profilo…") }
            if let message = timeline.message {
                Section {
                    Text(message)
                    Button("Riprova") { Task { await load(refresh: true) } }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Profilo")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load(refresh: true) }
        .task(id: scenePhase) {
            if scenePhase == .active { await load(refresh: true) }
            else { timeline.clear() }
        }
        .onDisappear { timeline.clear() }
    }

    private func load(refresh: Bool) async {
        await timeline.load(id: id, refresh: refresh,
                            profile: { try await coordinator.person(id: $0) },
                            page: { try await coordinator.personPosts(id: $0, before: $1) })
    }
}
