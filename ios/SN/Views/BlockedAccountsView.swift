import SwiftUI

struct BlockedAccountsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var ids: [String] = []
    @State private var cursor: String?
    @State private var request = 0
    @State private var loading = true
    @State private var failed = false
    @State private var confirming: String?
    @State private var writing = false
    @State private var message: String?

    var body: some View {
        List {
            if scenePhase == .active {
                if let message { Text(message).font(.footnote) }
                ForEach(ids, id: \.self) { id in
                    VStack(alignment: .leading) {
                        Text("Account bloccato")
                        Text(id).font(.footnote.monospaced()).textSelection(.enabled)
                        Button("Sblocca") { confirming = id }
                            .buttonStyle(.borderless)
                            .disabled(writing)
                    }
                }
                if loading {
                    ProgressView("Caricamento…")
                } else if failed {
                    Button("Riprova a caricare") { reload() }
                } else if cursor != nil {
                    Button("Carica altri account") { loading = true; request += 1 }
                        .disabled(writing)
                } else if ids.isEmpty {
                    Text("Non hai account bloccati.")
                }
            }
        }
        .navigationTitle("Account bloccati")
        .confirmationDialog("Sbloccare questo account?", isPresented: Binding(
            get: { confirming != nil },
            set: { if !$0 { confirming = nil } }
        ), titleVisibility: .visible, presenting: confirming) { id in
            Button("Sblocca", role: .destructive) { Task { await unblock(id) } }
        } message: { id in
            Text("Lo sblocco non ripristina le relazioni precedenti.\n\(id)")
        }
        .refreshable { if !writing { reload() } }
        .task(id: request) {
            guard scenePhase == .active else { return }
            let generation = request
            do {
                let page = try await coordinator.blocks(after: cursor)
                try Task.checkCancellation()
                guard generation == request else { return }
                let previous = Set(ids)
                ids += page.items.filter { !previous.contains($0) }
                cursor = page.nextCursor
                loading = false
            } catch {
                guard !Task.isCancelled, generation == request else { return }
                ids = []
                cursor = nil
                loading = false
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in
            confirming = nil
            reload()
        }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
    }

    private func reload() {
        ids = []
        cursor = nil
        loading = true
        failed = false
        request += 1
    }

    private func unblock(_ id: String) async {
        guard !writing, ids.contains(id), scenePhase == .active else { return }
        writing = true
        defer { writing = false }
        do {
            try await coordinator.changeRelationship(id: id, action: .unblock)
            message = "Account sbloccato."
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Controlla l’elenco aggiornato."
        } catch {
            message = "Non riesco a sbloccare l’account."
        }
        reload()
    }
}
