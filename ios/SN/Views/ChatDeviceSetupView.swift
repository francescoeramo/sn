import SNChatCrypto
import SwiftUI
#if DEBUG
import Security
#endif

struct ChatDeviceSetupView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let userID: String
    @State private var activating = false
    @State private var registered = false
    @State private var message: String?

    var body: some View {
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
        }
        .navigationTitle("Messaggi")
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
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            message = "Esito incerto. Puoi registrare di nuovo la stessa chiave."
        } catch {
            message = "Non riesco a registrare questo iPhone."
        }
    }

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
