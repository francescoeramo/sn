import Foundation
import XCTest
@testable import SNChatCrypto

final class ChatCryptoTests: XCTestCase {
    func testProductionWebVectorsAndNativeReplies() throws {
        let report = try ChatInteropProbe.run()
        let value = try XCTUnwrap(JSONSerialization.jsonObject(with: report) as? [String: Any])
        XCTAssertEqual(value["status"] as? String, "passed")
        XCTAssertEqual((value["replies"] as? [Any])?.count, 3)
        XCTAssertGreaterThanOrEqual((value["checks"] as? [String])?.count ?? 0, 30)
    }

    func testStoredDeviceRetainsIdentityAndRejectsCrossAccountRestore() throws {
        let original = ChatLocalDevice(userID: "alice")
        let bytes = try original.storedRepresentation
        let restored = try ChatLocalDevice(storedRepresentation: bytes, userID: "alice")
        XCTAssertEqual(restored.device, original.device)
        XCTAssertEqual(try ChatCrypto.fingerprint(restored.device), try ChatCrypto.fingerprint(original.device))
        XCTAssertThrowsError(try ChatLocalDevice(storedRepresentation: bytes, userID: "bob"))
        XCTAssertThrowsError(try ChatLocalDevice(storedRepresentation: Data(), userID: "alice"))
    }

    func testNewDeviceHasValidPublicKeyAndDifferentIdentity() throws {
        let a = ChatLocalDevice(userID: "alice"), b = ChatLocalDevice(userID: "alice")
        XCTAssertNotEqual(a.device.id, b.device.id)
        XCTAssertNotEqual(try ChatCrypto.fingerprint(a.device), try ChatCrypto.fingerprint(b.device))
    }
}
