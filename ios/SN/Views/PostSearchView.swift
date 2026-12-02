import SwiftUI

struct PostSearchView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var draft = ""
    @State private var submitted = ""
    @State private var posts: [FeedPost] = []
    @State private var cursor: PostCursor?
    @State private var loading = false
    @State private var failed = false
    @State private var request = 0

    private var term: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool { !term.isEmpty && term.utf16.count <= 100 }

    var body: some View {
        List {
            Section {
                TextField("Testo da cercare", text: $draft, prompt: Text("Testo da cercare").foregroundStyle(.secondary))
                    .submitLabel(.search)
                    .onSubmit { search() }
                Button("Cerca") { search() }.disabled(!valid)
                if term.utf16.count > 100 {
                    Text("Usa al massimo 100 caratteri.").font(.footnote)
                }
            }
            if scenePhase == .active, !submitted.isEmpty {
                ForEach(posts) { post in
                    PostRow(post: post, author: post.author ?? coordinator.profiles.first { $0.id == post.author_id })
                }
                if loading {
                    ProgressView("Ricerca in corso…")
                } else if failed {
                    Text("Ricerca non disponibile.")
                    Button("Riprova") { reload() }
                } else if cursor != nil {
                    Button("Carica altri risultati") {
                        loading = true
                        request += 1
                    }
                } else if posts.isEmpty {
                    Text("Nessun post trovato.")
                }
            }
        }
        .navigationTitle("Cerca post")
        .task(id: request) {
            guard scenePhase == .active, !submitted.isEmpty else { return }
            do {
                let page = try await coordinator.searchPosts(term: submitted, before: cursor)
                try Task.checkCancellation()
                let existing = Set(posts.map(\.id))
                posts.append(contentsOf: page.posts.filter { !existing.contains($0.id) })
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
        .onChange(of: draft) { _, _ in
            guard term != submitted else { return }
            submitted = ""
            reload()
        }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
        .onChange(of: scenePhase) { _, _ in reload() }
    }

    private func search() {
        guard valid else { return }
        submitted = term
        reload()
    }

    private func reload() {
        posts = []
        cursor = nil
        failed = false
        loading = !submitted.isEmpty
        request += 1
    }
}
