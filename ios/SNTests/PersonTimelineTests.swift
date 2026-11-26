import XCTest
@testable import SN

@MainActor
final class PersonTimelineTests: XCTestCase {
    private let id = "00000000-0000-4000-8000-000000000002"
    private func person(_ id: String) -> PersonProfile {
        PersonProfile(id: id, username: "persona", display_name: "Persona sintetica", bio: "Bio", is_private: true)
    }
    private func post(_ number: Int) -> FeedPost {
        FeedPost(id: String(number), author_id: id, body: "Sintetico", kind: "post", media_path: nil,
                 media_type: nil, alt: "", created_at: "2026-11-26T12:00:00Z", content_warning: nil, media: nil, circle_links: nil)
    }
    func testPaginationDeduplicatesAndStopsAtEnd() async {
        let subject = PersonTimeline()
        var cursors: [PostCursor?] = []
        let boundary = PostCursor(created_at: "2026-11-26T12:00:00Z", post_id: "2")
        await subject.load(id: id, refresh: true, profile: { self.person($0) }, page: { _, cursor in
            cursors.append(cursor)
            return ProfilePostsPage(posts: [self.post(3), self.post(2)], nextCursor: boundary)
        })
        for _ in 0..<2 {
            await subject.load(id: id, refresh: false, profile: { self.person($0) }, page: { _, cursor in
                cursors.append(cursor)
                return ProfilePostsPage(posts: [self.post(2), self.post(1)], nextCursor: nil)
            })
        }
        XCTAssertEqual(subject.posts.map(\.id), ["3", "2", "1"])
        XCTAssertEqual(cursors, [nil, boundary])
        XCTAssertTrue(subject.loaded)
        XCTAssertNil(subject.cursor)
    }
    func testAccessFailurePurgesEarlierPageAndRetryStartsAtBeginning() async {
        let subject = PersonTimeline()
        await subject.load(id: id, refresh: true, profile: { self.person($0) }, page: { _, _ in
            ProfilePostsPage(posts: [self.post(1)], nextCursor: PostCursor(created_at: "date", post_id: "1"))
        })
        await subject.load(id: id, refresh: false, profile: { _ in
            throw APIError.server(status: 404, message: "Non disponibile", code: nil)
        }, page: { _, _ in XCTFail("Must stop before reading posts"); return ProfilePostsPage(posts: [], nextCursor: nil) })
        XCTAssertNil(subject.profile)
        XCTAssertTrue(subject.posts.isEmpty)
        XCTAssertNotNil(subject.message)
        await subject.load(id: id, refresh: true, profile: { self.person($0) }, page: { _, cursor in
            XCTAssertNil(cursor)
            return ProfilePostsPage(posts: [], nextCursor: nil)
        })
        XCTAssertTrue(subject.loaded)
        XCTAssertNil(subject.message)
    }
    func testClearDiscardsSuspendedRead() async {
        let subject = PersonTimeline()
        var gate: CheckedContinuation<PersonProfile, Never>?
        let reading = Task {
            await subject.load(id: id, refresh: true, profile: { _ in
                await withCheckedContinuation { gate = $0 }
            }, page: { _, _ in XCTFail("Cleared read must not fetch posts"); return ProfilePostsPage(posts: [self.post(1)], nextCursor: nil) })
        }
        while gate == nil { await Task.yield() }
        subject.clear()
        gate?.resume(returning: person(id))
        await reading.value
        XCTAssertNil(subject.profile)
        XCTAssertTrue(subject.posts.isEmpty)
        XCTAssertFalse(subject.loading)
        XCTAssertFalse(subject.loaded)
    }
    func testWrongAuthorIsRejected() async {
        let subject = PersonTimeline()
        await subject.load(id: "different", refresh: true, profile: { self.person($0) }, page: { _, _ in
            ProfilePostsPage(posts: [self.post(1)], nextCursor: nil)
        })
        XCTAssertTrue(subject.posts.isEmpty)
        XCTAssertNotNil(subject.message)
    }
    func testLateVisitedPageFailureAfterLogoutDoesNotSetOfflineOrError() async {
        let api = MockAPI(), store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "access", refreshToken: "refresh", expiresAt: Int(Date().timeIntervalSince1970 + 3600), tokenType: "bearer")
        await api.setBootstrapResult(.success(Bootstrap(userId: "me", me: Me(id: "me", username: "fixture", displayName: "Fixture"))))
        let coordinator = AuthCoordinator(api: api, store: store)
        await coordinator.restore()
        await api.suspendProfile()
        let reading = Task { try await coordinator.personPosts(id: id, before: nil) }
        await api.waitForProfile()
        await coordinator.logout()
        await api.releaseProfile()
        do { _ = try await reading.value; XCTFail("Expected cancellation") }
        catch { XCTAssertTrue(error is CancellationError) }
        XCTAssertEqual(coordinator.state, .signedOut)
        XCTAssertFalse(coordinator.offline)
        XCTAssertNil(coordinator.lastErrorMessage)
    }

}
