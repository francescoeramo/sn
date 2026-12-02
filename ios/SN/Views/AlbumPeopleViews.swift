import SwiftUI

struct AlbumInvitationsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @State private var revision = 0
    @State private var responding = false
    @State private var message: String?

    var body: some View {
        AlbumPeopleList(revision: revision, empty: "Non hai inviti agli album.",
                        load: { try await coordinator.albumInvitations(before: $0) }) {
            if let message { Text(message).font(.footnote) }
        } row: { invitation in
            VStack(alignment: .leading, spacing: 8) {
                Text(invitation.inviter.map { "Invito da \($0.name)" } ?? "Invito a un album")
                    .font(.headline)
                if let preview = invitation.preview, !preview.isEmpty {
                    Text(preview).lineLimit(2)
                }
                ViewThatFits(in: .horizontal) {
                    HStack { responseButtons(invitation) }
                    VStack(alignment: .leading) { responseButtons(invitation) }
                }
            }
        }
        .navigationTitle("Inviti agli album")
    }

    private func responseButtons(_ invitation: AlbumInvitation) -> some View {
        Group {
            Button("Accetta") { Task { await respond(invitation, accept: true) } }
                .buttonStyle(.bordered)
            Button("Rifiuta", role: .destructive) { Task { await respond(invitation, accept: false) } }
                .buttonStyle(.bordered)
        }
        .disabled(responding)
    }

    private func respond(_ invitation: AlbumInvitation, accept: Bool) async {
        guard !responding else { return }
        responding = true
        defer { responding = false }
        do {
            try await coordinator.respondToAlbumInvitation(postId: invitation.post_id, accept: accept)
            message = accept ? "Invito accettato." : "Invito rifiutato."
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Controlla gli inviti aggiornati."
        } catch {
            message = "Non riesco ad aggiornare l’invito."
        }
        revision += 1
    }
}

struct AlbumCollaboratorsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let post: FeedPost
    @State private var revision = 0
    @State private var updating = false
    @State private var selected: AlbumCollaborator?
    @State private var removal: AlbumCollaborator?
    @State private var message: String?

    private var contacts: [FeedProfile] {
        coordinator.profiles.filter { coordinator.mutualContactIds.contains($0.id) }
    }

    var body: some View {
        AlbumPeopleList(revision: revision, empty: "L’album non ha collaboratori.",
                        load: { try await coordinator.albumCollaborators(postId: post.id, after: $0) }) {
            if let message { Text(message).font(.footnote) }
            if !contacts.isEmpty {
                Menu("Invita contatto") {
                    ForEach(contacts) { contact in
                        Button(contact.display_name.isEmpty ? contact.username : contact.display_name) {
                            Task {
                                await change(AlbumCollaboratorChange(type: .invite, post_id: post.id, user_id: contact.id))
                            }
                        }
                    }
                }
                .disabled(updating)
            }
        } row: { collaborator in
            VStack(alignment: .leading, spacing: 8) {
                Text(collaborator.profile?.name ?? "Collaboratore").font(.headline)
                Text(collaborator.status == "active" ? "Invito accettato" : "In attesa di risposta")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(collaborator.can_media ? "Può aggiungere foto" : "Aggiunta foto disattivata")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Menu("Gestisci") {
                    Button("Permessi") { selected = collaborator }
                    Button("Rimuovi", role: .destructive) { removal = collaborator }
                }
                .disabled(updating)
            }
        }
        .navigationTitle("Collaboratori")
        .sheet(item: $selected) { collaborator in
            AlbumPermissionEditor(collaborator: collaborator) { media in
                await change(AlbumCollaboratorChange(
                    type: .permissions, post_id: post.id, user_id: collaborator.id,
                    can_media: media
                ))
            }
        }
        .alert("Rimuovere il collaboratore?", isPresented: Binding(
            get: { removal != nil },
            set: { if !$0 { removal = nil } }
        ), presenting: removal) { collaborator in
            Button("Rimuovi", role: .destructive) {
                Task {
                    await change(AlbumCollaboratorChange(type: .remove, post_id: post.id, user_id: collaborator.id))
                }
            }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("La persona non potrà più contribuire all’album.")
        }
    }

    private func change(_ update: AlbumCollaboratorChange) async {
        guard !updating else { return }
        updating = true
        defer { updating = false }
        message = nil
        do {
            try await coordinator.changeAlbumCollaborator(update)
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Controlla l’elenco aggiornato."
        } catch {
            message = "Non riesco ad aggiornare i collaboratori."
        }
        revision += 1
    }
}

private struct AlbumPermissionEditor: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Bool) async -> Void
    @State private var media: Bool
    @State private var saving = false

    init(collaborator: AlbumCollaborator, onSave: @escaping (Bool) async -> Void) {
        self.onSave = onSave
        _media = State(initialValue: collaborator.can_media)
    }

    var body: some View {
        NavigationStack {
            Form {
                #if DEBUG
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
                   ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "album-permissions" {
                    Text("Collaudo M1 · dati locali")
                }
                #endif
                Toggle("Aggiungere foto", isOn: $media)
            }
            .disabled(saving)
            .navigationTitle("Permessi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        Task {
                            saving = true
                            await onSave(media)
                            dismiss()
                        }
                    }
                    .disabled(saving)
                }
            }
        }
        .interactiveDismissDisabled(saving)
    }
}

private struct AlbumPeopleList<Item: Decodable & Sendable & Identifiable, Header: View, Row: View>: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let revision: Int
    let empty: String
    let load: (String?) async throws -> AlbumPeoplePage<Item>
    @ViewBuilder let header: () -> Header
    @ViewBuilder let row: (Item) -> Row
    @State private var items: [Item] = []
    @State private var cursor: String?
    @State private var loading = true
    @State private var failed = false
    @State private var request = 0

    var body: some View {
        List {
            if scenePhase == .active {
                header()
                ForEach(items, content: row)
                if loading {
                    ProgressView("Caricamento…")
                } else if failed {
                    Button("Riprova") { reload() }
                } else if cursor != nil {
                    Button("Carica altri") {
                        loading = true
                        request += 1
                    }
                } else if items.isEmpty {
                    Text(empty)
                }
            }
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                let page = try await load(cursor)
                try Task.checkCancellation()
                let known = Set(items.map(\.id))
                items.append(contentsOf: page.items.filter { !known.contains($0.id) })
                cursor = page.nextCursor
                loading = false
            } catch {
                guard !Task.isCancelled else { return }
                items = []
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: revision) { _, _ in reload() }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
        .onChange(of: scenePhase) { _, _ in reload() }
    }

    private func reload() {
        items = []
        cursor = nil
        loading = true
        failed = false
        request += 1
    }
}
