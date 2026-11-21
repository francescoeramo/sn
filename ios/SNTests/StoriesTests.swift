import XCTest
@testable import SN

@MainActor
final class StoriesTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func story(_ id: String = "story", expiry: Date? = nil, warning: String? = nil, author: String = "me") -> NativeStory {
        NativeStory(id: id, author_id: author, body: "Foto", media_path: "fixture/photo.png", media_type: "image/png",
            alt: nil, content_warning: warning, created_at: "2026-10-27T10:00:00Z",
            expires_at: ISO8601DateFormatter().string(from: expiry ?? now.addingTimeInterval(60)),
            author: nil, media: nil, viewed: false)
    }
    private func coordinator(_ api: MockAPI) async -> AuthCoordinator {
        let store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "access", refreshToken: "refresh",
            expiresAt: Int(Date().timeIntervalSince1970 + 3600), tokenType: "bearer")
        await api.setBootstrapResult(.success(Bootstrap(userId: "me", me: Me(id: "me", username: "fixture", displayName: "Fixture"))))
        let subject = AuthCoordinator(api: api, store: store)
        await subject.restore()
        return subject
    }
    func testPublicationDiscardsAnOlderReadAndRefreshesStoriesOnly() async throws {
        for failure in [false, true] {
            let api = MockAPI()
            let subject = await coordinator(api)
            if failure { await api.setStoriesResult(.failure(.transport)) }
            await api.suspendStories()
            let reading = Task { await subject.loadStories() }
            await api.waitForStories()
            let fresh = story("new", expiry: Date().addingTimeInterval(3600))
            await api.setStoriesResult(.success(NativeStoriesPage(stories: [fresh], nextCursor: nil)))
            try await subject.sendStory(body: "Foto", alt: "", path: "owned/photo")
            await api.releaseStories()
            await reading.value
            for _ in 0..<1000 where subject.stories.isEmpty { await Task.yield() }
            XCTAssertEqual(subject.stories.map(\.id), ["new"])
            XCTAssertNil(subject.storiesError)
            let posts = await api.publishedPosts
            XCTAssertEqual(posts.count, 1)
            XCTAssertEqual(posts.first?.kind, "story")
            XCTAssertTrue(subject.profilePosts.isEmpty)
        }
    }

    func testStoryWriteFailureIsNeverRetriedAndDefinitiveAuthClearsState() async throws {
        for error in [APIError.transport, .unauthorized(code: "session_invalid")] {
            let api = MockAPI()
            let subject = await coordinator(api)
            await api.setPublishResult(.failure(error))
            do {
                try await subject.sendStory(body: "", alt: "", path: "owned/photo")
                XCTFail("Expected write failure")
            } catch {}
            let posts = await api.publishedPosts
            let reads = await api.storyCursors
            XCTAssertEqual(posts.count, 1)
            XCTAssertTrue(reads.isEmpty)
            if error.isDefinitiveSessionFailure { XCTAssertEqual(subject.state, .signedOut) }
            else { XCTAssertNotEqual(subject.state, .signedOut) }
        }
    }

    func testValidationFailureKeepsUploadedPhotoForAnExplicitResend() async throws {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.setUploadResult(.success(UploadedMedia(path: "owned/photo", mime: "image/jpeg")))
        let path = try await subject.uploadPhoto(jpeg: Data([1]), uploaded: nil)
        await api.setPublishResult(.failure(.server(status: 400, message: "Descrizione", code: nil)))
        do { try await subject.sendStory(body: "invalid", alt: "", path: path!); XCTFail("Expected validation error") }
        catch {}
        let retained = try await subject.uploadPhoto(jpeg: Data([1]), uploaded: path)
        XCTAssertEqual(retained, path)
        let uploads = await api.uploadCount
        XCTAssertEqual(uploads, 1)
        await api.setPublishResult(.success(()))
        try await subject.sendStory(body: "corretto", alt: "", path: retained!)
        let posts = await api.publishedPosts
        XCTAssertEqual(posts.count, 2)
        XCTAssertEqual(posts.last?.media_path, path)
    }

    func testLateDefinitiveStoryReadFailureStillLogsOutAfterPublication() async throws {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.setStoriesResult(.failure(.server(status: 403, message: "Sessione terminata", code: "session_invalid")))
        await api.suspendStories()
        let reading = Task { await subject.loadStories() }
        await api.waitForStories()
        try await subject.sendStory(body: "", alt: "", path: "owned/photo")
        await api.releaseStories()
        await reading.value
        XCTAssertEqual(subject.state, .signedOut)
        XCTAssertTrue(subject.stories.isEmpty)
    }

    func testStoryPublicationAfterLogoutCannotRestoreOrRefreshStories() async {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.suspendPublish()
        let sending = Task { try await subject.sendStory(body: "", alt: "", path: "owned/photo") }
        await api.waitForPublish()
        await subject.logout()
        await api.releasePublish()
        do { try await sending.value; XCTFail("Expected cancellation") }
        catch {}
        XCTAssertEqual(subject.state, .signedOut)
        let reads = await api.storyCursors
        XCTAssertTrue(reads.isEmpty)
    }

    func testReceiptPolicyRequiresVisibilityConsentAndForeground() {
        let item = story(warning: "Avviso")
        XCTAssertFalse(item.mayRecordView(at: now, ready: false, revealed: true, active: true))
        XCTAssertFalse(item.mayRecordView(at: now, ready: true, revealed: false, active: true))
        XCTAssertFalse(item.mayRecordView(at: now, ready: true, revealed: true, active: false))
        XCTAssertTrue(item.mayRecordView(at: now, ready: true, revealed: true, active: true))
        XCTAssertFalse(story(expiry: now).mayRecordView(at: now, ready: true, revealed: true, active: true))
    }
    func testReceiptIsSentOnceAndReordersOnlyWhenPlayerCloses() async {
        let api = MockAPI()
        let subject = await coordinator(api)
        let item = story("watched", expiry: Date().addingTimeInterval(3600), author: "friend")
        await api.setStoriesResult(.success(NativeStoriesPage(stories: [item, story("unseen", expiry: Date().addingTimeInterval(3600))], nextCursor: nil)))
        await subject.loadStories()
        let error = await subject.recordStoryView(item)
        XCTAssertNil(error)
        _ = await subject.recordStoryView(item)
        XCTAssertFalse(subject.stories[0].viewed)
        subject.finishStoryPlayback()
        XCTAssertEqual(subject.stories.map(\.id), ["unseen", "watched"])
        XCTAssertTrue(subject.stories.last!.viewed)
        let views = await api.recordedViews
        XCTAssertEqual(views, ["watched"])
        await subject.logout()
        XCTAssertTrue(subject.stories.isEmpty)
    }
    func testAmbiguousReceiptIsNotRetriedOrMarkedViewed() async {
        let api = MockAPI()
        let subject = await coordinator(api)
        let item = story(expiry: Date().addingTimeInterval(3600), author: "friend")
        await api.setViewResult(.failure(.transport))
        let error = await subject.recordStoryView(item)
        XCTAssertNotNil(error)
        _ = await subject.recordStoryView(item)
        let views = await api.recordedViews
        XCTAssertEqual(views.count, 1)
    }

    func testStoryHTTPPagination85WithIdenticalTimestamps() async {
        #if DEBUG
        let subject = M1HTTPFixture.coordinator()
        await subject.restore()
        M1HTTPFixture.control.setStoryPages(true)
        await subject.loadStories()
        XCTAssertEqual(subject.stories.count, 40)
        await subject.loadStories()
        XCTAssertEqual(subject.stories.count, 80)
        await subject.loadStories()
        XCTAssertEqual(subject.stories.count, 85)
        XCTAssertEqual(Set(subject.stories.map(\.id)).count, 85)
        XCTAssertNil(subject.storiesCursor)
        let requests = M1HTTPFixture.control.requests.count
        await subject.loadStories()
        XCTAssertEqual(M1HTTPFixture.control.requests.count, requests)
        #endif
    }

    func testInvalidatedStoryCannotBeRecachedByALateMediaResponse() async throws {
        let api = MockAPI()
        let subject = await coordinator(api)
        let item = story(expiry: Date().addingTimeInterval(3600))
        await api.setMediaResult(.success(Data([1])))
        await api.suspendMedia()
        let fetching = Task { try await subject.image(path: "fixture/photo.png") }
        await api.waitForMedia()
        subject.invalidateStory(item)
        await api.releaseMedia()
        do { _ = try await fetching.value; XCTFail("Invalidated media must be discarded") }
        catch is CancellationError {} catch { XCTFail("Expected cancellation") }
        await api.setMediaResult(.success(Data([2])))
        let fresh = try await subject.image(path: "fixture/photo.png")
        XCTAssertEqual(fresh, Data([2]))
        let count = await api.mediaCount
        XCTAssertEqual(count, 2)
    }

    func testClockWaitsForMediaConsentForegroundAndReader() {
        let item = story(warning: "Avviso")
        var clock = StoryPlayback()
        for gate in 0..<5 {
            XCTAssertFalse(clock.advance(by: 10, now: now, story: item,
                ready: gate != 0, revealed: gate != 1, paused: gate == 2,
                active: gate != 3, voiceOver: gate == 4))
            XCTAssertEqual(clock.elapsed, 0)
        }
        XCTAssertFalse(clock.advance(by: 4.9, now: now, story: item,
            ready: true, revealed: true, paused: false, active: true, voiceOver: false))
        XCTAssertTrue(clock.advance(by: 0.1, now: now, story: item,
            ready: true, revealed: true, paused: false, active: true, voiceOver: false))
        XCTAssertEqual(clock.progress, 1)
        XCTAssertFalse(clock.advance(by: 5, now: now, story: item,
            ready: true, revealed: true, paused: false, active: true, voiceOver: false))
    }
    func testExpiryStopsClockAndMediaEvenWhenPausedOrVoiceOverActive() {
        let item = story(expiry: now)
        var clock = StoryPlayback()
        XCTAssertFalse(clock.advance(by: 1, now: now, story: item,
            ready: true, revealed: true, paused: true, active: true, voiceOver: true))
        XCTAssertTrue(clock.expired)
        XCTAssertFalse(item.mayLoadPhoto(at: now, revealed: true, active: true))
        let protected = story(warning: "Avviso")
        XCTAssertFalse(protected.mayLoadPhoto(at: now, revealed: false, active: true))
        XCTAssertFalse(protected.mayLoadPhoto(at: now, revealed: true, active: false))
        XCTAssertTrue(protected.mayLoadPhoto(at: now, revealed: true, active: true))
    }
    func testInvalidClockDeltasDoNotAdvance() {
        var clock = StoryPlayback()
        for delta in [-1, Double.nan, Double.infinity, 0] {
            XCTAssertFalse(clock.advance(by: delta, now: now, story: story(),
                ready: true, revealed: true, paused: false, active: true, voiceOver: false))
        }
        XCTAssertEqual(clock.elapsed, 0)
    }
    func testNullableStoryContractAndInvalidExpiryFailClosed() throws {
        let json = """
        {"stories":[{"id":"s","author_id":"a","body":"","media_path":null,"media_type":null,"alt":null,
        "content_warning":null,"created_at":"2026-10-27T10:00:00Z","expires_at":"invalid",
        "author":null,"media":[],"viewed":false}],"nextCursor":null}
        """
        let page = try JSONDecoder().decode(NativeStoriesPage.self, from: Data(json.utf8))
        XCTAssertNil(page.nextCursor)
        XCTAssertNil(page.stories[0].photo)
        XCTAssertFalse(page.stories[0].isActive(at: now))
    }
    func testStoryPaginationKeepsIndependentCursorAndRetriesWithoutLosingData() async {
        let api = MockAPI()
        let subject = await coordinator(api)
        let expiry = Date().addingTimeInterval(3600)
        let cursor = PostCursor(created_at: "2026-10-27T10:00:00Z", post_id: "first")
        await api.setStoriesResult(.success(NativeStoriesPage(stories: [story("first", expiry: expiry)], nextCursor: cursor)))
        await subject.loadStories()
        await api.setStoriesResult(.failure(.transport))
        await subject.loadStories()
        XCTAssertEqual(subject.stories.map(\.id), ["first"])
        XCTAssertEqual(subject.storiesCursor, cursor)
        XCTAssertNotNil(subject.storiesError)
        await api.setStoriesResult(.success(NativeStoriesPage(stories: [story("first", expiry: expiry), story("second", expiry: expiry)], nextCursor: nil)))
        await subject.loadStories()
        await subject.loadStories()
        XCTAssertEqual(subject.stories.map(\.id), ["first", "second"])
        XCTAssertNil(subject.storiesError)
        XCTAssertNil(subject.storiesCursor)
        let reads = await api.storyCursors
        XCTAssertEqual(reads, [nil, cursor, cursor])
        XCTAssertTrue(subject.profilePosts.isEmpty)
    }
    func testLateStoryResponseAfterLogoutCannotRepopulateMemory() async {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.setStoriesResult(.success(NativeStoriesPage(stories: [story(expiry: Date().addingTimeInterval(3600))], nextCursor: nil)))
        await api.suspendStories()
        let loading = Task { await subject.loadStories() }
        await api.waitForStories()
        await subject.logout()
        await api.releaseStories()
        await loading.value
        XCTAssertTrue(subject.stories.isEmpty)
        XCTAssertFalse(subject.storiesHaveLoaded)
        XCTAssertFalse(subject.isLoadingStories)
        XCTAssertNil(subject.storiesError)
        XCTAssertEqual(subject.state, .signedOut)
    }
    func testExpiredStoriesAreRemovedAndHTTPReadsDoNotRecordViews() async throws {
        let api = MockAPI()
        let subject = await coordinator(api)
        await api.setStoriesResult(.success(NativeStoriesPage(stories: [story(expiry: Date().addingTimeInterval(-1))], nextCursor: nil)))
        await subject.loadStories()
        XCTAssertTrue(subject.stories.isEmpty)
        #if DEBUG
        M1HTTPFixture.control.reset()
        let cursor = PostCursor(created_at: "2026-10-27T10:00:00+02:00", post_id: "00000000-0000-4000-8000-000000000001")
        let page = try await M1HTTPFixture.client().stories(accessToken: "m1-fixture", before: cursor)
        XCTAssertTrue(page.stories.isEmpty)
        let requests = M1HTTPFixture.control.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertTrue(requests[0].hasPrefix("/api/native/stories?"))
        XCTAssertTrue(requests[0].contains("%2B02:00"))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        #endif
    }
    func testPhotoFixtureDecodesStoriesWithoutPrefetchOrViewWrite() async {
        #if DEBUG
        let subject = M1HTTPFixture.coordinator(screen: "stories")
        await subject.restore()
        await subject.loadStories()
        XCTAssertEqual(subject.stories.count, 2)
        XCTAssertEqual(subject.stories.first?.authorName, "Storia prova")
        XCTAssertNotNil(subject.stories.first?.warning)
        XCTAssertNotNil(subject.stories.first?.photo)
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/bootstrap", "/api/native/stories"])
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        #endif
    }

    func testServerFractionalExpiryAndOffsetDescribeTheSameUTCInstant() throws {
        let item = NativeStory(id: "expiry", author_id: "me", body: "", media_path: nil,
            media_type: nil, alt: nil, content_warning: nil, created_at: "2026-10-27T10:00:00+02:00",
            expires_at: "2026-10-27T10:00:00.123456+02:00", author: nil, media: nil, viewed: false)
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-10-27T08:00:00Z"))
        let expiry = try XCTUnwrap(item.expiry)
        XCTAssertEqual(expiry.timeIntervalSince(instant), 0.123456, accuracy: 0.001)
        XCTAssertTrue(item.isActive(at: instant))
        XCTAssertFalse(item.isActive(at: instant.addingTimeInterval(0.124)))
    }

}
