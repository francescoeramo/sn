import XCTest
@testable import SN

final class PostDraftTests: XCTestCase {
    func testCarouselRevisionMetadataAndLimits() {
        var draft = PostDraft()
        let old = draft.selectPhoto(present: true)
        let current = draft.selectPhoto(present: true)
        XCTAssertFalse(draft.finishPhotos([Data([1])], revision: old))
        XCTAssertTrue(draft.preparing)
        XCTAssertTrue(draft.finishPhotos([Data([2]), Data([3])], revision: current))
        XCTAssertTrue(draft.canPublish)
        draft.photos[0].alt = String(repeating: "😀", count: 151)
        XCTAssertFalse(draft.canPublish)
        draft.photos[0].alt = "Prima foto"
        draft.photos[0].uploadedPath = "owned/first"
        draft.photos.swapAt(0, 1)
        XCTAssertEqual(draft.photos[1].uploadedPath, "owned/first")
        XCTAssertEqual(draft.photos[1].alt, "Prima foto")
        draft.photos.removeAll()
        XCTAssertFalse(draft.canPublish)
    }

    func testPollValidationAndIncompatibleModes() {
        var draft = PostDraft()
        draft.body = "Domanda?"
        draft.pollEnabled = true
        XCTAssertFalse(draft.canPublish)
        draft.pollOptions = [" Sì ", "No"]
        XCTAssertTrue(draft.canPublish)
        XCTAssertEqual(draft.poll?.options, ["Sì", "No"])
        draft.pollOptions = ["Sì", " sì "]
        XCTAssertFalse(draft.canPublish)
        draft.pollOptions = ["Sì", "No"]
        draft.collaborationEnabled = true
        XCTAssertFalse(draft.canPublish)
        draft.collaborationEnabled = false
        draft.pollDuration = 0
        XCTAssertNil(draft.poll?.duration)
        draft.pollDuration = 42
        XCTAssertFalse(draft.canPublish)
    }

