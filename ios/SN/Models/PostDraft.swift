import Foundation

/// Composer state stays in memory. Only the latest photo selection may complete.
struct PostDraft {
    struct Photo: Identifiable {
        let id = UUID()
        let jpeg: Data
        var alt = ""
        var caption = ""
        var uploadedPath: String?
    }
    var photos: [Photo] = []
    var pollEnabled = false
    var pollOptions = ["", ""]
    var pollDuration = 86400
    var collaborationEnabled = false
    var collaborators: Set<String> = []
    var poll: PostPollInput? {
        pollEnabled ? PostPollInput(options: pollOptions.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }, duration: pollDuration == 0 ? nil : pollDuration) : nil
    }
    var advancedValid: Bool {
        photos.count <= 10 && photos.allSatisfy { $0.alt.utf16.count <= 300 && $0.caption.utf16.count <= 2200 }
        && collaborators.count <= 10
        && (!pollEnabled || (!isStory && photos.isEmpty && attachment == nil && !collaborationEnabled
            && !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (2...4).contains(pollOptions.count)
            && pollOptions.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count <= 100 }
            && Set(pollOptions.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }).count == pollOptions.count
            && [0, 3600, 86400, 259200, 604800].contains(pollDuration)))
    }
    var isStory = false
    var bodyLimit: Int { isStory ? 128 : 2200 }
    var body = ""
    var alt = ""
    var warningEnabled = false
    var contentWarning = ""
    private(set) var jpeg: Data?
    private(set) var video: Data?
    var attachment: Data? { video ?? jpeg }
    var uploadedPath: String?
    private(set) var preparing = false
    private var photoRevision = 0

    var warning: String {
        warningEnabled ? contentWarning.trimmingCharacters(in: .whitespacesAndNewlines) : ""
    }

    var hasChanges: Bool {
        !body.isEmpty || attachment != nil || !photos.isEmpty || pollEnabled || collaborationEnabled || preparing || !contentWarning.isEmpty
    }

    var canPublish: Bool {
        advancedValid && !preparing && body.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count <= bodyLimit && alt.utf16.count <= 300
            && (!isStory || attachment != nil)
            && (!body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachment != nil || !photos.isEmpty)
            && (!warningEnabled || (!warning.isEmpty && warning.utf16.count <= 160))
    }

    /// Synchronous invalidation, before starting/cancelling any asynchronous load.
    @discardableResult
    mutating func selectPhoto(present: Bool) -> Int {
        photoRevision += 1
        jpeg = nil
        photos = []
        video = nil
        uploadedPath = nil
        alt = ""
        preparing = present
        return photoRevision
    }

    mutating func finishPhotos(_ data: [Data], revision: Int) -> Bool {
        guard photoRevision == revision else { return false }
        photos = data.map { Photo(jpeg: $0) }
        preparing = false
        return true
    }

    /// A late completion (including failure) cannot clear a newer loading state.
    @discardableResult
    mutating func finishPhoto(_ data: Data?, revision: Int) -> Bool {
        guard photoRevision == revision else { return false }
        jpeg = data
        preparing = false
        return true
    }
    @discardableResult
    mutating func finishVideo(_ data: Data?, revision: Int) -> Bool {
        guard photoRevision == revision else { return false }
        video = data
        jpeg = nil
        preparing = false
        return true
    }

}
