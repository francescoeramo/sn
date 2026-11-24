import XCTest
@testable import SN

@MainActor
final class ProfileEditTests: XCTestCase {
    private func coordinator(_ api: MockAPI) async -> AuthCoordinator {
        let store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "access", refreshToken: "refresh", expiresAt: Int(Date().timeIntervalSince1970 + 3600), tokenType: "bearer")
        await api.setBootstrapResult(.success(Bootstrap(userId: "me", me: Me(id: "me", username: "fixture", displayName: "Fixture"))))
        let subject = AuthCoordinator(api: api, store: store)
        await subject.restore()
        return subject
    }
    func testTextLimitsMatchServerUTF16AndNormalizeWhitespace() {
        XCTAssertFalse(ProfileText(display_name: " \n", bio: "").isValid)
        XCTAssertTrue(ProfileText(display_name: String(repeating: "😀", count: 30), bio: String(repeating: "x", count: 300)).isValid)
        XCTAssertFalse(ProfileText(display_name: String(repeating: "😀", count: 31), bio: "").isValid)
        XCTAssertFalse(ProfileText(display_name: "Nome", bio: String(repeating: "x", count: 301)).isValid)
    }
    func testSuccessfulSaveUpdatesNameAndBioWithoutPublishing() async throws {
        let api = MockAPI(), text = ProfileText(display_name: " Nome ", bio: " Ciao ")
        let subject = await coordinator(api)
        try await subject.updateProfile(text)
        XCTAssertEqual(subject.state, .signedIn(me: Me(id: "me", username: "fixture", displayName: "Nome")))
        XCTAssertEqual(subject.profiles.first?.bio, "Ciao")
        let sent = await api.updatedProfileText
        XCTAssertEqual(sent, text.normalized)
    }
    func testWriteFailureIsNotRetriedAndKeepsSessionUnlessDefinitive() async {
        for error in [APIError.transport, .invalidResponse, .unauthorized(code: "session_invalid")] {
            let api = MockAPI()
            let subject = await coordinator(api)
            await api.setPublishResult(.failure(error))
            do { try await subject.updateProfile(ProfileText(display_name: "Nome", bio: "")); XCTFail("Expected failure") } catch {}
            let writes = await api.publishedPosts
            XCTAssertEqual(writes.count, 1)
            XCTAssertEqual(subject.state == .signedOut, error.isDefinitiveSessionFailure)
        }
    }
    func testBootstrapStartedBeforeSaveCannotRestoreOldProfile() async throws {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.suspendBootstrap()
        let reading = Task { await subject.probe() }
        await api.waitForBootstrap()
        try await subject.updateProfile(ProfileText(display_name: "Nuovo", bio: "Ciao"))
        await api.setBootstrapResult(.success(Bootstrap(userId: "me", me: Me(id: "me", username: "fixture", displayName: "Nuovo"), profiles: [FeedProfile(id: "me", username: "fixture", display_name: "Nuovo", bio: "Ciao")])))
        await api.releaseBootstrap()
        await reading.value
        for _ in 0..<100 { await Task.yield() }
        XCTAssertEqual(subject.state, .signedIn(me: Me(id: "me", username: "fixture", displayName: "Nuovo")))
        XCTAssertEqual(subject.profiles.first?.bio, "Ciao")
    }
    func testLateSaveAfterLogoutCannotRestoreProfile() async {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.suspendPublish()
        let saving = Task { try await subject.updateProfile(ProfileText(display_name: "Nome", bio: "Ciao")) }
        await api.waitForPublish()
        await subject.logout()
        await api.releasePublish()
        do { try await saving.value; XCTFail("Expected cancellation") } catch {}
        XCTAssertEqual(subject.state, .signedOut)
        XCTAssertTrue(subject.profiles.isEmpty)
    }
    func testOverlappingSavesAreRejectedWithoutSecondWrite() async throws {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.suspendPublish()
        let saving = Task { try await subject.updateProfile(ProfileText(display_name: "Primo", bio: "")) }
        await api.waitForPublish()
        do { try await subject.updateProfile(ProfileText(display_name: "Secondo", bio: "")); XCTFail("Expected rejection") } catch {}
        await api.releasePublish()
        try await saving.value
        let writes = await api.publishedPosts
        XCTAssertEqual(writes.count, 1)
    }
}
