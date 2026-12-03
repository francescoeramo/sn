import SwiftUI

struct ShareComposer: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    let commentID: String?
    @State private var destination: NativeShareDestination = .chat
    @State private var selectedID: String?
    @State private var note = ""
    @State private var circles: [NativeCircle] = []
    @State private var contacts: [FeedProfile] = []
    @State private var cursor: String?
    @State private var request = 0
    @State private var loading = false
    @State private var failed = false
    @State private var saving = false
    @State private var uncertain = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                #if DEBUG
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
                    Text("Collaudo M3 · dati locali").font(.caption2)
                }
                #endif
                Picker("Destinazione", selection: $destination) {
                    Text("Chat diretta").tag(NativeShareDestination.chat)
                    Text("Cerchia").tag(NativeShareDestination.circle)
                }
                .disabled(saving || uncertain)
                .onChange(of: destination) { _, _ in selectedID = nil; resetDestinations() }
                if destination == .chat {
                    ForEach(contacts) { contact in choice(contact.display_name, id: contact.id) }
                } else {
                    ForEach(circles) { circle in choice(circle.name, id: circle.id) }
                }
                if loading { ProgressView("Caricamento destinazioni…") }
                else if failed { Button("Riprova") { request += 1 } }
                else if cursor != nil { Button("Carica altre destinazioni") { request += 1 } }
                else if contacts.isEmpty && circles.isEmpty { Text("Nessuna destinazione disponibile.") }
                Section {
                    TextField("Nota facoltativa", text: $note, axis: .vertical)
                        .disabled(saving || uncertain)
                    if note.utf16.count > 280 { Text("Usa al massimo 280 caratteri.") }
                } footer: {
                    Text("Chi riceve la condivisione può aprire il contenuto se ha già accesso. La nota è visibile nella destinazione e non usa la cifratura della chat.")
                }
                if let message { Text(message).font(.footnote) }
            }
            .navigationTitle(commentID == nil ? "Condividi post" : "Condividi commento")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(uncertain ? "Chiudi" : "Annulla") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Condividi") { Task { await send() } }
                        .disabled(selectedID == nil || saving || uncertain || note.utf16.count > 280)
                }
            }
            .interactiveDismissDisabled(saving)
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            loading = true
            failed = false
            let generation = request
            do {
                if destination == .chat {
                    let page = try await coordinator.shareContacts(after: cursor)
                    try Task.checkCancellation()
                    guard generation == request else { return }
                    let known = Set(contacts.map(\.id))
                    contacts += page.items.filter { !known.contains($0.id) }
                    cursor = page.nextCursor
                } else {
                    let page = try await coordinator.circles(after: cursor)
                    try Task.checkCancellation()
                    guard generation == request else { return }
                    let known = Set(circles.map(\.id))
                    circles += page.items.compactMap { item in
                        guard item.status == "active", let circle = item.circle,
                              circle.archived_at == nil, !known.contains(circle.id) else { return nil }
                        return circle
                    }
                    cursor = page.nextCursor
                }
                loading = false
            } catch {
                guard !Task.isCancelled, generation == request else { return }
                loading = false
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in selectedID = nil; resetDestinations() }
        .onChange(of: coordinator.feedGeneration) { _, _ in selectedID = nil; resetDestinations() }
    }

    private func choice(_ name: String, id: String) -> some View {
        Button {
            selectedID = id
        } label: {
            if selectedID == id { Label(name, systemImage: "checkmark") }
            else { Text(name) }
        }
        .accessibilityAddTraits(selectedID == id ? .isSelected : [])
        .disabled(saving || uncertain)
    }

    private func resetDestinations() {
        circles = []
        contacts = []
        cursor = nil
        request += 1
    }

    private func send() async {
        guard let id = selectedID, scenePhase == .active, !saving, !uncertain,
              note.utf16.count <= 280 else { return }
        saving = true
        defer { saving = false }
        do {
            try await coordinator.share(NativeShareInput(
                target_type: commentID == nil ? "post" : "comment", target_id: commentID ?? post.id,
                destination_type: destination, destination_id: id, note: note
            ))
            dismiss()
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            uncertain = true
            message = "Esito incerto. Controlla le condivisioni nella destinazione prima di inviare di nuovo."
        } catch {
            message = "Non riesco a condividere il contenuto."
        }
    }
}

struct SharedItemsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let destination: NativeShareDestination
    let id: String
    @State private var items: [NativeSharedItem] = []
    @State private var cursor: PostCursor?
    @State private var request = 0
    @State private var loading = true
    @State private var failed = false

    var body: some View {
        List {
            if scenePhase == .active {
                ForEach(items) { item in
                    NavigationLink {
                        NotificationPostView(id: item.post_id, showComments: item.comment_id != nil)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.target_type == "comment" ? "Commento condiviso" : "Post condiviso")
                            if let sender = coordinator.profiles.first(where: { $0.id == item.user_id }) {
                                Text(sender.display_name).font(.footnote)
                            }
                            if !item.note.isEmpty { Text(item.note).font(.footnote) }
                        }
                    }
                }
                if loading { ProgressView("Caricamento condivisioni…") }
                else if failed { Button("Riprova") { reload() } }
                else if cursor != nil {
                    Button("Carica altre condivisioni") { loading = true; request += 1 }
                } else if items.isEmpty { Text("Nessuna condivisione disponibile.") }
            }
        }
        .navigationTitle("Condivisioni")
        .refreshable { reload() }
        .task(id: request) {
            guard scenePhase == .active else { return }
            let generation = request
            do {
                let page = try await coordinator.sharedItems(destination: destination, id: id, before: cursor)
                try Task.checkCancellation()
                guard generation == request else { return }
                let known = Set(items.map(\.id))
                items += page.items.filter { !known.contains($0.id) }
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
        loading = true
        failed = false
        request += 1
    }
}
