import XCTest
@testable import SN

@MainActor
final class RelationshipTests: XCTestCase {
    private let relation = Relationship(target_id: "friend", is_self: false, blocked: false, outgoing: .none, incoming: .pending)
    private func coordinator(_ api: MockAPI) async -> AuthCoordinator {
        let store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "access", refreshToken: "refresh", expiresAt: Int(Date().timeIntervalSince1970 + 3600), tokenType: "bearer")
        await api.setBootstrapResult(.success(Bootstrap(userId: "me", me: Me(id: "me", username: "fixture", displayName: "Fixture"))))
        let coordinator = AuthCoordinator(api: api, store: store)
        await coordinator.restore()
        return coordinator
    }
    func testLostWriteBlocksAnotherActionUntilSuccessfulRead() async {
        let state = RelationshipState()
        await state.load(id: "friend") { self.relation }
        var writes = 0
        let result = await state.change { writes += 1; throw APIError.transport }
        XCTAssertFalse(result)
        XCTAssertTrue(state.uncertain)
        _ = await state.change { writes += 1 }
        XCTAssertEqual(writes, 1)
        await state.load(id: "friend") { self.relation }
        XCTAssertFalse(state.uncertain)
        XCTAssertNil(state.message)
        let next = await state.change { writes += 1 }
        XCTAssertTrue(next)
        XCTAssertEqual(writes, 2)
        XCTAssertNil(state.value)
        XCTAssertTrue(state.uncertain)
    }
    func testBackgroundClearCannotUnlockInFlightWriteOrApplyItsResponse() async {
        let state = RelationshipState()
        await state.load(id: "friend") { self.relation }
        var gate: CheckedContinuation<Void, Never>?
        let writing = Task { await state.change { await withCheckedContinuation { gate = $0 } } }
        while gate == nil { await Task.yield() }
        state.clear()
        XCTAssertTrue(state.saving)
        await state.load(id: "friend") { XCTFail("Must wait for pending write"); return self.relation }
        gate?.resume()
        let completed = await writing.value
        XCTAssertFalse(completed)
        XCTAssertFalse(state.saving)
        XCTAssertNil(state.value)
        await state.load(id: "friend") { self.relation }
        XCTAssertNotNil(state.value)
        XCTAssertFalse(state.uncertain)
    }
    func testClearedRelationshipReadCannotRestoreOldState() async {
        let state = RelationshipState()
        var gate: CheckedContinuation<Relationship, Never>?
        let reading = Task { await state.load(id: "friend") { await withCheckedContinuation { gate = $0 } } }
        while gate == nil { await Task.yield() }
        state.clear()
        gate?.resume(returning: relation)
        await reading.value
        XCTAssertNil(state.value)
        XCTAssertFalse(state.loading)
    }
    func testCoordinatorRejectsConcurrentWritesAndIgnoresLogoutCompletion() async {
        let api = MockAPI(), coordinator = await coordinator(api)
        await api.suspendPublish()
        let writing = Task { try await coordinator.changeRelationship(id: "friend", action: .follow) }
        await api.waitForPublish()
        do { try await coordinator.changeRelationship(id: "friend", action: .unfollow); XCTFail("Expected lock") } catch {}
        await coordinator.logout()
        await api.releasePublish()
        do { try await writing.value; XCTFail("Expected cancellation") } catch { XCTAssertTrue(error is CancellationError) }
        let writes = await api.publishedPosts
        XCTAssertEqual(writes.count, 1)
        XCTAssertEqual(coordinator.state, .signedOut)
        XCTAssertTrue(coordinator.feed.isEmpty)
    }
    func testRelationshipWriteIsAttemptedOnlyOnce() async {
        let api = MockAPI(), coordinator = await coordinator(api)
        await api.setPublishResult(.failure(.transport))
        do { try await coordinator.changeRelationship(id: "friend", action: .follow); XCTFail("Expected failure") } catch {}
        let writes = await api.publishedPosts
        XCTAssertEqual(writes.count, 1)
        XCTAssertNotEqual(coordinator.state, .signedOut)
    }
    func testRefreshDuringPendingBlockCannotRestoreTargetPosts() async {
        let api = MockAPI(), coordinator = await coordinator(api)
        let post = FeedPost(id: "post", author_id: "friend", body: "Privato", kind: "post", media_path: nil, media_type: nil, alt: "", created_at: "2026-11-26T12:00:00Z", content_warning: nil, media: nil, circle_links: nil)
        var snapshot = Bootstrap(userId: "me", me: Me(id: "me", username: "fixture", displayName: "Fixture"), posts: [post])
        snapshot.follows = [FeedFollow(follower_id: "me", following_id: "friend", accepted: true),
                            FeedFollow(follower_id: "friend", following_id: "me", accepted: true)]
        await api.setBootstrapResult(.success(snapshot))
        await coordinator.probe()
        XCTAssertEqual(coordinator.homePosts.count, 1)
        XCTAssertEqual(coordinator.mutualContactIds, ["friend"])
        await api.suspendPublish()
        let writing = Task { try await coordinator.changeRelationship(id: "friend", action: .block) }
        await api.waitForPublish()
        XCTAssertTrue(coordinator.homePosts.isEmpty)
        XCTAssertTrue(coordinator.mutualContactIds.isEmpty)
        await coordinator.probe() // Server may still return its pre-write snapshot.
        XCTAssertTrue(coordinator.homePosts.isEmpty)
        XCTAssertTrue(coordinator.mutualContactIds.isEmpty)
        await coordinator.logout()
        await api.releasePublish()
        _ = try? await writing.value
    }
    func testVisitedPageStartedBeforeBlockCannotReturnAfterBlockCommit() async {
        let api = MockAPI(), coordinator = await coordinator(api)
        let post = FeedPost(id: "post", author_id: "friend", body: "Privato", kind: "post", media_path: nil, media_type: nil, alt: "", created_at: "2026-11-26T12:00:00Z", content_warning: nil, media: nil, circle_links: nil)
        await api.setProfilePostsResult(.success(ProfilePostsPage(posts: [post], nextCursor: nil)))
        await api.suspendProfile()
        let reading = Task { try await coordinator.personPosts(id: "friend", before: nil) }
        await api.waitForProfile()
        try? await coordinator.changeRelationship(id: "friend", action: .block)
        await api.releaseProfile()
        do { _ = try await reading.value; XCTFail("Old private page must be discarded") }
        catch { XCTAssertTrue(error is CancellationError) }
    }
    #if DEBUG
    func testHTTPExplicitActionsUseBearerAndLostResponseNeedsReadWithoutRetry() async throws {
        M1HTTPFixture.control.reset()
        M1HTTPFixture.control.setRelationshipMode("relationships-lost")
        let client = M1HTTPFixture.client(), id = M1HTTPFixture.peerId
        let pending = try await client.followRequests(accessToken: "m1-fixture", before: nil)
        XCTAssertEqual(pending.requests.first?.profile.id, id)
        do { try await client.changeRelationship(accessToken: "m1-fixture", change: RelationshipChange(target_id: id, action: .follow)); XCTFail("Expected lost response") } catch {}
        let state = try await client.relationship(accessToken: "m1-fixture", id: id)
        XCTAssertEqual(state.outgoing, .pending)
        XCTAssertEqual(M1HTTPFixture.control.requests.filter { $0 == "/api/native/relationship" }.count, 1)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        try await client.changeRelationship(accessToken: "m1-fixture", change: RelationshipChange(target_id: id, action: .block))
        let blocked = try await client.relationship(accessToken: "m1-fixture", id: id)
        XCTAssertTrue(blocked.blocked)
        try await client.changeRelationship(accessToken: "m1-fixture", change: RelationshipChange(target_id: id, action: .unblock))
        let unblocked = try await client.relationship(accessToken: "m1-fixture", id: id)
        XCTAssertFalse(unblocked.blocked)
        XCTAssertEqual(unblocked.outgoing, .none)
        XCTAssertEqual(unblocked.incoming, .none)
    }
    #endif
}
