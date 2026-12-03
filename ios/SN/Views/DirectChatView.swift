import PhotosUI
import SNChatCrypto
import SwiftUI
import UIKit

struct DirectChatView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let contact: FeedProfile
    let local: ChatLocalDevice
    @State private var page: ThreadPage?
    @State private var rows: [ThreadRow] = []
    @State private var plaintext: [String: ChatClearMessage] = [:]
    @State private var images: [String: UIImage] = [:]
    @State private var openingImages: Set<String> = []
    @State private var failedImages: Set<String> = []
    @State private var imageGeneration = UUID()
    @State private var messageFrames: [String: CGRect] = [:]
    @State private var viewport = CGRect.zero
    @State private var acknowledged: Set<DirectChatReadReceipt> = []
    @State private var trusted: Set<String> = []
    @State private var codes: [String] = []
    @State private var devices: [ChatDevice] = []
    @State private var changing = false
    @State private var deletion: ThreadRow?
    private static let durations = [0, 3600, 10800, 86400, 172800, 604800, 2592000]
    private static let durationLabels = ["Disattivati", "1 ora", "3 ore", "1 giorno", "2 giorni", "1 settimana", "30 giorni"]
    @State private var selection: PhotosPickerItem?
    @State private var photo: Data?
    @State private var preparingPhoto = false
    @State private var draft = ""
    @State private var loading = true
    @State private var sending = false
    @State private var message: String?
    @State private var uncertain: PendingSend?
    @State private var confirmAbandon = false

    private struct PendingSend {
        let id: String
        let data: Data
        let codes: Set<String>
        let ttl: Int
        let retryUntil: Date
    }
    @State private var request = 0
    @State private var loadID = UUID()

    private struct ThreadPage: Decodable {
        let messages: [ThreadRow]
        let devices: [ChatDevice]
        let ttl: Int
        let nextCursor: PostCursor?
    }

    private struct ThreadRow: Decodable, Identifiable {
        let id: String
        let sender_id: String
        let recipient_id: String
        let created_at: String?
        let expires_at: String?
        let encrypted: ChatPacket
        let media_path: String?
        let delivered_at: String?
        let read_at: String?
    }

    private var name: String { contact.display_name.isEmpty ? contact.username : contact.display_name }
    private var text: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canShow: Bool { scenePhase == .active && coordinator.mutualContactIds.contains(contact.id) }
    private var canRead: Bool { !trusted.isEmpty && trusted == Set(codes) }
    private var canSend: Bool { canRead && devices.contains(local.device) && page != nil }

    private var visibleReceipts: [DirectChatReadReceipt] {
        guard canShow && canRead else { return [] }
        return rows.compactMap { row in
            guard row.recipient_id == local.device.user_id, row.read_at == nil,
                  plaintext[row.id] != nil, let frame = messageFrames[row.id],
                  DirectChatReadReceipt.visible(frame: frame, viewport: viewport),
                  row.expires_at == nil || date(row.expires_at).map({ $0 > Date() }) == true
            else { return nil }
            let receipt = DirectChatReadReceipt(id: row.id, revision: row.encrypted.context.revision ?? 0)
            return acknowledged.contains(receipt) ? nil : receipt
        }
    }

    var body: some View {
        List {
            if canShow {
                if !codes.isEmpty && !canRead {
                    Section {
                        Text("Confronta questi codici con il contatto prima di continuare.")
                        ForEach(codes, id: \.self) { Text($0).font(.footnote.monospaced()).textSelection(.enabled) }
                        Button("Conferma i codici") {
                            trusted = Set(codes)
                            openCurrentMessages()
                        }
                    }
                }
                if canRead {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(rows.reversed()) { row in
                                if row.expires_at == nil || date(row.expires_at).map({ $0 > tick.date }) == true {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(row.sender_id == local.device.user_id ? "Tu" : name)
                                            Spacer()
                                            if let sent = date(row.created_at) {
                                                Text(sent.formatted(date: .abbreviated, time: .shortened))
                                            }
                                        }
                                        .font(.caption).foregroundStyle(.secondary)
                                        if let expiry = date(row.expires_at) {
                                            Label("Scade il \(expiry.formatted(date: .abbreviated, time: .shortened))",
                                                  systemImage: "timer")
                                                .font(.caption2).foregroundStyle(.secondary)
                                        }
                                        messageContent(row)
                                        if row.sender_id == local.device.user_id {
                                            let delivery = DirectChatDelivery(deliveredAt: row.delivered_at, readAt: row.read_at)
                                            HStack(spacing: 4) {
                                                HStack(spacing: -4) {
                                                    Image(systemName: "checkmark")
                                                    if delivery != .sent { Image(systemName: "checkmark") }
                                                }
                                                .accessibilityHidden(true)
                                                Text(delivery.label)
                                            }
                                            .font(.caption2)
                                            .foregroundStyle(delivery == .read ? SNAppearance.accent : .secondary)
                                        }
                                    }
                                    .contextMenu {
                                        Button("Elimina messaggio…", systemImage: "trash", role: .destructive) {
                                            deletion = row
                                        }
                                        .disabled(changing || sending || loading)
                                    }
                                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                                        messageFrames[row.id] = $0
                                    }
                                    .onDisappear { messageFrames[row.id] = nil }
                                }
                            }
                        }
                    }
                    if page?.nextCursor != nil {
                        Button("Carica messaggi precedenti") { Task { await load(older: true) } }
                            .disabled(loading || sending)
                    }
                }
                if canRead, let ttl = page?.ttl {
                    Menu {
                        ForEach(Array(Self.durations.indices), id: \.self) { index in
                            let duration = Self.durations[index]
                            Button {
                                Task { await updateTemporary(duration) }
                            } label: {
                                Label(Self.durationLabels[index], systemImage: duration == ttl ? "checkmark.circle.fill" : "circle")
                            }
                            .disabled(duration == ttl)
                        }
                    } label: {
                        Label("Messaggi temporanei", systemImage: "timer")
                    }
                    .disabled(changing || loading || sending || uncertain != nil)
                    if let index = Self.durations.firstIndex(of: ttl) {
                        Text("Nuovi messaggi · \(Self.durationLabels[index])").font(.footnote)
                    }
                }
                if canSend {
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label("Allega foto", systemImage: "photo.badge.plus")
                    }
                    .disabled(preparingPhoto || changing || sending || loading || uncertain != nil)
                    #if DEBUG
                    if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
                       ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "chat-compose" {
                        Button("Carica campione") {
                            photo = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 80)).image { painter in
                                UIColor.systemGreen.setFill()
                                painter.fill(CGRect(x: 0, y: 0, width: 80, height: 80))
                            }.jpegData(compressionQuality: 0.8)
                        }
                        .disabled(sending || uncertain != nil)
                    }
                    #endif
                    if preparingPhoto { ProgressView("Preparazione foto…") }
                    if photo != nil {
                        Button("Rimuovi foto", systemImage: "xmark.circle") { clearPhoto() }
                            .disabled(sending || uncertain != nil)
                    }
                    TextField("Messaggio", text: $draft, axis: .vertical)
                        .lineLimit(1...4)
                        .disabled(sending || uncertain != nil)
                    if text.utf16.count > 2000 { Text("Usa al massimo 2000 caratteri.") }
                    Button("Invia") { Task { await send() } }
                        .disabled(changing || sending || loading || uncertain != nil || preparingPhoto || (text.isEmpty && photo == nil) || text.utf16.count > 2000)
                }
                if canRead, let pending = uncertain {
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        Button("Riprova lo stesso invio", systemImage: "arrow.clockwise") {
                            Task { await retry(pending) }
                        }
                        .disabled(sending || loading || changing || !canRetry(pending, now: tick.date))
                    }
                    Button("Chiudi verifica") { confirmAbandon = true }
                        .disabled(sending || loading)
                }
                if loading || sending { ProgressView(sending ? "Invio…" : "Caricamento…") }
                if let message { Text(message).font(.footnote) }
            } else if scenePhase == .active {
                Text("Conversazione non disponibile.")
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if canShow {
                NavigationLink {
                    SharedItemsView(destination: .chat, id: contact.id)
                } label: {
                    Label("Condivisioni", systemImage: "square.and.arrow.up")
                }
            }
            Button("Aggiorna", systemImage: "arrow.clockwise") { request += 1 }.disabled(sending || changing)
        }
        .confirmationDialog("Eliminare il messaggio?", isPresented: Binding(
            get: { deletion != nil },
            set: { if !$0 { deletion = nil } }
        ), titleVisibility: .visible, presenting: deletion) { row in
            Button("Elimina per me", role: .destructive) { Task { await delete(row, everyone: false) } }
            if row.sender_id == local.device.user_id {
                Button("Elimina per tutti", role: .destructive) { Task { await delete(row, everyone: true) } }
            }
        }
        .alert("Chiudere la verifica?", isPresented: $confirmAbandon) {
            Button("Chiudi verifica", role: .destructive) {
                uncertain = nil
                draft = ""
                clearPhoto()
                message = nil
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Il messaggio potrebbe essere già arrivato. Aggiorna la conversazione prima di inviarlo di nuovo.")
        }
        .task(id: selection) { await preparePhoto(selection) }
        .task(id: request) { await load(older: false) }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { viewport = $0 }
        .task(id: visibleReceipts) { await sendReadReceipts() }
        .onDisappear {
            loadID = UUID()
            clear()
            uncertain = nil
            draft = ""
        }
        .onChange(of: coordinator.feedGeneration) { _, _ in
            loadID = UUID()
            clear()
            uncertain = nil
            draft = ""
            request += 1
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                loadID = UUID()
                clear()
            }
            request += 1
        }
    }

    private func load(older: Bool) async {
        guard canShow else { return }
        let ticket = UUID()
        loadID = ticket
        loading = true
        defer { if loadID == ticket { loading = false } }
        do {
            let data = try await coordinator.chatThread(other: contact.id, before: older ? page?.nextCursor : nil)
            try Task.checkCancellation()
            guard canShow, loadID == ticket else { return }
            let incoming = try JSONDecoder().decode(ThreadPage.self, from: data)
            let currentCodes = try Set(incoming.devices.map(ChatCrypto.fingerprint)).sorted()
            guard incoming.devices.count <= 10,
                  Set(incoming.devices.map(\.id)).count == incoming.devices.count,
                  incoming.devices.allSatisfy({ [contact.id, local.device.user_id].contains($0.user_id) }),
                  incoming.devices.contains(where: { $0.user_id == contact.id }) else {
                clear()
                message = "Il contatto deve configurare un dispositivo per la chat."
                return
            }
            if currentCodes != codes {
                trusted = []
                rows = []
            }
            codes = currentCodes
            devices = incoming.devices
            page = incoming
            clearImages()
            let known = older ? Set(rows.map(\.id)) : []
            let newRows = incoming.messages.filter { !known.contains($0.id) }
            if older { rows.append(contentsOf: newRows) } else { rows = newRows }
            openCurrentMessages()
            if let uncertain, rows.contains(where: { $0.id == uncertain.id }) {
                self.uncertain = nil
                draft = ""
                clearPhoto()
            }
            message = uncertain == nil ? nil : "Invio in verifica. Aggiorna per controllare se è arrivato."
        } catch {
            guard !Task.isCancelled, loadID == ticket else { return }
            clear()
            message = "Non riesco a leggere la conversazione."
        }
    }

    private func updateTemporary(_ ttl: Int) async {
        guard canShow, canRead, !changing, !sending, !loading, uncertain == nil else { return }
        changing = true
        defer { changing = false }
        do {
            try await coordinator.setChatTemporary(other: contact.id, ttl: ttl)
            await load(older: false)
        } catch {
            await load(older: false)
            message = "Aggiornamento dei messaggi temporanei da verificare."
        }
    }

    private func delete(_ row: ThreadRow, everyone: Bool) async {
        guard canShow, canRead, !changing, !sending, !loading, rows.contains(where: { $0.id == row.id }) else { return }
        changing = true
        defer { changing = false }
        do {
            try await coordinator.deleteChatMessage(other: contact.id, id: row.id, everyone: everyone)
            rows.removeAll { $0.id == row.id }
            plaintext[row.id] = nil
            clearImages()
            await load(older: false)
        } catch {
            await load(older: false)
            message = "Eliminazione del messaggio da verificare."
        }
    }

    private func send() async {
        guard canShow, canSend, !changing, !sending, !loading, uncertain == nil, !preparingPhoto, !text.isEmpty || photo != nil, text.utf16.count <= 2000,
              let ttl = page?.ttl, Self.durations.contains(ttl) else { return }
        sending = true
        defer { sending = false }
        let id = UUID().uuidString.lowercased()
        let ticket = loadID
        let sentAt = Date()
        let fingerprints = trusted
        do {
            let expiry = ttl > 0 ? ISO8601DateFormatter().string(from: sentAt.addingTimeInterval(Double(ttl))) : nil
            let context = ChatContext(id: id, senderID: local.device.user_id, recipientID: contact.id, expiresAt: expiry)
            let sealed = try ChatCrypto.seal(sender: local, devices: devices, context: context,
                                             body: text, attachment: photo, mime: "image/jpeg")
            var path: String?
            if let bytes = sealed.attachment {
                let uploaded = try await coordinator.uploadChatAttachment(other: contact.id, ciphertext: bytes)
                guard canShow, canSend, loadID == ticket else { return }
                guard uploaded.mime == "application/octet-stream" else { throw APIError.invalidResponse }
                path = uploaded.path
            }
            struct SendText: Encodable {
                let id: String
                let user_id: String
                let encrypted: ChatPacket
                let ttl: Int
                let media_path: String?
            }
            let data = try JSONEncoder().encode(SendText(id: id, user_id: contact.id, encrypted: sealed.sealed, ttl: ttl, media_path: path))
            let pending = PendingSend(id: id, data: data, codes: fingerprints, ttl: ttl,
                                      retryUntil: sentAt.addingTimeInterval(ttl == 0 ? 45 * 60 : 25))
            await submit(pending, retrying: false)
        } catch is CancellationError {
            return
        } catch {
            message = "Non riesco a preparare l’invio. Aggiorna e riprova."
        }
    }

    private func canRetry(_ pending: PendingSend, now: Date) -> Bool {
        canShow && canSend && trusted == pending.codes && page?.ttl == pending.ttl && now < pending.retryUntil
    }

    private func retry(_ pending: PendingSend) async {
        guard uncertain?.id == pending.id, canRetry(pending, now: Date()),
              !sending, !loading, !changing else { return }
        sending = true
        defer { sending = false }
        await submit(pending, retrying: true)
    }

    private func submit(_ pending: PendingSend, retrying: Bool) async {
        let generation = coordinator.feedGeneration
        do {
            try await coordinator.sendChatText(other: contact.id, encryptedMessage: pending.data)
            guard coordinator.feedGeneration == generation else { return }
            uncertain = nil
            draft = ""
            clearPhoto()
            await load(older: false)
        } catch is CancellationError {
            return
        } catch {
            guard coordinator.feedGeneration == generation else { return }
            if retrying || (error as? APIError)?.mayHaveCommitted == true {
                uncertain = pending
                clearPhoto()
                await load(older: false)
            } else {
                message = "Non riesco a inviare il messaggio. Aggiorna e riprova."
            }
        }
    }

    private func preparePhoto(_ item: PhotosPickerItem?) async {
        guard let item, canShow, canSend, uncertain == nil else { return }
        photo = nil
        preparingPhoto = true
        defer { if selection == item { preparingPhoto = false } }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw ChatCryptoError.invalidAttachment
            }
            let jpeg = try await PhotoPreparation.prepareJPEG(data: data, maxBytes: 3 * 1024 * 1024 - 16)
            guard !Task.isCancelled, selection == item, canShow, canSend else { return }
            photo = jpeg
        } catch {
            if !Task.isCancelled && selection == item {
                clearPhoto()
                message = "Non riesco a preparare la foto."
            }
        }
    }

    private func clearPhoto() {
        selection = nil
        photo = nil
        preparingPhoto = false
    }

    private func sendReadReceipts() async {
        guard !visibleReceipts.isEmpty else { return }
        do {
            try await Task.sleep(for: .milliseconds(300))
            let batch = Array(visibleReceipts.prefix(30))
            guard !batch.isEmpty else { return }
            try await coordinator.readChatMessages(other: contact.id, receipts: batch)
            acknowledged.formUnion(batch)
        } catch {
            // The same revision can be acknowledged on a subsequent appearance.
        }
    }

    private func openCurrentMessages() {
        var opened: [String: ChatClearMessage] = [:]
        if canRead {
            let now = Date()
            for row in rows where row.expires_at == nil || date(row.expires_at).map({ $0 > now }) == true {
                opened[row.id] = clearText(row, now: now)
            }
        }
        plaintext = opened
    }

    private func clearText(_ row: ThreadRow, now: Date) -> ChatClearMessage? {
        let context = row.encrypted.context
        guard context.id == row.id, context.sender_id == row.sender_id, context.recipient_id == row.recipient_id,
              Set([row.sender_id, row.recipient_id]) == Set([local.device.user_id, contact.id]),
              context.retention == "synced", date(context.expires_at) == date(row.expires_at),
              let fingerprint = try? ChatCrypto.fingerprint(row.encrypted.sender),
              trusted.contains(fingerprint),
              let clear = try? ChatCrypto.unseal(device: local, context: context, packet: row.encrypted, now: now)
        else { return nil }
        return clear
    }

    @ViewBuilder
    private func messageContent(_ row: ThreadRow) -> some View {
        if let clear = plaintext[row.id] {
            if !clear.body.isEmpty { Text(clear.body).textSelection(.enabled) }
            if let media = clear.media {
                if let path = row.media_path, ["image/jpeg", "image/png", "image/webp"].contains(media.mime) {
                    if let image = images[row.id] {
                        Image(uiImage: image).resizable().scaledToFit()
                            .frame(maxHeight: 360)
                            .accessibilityLabel("Immagine cifrata del messaggio")
                    } else if openingImages.contains(row.id) {
                        ProgressView("Apertura immagine…")
                    } else {
                        Button(failedImages.contains(row.id) ? "Riprova immagine" : "Apri immagine",
                               systemImage: "photo") {
                            Task { await openImage(row, path: path, media: media) }
                        }
                        .buttonStyle(.borderless)
                    }
                } else {
                    Text("Allegato cifrato. Aprilo dal web.").font(.footnote)
                }
            }
        } else {
            Text("Messaggio non decifrabile su questo dispositivo.")
        }
    }

    private func openImage(_ row: ThreadRow, path: String, media: ChatMedia) async {
        guard canShow, canRead, openingImages.insert(row.id).inserted else { return }
        let generation = imageGeneration
        defer { if generation == imageGeneration { openingImages.remove(row.id) } }
        failedImages.remove(row.id)
        do {
            let bytes = try await coordinator.image(path: path)
            guard canShow, canRead, generation == imageGeneration,
                  row.expires_at == nil || date(row.expires_at).map({ $0 > Date() }) == true else { return }
            guard bytes.count <= 3 * 1024 * 1024 else { throw ChatCryptoError.invalidAttachment }
            let clear = try ChatCrypto.openAttachment(context: row.encrypted.context, media: media, bytes: bytes)
            guard let image = PhotoPreparation.thumbnail(data: clear) else { throw ChatCryptoError.invalidAttachment }
            images[row.id] = image
        } catch {
            if generation == imageGeneration { failedImages.insert(row.id) }
        }
    }

    private func clearImages() {
        imageGeneration = UUID()
        images = [:]
        openingImages = []
        failedImages = []
    }

    private func date(_ value: String?) -> Date? {
        guard let value else { return nil }
        let parser = ISO8601DateFormatter()
        parser.formatOptions.insert(.withFractionalSeconds)
        return parser.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }

    private func clear() {
        page = nil
        rows = []
        plaintext = [:]
        clearImages()
        clearPhoto()
        messageFrames = [:]
        devices = []
        codes = []
        trusted = []
    }
}
