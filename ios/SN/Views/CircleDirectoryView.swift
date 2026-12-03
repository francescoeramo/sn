import SwiftUI

struct CircleDirectoryView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var entries: [NativeCircleMembership] = []
    @State private var cursor: String?
    @State private var request = 0
    @State private var loading = true
    @State private var handledInvitation: String?
    @State private var message: String?
    @State private var failed = false

    var body: some View {
        List {
            if scenePhase == .active {
                if let message { Text(message).font(.footnote) }
                ForEach(entries) { membership in
                    if let circle = membership.circle {
                        if membership.status == "active" {
                            NavigationLink {
                                CirclePostsView(circle: circle)
                            } label: { CircleSummary(circle: circle) }
                        } else {
                            VStack(alignment: .leading, spacing: 8) {
                                CircleSummary(circle: circle)
                                Text("Invito ricevuto").font(.footnote)
                                ViewThatFits(in: .horizontal) {
                                    HStack { responseButtons(circle.id) }
                                    VStack(alignment: .leading) { responseButtons(circle.id) }
                                }
                            }
                        }
                    }
                }
                if loading {
                    ProgressView("Caricamento cerchie…")
                } else if failed {
                    Text("Cerchie non disponibili.")
                    Button("Riprova") { reload() }
                } else if cursor != nil {
                    Button("Carica altre cerchie") {
                        loading = true
                        request += 1
                    }
                } else if entries.isEmpty {
                    Text("Non fai ancora parte di una cerchia.")
                }
            }
        }
        .navigationTitle("Cerchie")
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                let page = try await coordinator.circles(after: cursor)
                try Task.checkCancellation()
                let known = Set(entries.map(\.id))
                entries.append(contentsOf: page.items.filter { !known.contains($0.id) && $0.circle != nil })
                cursor = page.nextCursor
                loading = false
            } catch {
                guard !Task.isCancelled else { return }
                entries = []
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
        .onChange(of: scenePhase) { _, _ in reload() }
        .toolbar {
            Button("Aggiorna cerchie", systemImage: "arrow.clockwise") { reload() }
                .disabled(handledInvitation != nil)
        }
    }

    private func responseButtons(_ id: String) -> some View {
        Group {
            Button("Accetta") { Task { await respond(id, accept: true) } }
                .buttonStyle(.bordered)
            Button("Rifiuta", role: .destructive) { Task { await respond(id, accept: false) } }
                .buttonStyle(.bordered)
        }
        .disabled(handledInvitation != nil)
    }

    private func respond(_ id: String, accept: Bool) async {
        guard handledInvitation == nil else { return }
        handledInvitation = id
        defer { handledInvitation = nil }
        do {
            try await coordinator.respondToCircle(id: id, accept: accept)
            message = accept ? "Invito accettato." : "Invito rifiutato."
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Controlla l’elenco aggiornato."
        } catch {
            message = "Non riesco ad aggiornare l’invito."
        }
        reload()
    }

    private func reload() {
        entries = []
        cursor = nil
        failed = false
        loading = true
        request += 1
    }
}

private struct CircleSummary: View {
    let circle: NativeCircle

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(circle.name).font(.headline)
            if !circle.description.isEmpty { Text(circle.description).font(.subheadline) }
            if circle.archived_at != nil { Text("Archiviata").font(.caption) }
        }
    }
}

private struct CirclePostsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let circle: NativeCircle
    @State private var posts: [FeedPost] = []
    @State private var cursor: PostCursor?
    @State private var request = 0
    @State private var loading = true
    @State private var failed = false

    var body: some View {
        List {
            if scenePhase == .active {
                NavigationLink("Condivisioni") { SharedItemsView(destination: .circle, id: circle.id) }
                ForEach(posts) { post in
                    PostRow(post: post, author: coordinator.profiles.first { $0.id == post.author_id })
                }
                if loading {
                    ProgressView("Caricamento dei post…")
                } else if failed {
                    Text("Post della cerchia non disponibili.")
                    Button("Riprova") { reload() }
                } else if cursor != nil {
                    Button("Carica altri post") {
                        loading = true
                        request += 1
                    }
                } else if posts.isEmpty {
                    Text("Nessun post in questa cerchia.")
                }
            }
        }
        .navigationTitle(circle.name)
        .navigationDestination(for: String.self) { PersonProfileView(id: $0) }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                let page = try await coordinator.circlePosts(id: circle.id, before: cursor)
                try Task.checkCancellation()
                let known = Set(posts.map(\.id))
                posts.append(contentsOf: page.posts.filter { !known.contains($0.id) })
                cursor = page.nextCursor
                loading = false
            } catch {
                guard !Task.isCancelled else { return }
                posts = []
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
        .onChange(of: scenePhase) { _, _ in reload() }
        .toolbar {
            Button("Aggiorna post", systemImage: "arrow.clockwise") { reload() }
        }
    }

    private func reload() {
        posts = []
        cursor = nil
        failed = false
        loading = true
        request += 1
    }
}
