import SwiftUI

struct NotificationsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var items: [NativeNotification] = []
    @State private var cursor: NativeNotificationCursor?
    @State private var request = 0
    @State private var loading = true
    @State private var failed = false
    @State private var writing = false
    @State private var message: String?

    var body: some View {
        List {
            if scenePhase == .active {
                NavigationLink("Preferenze menzioni") { MentionPreferenceView() }
                if let message { Text(message).font(.footnote) }
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        if let actor = item.actor {
                            NavigationLink(actor.display_name, value: ProfileRoute.person(actor.id))
                                .font(.headline)
                        }
                        Text(summary(item.kind))
                            .fontWeight(item.read ? .regular : .semibold)
                        if let date = item.date {
                            Text(date.formatted(date: .abbreviated, time: .shortened))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        if let post = item.post {
                            NavigationLink {
                                NotificationPostView(id: post.id)
                            } label: {
                                Text("Apri post")
                            }
                            .buttonStyle(.borderless)
                        }
                        if !item.read {
                            Button("Segna come letta") {
                                Task { await markRead(item.id) }
                            }
                            .buttonStyle(.bordered)
                            .disabled(writing || loading)
                        }
                    }
                }
                if loading {
                    ProgressView("Caricamento…")
                } else if failed {
                    Text("Notifiche non disponibili.")
                    Button("Riprova") { reload() }.disabled(writing)
                } else if cursor != nil {
                    Button("Carica altre notifiche") {
                        loading = true
                        request += 1
                    }
                    .disabled(writing)
                } else if items.isEmpty {
                    Text("Non hai notifiche.")
                }
            }
        }
        .navigationTitle("Notifiche")
        .refreshable { if !writing { reload() } }
        .task(id: request) {
            guard scenePhase == .active else { return }
            let generation = request
            do {
                let page = try await coordinator.notifications(before: cursor)
                try Task.checkCancellation()
                guard generation == request else { return }
                let known = Set(items.map(\.id))
                items.append(contentsOf: page.items.filter { !known.contains($0.id) })
                cursor = page.nextCursor
                loading = false
            } catch {
                guard !Task.isCancelled, generation == request else { return }
                items = []
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
    }

    private func reload() {
        items = []
        cursor = nil
        failed = false
        loading = true
        request += 1
    }

    private func markRead(_ id: String) async {
        guard !writing, !loading else { return }
        writing = true
        message = nil
        defer { writing = false }
        do {
            try await coordinator.markNotificationRead(id: id)
            if let index = items.firstIndex(where: { $0.id == id }) {
                items[index].read = true
            }
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Controlla l’elenco aggiornato."
            reload()
        } catch {
            message = "Non riesco ad aggiornare la notifica."
        }
    }

    private func summary(_ kind: String) -> String {
        switch kind {
        case "note_approved": "Ha approvato la tua nota della comunità."
        case "note_rejected": "Ha rifiutato la tua nota della comunità."
        case "likes": "Ha messo mi piace al tuo post."
        case "comments": "Ha risposto al tuo post."
        case "message": "Ti ha scritto."
        case "group_message": "Ha scritto in un gruppo."
        case "event_update": "Ha pubblicato un aggiornamento per un evento."
        case "event_cancelled": "Ha annullato un evento."
        case "mention": "Ti ha menzionato in un post."
        case "request": "Ha chiesto di seguirti."
        case "follow", "follows": "Ha iniziato a seguirti."
        default: "Nuova attività."
        }
    }
}

private struct MentionPreferenceView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var enabled: Bool?
    @State private var request = 0
    @State private var writing = false
    @State private var failed = false
    @State private var message: String?

    var body: some View {
        Form {
            if scenePhase == .active {
                if let message { Text(message).font(.footnote) }
                if let enabled {
                    Toggle("Consenti menzioni", isOn: Binding(
                        get: { enabled },
                        set: { value in Task { await save(value) } }
                    ))
                    .disabled(writing)
                } else if failed {
                    Text("Preferenza non disponibile.")
                    Button("Riprova") { reload() }
                } else {
                    ProgressView("Caricamento…")
                }
            }
        }
        .navigationTitle("Menzioni")
        .task(id: request) {
            guard scenePhase == .active else { return }
            let generation = request
            do {
                let value = try await coordinator.mentionPreference()
                try Task.checkCancellation()
                guard generation == request else { return }
                enabled = value
            } catch {
                guard !Task.isCancelled, generation == request else { return }
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
    }

    private func reload() {
        enabled = nil
        failed = false
        request += 1
    }

    private func save(_ value: Bool) async {
        guard !writing, let enabled, enabled != value else { return }
        writing = true
        message = nil
        defer { writing = false }
        do {
            try await coordinator.setMentionPreference(enabled: value)
            reload()
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Controlla la preferenza aggiornata."
            reload()
        } catch {
            message = "Non riesco ad aggiornare la preferenza."
        }
    }
}

private struct NotificationPostView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let id: String
    @State private var post: FeedPost?
    @State private var failed = false
    @State private var request = 0

    var body: some View {
        List {
            if scenePhase == .active {
                if let post {
                    PostRow(post: post, author: post.author)
                } else if failed {
                    Text("Post non disponibile.")
                    Button("Riprova") { reload() }
                } else {
                    ProgressView("Caricamento…")
                }
            }
        }
        .navigationTitle("Post")
        .navigationDestination(for: String.self) { PersonProfileView(id: $0) }
        .refreshable { reload() }
        .task(id: request) {
            guard scenePhase == .active else { return }
            let generation = request
            do {
                let current = try await coordinator.postDetail(id: id)
                try Task.checkCancellation()
                guard generation == request else { return }
                post = current
            } catch {
                guard !Task.isCancelled, generation == request else { return }
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
    }

    private func reload() {
        post = nil
        failed = false
        request += 1
    }
}
