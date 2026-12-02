import SwiftUI

struct PersonProfileView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var relationship = RelationshipState()
    @State private var confirmAction = false
    @State private var pendingAction: RelationshipAction?
    @StateObject private var timeline = PersonTimeline()
    let id: String

    var body: some View {
        List {
            if let profile = timeline.profile {
                Section {
                    ProfileAvatar(id: profile.id, size: 64)
                    Text(profile.display_name.isEmpty ? profile.username : profile.display_name)
                        .font(.title2.bold()).textSelection(.enabled)
                    Text("@\(profile.username)")
                    if !profile.bio.isEmpty { Text(profile.bio).textSelection(.enabled) }
                    if profile.is_private { Label("Profilo privato", systemImage: "lock") }
                }
            }
            if let relation = relationship.value, !relation.is_self {
                Section {
                    if relation.blocked {
                        Text("Hai bloccato questo profilo. Lo sblocco non ripristina i follow precedenti.")
                        actionButton("Sblocca", action: .unblock)
                    } else {
                        switch relation.outgoing {
                        case .none: actionButton("Segui", action: .follow)
                        case .pending:
                            Text("Richiesta inviata")
                            actionButton("Annulla richiesta", action: .unfollow)
                        case .accepted: actionButton("Smetti di seguire", action: .unfollow)
                        }
                        if relation.incoming == .pending {
                            Text("Ha chiesto di seguirti")
                            actionButton("Accetta", action: .accept)
                            actionButton("Rifiuta", action: .reject)
                        } else if relation.incoming == .accepted {
                            Label("Ti segue", systemImage: "person.crop.circle.badge.checkmark")
                        }
                        actionButton("Blocca", action: .block)
                    }
                } header: { Text("Relazione").foregroundStyle(Color(uiColor: .label)) }
            }
            if relationship.loading { ProgressView("Lettura della relazione…") }
            if relationship.saving { ProgressView("Aggiornamento della relazione…") }
            if let message = relationship.message {
                Section {
                    Text(message)
                    Button(relationship.uncertain ? "Rileggi relazione" : "Riprova") { Task { await load(refresh: true) } }
                        .disabled(relationship.loading || relationship.saving)
                }
            }
            if timeline.profile != nil {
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
            else { timeline.clear(); relationship.clear() }
        }
        .onChange(of: relationship.saving) { old, saving in
            if old && !saving && relationship.value == nil && scenePhase == .active {
                Task { await load(refresh: true) }
            }
        }
        .onDisappear { timeline.clear(); relationship.clear() }
        .confirmationDialog(pendingAction == .block ? "Bloccare questo profilo?" : "Smettere di seguire questo profilo?",
                            isPresented: $confirmAction, titleVisibility: .visible) {
            Button(pendingAction == .block ? "Blocca profilo" : "Conferma", role: .destructive) {
                if let pendingAction { Task { await change(pendingAction) } }
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text(pendingAction == .block ? "Il blocco interrompe i follow in entrambe le direzioni e nasconde i contenuti." : "I contenuti riservati ai follower non saranno più disponibili.")
        }
    }

    private func actionButton(_ title: String, action: RelationshipAction) -> some View {
        Button(title, role: action == .block || action == .unfollow || action == .reject ? .destructive : nil) {
            if action == .block || (action == .unfollow && relationship.value?.outgoing == .accepted) {
                pendingAction = action
                confirmAction = true
            } else { Task { await change(action) } }
        }
        .frame(minHeight: 44)
        .disabled(relationship.loading || relationship.saving || relationship.uncertain)
    }

    private func change(_ action: RelationshipAction) async {
        timeline.clear()
        _ = await relationship.change { try await coordinator.changeRelationship(id: id, action: action) }
    }

    private func load(refresh: Bool) async {
        guard !relationship.saving else { return }
        if refresh { timeline.clear() }
        await relationship.load(id: id) { try await coordinator.relationship(id: id) }
        guard let state = relationship.value, !state.blocked else { timeline.clear(); return }
        await timeline.load(id: id, refresh: refresh,
                            profile: { try await coordinator.person(id: $0) },
                            page: { try await coordinator.personPosts(id: $0, before: $1) })
    }
}
