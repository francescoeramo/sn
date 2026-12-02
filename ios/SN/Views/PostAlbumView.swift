import SwiftUI

struct PostAlbumView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let post: FeedPost

    var body: some View {
        PostAlbumList(post: post).id(coordinator.feedGeneration)
            .navigationTitle("Album condiviso")
    }
}

private struct PostAlbumList: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    @State private var items: [AlbumItem] = []
    @State private var cursor: AlbumCursor?
    @State private var closed = false
    @State private var loading = true
    @State private var failed = false
    @State private var request = 0

    var body: some View {
        List {
            if scenePhase == .active {
                if closed { Text("Album chiuso") }
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        PrivatePostImage(path: item.media_path, alt: item.caption.isEmpty ? "Foto dell’album" : item.caption)
                        if !item.caption.isEmpty { Text(item.caption) }
                    }
                }
                if loading {
                    ProgressView("Caricamento album…")
                } else if failed {
                    Text("Album non disponibile.")
                    Button("Riprova") { reload() }
                } else if cursor != nil {
                    Button("Carica altre foto") {
                        loading = true
                        request += 1
                    }
                } else if items.isEmpty {
                    Text("L’album è ancora vuoto.")
                }
            }
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                let page = try await coordinator.album(post: post, before: cursor)
                try Task.checkCancellation()
                let existing = Set(items.map(\.id))
                items.append(contentsOf: page.items.filter { !existing.contains($0.id) })
                cursor = page.nextCursor
                closed = page.closed
                loading = false
            } catch {
                guard !Task.isCancelled else { return }
                items = []
                closed = false
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
        .toolbar {
            Button("Aggiorna album", systemImage: "arrow.clockwise") { reload() }
        }
    }

    private func reload() {
        items = []
        cursor = nil
        closed = false
        loading = true
        failed = false
        request += 1
    }
}
