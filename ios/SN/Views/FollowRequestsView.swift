import SwiftUI

struct FollowRequestsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var requests: [FollowRequest] = []
    @State private var cursor: String?
    @State private var loaded = false
    @State private var loading = false
    @State private var message: String?
    @State private var revision = 0

    var body: some View {
        List {
            ForEach(requests) { request in
                NavigationLink(value: ProfileRoute.person(request.id)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(request.profile.display_name).font(.headline)
                        Text("@\(request.profile.username)")
                    }.foregroundStyle(.primary)
                }
            }
            if loaded && requests.isEmpty { Text("Non hai richieste di follow in attesa.") }
            if loading { ProgressView("Caricamento delle richieste…") }
            if let message {
                Text(message)
                Button("Riprova") { Task { await load(refresh: true) } }
            }
            if cursor != nil {
                Button("Carica altre richieste") { Task { await load(refresh: false) } }.disabled(loading)
            } else if loaded && !requests.isEmpty {
                Label("Hai caricato tutte le richieste", systemImage: "checkmark")
            }
        }
        .navigationTitle("Richieste di follow")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load(refresh: true) }
        .task(id: scenePhase) {
            if scenePhase == .active { await load(refresh: true) }
            else { clear() }
        }
        .onDisappear { clear() }
    }

    private func clear() {
        revision += 1
        requests = []
        cursor = nil
        loaded = false
        loading = false
        message = nil
    }
    private func load(refresh: Bool) async {
        if refresh { clear() }
        guard !loading, refresh || cursor != nil else { return }
        let version = revision
        loading = true
        defer { if version == revision { loading = false } }
        do {
            let page = try await coordinator.followRequests(before: cursor)
            try Task.checkCancellation()
            guard version == revision else { return }
            var known = Set(requests.map(\.id))
            requests += page.requests.filter { known.insert($0.id).inserted }
            cursor = page.nextCursor
            loaded = true
        } catch is CancellationError {
        } catch {
            guard version == revision else { return }
            requests = []
            cursor = nil
            loaded = false
            message = "Non riesco a caricare le richieste. Controlla la connessione e riprova."
        }
    }
}
