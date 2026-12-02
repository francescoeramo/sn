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
    @State private var canClose = false
    @State private var canManage = false
    @State private var canContribute = false
    @State private var composing = false
    @State private var removal: AlbumItem?
    @State private var removing = false
    @State private var confirmsClose = false
    @State private var closeMessage: String?

    private var closing: Bool { coordinator.closingAlbumIds.contains(post.id) }
    @State private var loading = true
    @State private var failed = false
    @State private var request = 0

    var body: some View {
        List {
            if scenePhase == .active {
                if closed { Text("Album chiuso") }
                if let closeMessage { Text(closeMessage).font(.footnote) }
                if canManage {
                    NavigationLink("Collaboratori") { AlbumCollaboratorsView(post: post) }
                }
                if canClose {
                    Button("Chiudi album", role: .destructive) { confirmsClose = true }
                        .disabled(closing)
                }
                if canContribute {
                    Button("Aggiungi foto", systemImage: "plus") { composing = true }
                        .disabled(closing || removing)
                }
                if closing { ProgressView("Chiusura album…") }
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        PrivatePostImage(path: item.media_path, alt: item.caption.isEmpty ? "Foto dell’album" : item.caption)
                        if !item.caption.isEmpty { Text(item.caption) }
                        if item.canRemove == true {
                            Button("Rimuovi foto", role: .destructive) { removal = item }
                                .buttonStyle(.borderless)
                                .disabled(removing || closing)
                        }
                    }
                }
                if removing { ProgressView("Rimozione foto…") }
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
                canClose = page.canClose == true && !page.closed
                canManage = page.canManage == true
                canContribute = page.canContribute == true && !page.closed
                loading = false
            } catch {
                guard !Task.isCancelled else { return }
                items = []
                closed = false
                canClose = false
                canManage = false
                canContribute = false
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
        .confirmationDialog("Chiudere l’album?", isPresented: $confirmsClose, titleVisibility: .visible) {
            Button("Chiudi definitivamente", role: .destructive) { Task { await close() } }
        } message: {
            Text("I contributi già presenti restano visibili. Non sarà più possibile aggiungerne.")
        }
        .sheet(isPresented: $composing) {
            AlbumPhotoComposer(post: post, onChange: reload)
        }
        .alert("Rimuovere la foto?", isPresented: Binding(
            get: { removal != nil },
            set: { if !$0 { removal = nil } }
        ), presenting: removal) { item in
            Button("Rimuovi foto", role: .destructive) { Task { await remove(item) } }
            Button("Annulla", role: .cancel) {}
        } message: { _ in
            Text("La foto verrà tolta dall’album condiviso.")
        }
        .toolbar {
            Button("Aggiorna album", systemImage: "arrow.clockwise") { reload() }.disabled(closing)
        }
    }

    private func remove(_ item: AlbumItem) async {
        guard !removing else { return }
        removing = true
        defer { removing = false }
        closeMessage = nil
        do {
            try await coordinator.removeAlbumItem(id: item.id)
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            closeMessage = "Esito incerto. Controlla se la foto è ancora nell’album."
        } catch {
            closeMessage = "Non riesco a rimuovere la foto."
        }
        reload()
    }

    private func close() async {
        closeMessage = nil
        do {
            try await coordinator.closeAlbum(post: post)
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            closeMessage = "Esito incerto. Verifica lo stato dell’album."
        } catch {
            closeMessage = "Non riesco a chiudere l’album."
        }
        reload()
    }

    private func reload() {
        items = []
        cursor = nil
        closed = false
        canClose = false
        canManage = false
        canContribute = false
        loading = true
        failed = false
        request += 1
    }
}