    func testAdvancedPayloadPreservesOrderAndRequiredNulls() throws {
        let post = NewPost(body: "Domanda", media_path: nil, alt: "",
                           poll: PostPollInput(options: ["Uno", "Due"], duration: nil))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(post)) as? [String: Any])
        XCTAssertTrue(json["media_path"] is NSNull)
        let poll = try XCTUnwrap(json["poll"] as? [String: Any])
        XCTAssertTrue(poll["duration"] is NSNull)
        XCTAssertNil(json["collaborators"])
        let carousel = NewPost(body: "", media_path: nil, alt: "", media: [
            PostMediaInput(media_path: "b", alt: "Seconda", caption: "Didascalia"),
            PostMediaInput(media_path: "a", alt: "Prima", caption: "")], collaborators: [])
        let value = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(carousel)) as? [String: Any])
        XCTAssertEqual((value["media"] as? [[String: Any]])?.map { $0["media_path"] as? String }, ["b", "a"])
        XCTAssertNotNil(value["collaborators"])
    }

    func testFeedPollAndPhotoCaptionDecodeExistingDatabaseShape() throws {
        let json = Data(#"{"id":"p","author_id":"u","body":"Domanda","kind":"post","media_path":null,"media_type":null,"alt":"","created_at":"2026-11-26T12:00:00Z","content_warning":"","circle_links":[],"media":[{"id":"m","media_path":"u/m","media_type":"image/jpeg","alt":"Foto","caption":"Didascalia","position":0}],"poll":{"post_id":"p","closes_at":null,"options":[{"id":"o","body":"Risposta","position":0}]}}"#.utf8)
        let post = try JSONDecoder().decode(FeedPost.self, from: json)
        XCTAssertEqual(post.attachments.first?.caption, "Didascalia")
        XCTAssertEqual(post.poll?.options.first?.body, "Risposta")
    }

    func testStoryRequiresPhotoAndCountsTrimmedUTF16() {
        var draft = PostDraft(isStory: true)
        draft.body = String(repeating: "😀", count: 64)
        XCTAssertFalse(draft.canPublish)
        let first = draft.selectPhoto(present: true)
        draft.finishPhoto(Data([1]), revision: first)
        draft.body = "  " + draft.body + "\n"
        XCTAssertTrue(draft.canPublish)
        draft.body += "😀"
        XCTAssertFalse(draft.canPublish)
        draft.body = ""
        XCTAssertTrue(draft.canPublish)
        draft.uploadedPath = "owned/photo"
        draft.warningEnabled = true
        draft.contentWarning = " "
        XCTAssertFalse(draft.canPublish)
        XCTAssertEqual(draft.uploadedPath, "owned/photo")
        draft.contentWarning = "Avviso"
        XCTAssertTrue(draft.canPublish)
        draft.selectPhoto(present: false)
        XCTAssertNil(draft.uploadedPath)
        XCTAssertFalse(draft.canPublish)
    }

    func testVideoSelectionUsesTheSameRevisionAndRemovalRules() {
        var draft = PostDraft(isStory: true)
        let old = draft.selectPhoto(present: true)
        let latest = draft.selectPhoto(present: true)
        XCTAssertFalse(draft.finishVideo(Data([1]), revision: old))
        XCTAssertFalse(draft.canPublish)
        XCTAssertTrue(draft.finishVideo(Data([2]), revision: latest))
        XCTAssertTrue(draft.canPublish)
        XCTAssertNil(draft.jpeg)
        XCTAssertEqual(draft.attachment, Data([2]))
        draft.selectPhoto(present: false)
        XCTAssertNil(draft.video)
        XCTAssertFalse(draft.canPublish)
    }

    func testOnlyConfirmedRejectionsAllowManualResend() {
        XCTAssertTrue(APIError.transport.mayHaveCommitted)
        XCTAssertTrue(APIError.server(status: 408, message: "Timeout", code: nil).mayHaveCommitted)
        XCTAssertTrue(APIError.server(status: 503, message: "Unavailable", code: nil).mayHaveCommitted)
        XCTAssertFalse(APIError.unauthorized(code: nil).mayHaveCommitted)
        XCTAssertFalse(APIError.server(status: 400, message: "Invalid", code: nil).mayHaveCommitted)
        XCTAssertFalse(APIError.server(status: 429, message: "Limit", code: nil).mayHaveCommitted)
    }
    func testOldPhotoCompletionCannotPublishOrStopNewSelection() {
        var draft = PostDraft()
        draft.body = "Testo"
        let old = draft.selectPhoto(present: true)
        let latest = draft.selectPhoto(present: true)
        XCTAssertFalse(draft.finishPhoto(Data([1]), revision: old))
        XCTAssertTrue(draft.preparing)
        XCTAssertFalse(draft.canPublish)
        XCTAssertFalse(draft.finishPhoto(nil, revision: old))
        XCTAssertTrue(draft.preparing)
        XCTAssertTrue(draft.finishPhoto(Data([2]), revision: latest))
        XCTAssertEqual(draft.jpeg, Data([2]))
        XCTAssertTrue(draft.canPublish)
    }

    func testRemovalInvalidatesPendingPhotoAndPreviousUpload() {
        var draft = PostDraft()
        let revision = draft.selectPhoto(present: true)
        draft.uploadedPath = "previous-upload"
        draft.alt = "Vecchia descrizione"
        draft.selectPhoto(present: false)
        XCTAssertFalse(draft.finishPhoto(Data([1]), revision: revision))
        XCTAssertNil(draft.jpeg)
        XCTAssertNil(draft.uploadedPath)
        XCTAssertTrue(draft.alt.isEmpty)
        XCTAssertFalse(draft.hasChanges)
        XCTAssertFalse(draft.canPublish)
    }

    func testFailedReplacementDoesNotReusePreviousPhoto() {
        var draft = PostDraft()
        let first = draft.selectPhoto(present: true)
        draft.finishPhoto(Data([1]), revision: first)
        draft.uploadedPath = "uploaded-first"
        let second = draft.selectPhoto(present: true)
        XCTAssertTrue(draft.hasChanges)
        draft.finishPhoto(nil, revision: second)
        XCTAssertNil(draft.jpeg)
        XCTAssertNil(draft.uploadedPath)
        XCTAssertFalse(draft.canPublish)
    }

    func testWarningUsesServerTrimAndUTF16Limits() {
        var draft = PostDraft()
        draft.body = "Testo"
        draft.warningEnabled = true
        draft.contentWarning = " \n "
        XCTAssertFalse(draft.canPublish)
        draft.contentWarning = "  " + String(repeating: "😀", count: 80) + " \n"
        XCTAssertTrue(draft.canPublish)
        XCTAssertEqual(draft.warning.utf16.count, 160)
        draft.contentWarning += "😀"
        XCTAssertFalse(draft.canPublish)
        draft.warningEnabled = false
        XCTAssertTrue(draft.canPublish)
        XCTAssertEqual(draft.warning, "")
    }
}
