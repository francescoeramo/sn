import SNChatCrypto
import SwiftUI
#if DEBUG
import Security
import UIKit
#endif

struct ChatDeviceSetupView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let userID: String
    var initialContact: FeedProfile? = nil
    @State private var activating = false
    @State private var registered = false
    @State private var device: ChatLocalDevice?
    @State private var message: String?

    var body: some View {
        Group {
            if let device, let contact = initialContact,
               coordinator.mutualContactIds.contains(contact.id) {
                DirectChatView(contact: contact, local: device)
            } else {
                directory
            }
        }
        .task { loadDevice() }
    }

    private var directory: some View {
        List {
            Section {
                if registered {
                    Label("iPhone registrato", systemImage: "checkmark.circle")
                } else {
                    Text("Registra una chiave per la chat cifrata su questo iPhone.")
                    Button("Registra iPhone") { Task { await register() } }
                        .disabled(activating)
                    if activating { ProgressView("Registrazione…") }
                }
                if let message { Text(message).font(.footnote) }
            }
            if let device {
                Section("Contatti") {
                    let contacts = coordinator.profiles.filter { coordinator.mutualContactIds.contains($0.id) && (initialContact == nil || $0.id == initialContact?.id) }
                    if contacts.isEmpty {
                        Text("Le conversazioni sono disponibili tra contatti reciproci.")
                    }
                    ForEach(contacts) { contact in
                        NavigationLink {
                            DirectChatView(contact: contact, local: device)
                        } label: {
                            Label(contact.display_name.isEmpty ? contact.username : contact.display_name,
                                  systemImage: "bubble.left")
                        }
                    }
                }
            }
        }
        .navigationTitle("Messaggi")
    }

    private func loadDevice() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
            let screen = ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"]
            if ["chat-thread", "chat-image", "chat-compose", "chat-manage", "m3-alerts"].contains(screen) {
                device = try? seedThread(withImage: screen == "chat-image")
                registered = device != nil
            }
            return
        }
        #endif
        if let existing = try? ChatDeviceKeychain().loadExisting(userID: userID) {
            device = existing
        }
    }

    private func register() async {
        guard !activating else { return }
        activating = true
        defer { activating = false }
        message = nil
        do {
            let device = try localDevice()
            let data = try JSONEncoder().encode(device)
            try await coordinator.registerChatDevice(publicDevice: data, userID: userID)
            registered = true
            #if DEBUG
            if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" { return }
            #endif
            self.device = try ChatDeviceKeychain().loadExisting(userID: userID)
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Puoi registrare di nuovo la stessa chiave."
        } catch {
            message = "Non riesco a registrare questo iPhone."
        }
    }

    #if DEBUG
    private func seedThread(withImage: Bool) throws -> ChatLocalDevice {
        let local = ChatLocalDevice(userID: userID)
        let other = ChatLocalDevice(userID: M1HTTPFixture.peerId)
        let devices = [local.device, other.device]
        let id = UUID().uuidString.lowercased()
        let context = ChatContext(id: id, senderID: other.device.user_id, recipientID: userID)
        let attachment = withImage ? UIGraphicsImageRenderer(size: CGSize(width: 240, height: 140)).image { painter in
            UIColor(red: 0.1, green: 0.75, blue: 0.1, alpha: 1).setFill()
            painter.fill(CGRect(x: 0, y: 0, width: 240, height: 140))
        }.jpegData(compressionQuality: 0.8) : nil
        let sealed = try ChatCrypto.seal(sender: other, devices: devices, context: context,
                                       body: "Saluto cifrato di prova", attachment: attachment,
                                       mime: attachment == nil ? nil : "image/jpeg")
        M1HTTPFixture.control.seedDirectImage(sealed.attachment)
        struct FixtureRow: Encodable {
            let id: String
            let sender_id: String
            let recipient_id: String
            let created_at: String
            let encrypted: ChatPacket
            let media_path: String?
        }
        struct FixturePage: Encodable {
            let messages: [FixtureRow]
            let devices: [ChatDevice]
            let ttl = 0
        }
        let row = FixtureRow(id: id, sender_id: other.device.user_id, recipient_id: userID, created_at: M1HTTPFixture.timestamp, encrypted: sealed.sealed,
                             media_path: attachment == nil ? nil : "encrypted-fixture")
        M1HTTPFixture.control.seedDirectThread(try JSONEncoder().encode(FixturePage(messages: [row], devices: devices)))
        return local
    }
    #endif

    private func localDevice() throws -> ChatDevice {
        #if DEBUG
        if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
           ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "chat-device",
           let run = ProcessInfo.processInfo.environment["SN_M2_UI_RUN_ID"],
           UUID(uuidString: run) != nil {
            let service = "it.sn.app.chat-device.fixture." + run
            let keychain = ChatDeviceKeychain(service: service)
            defer {
                SecItemDelete([
                    kSecClass as String: kSecClassGenericPassword,
                    kSecAttrService as String: service,
                    kSecAttrAccount as String: userID.lowercased(),
                ] as CFDictionary)
            }
            let first = try keychain.loadOrCreate(userID: userID).device
            let reopened = try keychain.loadOrCreate(userID: userID).device
            guard first == reopened else { throw ChatCryptoError.invalidPacket }
            return first
        }
        #endif
        return try ChatDeviceKeychain().loadOrCreate(userID: userID).device
    }
}
