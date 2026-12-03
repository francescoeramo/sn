#if DEBUG
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import SN

@MainActor
final class M1HTTPTests: XCTestCase {
    func testDirectChatReceiptRequiresVisibleMessageArea() {
        let viewport = CGRect(x: 0, y: 0, width: 400, height: 600)
        let visible = CGRect(x: 0, y: 100, width: 350, height: 100)
        let mostlyHidden = CGRect(x: 0, y: 575, width: 350, height: 100)
        XCTAssertTrue(DirectChatReadReceipt.visible(frame: visible, viewport: viewport))
        XCTAssertFalse(DirectChatReadReceipt.visible(frame: mostlyHidden, viewport: viewport))
        XCTAssertFalse(DirectChatReadReceipt.visible(frame: visible, viewport: .zero))
    }

    func testDirectChatDeliveryFollowsReceiptPrecedence() {
        XCTAssertEqual(DirectChatDelivery(deliveredAt: nil, readAt: nil), .sent)
        XCTAssertEqual(DirectChatDelivery(deliveredAt: "date", readAt: nil), .delivered)
        XCTAssertEqual(DirectChatDelivery(deliveredAt: "date", readAt: "date"), .read)
    }

    func testVisitedProfileAndTimelineUseBearerAndCompositeCursor() async throws {
        M1HTTPFixture.control.reset()
        let client = M1HTTPFixture.client()
        let id = "00000000-0000-4000-8000-000000000002"
        let person = try await client.person(accessToken: "m1-fixture", id: id)
        XCTAssertEqual(person.id, id)
        XCTAssertTrue(person.is_private)
        let page = try await client.personPosts(accessToken: "m1-fixture", id: id, before: nil)
        XCTAssertEqual(page.posts.count, 40)
        XCTAssertTrue(page.posts.allSatisfy { $0.author_id == id })
        let cursor = PostCursor(created_at: "2026-11-26T12:00:00+02:00", post_id: page.posts.last!.id)
        let next = try await client.personPosts(accessToken: "m1-fixture", id: id, before: cursor)
        XCTAssertEqual(next.posts.count, 40)
        XCTAssertTrue(M1HTTPFixture.control.requests.last!.contains("%2B02:00"))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testChatDeviceRegistrationUsesBearerAndCurrentAccountOnly() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let id = M1HTTPFixture.userId
        let payload = try JSONSerialization.data(withJSONObject: [
            "id": id, "user_id": id, "label": "Questo iPhone",
            "public_key": ["kty": "EC", "crv": "P-256", "x": "fixture-x", "y": "fixture-y"],
        ])
        do {
            try await coordinator.registerChatDevice(publicDevice: payload, userID: M1HTTPFixture.peerId)
            XCTFail("Expected another account to be rejected")
        } catch is CancellationError {}
        try await coordinator.registerChatDevice(publicDevice: payload, userID: id)
        XCTAssertEqual(M1HTTPFixture.control.requests.filter { $0 == "/api/native/chat/device" }.count, 1)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testNativeNotificationsPageAndMentionPreferenceUseBearer() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let page = try await coordinator.notifications(before: nil)
        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.kind, "mention")
        XCTAssertEqual(item.actor?.id, M1HTTPFixture.peerId)
        let postID = try XCTUnwrap(item.post?.id)
        let post = try await coordinator.postDetail(id: postID)
        XCTAssertEqual(post.body, "Post sintetico")
        XCTAssertNotNil(item.date)
        XCTAssertFalse(item.read)
        let cursor = try XCTUnwrap(page.nextCursor)
        let end = try await coordinator.notifications(before: cursor)
        XCTAssertTrue(end.items.isEmpty)
        XCTAssertNil(end.nextCursor)
        XCTAssertTrue(M1HTTPFixture.control.requests.last!.contains("%2B00:00"))

