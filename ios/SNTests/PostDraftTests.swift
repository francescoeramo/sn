import XCTest
@testable import SN

final class PostDraftTests: XCTestCase {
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
