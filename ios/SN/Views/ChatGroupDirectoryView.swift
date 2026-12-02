import SwiftUI

struct ChatGroupDirectoryView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var invites = false
    @State private var entries: [NativeChatGroupEntry] = []
    @State private var cursor: String?
    @State private var request = 0
    @State private var loading = true
    @State private var updating = false
    @State private var composing = false
    @State private var message: String?
    @State private var failed = false

    var body: some View {
        List {
            Picker("Elenco", selection: $invites) {
                Text("Gruppi").tag(false)
                Text("Inviti").tag(true)
            }
            .pickerStyle(.segmented)
            if let message { Text(message).font(.footnote) }
            if scenePhase == .active {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 8) {
                        if invites {
                            Text(entry.inviter.map { "Invito da \($0.name)" } ?? "Invito a un gruppo")
                                .font(.headline)
                            ViewThatFits(in: .horizontal) {
                                HStack { responseButtons(entry.id) }
                                VStack(alignment: .leading) { responseButtons(entry.id) }
                            }
                        } else if let group = entry.group {
                            Text(group.name).font(.headline)
                            Text(entry.role == "admin" ? "Amministratore" : "Membro")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                if loading {
                    ProgressView("Caricamento…")
                } else if failed {
                    Text("Gruppi non disponibili.")
                    Button("Riprova") { reload() }
                } else if cursor != nil {
                    Button(invites ? "Carica altri inviti" : "Carica altri gruppi") {
                        loading = true
                        request += 1
                    }
                } else if entries.isEmpty {
                    Text(invites ? "Non hai inviti ai gruppi." : "Non fai ancora parte di un gruppo.")
                }
            }
        }
        .navigationTitle("Gruppi chat")
        .toolbar {
            Button("Nuovo") { composing = true }
                .accessibilityLabel("Nuovo gruppo")
                .disabled(updating)
        }
        .sheet(isPresented: $composing) {
            CreateChatGroupView {
                invites = false
                reload()
            }
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                let page = try await coordinator.chatGroups(invites: invites, after: cursor)
                try Task.checkCancellation()
                let known = Set(entries.map(\.id))
                entries.append(contentsOf: page.items.filter { !known.contains($0.id) })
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
        .onChange(of: invites) { _, _ in reload() }
        .onChange(of: coordinator.feedGeneration) { _, _ in reload() }
        .onChange(of: scenePhase) { _, _ in reload() }
    }

    private func responseButtons(_ id: String) -> some View {
        Group {
            Button("Accetta") { Task { await respond(id, accept: true) } }.buttonStyle(.bordered)
            Button("Rifiuta", role: .destructive) { Task { await respond(id, accept: false) } }
                .buttonStyle(.bordered)
        }
        .disabled(updating)
    }

    private func respond(_ id: String, accept: Bool) async {
        guard !updating else { return }
        updating = true
        defer { updating = false }
        do {
            try await coordinator.respondToChatGroup(id: id, accept: accept)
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

private struct CreateChatGroupView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    let onChange: () -> Void
    @State private var name = ""
    @State private var saving = false
    @State private var uncertain = false
    @State private var message: String?

    private var title: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                #if DEBUG
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
                   ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "chat-groups" {
                    Text("Collaudo M1 · dati locali")
                }
                #endif
                TextField("Nome del gruppo", text: $name)
                    .disabled(saving || uncertain)
                if title.utf16.count > 60 { Text("Usa al massimo 60 caratteri.") }
                if let message { Text(message).font(.footnote) }
            }
            .navigationTitle("Nuovo gruppo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Crea") { Task { await save() } }
                        .disabled(saving || uncertain || title.isEmpty || title.utf16.count > 60)
                }
            }
        }
        .interactiveDismissDisabled(saving)
    }

    private func save() async {
        guard !saving, !uncertain, !title.isEmpty, title.utf16.count <= 60 else { return }
        saving = true
        defer { saving = false }
        do {
            try await coordinator.createChatGroup(name: title)
            onChange()
            dismiss()
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            uncertain = true
            message = "Esito incerto. Chiudi e controlla se il gruppo è stato creato."
            onChange()
        } catch {
            message = "Non riesco a creare il gruppo."
        }
    }
}
