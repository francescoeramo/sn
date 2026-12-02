#if canImport(Security)
import Foundation
import Security

public enum ChatDeviceStorageError: Error {
    case invalidAccount
    case invalidRecord
    case keychain(OSStatus)
}

/// One protected device identity per account. The private key never leaves SNChatCrypto.
public struct ChatDeviceKeychain: Sendable {
    private let service: String

    public init(service: String = "it.sn.app.chat-device") {
        self.service = service
    }

    public func loadExisting(userID: String) throws -> ChatLocalDevice? {
        guard let id = UUID(uuidString: userID) else { throw ChatDeviceStorageError.invalidAccount }
        let account = id.uuidString.lowercased()
        return try load(query(account), account: account)
    }

    public func loadOrCreate(userID: String) throws -> ChatLocalDevice {
        guard let id = UUID(uuidString: userID) else { throw ChatDeviceStorageError.invalidAccount }
        let account = id.uuidString.lowercased()
        let key = query(account)
        if let stored = try load(key, account: account) { return stored }

        let candidate = ChatLocalDevice(userID: account)
        var record = key
        record[kSecValueData as String] = try candidate.storedRepresentation
        record[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(record as CFDictionary, nil)
        if status == errSecDuplicateItem {
            guard let stored = try load(key, account: account) else { throw ChatDeviceStorageError.invalidRecord }
            return stored
        }
        guard status == errSecSuccess else { throw ChatDeviceStorageError.keychain(status) }
        return candidate
    }

    private func load(_ key: [String: Any], account: String) throws -> ChatLocalDevice? {
        var lookup = key
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw ChatDeviceStorageError.keychain(status) }
        guard let data = item as? Data else { throw ChatDeviceStorageError.invalidRecord }
        return try ChatLocalDevice(storedRepresentation: data, userID: account)
    }

    private func query(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: false,
        ]
    }
}
#endif