        try await coordinator.markNotificationRead(id: item.id)
        let updated = try await coordinator.notifications(before: nil)
        XCTAssertEqual(updated.items.first?.read, true)
        let wasEnabled = try await coordinator.mentionPreference()
        XCTAssertTrue(wasEnabled)
        try await coordinator.setMentionPreference(enabled: false)
        let isEnabled = try await coordinator.mentionPreference()
        XCTAssertFalse(isEnabled)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testM3BlockListUnblocksAndRereadsWithBearer() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "m3-blocks")
        await coordinator.restore()
        let first = try await coordinator.blocks(after: nil)
        let id = try XCTUnwrap(first.items.first)
        XCTAssertEqual(first.items, [M1HTTPFixture.peerId])
        let tail = try await coordinator.blocks(after: first.nextCursor)
        XCTAssertTrue(tail.items.isEmpty)
        try await coordinator.changeRelationship(id: id, action: .unblock)
        let refreshed = try await coordinator.blocks(after: nil)
        XCTAssertTrue(refreshed.items.isEmpty)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testM3NotificationsOpenCurrentEventAndGroupAndShareOnce() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "m3-alerts")
        await coordinator.restore()
        let notifications = try await coordinator.notifications(before: nil)
        let eventID = try XCTUnwrap(notifications.items.first(where: { $0.event != nil })?.event?.id)
        let groupID = try XCTUnwrap(notifications.items.first(where: { $0.group != nil })?.group?.id)
        let event = try await coordinator.event(id: eventID)
        let group = try await coordinator.chatGroup(id: groupID)
        XCTAssertEqual(event.title, "Evento sintetico")
        XCTAssertEqual(group.name, "Gruppo sintetico")
        XCTAssertTrue(notifications.items.contains { $0.kind == "message" && $0.actor?.id == M1HTTPFixture.peerId })
        let contacts = try await coordinator.shareContacts(after: nil)
        XCTAssertEqual(contacts.items.map(\.id), [M1HTTPFixture.peerId])
        try await coordinator.share(NativeShareInput(target_type: "post", target_id: groupID,
            destination_type: .chat, destination_id: M1HTTPFixture.peerId, note: "Nota sintetica"))
        let shared = try await coordinator.sharedItems(destination: .chat, id: M1HTTPFixture.peerId, before: nil)
        XCTAssertEqual(shared.items.first?.post_id, groupID)
        XCTAssertEqual(shared.items.first?.note, "Nota sintetica")
        XCTAssertEqual(M1HTTPFixture.control.requests.filter { $0 == "/api/native/shares" }.count, 1)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testNativeChatGroupsListCreatesAndAcceptsWithBearer() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let invites = try await coordinator.chatGroups(invites: true, after: nil)
        let invite = try XCTUnwrap(invites.items.first)
        XCTAssertEqual(invite.inviter?.name, "Ospite sintetico")
        try await coordinator.respondToChatGroup(id: invite.id, accept: true)
        try await coordinator.createChatGroup(name: "Nuovo gruppo")
        let groups = try await coordinator.chatGroups(invites: false, after: nil)
        XCTAssertEqual(groups.items.compactMap { $0.group?.name }, ["Percorsi", "Nuovo gruppo"])
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testCircleInvitationUnlocksTheCirclePosts() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let invited = try await coordinator.circles(after: nil)
        let membership = try XCTUnwrap(invited.items.first)
        XCTAssertEqual(membership.status, "invited")
        try await coordinator.respondToCircle(id: membership.id, accept: true)
        let accepted = try await coordinator.circles(after: nil)
        XCTAssertEqual(accepted.items.first?.status, "active")
        let page = try await coordinator.circlePosts(id: membership.id, before: nil)
        XCTAssertEqual(page.posts.first?.body, "Post riservato ai membri")
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testAvatarRefreshesThePrivateCacheAfterReplacementAndRemoval() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        let id = M1HTTPFixture.userId
        await coordinator.restore()
        let empty = try await coordinator.avatar(id: id)
        XCTAssertTrue(empty.isEmpty)
        let bytes = Data([0xff, 0xd8, 0xff, 0xff, 0xd9])
        try await coordinator.updateAvatar(jpeg: bytes)
        let replacement = try await coordinator.avatar(id: id)
        XCTAssertEqual(replacement, bytes)
        try await coordinator.updateAvatar(jpeg: nil)
        let removed = try await coordinator.avatar(id: id)
        XCTAssertTrue(removed.isEmpty)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testAlbumInvitationsAndCollaboratorPermissionsUseBearer() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "album-permissions")
        await coordinator.restore()
        let invitationPage = try await coordinator.albumInvitations(before: nil)
        let invitation = try XCTUnwrap(invitationPage.items.first)
        try await coordinator.respondToAlbumInvitation(postId: invitation.id, accept: true)
        let remaining = try await coordinator.albumInvitations(before: nil)
        XCTAssertTrue(remaining.items.isEmpty)
        let ownerPage = try await coordinator.albumCollaborators(postId: invitation.id, after: nil)
        let collaborator = try XCTUnwrap(ownerPage.items.first)
        try await coordinator.changeAlbumCollaborator(AlbumCollaboratorChange(
            type: .permissions, post_id: invitation.id, user_id: collaborator.id,
            can_media: false
        ))
        let revised = try await coordinator.albumCollaborators(postId: invitation.id, after: nil)
        XCTAssertEqual(revised.items.first?.can_media, false)
        try await coordinator.changeAlbumCollaborator(AlbumCollaboratorChange(
            type: .remove, post_id: invitation.id, user_id: collaborator.id
        ))
        let removed = try await coordinator.albumCollaborators(postId: invitation.id, after: nil)
        XCTAssertTrue(removed.items.isEmpty)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testAlbumContributionUsesExistingUploadAndExplicitItemCommands() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "album-contribute")
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        let before = try await coordinator.album(post: post, before: nil)
        XCTAssertEqual(before.canContribute, true)
        let uploaded = try await coordinator.uploadPhoto(jpeg: Data([0xff, 0xd8, 0xff]), uploaded: nil)
        let path = try XCTUnwrap(uploaded)
        try await coordinator.addAlbumItem(post: post, path: path, caption: "Contributo sintetico")
        let updated = try await coordinator.album(post: post, before: nil)
        let item = try XCTUnwrap(updated.items.first)
        XCTAssertEqual(item.canRemove, true)
        try await coordinator.removeAlbumItem(id: item.id)
        let after = try await coordinator.album(post: post, before: nil)
        XCTAssertEqual(after.items.map(\.id), before.items.map(\.id))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testAlbumCloseSendsOneBearerWriteAndKeepsExistingPhotos() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "album-close")
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        let before = try await coordinator.album(post: post, before: nil)
        XCTAssertEqual(before.canClose, true)
        try await coordinator.closeAlbum(post: post)
        let after = try await coordinator.album(post: post, before: nil)
        XCTAssertTrue(after.closed)
        XCTAssertEqual(after.canClose, false)
        XCTAssertEqual(before.items.map(\.id), after.items.map(\.id))
        XCTAssertEqual(M1HTTPFixture.control.requests.filter { $0 == "/api/native/post/album/close" }.count, 1)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testCollaborativeAlbumUsesBearerAndItsOwnCompositeCursor() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "album")
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        XCTAssertEqual(post.collaboration?.post_id, post.id)
        let first = try await coordinator.album(post: post, before: nil)
        XCTAssertTrue(first.closed)
        XCTAssertEqual(first.items.first?.caption, "Prima foto sintetica")
        let cursor = try XCTUnwrap(first.nextCursor)
        let next = try await coordinator.album(post: post, before: cursor)
        XCTAssertEqual(next.items.first?.caption, "Seconda foto sintetica")
        XCTAssertNil(next.nextCursor)
        XCTAssertTrue(M1HTTPFixture.control.requests.last!.contains("item_id="))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testSearchUsesBearerAndEncodesTermAndCursor() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let first = try await coordinator.searchPosts(term: "collaudo + test", before: nil)
        XCTAssertEqual(first.posts.count, 2)
        let cursor = try XCTUnwrap(first.nextCursor)
        let second = try await coordinator.searchPosts(term: "collaudo + test", before: cursor)
        XCTAssertEqual(second.posts.count, 1)
        XCTAssertNil(second.nextCursor)
        let empty = try await coordinator.searchPosts(term: "nessuno", before: nil)
        XCTAssertTrue(empty.posts.isEmpty)
        let paths = M1HTTPFixture.control.requests.filter { $0.hasPrefix("/api/native/search") }
        XCTAssertEqual(paths.count, 3)
        XCTAssertTrue(paths[0].contains("%2B"))
        XCTAssertTrue(paths[1].contains("post_id="))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testPollVoteUsesBearerAndReloadsSelectionAndResults() async throws {
        let coordinator = M1HTTPFixture.coordinator(screen: "poll-vote")
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        let option = try XCTUnwrap(post.poll?.options.first)
        let initial = try await coordinator.pollStatus(post: post)
        XCTAssertTrue(initial.canVote)
        XCTAssertTrue(initial.results.isEmpty)
        try await coordinator.voteInPoll(post: post, optionId: option.id)
        let result = try await coordinator.pollStatus(post: post)
        XCTAssertFalse(result.canVote)
        XCTAssertEqual(result.selected, option.id)
        XCTAssertEqual(result.percentage(for: option.id), 100)
        XCTAssertEqual(M1HTTPFixture.control.requests.filter { $0 == "/api/native/post/poll" }.count, 1)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testPrivateReactionLoadsReplacesAndRemovesWithExplicitNull() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        let empty = try await coordinator.postReaction(post: post)
        XCTAssertNil(empty)
        try await coordinator.setPostReaction(post: post, reaction: .heart)
        try await coordinator.setPostReaction(post: post, reaction: .agree)
        let selected = try await coordinator.postReaction(post: post)
        XCTAssertEqual(selected, .agree)
        try await coordinator.setPostReaction(post: post, reaction: nil)
        let removed = try await coordinator.postReaction(post: post)
        XCTAssertNil(removed)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testSavedPostsUseBearerAndExplicitIdempotentWrites() async throws {
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        try await coordinator.setBookmark(post: post, saved: true)
        try await coordinator.setBookmark(post: post, saved: true)
        let saved = try await coordinator.savedPosts(before: nil)
        XCTAssertEqual(saved.posts.map(\.id), [post.id])
        try await coordinator.setBookmark(post: post, saved: false)
        let empty = try await coordinator.savedPosts(before: nil)
        XCTAssertTrue(empty.posts.isEmpty)
        let cursor = PostCursor(created_at: "2026-11-26T12:00:00+02:00", post_id: post.id)
        _ = try await coordinator.savedPosts(before: cursor)
        XCTAssertTrue(M1HTTPFixture.control.requests.last!.contains("%2B02:00"))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testCommentsUseBearerAndPreserveTimeZoneInCursor() async throws {
        M1HTTPFixture.control.reset()
        let client = M1HTTPFixture.client()
        let id = "00000000-0000-4000-8000-000000000002"
        let page = try await client.postComments(accessToken: "m1-fixture", id: id, before: nil)
        XCTAssertEqual(page.comments.first?.body, "Commento sintetico")
        let cursor = try XCTUnwrap(page.nextCursor)
        XCTAssertEqual(cursor.comment_id, id)
        let next = try await client.postComments(
            accessToken: "m1-fixture", id: id,
            before: CommentCursor(created_at: "2026-11-26T12:00:00+02:00", comment_id: cursor.comment_id)
        )
        XCTAssertTrue(next.comments.isEmpty)
        XCTAssertNil(next.nextCursor)
        XCTAssertTrue(M1HTTPFixture.control.requests.last!.contains("%2B02:00"))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testCommentWriteUsesBearerAndDoesNotRetryLostReceipt() async throws {
        M1HTTPFixture.control.reset()
        let client = M1HTTPFixture.client()
        let id = "00000000-0000-4000-8000-000000000002"
        try await client.publishComment(accessToken: "m1-fixture", postId: id, text: "Ciao")
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/post/comments"])

        M1HTTPFixture.control.reset()
        M1HTTPFixture.control.setMalformedResponse(true)
        do {
            try await client.publishComment(accessToken: "m1-fixture", postId: id, text: "Ciao")
            XCTFail("Expected ambiguous receipt")
        } catch let error as APIError {
            XCTAssertTrue(error.mayHaveCommitted)
        }
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/post/comments"])
    }

    func testCommentReplySendsTheSelectedParent() async throws {
        let control = M1HTTPFixture.control
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        let page = try await coordinator.postComments(post: post, before: nil)
        let parent = try XCTUnwrap(page.comments.first)
        try await coordinator.publishComment(post: post, text: "Risposta", parentId: parent.id)
        XCTAssertTrue(control.validRequests)
        XCTAssertEqual(control.requests.filter { $0 == "/api/native/post/comments" }.count, 1)
    }

    func testCommentUncertaintyRequiresFirstPageBeforeAnotherWrite() async throws {
        let control = M1HTTPFixture.control
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        let post = try XCTUnwrap(coordinator.homePosts.first)
        control.setMalformedResponse(true)
        do {
            try await coordinator.publishComment(post: post, text: "Ciao")
            XCTFail("Expected ambiguous receipt")
        } catch let error as APIError {
            XCTAssertTrue(error.mayHaveCommitted)
        }
        XCTAssertTrue(coordinator.uncertainCommentIds.contains(post.id))
        control.setMalformedResponse(false)
        do {
            try await coordinator.publishComment(post: post, text: "Ciao")
            XCTFail("Expected write to be suspended")
        } catch is CancellationError {}
        XCTAssertEqual(control.requests.filter { $0 == "/api/native/post/comments" }.count, 1)
        _ = try await coordinator.postComments(post: post, before: nil)
        XCTAssertFalse(coordinator.uncertainCommentIds.contains(post.id))
    }

    func testProfileUsesBearerAndLostResponseIsNotRetried() async throws {
        M1HTTPFixture.control.reset()
        let client = M1HTTPFixture.client()
        let profile = try await client.ownProfile(accessToken: "m1-fixture")
        XCTAssertEqual(profile.id, M1HTTPFixture.userId)
        let text = ProfileText(display_name: "Nuovo nome", bio: "Biografia sintetica")
        let updated = try await client.updateProfile(accessToken: "m1-fixture", text: text)
        XCTAssertEqual(updated.display_name, text.display_name)
        XCTAssertEqual(updated.bio, text.bio)
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/profile", "/api/native/profile"])
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(text)) as! [String: Any]
        XCTAssertEqual(Set(encoded.keys), Set(["display_name", "bio"]))
        M1HTTPFixture.control.reset()
        M1HTTPFixture.control.setMalformedResponse(true)
        do { _ = try await client.updateProfile(accessToken: "m1-fixture", text: text); XCTFail("Expected invalid response") }
        catch let error as APIError { XCTAssertTrue(error.mayHaveCommitted) }
        XCTAssertEqual(M1HTTPFixture.control.requests.count, 1)
    }

    func testStoryHTTPWritesOnceWithBearerAndRejectsAmbiguousReceipts() async throws {
        M1HTTPFixture.control.reset()
        let post = NewPost(body: "Foto", media_path: "fixture-photo", alt: "", kind: "story")
        try await M1HTTPFixture.client().publishStory(accessToken: "m1-fixture", post: post)
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/story"])
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(post)) as! [String: Any]
        XCTAssertEqual(encoded["kind"] as? String, "story")
        XCTAssertEqual(encoded["media_path"] as? String, "fixture-photo")
        XCTAssertNil(encoded["expires_at"])
        M1HTTPFixture.control.reset()
        M1HTTPFixture.control.setMalformedResponse(true)
        do {
            try await M1HTTPFixture.client().publishStory(accessToken: "m1-fixture", post: post)
            XCTFail("Expected ambiguous response")
        } catch let error as APIError { XCTAssertTrue(error.mayHaveCommitted) }
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/story"])
    }

    func testStoryReceiptAndViewersUseRestrictedPrivateHTTP() async throws {
        M1HTTPFixture.control.reset()
        let client = M1HTTPFixture.client()
        let id = "00000000-0000-4000-8000-000000000010"
        try await client.validateStory(accessToken: "m1-fixture", id: id)
        try await client.viewStory(accessToken: "m1-fixture", id: id)
        let cursor = PostCursor(created_at: "2026-11-21T10:00:00+02:00", post_id: id)
        let page = try await client.storyViewers(accessToken: "m1-fixture", id: id, before: cursor)
        XCTAssertEqual(page.viewers.first?.name, "Lettore sintetico")
        XCTAssertNil(page.nextCursor)
        let paths = M1HTTPFixture.control.requests
        XCTAssertEqual(paths.count, 3)
        XCTAssertTrue(paths[0].hasPrefix("/api/native/story?story_id="))
        XCTAssertEqual(paths[1], "/api/native/story/view")
        XCTAssertTrue(paths[2].contains("viewer_id="))
        XCTAssertTrue(paths[2].contains("%2B02:00"))
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        M1HTTPFixture.control.reset()
        M1HTTPFixture.control.setMalformedResponse(true)
        do { try await client.viewStory(accessToken: "m1-fixture", id: id); XCTFail("Expected ambiguous receipt") }
        catch let error as APIError { XCTAssertTrue(error.mayHaveCommitted) }
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/story/view"])
    }

    func testSyntheticStorageFailureKeepsFeedAndExposesLocalRetry() async {
        let coordinator = M1HTTPFixture.coordinator(screen: "storage")
        await coordinator.restore()
        XCTAssertEqual(coordinator.homePosts.count, 40)
        XCTAssertTrue(coordinator.sessionStorageNeedsRetry)
        XCTAssertFalse(coordinator.offline)
        let requests = M1HTTPFixture.control.requests
        coordinator.retrySessionStorage()
        XCTAssertEqual(M1HTTPFixture.control.requests, requests)
        XCTAssertTrue(coordinator.sessionStorageNeedsRetry)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        await coordinator.logout()
        XCTAssertFalse(coordinator.sessionStorageNeedsRetry)
    }

    func testDefaultTransportDisablesHTTPDiskCacheAndCookies() {
        let configuration = APIClient(baseURL: URL(string: "https://sn-m1.invalid")!).session.configuration
        XCTAssertNil(configuration.urlCache)
        XCTAssertNil(configuration.httpCookieStorage)
        XCTAssertFalse(configuration.httpShouldSetCookies)
        XCTAssertEqual(configuration.requestCachePolicy, .reloadIgnoringLocalCacheData)
    }

    func testSyntheticLoginMfaAndCancellationUseOnlyFixtureHTTP() async {
        let coordinator = M1HTTPFixture.coordinator(screen: "login")
        await coordinator.restore()
        XCTAssertEqual(coordinator.state, .signedOut)
        await coordinator.login(email: "fixture@example.invalid", password: "fixture")
        XCTAssertEqual(coordinator.state, .mfaRequired(factorId: "fixture-factor"))
        XCTAssertTrue(coordinator.feed.isEmpty)
        await coordinator.verifyMfa(code: "123456")
        XCTAssertEqual(coordinator.homePosts.count, 40)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
        XCTAssertEqual(M1HTTPFixture.control.requests,
                       ["/api/native/auth/login", "/api/native/auth/mfa", "/api/native/bootstrap"])
        let pending = M1HTTPFixture.coordinator(screen: "mfa")
        await pending.restore()
        XCTAssertEqual(pending.state, .mfaRequired(factorId: "fixture-factor"))
        await pending.logout()
        XCTAssertEqual(pending.state, .signedOut)
        XCTAssertEqual(M1HTTPFixture.control.requests, ["/api/native/auth/logout"])
    }

    func testMalformedBootstrapPreservesSessionAndFeedWithoutClaimingNoConnection() async {
        M1HTTPFixture.control.reset()
        let store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "m1-fixture", refreshToken: "fixture-refresh",
            expiresAt: Int(Date().timeIntervalSince1970) + 3600, tokenType: "bearer")
        let coordinator = AuthCoordinator(api: M1HTTPFixture.client(), store: store)
        await coordinator.restore()
        let cursor = coordinator.nextCursor
        M1HTTPFixture.control.setMalformedResponse(true)
        await coordinator.probe()
        XCTAssertFalse(coordinator.offline)
        XCTAssertNotNil(store.tokens)
        XCTAssertEqual(coordinator.homePosts.count, 40)
        XCTAssertEqual(coordinator.nextCursor, cursor)
        XCTAssertNotNil(coordinator.lastErrorMessage)
        XCTAssertNotEqual(coordinator.lastErrorMessage, ErrorMessages.message(for: .transport))
        XCTAssertEqual(M1HTTPFixture.control.requests.count, 2)
        M1HTTPFixture.control.setMalformedResponse(false)
        await coordinator.probe()
        XCTAssertNil(coordinator.lastErrorMessage)
        XCTAssertFalse(coordinator.offline)
    }

    func testMalformedUploadResponseIsAmbiguousAndNeverRetried() async {
        M1HTTPFixture.control.reset()
        M1HTTPFixture.control.setMalformedResponse(true)
        do {
            _ = try await M1HTTPFixture.client().upload(accessToken: "m1-fixture", jpeg: Data([1, 2, 3]))
            XCTFail("Malformed response must fail decoding")
        } catch let error as APIError {
            XCTAssertEqual(error.code, "invalid_response")
            XCTAssertFalse(error.isConnectivityFailure)
            XCTAssertTrue(error.mayHaveCommitted)
        } catch { XCTFail("Unexpected error: \(error)") }
        XCTAssertEqual(M1HTTPFixture.control.requests.count, 1)
    }

    func testEightyFiveFeedPostsWithIdenticalTimestampsCrossThreePages() async {
        M1HTTPFixture.control.reset()
        let store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "m1-fixture", refreshToken: "fixture-refresh",
            expiresAt: Int(Date().timeIntervalSince1970) + 3600, tokenType: "bearer")
        let coordinator = AuthCoordinator(api: M1HTTPFixture.client(), store: store)
        await coordinator.restore()
        XCTAssertEqual(coordinator.homePosts.count, 40)
        await coordinator.loadMore()
        XCTAssertEqual(coordinator.homePosts.count, 80)
        await coordinator.loadMore()
        XCTAssertEqual(coordinator.homePosts.count, 85)
        XCTAssertEqual(Set(coordinator.homePosts.map(\.id)).count, 85)
        XCTAssertNil(coordinator.nextCursor)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }

    func testProfileHTTPPaginationAndOfflineRecoveryKeepTheSession() async {
        M1HTTPFixture.control.reset()
        let store = MemoryTokenStore()
        store.tokens = TokenPair(accessToken: "m1-fixture", refreshToken: "fixture-refresh",
            expiresAt: Int(Date().timeIntervalSince1970) + 3600, tokenType: "bearer")
        let coordinator = AuthCoordinator(api: M1HTTPFixture.client(), store: store)
        await coordinator.restore()
        await coordinator.loadProfile()
        XCTAssertEqual(coordinator.profilePosts.count, 40)
        M1HTTPFixture.control.setOffline(true)
        await coordinator.loadProfile()
        XCTAssertTrue(coordinator.offline)
        XCTAssertEqual(coordinator.profilePosts.count, 40)
        XCTAssertNotNil(store.tokens)
        M1HTTPFixture.control.setOffline(false)
        await coordinator.loadProfile()
        XCTAssertEqual(coordinator.profilePosts.count, 80)
        await coordinator.loadProfile()
        XCTAssertEqual(coordinator.profilePosts.count, 85)
        XCTAssertNil(coordinator.profileNextCursor)
        XCTAssertFalse(coordinator.offline)
        XCTAssertNil(coordinator.profileError)
        XCTAssertTrue(M1HTTPFixture.control.validRequests)
    }
}

#endif
