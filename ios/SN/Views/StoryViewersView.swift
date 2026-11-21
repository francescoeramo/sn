import SwiftUI

struct StoryViewersView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    let story: NativeStory
    @State private var rows: [StoryViewer] = []
    @State private var cursor: PostCursor?
    @State private var loaded = false
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Text("Le visualizzazioni sono visibili solo a te.").font(.footnote)
                if let error {
                    Text(error)
                    Button("Riprova") { Task { await load(refresh: !loaded) } }.disabled(loading)
                }
                if loading { ProgressView("Caricamento visualizzazioni…") }
                if loaded && rows.isEmpty { Text("Nessuna visualizzazione disponibile.") }
                ForEach(rows) { row in
                    VStack(alignment: .leading) {
                        Text(row.name)
                        if let date = ISO8601DateFormatter().date(from: row.viewed_at) {
                            Text(date, format: .dateTime.day().month().hour().minute()).font(.caption)
                        }
                    }
                }
                if cursor != nil {
                    Button("Carica le visualizzazioni precedenti") { Task { await load(refresh: false) } }.disabled(loading)
                } else if loaded && !rows.isEmpty { Text("Hai caricato tutte le visualizzazioni.").font(.footnote) }
            }
            #if DEBUG
            .safeAreaInset(edge: .top) {
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
                    Text("Collaudo M2 · dati locali").font(.caption2).padding(4)
                        .dynamicTypeSize(.large).accessibilityHidden(true)
                }
            }
            #endif
            .navigationTitle("Chi ha visto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
            .task { await load(refresh: true) }
            .task {
                guard let expiry = story.expiry else { rows = []; return }
                let delay = max(0, expiry.timeIntervalSinceNow)
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                rows = []; cursor = nil; error = "Storia scaduta."
            }
            .refreshable { await load(refresh: true) }
        }
    }
    private func load(refresh: Bool) async {
        guard !loading, story.isActive(at: Date()) else { return }
        loading = true
        defer { loading = false }
        do {
            let page = try await coordinator.loadStoryViewers(id: story.id, cursor: refresh ? nil : cursor)
            try Task.checkCancellation()
            guard story.isActive(at: Date()) else { rows = []; return }
            var ids = refresh ? Set<String>() : Set(rows.map(\.id))
            let additions = page.viewers.filter { ids.insert($0.id).inserted }
            rows = refresh ? additions : rows + additions
            cursor = page.nextCursor; loaded = true; error = nil
        } catch is CancellationError { return }
        catch {
            // A current denial may represent expiry, revocation or blocking: remove stale people.
            rows = []; cursor = nil
            self.error = ErrorMessages.message(for: (error as? APIError) ?? .transport)
        }
    }
}
