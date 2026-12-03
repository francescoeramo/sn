#if DEBUG
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Opt-in test transport. Reserved .invalid host; no cloud, real tokens or real posts.
final class M1HTTPFixture: URLProtocol, @unchecked Sendable {
    static let userId = "00000000-0000-4000-8000-000000000001"
    static let peerId = "00000000-0000-4000-8000-000000000002"
    static let timestamp = "2026-10-24T09:00:00.123456+00:00"
    static let control = Control()

    @MainActor
    static func coordinator(screen: String? = nil) -> AuthCoordinator {
        control.reset()
        if screen == "feed-avatar" { control.saveAvatar(Data(base64Encoded: "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wAARCAAwADADASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAb/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFgEBAQEAAAAAAAAAAAAAAAAAAAMF/8QAFBEBAAAAAAAAAAAAAAAAAAAAAP/aAAwDAQACEQMRAD8AmAFmKAAAAAAAAAAAAAAAA//Z")) }
        control.setM3Notifications(screen == "m3-alerts")
        if screen == "m3-blocks" { _ = control.applyRelationship(.block) }
        control.setRelationshipMode(screen?.hasPrefix("relationships") == true ? screen! : "")
        control.setPersonMode(screen?.hasPrefix("person") == true ? screen! : "")
        control.setWarningFixture(screen == "warning")
        control.setPollFixture(screen == "poll-vote")
        let albumOpen = ["album-close", "album-contribute", "album-permissions"].contains(screen)
        control.setAlbumFixture(screen == "album" || albumOpen, closed: !albumOpen)
        control.setStoriesFixture(screen == "stories" || screen == "story-compose" || (screen?.hasPrefix("video") ?? false))
        control.setVideoFixture((screen?.hasPrefix("video") ?? false))
        control.setOffscreenFixture(screen == "video-offscreen")
        let store = FixtureStore(screen: screen)
        let defaults = UserDefaults(suiteName: "it.sn.m1-fixture")!
        defaults.removePersistentDomain(forName: "it.sn.m1-fixture")
        return AuthCoordinator(api: client(), store: store, defaults: defaults)
    }

    private final class FixtureStore: TokenStore {
        var tokens: TokenPair? = TokenPair(accessToken: "m1-fixture", refreshToken: "fixture-refresh",
            expiresAt: Int(Date().timeIntervalSince1970) + 3600, tokenType: "bearer")
        private let failWrites: Bool
        private enum StoreError: Error { case unavailable }
        init(screen: String?) {
            failWrites = screen == "storage"
            if failWrites {
                tokens = TokenPair(accessToken: "m1-fixture", refreshToken: "fixture-refresh",
                    expiresAt: Int(Date().timeIntervalSince1970) - 120, tokenType: "bearer")
            }
            if screen == "login" { tokens = nil }
            if screen == "mfa" { tokens?.pendingMfaFactorId = "fixture-factor" }
        }
        func load() -> TokenPair? { tokens }
        func save(_ value: TokenPair) throws {
            if failWrites { throw StoreError.unavailable }
            tokens = value
        }
        func clear() { tokens = nil }
    }

    final class Control: @unchecked Sendable {
        private let lock = NSLock()
        private var relationshipModeValue = ""
        private var outgoing = "none"
        private var incoming = "pending"
        private var blocked = false
        private var lostConsumed = false
        func setRelationshipMode(_ mode: String) { lock.withLock { relationshipModeValue = mode } }
        var relationshipMode: String { lock.withLock { relationshipModeValue } }
        func relationship(id: String) -> [String: Any] {
            lock.withLock { ["target_id": id, "is_self": id == M1HTTPFixture.userId, "blocked": blocked,
                             "outgoing": outgoing, "incoming": relationshipModeValue.isEmpty ? "none" : incoming] }
        }
        func applyRelationship(_ action: RelationshipAction) -> Bool {
            lock.withLock {
                switch action {
                case .follow: outgoing = relationshipModeValue.contains("public") ? "accepted" : "pending"
                case .unfollow: outgoing = "none"
                case .accept: incoming = "accepted"
                case .reject: incoming = "none"
                case .block: blocked = true; outgoing = "none"; incoming = "none"
                case .unblock: blocked = false
                }
                if relationshipModeValue == "relationships-lost" && action == .follow && !lostConsumed {
                    lostConsumed = true
                    return true
                }
                return false
            }
        }
        private var personModeValue = ""
        func setPersonMode(_ value: String) { lock.withLock { personModeValue = value } }
        var personMode: String { lock.withLock { personModeValue } }
        private var disconnected = false
        private var malformed = false
        private var showWarning = false
        private var showStories = false
        private var showVideo = false
        private var pagedStories = false
        private var offscreenVideo = false
        private var reactions: [String: String] = [:]
        func reaction(_ id: String) -> String? { lock.withLock { reactions[id] } }
        func setReaction(_ value: String?, id: String) { lock.withLock { reactions[id] = value } }
        private var bookmarked: Set<String> = []
        func setBookmark(_ id: String, saved: Bool) {
            lock.withLock {
                if saved { bookmarked.insert(id) }
                else { bookmarked.remove(id) }
            }
        }
        var bookmarks: Set<String> { lock.withLock { bookmarked } }
        private var showAlbum = false
        private var albumClosed = true
        private var addedPhoto: String?
        func addAlbumPhoto(path: String) { lock.withLock { addedPhoto = path } }
        func removeAlbumPhoto() { lock.withLock { addedPhoto = nil } }
        var albumPhoto: String? { lock.withLock { addedPhoto } }
        func setAlbumFixture(_ value: Bool, closed: Bool) {
            lock.withLock { showAlbum = value; albumClosed = closed }
        }
        func closeAlbum() { lock.withLock { albumClosed = true } }
        var albumFixture: Bool { lock.withLock { showAlbum } }
        var albumIsClosed: Bool { lock.withLock { albumClosed } }
        private var showPoll = false
        private var voteValue: String?
        func setPollFixture(_ value: Bool) { lock.withLock { showPoll = value } }
        var pollFixture: Bool { lock.withLock { showPoll } }
        func vote(_ id: String) { lock.withLock { voteValue = id } }
        var pollVote: String? { lock.withLock { voteValue } }
        private var invitationPending = true
        private var collaboratorPresent = true
        private var collaboratorCanAdd = true
        func replyToInvitation() { lock.withLock { invitationPending = false } }
        var pendingAlbumInvite: Bool { lock.withLock { invitationPending } }
        func editCollaborator(media: Bool) { lock.withLock { collaboratorCanAdd = media } }
        func setCollaboratorPresent(_ present: Bool) { lock.withLock { collaboratorPresent = present } }
        var albumCollaborator: [String: Any]? {
            lock.withLock {
                guard collaboratorPresent else { return nil }
                return ["user_id": M1HTTPFixture.peerId, "status": "active",
                        "can_media": collaboratorCanAdd, "profile": ["username": "ospite", "display_name": "Ospite sintetico"]]
            }
        }
        private var avatarData: Data?
        func saveAvatar(_ data: Data?) { lock.withLock { avatarData = data } }
        var avatar: Data? { lock.withLock { avatarData } }
        private var circleMembership: String? = "invited"
        func respondToCircle(_ accept: Bool) { lock.withLock { circleMembership = accept ? "active" : nil } }
        var circleStatus: String? { lock.withLock { circleMembership } }
        private var groupInvited = true
        private var groupJoined = false
        private var groupCreated: String?
        func respondToGroup(_ accept: Bool) { lock.withLock { groupInvited = false; groupJoined = accept } }
        func createGroup(_ name: String) { lock.withLock { groupCreated = name } }
        func groups(invites: Bool) -> [[String: Any]] {
            lock.withLock {
                let id = "00000000-0000-4000-8000-000000000076"
                if invites {
                    return groupInvited ? [[
                        "id": id, "inviter": ["username": "ospite", "display_name": "Ospite sintetico"],
                    ]] : []
                }
                var groups: [[String: Any]] = groupJoined ? [["id": id, "role": "member", "group": ["name": "Percorsi"]]] : []
                if let groupCreated {
                    groups.append(["id": "00000000-0000-4000-8000-000000000077", "role": "admin",
                                   "group": ["name": groupCreated]])
                }
                return groups
            }
        }
        private var directThread: Data?
        private var directImage: Data?
        private var pendingFixtureBody: Data?
        func retryFixtureSend(_ body: Data) throws {
            try lock.withLock {
                if let original = pendingFixtureBody {
                    guard original == body else { throw URLError(.badServerResponse) }
                } else {
                    pendingFixtureBody = body
                    throw URLError(.networkConnectionLost)
                }
            }
        }
        func seedDirectImage(_ data: Data?) { lock.withLock { directImage = data } }
        var chatImage: Data? { lock.withLock { directImage } }
        func seedDirectThread(_ data: Data) { lock.withLock { directThread = data } }
        var chatThread: Data? { lock.withLock { directThread } }
        private var paths: [String] = []
        private var publications: [[String: Any]] = []
        private var profile = ProfileText(display_name: "Collaudo M1", bio: "Dati sintetici locali")
        func profileText(updating value: ProfileText? = nil) -> ProfileText {
            lock.withLock {
                if let value { profile = value }
                return profile
            }
        }
        private var contractValid = true

        private var m3NotificationsEnabled = false
        func setM3Notifications(_ enabled: Bool) { lock.withLock { m3NotificationsEnabled = enabled } }
        var hasM3Notifications: Bool { lock.withLock { m3NotificationsEnabled } }
        private var shareSucceeded = false
        func recordShare() { lock.withLock { shareSucceeded = true } }
        func shared() -> Bool { lock.withLock { shareSucceeded } }
        var blockedAccount: Bool { lock.withLock { blocked } }
        func m3Notifications() -> [[String: Any]] {
            let actor = ["id": M1HTTPFixture.peerId, "display_name": "Ospite sintetico"]
            let target = ["id": M1HTTPFixture.peerId]
            return [
                ["id": "m3-event", "kind": "event_update", "read": true,
                 "created_at": M1HTTPFixture.timestamp, "actor": actor, "event": target],
                ["id": "m3-group", "kind": "group_message", "read": true,
                 "created_at": M1HTTPFixture.timestamp, "actor": actor, "group": target],
                ["id": "m3-chat", "kind": "message", "read": true,
                 "created_at": M1HTTPFixture.timestamp, "actor": actor],
            ]
        }
        private var notificationRead = false
        private var mentionsEnabled = true

        func notification() -> [String: Any] {
            lock.withLock {
                ["id": M1HTTPFixture.peerId, "kind": "mention", "read": notificationRead,
                 "created_at": M1HTTPFixture.timestamp, "post": ["id": M1HTTPFixture.peerId],
                 "actor": ["id": M1HTTPFixture.peerId, "display_name": "Ospite sintetico"]]
            }
        }

        func markNotificationRead() { lock.withLock { notificationRead = true } }
        func mentionPreference() -> Bool { lock.withLock { mentionsEnabled } }
        func setMentionPreference(_ value: Bool) { lock.withLock { mentionsEnabled = value } }

        func reset() {
            lock.withLock {
                notificationRead = false
                shareSucceeded = false
                m3NotificationsEnabled = false
                mentionsEnabled = true
                directThread = nil
                directImage = nil
                pendingFixtureBody = nil
                groupInvited = true
                groupJoined = false
                groupCreated = nil
                relationshipModeValue = ""
                outgoing = "none"
                incoming = "pending"
                blocked = false
                lostConsumed = false
                personModeValue = ""
                disconnected = false
                malformed = false
                showWarning = false
                showStories = false
                showVideo = false
                pagedStories = false
                offscreenVideo = false
                paths = []
                avatarData = nil
                circleMembership = "invited"
                invitationPending = true
                collaboratorPresent = true
                collaboratorCanAdd = true
                showAlbum = false
                albumClosed = true
                addedPhoto = nil
                showPoll = false
                voteValue = nil
                reactions = [:]
                bookmarked = []
                publications = []
                profile = ProfileText(display_name: "Collaudo M1", bio: "Dati sintetici locali")
                contractValid = true
            }
        }
        func setWarningFixture(_ value: Bool) { lock.withLock { showWarning = value } }
        func setStoriesFixture(_ value: Bool) { lock.withLock { showStories = value } }
        func setOffscreenFixture(_ value: Bool) { lock.withLock { offscreenVideo = value } }
        var offscreenFixture: Bool { lock.withLock { offscreenVideo } }
        func setVideoFixture(_ value: Bool) { lock.withLock { showVideo = value } }
        func setStoryPages(_ value: Bool) { lock.withLock { pagedStories = value } }
        var storyPagesFixture: Bool { lock.withLock { pagedStories } }
        var videoFixture: Bool { lock.withLock { showVideo } }
        var storiesFixture: Bool { lock.withLock { showStories } }
        var warningFixture: Bool { lock.withLock { showWarning } }
        func setOffline(_ value: Bool) { lock.withLock { disconnected = value } }
        func setMalformedResponse(_ value: Bool) { lock.withLock { malformed = value } }
        var malformedResponse: Bool { lock.withLock { malformed } }
        var requests: [String] { lock.withLock { paths } }
        var validRequests: Bool { lock.withLock { contractValid } }
        func receive(_ request: URLRequest) throws {
            try lock.withLock {
                if request.url?.path == "/api/native/post",
                   let body = try? M1HTTPFixture.requestBody(request),
                   let value = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                    publications.append(value)
                }
                paths.append(request.url!.path + (request.url!.query.map { "?" + $0 } ?? ""))
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
                   let runId = ProcessInfo.processInfo.environment["SN_M2_UI_RUN_ID"],
                   let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let report: [String: Any] = ["run_id": runId, "requests": paths, "publications": publications]
                    if let data = try? JSONSerialization.data(withJSONObject: report) {
                        try? data.write(to: directory.appendingPathComponent("m2-ui-network.json"), options: .atomic)
                    }
                }
                let expectedBearer = ["/api/native/auth/login", "/api/native/auth/refresh"].contains(request.url?.path ?? "") ? nil : "Bearer m1-fixture"
                contractValid = contractValid && request.value(forHTTPHeaderField: "Authorization") == expectedBearer
                    && !request.httpShouldHandleCookies && request.cachePolicy == .reloadIgnoringLocalCacheData
                if disconnected { throw URLError(.notConnectedToInternet) }
            }
        }
    }

    static func client() -> APIClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [M1HTTPFixture.self]
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return APIClient(baseURL: URL(string: "https://sn-m1.invalid")!, session: URLSession(configuration: configuration))
    }

    private static var pollOptions: [[String: Any]] {
        [
            ["id": "00000000-0000-4000-8000-000000000091", "body": "Mare", "position": 0],
            ["id": "00000000-0000-4000-8000-000000000092", "body": "Montagna", "position": 1],
        ]
    }

    static func posts() -> [[String: Any]] {
        (1...85).reversed().map { index in
            var post: [String: Any] = ["id": String(format: "00000000-0000-4000-8000-%012d", index),
             "author_id": userId, "body": index == 85 && control.warningFixture ? "Testo sotto avviso" : String(format: "Post collaudo %03d", index),
             "kind": "post", "media_path": NSNull(), "media_type": NSNull(), "alt": "",
             "created_at": timestamp, "content_warning": index == 85 && control.warningFixture ? "Avviso di collaudo" : "", "media": [], "circle_links": []]
            if index == 85 && ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "feed-carousel" {
                post["media"] = [
                    ["id": "photo-first", "media_path": "carousel-fixture/first.png", "media_type": "image/png",
                     "alt": "Prima foto", "caption": "Didascalia uno", "position": 0],
                    ["id": "photo-next", "media_path": "carousel-fixture/next.png", "media_type": "image/png",
                     "alt": "Seconda foto", "caption": "Didascalia due", "position": 1],
                ]
            }
            if index == 85 && control.albumFixture {
                post["collaboration"] = ["post_id": post["id"]!]
            }
            if index == 85 && control.pollFixture {
                post["poll"] = ["post_id": post["id"]!, "closes_at": NSNull(), "options": pollOptions]
            }
            return post
        }
    }

    private static func requestBody(_ request: URLRequest) throws -> Data {
        if let bytes = request.httpBody { return bytes }
        guard let stream = request.httpBodyStream else { throw URLError(.badServerResponse) }
        stream.open()
        defer { stream.close() }
        let limit = request.url?.path == "/api/native/post" ? 192_000 : 24_000
        var data = Data(), buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count >= 0, data.count + count <= limit else { throw URLError(.badServerResponse) }
            if count == 0 { break }
            data.append(contentsOf: buffer.prefix(count))
        }
        return data
    }

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "sn-m1.invalid" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            try Self.control.receive(request)
            let url = request.url!
            if url.path == "/api/native/chat/thread", request.httpMethod == "GET",
               let thread = Self.control.chatThread {
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"])!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: thread)
                client?.urlProtocolDidFinishLoading(self)
                return
            }
            if url.path == "/api/native/avatar", request.httpMethod == "GET" {
                let avatar = Self.control.avatar
                let response = HTTPURLResponse(url: url, statusCode: avatar == nil ? 204 : 200,
                    httpVersion: nil, headerFields: ["Content-Type": "image/jpeg"])!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                if let avatar { client?.urlProtocol(self, didLoad: avatar) }
                client?.urlProtocolDidFinishLoading(self)
                return
            }
            if url.path == "/api/media", url.query?.contains("encrypted-fixture") == true,
               let encrypted = Self.control.chatImage {
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                    headerFields: ["Content-Type": "application/octet-stream"])!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: encrypted)
                client?.urlProtocolDidFinishLoading(self)
                return
            }
            if url.path == "/api/media" {
                let data = Self.control.videoFixture ? StoryVideoFixture.playerClip : Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l9sAAAAASUVORK5CYII=")!
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                    headerFields: ["Content-Type": "image/png"])!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: data)
                client?.urlProtocolDidFinishLoading(self)
                return
            }
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let params = Dictionary(uniqueKeysWithValues: query.map { ($0.name, $0.value ?? "") })
            var rows = Self.posts()
            if let id = params["post_id"] { rows = rows.filter { ($0["id"] as! String) < id } }
            else if params["before"] != nil { rows = [] } // Legacy timestamp-only cursor skips ties.
            if Self.control.personMode == "person-denied", url.path.hasPrefix("/api/native/person") {
                let data = Data("{\"error\":\"Profilo non disponibile.\"}".utf8)
                let response = HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil,
                    headerFields: ["Content-Type": "application/json", "Cache-Control": "private, no-store"])!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: data)
                client?.urlProtocolDidFinishLoading(self)
                return
            }
            let page = Array(rows.prefix(40))
            var payload: [String: Any]
            if ["/api/native/auth/login", "/api/native/auth/mfa", "/api/native/auth/refresh"].contains(url.path) {
                payload = ["access_token": "m1-fixture", "refresh_token": "fixture-refresh",
                    "expires_at": Int(Date().timeIntervalSince1970) + 3600, "token_type": "bearer"]
                if url.path == "/api/native/auth/login" {
                    payload["mfa_required"] = true
                    payload["factor_id"] = "fixture-factor"
                }
            } else if url.path == "/api/native/relationship" {
                if request.httpMethod == "POST" {
                    let change = try JSONDecoder().decode(RelationshipChange.self, from: Self.requestBody(request))
                    if Self.control.applyRelationship(change.action) { throw URLError(.networkConnectionLost) }
                    payload = ["ok": true]
                } else { payload = Self.control.relationship(id: params["id"] ?? Self.userId) }
            } else if url.path == "/api/native/requests" {
                let state = Self.control.relationship(id: Self.peerId)
                let pending = !Self.control.relationshipMode.isEmpty && state["incoming"] as? String == "pending"
                payload = ["requests": pending ? [["follower_id": Self.peerId,
                    "profile": ["id": Self.peerId, "username": "persona", "display_name": "Persona sintetica", "bio": "Biografia sintetica locale"]]] : [], "nextCursor": NSNull()]
            } else if url.path == "/api/native/person" {
                payload = ["id": params["id"] ?? Self.userId, "username": "persona", "display_name": "Persona sintetica", "bio": "Biografia sintetica locale", "is_private": !Self.control.relationshipMode.contains("public")]
            } else if url.path == "/api/native/person/posts" {
                let personRows = Self.control.personMode.isEmpty ? rows : rows.filter { ($0["id"] as! String) <= "00000000-0000-4000-8000-000000000003" }
                let count = Self.control.personMode.isEmpty ? 40 : 2
                let relationship = Self.control.relationship(id: params["id"] ?? Self.userId)
                let privateHidden = !Self.control.relationshipMode.isEmpty && relationship["outgoing"] as? String != "accepted"
                let selected = Self.control.personMode == "person-empty" || privateHidden ? [] : Array(personRows.prefix(count))
                let items = selected.map { row in
                    var copy = row
                    copy["author_id"] = params["id"] ?? Self.userId
                    return copy
                }
                payload = ["posts": items, "nextCursor": personRows.count > count && !items.isEmpty
                    ? ["created_at": Self.timestamp, "post_id": items.last!["id"]!] : NSNull()]
            } else if url.path == "/api/native/chat/receipts" {
                struct Payload: Decodable {
                    struct Receipt: Decodable { let id: String; let revision: Int }
                    let user_id: String
                    let receipts: [Receipt]
                }
                let input = try JSONDecoder().decode(Payload.self, from: Self.requestBody(request))
                guard request.httpMethod == "POST", input.user_id == Self.peerId,
                      input.receipts.count == 1, input.receipts[0].revision == 0
                else { throw URLError(.badServerResponse) }
                payload = ["ok": true]
            } else if url.path == "/api/native/chat/settings" || url.path == "/api/native/chat/delete" {
                guard request.httpMethod == "POST", let stored = Self.control.chatThread,
                      var thread = try JSONSerialization.jsonObject(with: stored) as? [String: Any],
                      let input = try JSONSerialization.jsonObject(with: Self.requestBody(request)) as? [String: Any],
                      input["user_id"] as? String == Self.peerId else { throw URLError(.badServerResponse) }
                if url.path.hasSuffix("/settings") {
                    guard let temporary = input["temporary"] as? Bool, let duration = input["duration"] as? Int,
                          [3600, 10800, 86400, 172800, 604800, 2592000].contains(duration)
                    else { throw URLError(.badServerResponse) }
                    thread["ttl"] = temporary ? duration : 0
                } else {
                    guard let id = input["message_id"] as? String, let everyone = input["everyone"] as? Bool,
                          var messages = thread["messages"] as? [[String: Any]],
                          let index = messages.firstIndex(where: { $0["id"] as? String == id }),
                          !everyone || messages[index]["sender_id"] as? String == Self.userId
                    else { throw URLError(.badServerResponse) }
                    messages.remove(at: index)
                    thread["messages"] = messages
                }
                Self.control.seedDirectThread(try JSONSerialization.data(withJSONObject: thread))
                payload = ["ok": true]
            } else if url.path == "/api/native/chat/thread" {
                let body = try Self.requestBody(request)
                guard request.httpMethod == "POST", let stored = Self.control.chatThread,
                      var thread = try JSONSerialization.jsonObject(with: stored) as? [String: Any],
                      var messages = thread["messages"] as? [[String: Any]],
                      let input = try JSONSerialization.jsonObject(with: body) as? [String: Any],
                      Set(input.keys).subtracting(["media_path"]) == Set(["id", "user_id", "encrypted", "ttl"]),
                      let id = input["id"] as? String, let packet = input["encrypted"] as? [String: Any],
                      let context = packet["context"] as? [String: Any],
                      input["user_id"] as? String == Self.peerId else { throw URLError(.badServerResponse) }
                if ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "chat-compose" {
                    guard input["media_path"] as? String == "encrypted-fixture", Self.control.chatImage != nil else {
                        throw URLError(.badServerResponse)
                    }
                    try Self.control.retryFixtureSend(body)
                }
                if !messages.contains(where: { $0["id"] as? String == id }) {
                    var row: [String: Any] = ["id": id, "sender_id": Self.userId, "recipient_id": Self.peerId,
                                              "expires_at": context["expires_at"] ?? NSNull(), "encrypted": packet,
                                              "created_at": Self.timestamp, "delivered_at": Self.timestamp]
                    row["media_path"] = input["media_path"]
                    messages.insert(row, at: 0)
                    thread["messages"] = messages
                    Self.control.seedDirectThread(try JSONSerialization.data(withJSONObject: thread))
                }
                payload = ["ok": true]
            } else if url.path == "/api/native/chat/device" {
                let bytes = try Self.requestBody(request)
                guard let device = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
                      Set(device.keys) == Set(["id", "user_id", "label", "public_key"]),
                      device["user_id"] as? String == Self.userId,
                      let key = device["public_key"] as? [String: String],
                      Set(key.keys) == Set(["kty", "crv", "x", "y"]) else {
                    throw URLError(.badServerResponse)
                }
                payload = ["ok": true]
            } else if url.path == "/api/native/blocks" {
                let continued = params["after"] != nil
                let visible = Self.control.blockedAccount && !continued
                payload = ["items": visible ? [Self.peerId] : [], "nextCursor": visible ? Self.peerId as Any : NSNull()]
            } else if url.path == "/api/native/contacts" {
                payload = ["items": [["id": Self.peerId, "display_name": "Persona di collaudo",
                                      "username": "persona", "bio": "Contatto sintetico"]],
                           "nextCursor": NSNull()]
            } else if url.path == "/api/native/event" {
                guard params["id"] == Self.peerId else { throw URLError(.badServerResponse) }
                payload = ["title": "Evento sintetico", "description": "Programma", "location": "Luogo sintetico",
                           "starts_at": Self.timestamp]
            } else if url.path == "/api/native/chat/group" {
                guard params["id"] == Self.peerId else { throw URLError(.badServerResponse) }
                payload = ["name": "Gruppo sintetico"]
            } else if url.path == "/api/native/shares" {
                if request.httpMethod == "POST" {
                    let bytes = try Self.requestBody(request)
                    struct Share: Decodable {
                        let target_type: String
                        let target_id: String
                        let destination_type: String
                        let destination_id: String
                        let note: String
                    }
                    let share = try JSONDecoder().decode(Share.self, from: bytes)
                    guard ["post", "comment"].contains(share.target_type),
                          !share.target_id.isEmpty,
                          ["chat", "circle"].contains(share.destination_type),
                          !share.destination_id.isEmpty else { throw URLError(.badServerResponse) }
                    Self.control.recordShare()
                    payload = ["ok": true]
                } else {
                    guard ["chat", "circle"].contains(params["destination"] ?? ""),
                          params["id"] != nil else { throw URLError(.badServerResponse) }
                    let rows = Self.control.shared() ? [
                        ["id": Self.peerId, "post_id": Self.peerId, "user_id": Self.userId,
                         "target_type": "post", "note": "Nota sintetica"]
                    ] : []
                    payload = ["items": rows, "nextCursor": NSNull()]
                }
            } else if url.path == "/api/native/post/detail" {
                guard params["id"] == Self.peerId else { throw URLError(.badServerResponse) }
                payload = ["id": Self.peerId, "author_id": Self.userId, "body": "Post sintetico",
                           "kind": "post", "alt": "", "created_at": Self.timestamp]
            } else if url.path == "/api/native/notifications" {
                if request.httpMethod == "POST" {
                    struct ReadAction: Decodable { let id: String }
                    let action = try JSONDecoder().decode(ReadAction.self, from: Self.requestBody(request))
                    guard action.id == Self.peerId else { throw URLError(.badServerResponse) }
                    Self.control.markNotificationRead()
                    payload = ["ok": true]
                } else if let before = params["before"] {
                    guard before == Self.timestamp, params["id"] == Self.peerId else {
                        throw URLError(.badServerResponse)
                    }
                    payload = ["items": [], "nextCursor": NSNull()]
                } else {
                    if Self.control.hasM3Notifications {
                        payload = ["items": [Self.control.notification()] + Self.control.m3Notifications(),
                                   "nextCursor": NSNull()]
                    } else {
                        payload = ["items": [Self.control.notification()],
                               "nextCursor": ["created_at": Self.timestamp, "id": Self.peerId]]
                    }
                }
            } else if url.path == "/api/native/mention-preference" {
                if request.httpMethod == "POST" {
                    struct Preference: Decodable { let enabled: Bool }
                    let preference = try JSONDecoder().decode(Preference.self, from: Self.requestBody(request))
                    Self.control.setMentionPreference(preference.enabled)
                    payload = ["ok": true]
                } else {
                    payload = ["enabled": Self.control.mentionPreference()]
                }
            } else if url.path == "/api/native/chat/groups" {
                if request.httpMethod == "POST" {
                    struct GroupAction: Decodable { let action: String; let name: String?; let accept: Bool? }
                    let action = try JSONDecoder().decode(GroupAction.self, from: Self.requestBody(request))
                    switch action.action {
                    case "create":
                        guard let name = action.name else { throw URLError(.badServerResponse) }
                        Self.control.createGroup(name)
                    case "respond":
                        guard let accept = action.accept else { throw URLError(.badServerResponse) }
                        Self.control.respondToGroup(accept)
                    default: throw URLError(.badServerResponse)
                    }
                    payload = ["ok": true]
                } else {
                    payload = ["items": Self.control.groups(invites: params["kind"] == "invites"), "nextCursor": NSNull()]
                }
            } else if url.path == "/api/native/circles" {
                if request.httpMethod == "POST" {
                    struct Response: Decodable { let circle_id: String; let accept: Bool }
                    let response = try JSONDecoder().decode(Response.self, from: Self.requestBody(request))
                    Self.control.respondToCircle(response.accept)
                    payload = ["ok": true]
                } else {
                    let id = "00000000-0000-4000-8000-000000000075"
                    let circle = ["id": id, "name": "Camminate", "description": "Cerchia sintetica"]
                    let status = Self.control.circleStatus
                    let items: [[String: Any]] = status.map { [
                        "circle_id": id, "status": $0, "role": "member", "circle": circle,
                    ] }.map { [$0] } ?? []
                    payload = ["items": items, "nextCursor": NSNull()]
                }
            } else if url.path == "/api/native/circles/posts" {
                guard Self.control.circleStatus == "active", let first = rows.first else {
                    throw URLError(.badServerResponse)
                }
                var item = first
                item["body"] = "Post riservato ai membri"
                payload = ["posts": [item], "nextCursor": NSNull()]
            } else if url.path == "/api/native/avatar" {
                Self.control.saveAvatar(try Self.requestBody(request))
                payload = ["ok": true]
            } else if url.path == "/api/native/avatar/remove" {
                Self.control.saveAvatar(nil)
                payload = ["ok": true]
            } else if url.path == "/api/native/album-invitations" {
                if request.httpMethod == "POST" {
                    struct Response: Decodable { let post_id: String; let accept: Bool }
                    _ = try JSONDecoder().decode(Response.self, from: Self.requestBody(request))
                    Self.control.replyToInvitation()
                    payload = ["ok": true]
                } else {
                    let invitation: [String: Any] = [
                        "post_id": "00000000-0000-4000-8000-000000000085",
                        "inviter": ["username": "ospite", "display_name": "Ospite sintetico"],
                        "preview": "Una raccolta per il collaudo",
                    ]
                    payload = ["items": Self.control.pendingAlbumInvite ? [invitation] : [], "nextCursor": NSNull()]
                }
            } else if url.path == "/api/native/post/album/collaborators" {
                if request.httpMethod == "POST" {
                    struct Change: Decodable {
                        let type: String
                        let can_media: Bool?
                    }
                    let change = try JSONDecoder().decode(Change.self, from: Self.requestBody(request))
                    if change.type == "set-collaborator-permission",
                       let media = change.can_media {
                        Self.control.editCollaborator(media: media)
                    } else {
                        Self.control.setCollaboratorPresent(change.type == "invite-collaborator")
                    }
                    payload = ["ok": true]
                } else {
                    payload = ["items": Self.control.albumCollaborator.map { [$0] } ?? [], "nextCursor": NSNull()]
                }
            } else if url.path == "/api/native/post/album/add" {
                struct Input: Decodable { let post_id: String; let media_path: String; let caption: String }
                let input = try JSONDecoder().decode(Input.self, from: Self.requestBody(request))
                guard request.httpMethod == "POST", input.media_path.hasPrefix("fixture-photo-"),
                      !Self.control.albumIsClosed else { throw URLError(.badServerResponse) }
                Self.control.addAlbumPhoto(path: input.media_path)
                payload = ["ok": true]
            } else if url.path == "/api/native/post/album/remove" {
                struct Input: Decodable { let item_id: String }
                let input = try JSONDecoder().decode(Input.self, from: Self.requestBody(request))
                guard request.httpMethod == "POST", input.item_id.hasSuffix("023"),
                      Self.control.albumPhoto != nil else { throw URLError(.badServerResponse) }
                Self.control.removeAlbumPhoto()
                payload = ["ok": true]
            } else if url.path == "/api/native/post/album/close" {
                struct Close: Decodable { let post_id: String }
                let close = try JSONDecoder().decode(Close.self, from: Self.requestBody(request))
                guard close.post_id == "00000000-0000-4000-8000-000000000085",
                      request.httpMethod == "POST", !Self.control.albumIsClosed else {
                    throw URLError(.badServerResponse)
                }
                Self.control.closeAlbum()
                payload = ["ok": true]
            } else if url.path == "/api/native/post/album" {
                let first = params["item_id"] == nil
                let id = first ? "00000000-0000-4000-8000-000000000022" : "00000000-0000-4000-8000-000000000021"
                var items: [[String: Any]] = [[
                    "id": id, "media_path": first ? "album-fixture/first.png" : "album-fixture/next.png",
                    "caption": first ? "Prima foto sintetica" : "Seconda foto sintetica",
                ]]
                if first, let path = Self.control.albumPhoto {
                    items.insert(["id": "00000000-0000-4000-8000-000000000023", "media_path": path,
                                  "caption": "Contributo sintetico", "canRemove": true], at: 0)
                }
                payload = ["closed": Self.control.albumIsClosed, "canClose": !Self.control.albumIsClosed,
                           "canManage": true, "canContribute": !Self.control.albumIsClosed, "items": items,
                           "nextCursor": first ? ["created_at": Self.timestamp, "item_id": id] : NSNull()]
            } else if url.path == "/api/native/search" {
                let matches = params["q"] == "collaudo" || params["q"] == "collaudo + test"
                    ? rows.filter { ($0["id"] as! String) >= "00000000-0000-4000-8000-000000000083" }
                    : []
                let matchesPage = Array(matches.prefix(2))
                payload = ["posts": matchesPage, "nextCursor": matches.count > 2
                    ? ["created_at": Self.timestamp, "post_id": matchesPage.last!["id"]!] : NSNull()]
            } else if url.path == "/api/native/post/poll" {
                if request.httpMethod == "POST" {
                    struct Vote: Decodable { let post_id: String; let option_id: String }
                    let vote = try JSONDecoder().decode(Vote.self, from: Self.requestBody(request))
                    Self.control.vote(vote.option_id)
                    payload = ["ok": true]
                } else {
                    let selected = Self.control.pollVote
                    let results: [[String: Any]] = selected == nil ? [] : Self.pollOptions.map { option in
                        ["option_id": option["id"]!, "votes": option["id"] as? String == selected ? 1 : 0]
                    }
                    payload = ["closed": false, "selected": selected.map { $0 as Any } ?? NSNull(), "results": results]
                }
            } else if url.path == "/api/native/post/reaction" {
                if request.httpMethod == "POST" {
                    let bytes = try Self.requestBody(request)
                    guard let input = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
                          Set(input.keys) == Set(["post_id", "emoji"]),
                          let postId = input["post_id"] as? String else { throw URLError(.badServerResponse) }
                    Self.control.setReaction(input["emoji"] as? String, id: postId)
                    payload = ["ok": true]
                } else {
                    guard let postId = params["id"] else { throw URLError(.badServerResponse) }
                    payload = ["emoji": Self.control.reaction(postId).map { $0 as Any } ?? NSNull()]
                }
            } else if url.path == "/api/native/saved" {
                if request.httpMethod == "POST" {
                    struct Bookmark: Decodable { let post_id: String; let saved: Bool }
                    let bookmark = try JSONDecoder().decode(Bookmark.self, from: Self.requestBody(request))
                    Self.control.setBookmark(bookmark.post_id, saved: bookmark.saved)
                    payload = ["ok": true]
                } else {
                    let bookmarks = Self.control.bookmarks
                    let matches = rows.filter { bookmarks.contains($0["id"] as! String) }
                    let saved = Array(matches.prefix(40))
                    payload = ["posts": saved, "nextCursor": matches.count > 40
                        ? ["created_at": Self.timestamp, "post_id": saved.last!["id"]!] : NSNull()]
                }
            } else if url.path == "/api/native/post/comments" {
                if request.httpMethod == "POST" {
                    let body = try Self.requestBody(request)
                    guard let input = try JSONSerialization.jsonObject(with: body) as? [String: String],
                          Set(input.keys).isSubset(of: ["post_id", "body", "parent_id"]),
                          let postID = input["post_id"],
                          input["parent_id"].map({ $0 == postID }) ?? true,
                          input["body"]?.isEmpty == false else { throw URLError(.badServerResponse) }
                    payload = ["ok": true]
                } else {
                    guard request.httpMethod == "GET", let id = params["id"] else {
                        throw URLError(.badServerResponse)
                    }
                    let comment = ["id": id, "author_id": Self.userId, "body": "Commento sintetico", "created_at": Self.timestamp]
                    let first = params["comment_id"] == nil
                    payload = ["comments": first ? [comment] : [],
                               "nextCursor": first ? ["created_at": Self.timestamp, "comment_id": id] : NSNull()]
                }
            } else if url.path == "/api/native/profile" {
                var bytes = request.httpBody
                if bytes == nil, let stream = request.httpBodyStream {
                    stream.open()
                    defer { stream.close() }
                    var data = Data(), buffer = [UInt8](repeating: 0, count: 1024)
                    while stream.hasBytesAvailable {
                        let count = stream.read(&buffer, maxLength: buffer.count)
                        guard count >= 0, data.count + count <= 24_000 else { throw URLError(.badServerResponse) }
                        if count == 0 { break }
                        data.append(contentsOf: buffer.prefix(count))
                    }
                    bytes = data
                }
                let input = request.httpMethod == "POST" ? try bytes.map { try JSONDecoder().decode(ProfileText.self, from: $0) } : nil
                if request.httpMethod == "POST", input == nil { throw URLError(.badServerResponse) }
                let value = Self.control.profileText(updating: input)
                payload = ["id": Self.userId, "username": "collaudo", "display_name": value.display_name, "bio": value.bio]
            } else if url.path == "/api/native/bootstrap" {
                payload = ["user_id": Self.userId,
                    "me": ["id": Self.userId, "username": "collaudo", "display_name": "Collaudo M1"],
                    "profiles": [["id": Self.userId, "username": "collaudo", "display_name": "Collaudo M1", "bio": "Dati sintetici locali"]],
                    "posts": page, "nextCursor": Self.timestamp, "nextPostId": page.last!["id"]!]
                if ["advanced-collaboration", "chat-thread", "chat-image", "chat-compose", "chat-manage", "m3-alerts", "m3-shares"].contains(ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"]) {
                    payload["profiles"] = [
                        ["id": Self.userId, "username": "collaudo", "display_name": "Collaudo M1", "bio": "Dati sintetici locali"],
                        ["id": Self.peerId, "username": "persona", "display_name": "Persona di collaudo", "bio": "Contatto sintetico"]]
                    payload["follows"] = [
                        ["follower_id": Self.userId, "following_id": Self.peerId, "accepted": true],
                        ["follower_id": Self.peerId, "following_id": Self.userId, "accepted": true]]
                }
            } else if url.path == "/api/posts" {
                payload = ["posts": page, "nextCursor": rows.count > 40 ? Self.timestamp : NSNull(),
                           "nextPostId": rows.count > 40 ? page.last!["id"]! : NSNull()]
            } else if url.path == "/api/profile/posts" {
                payload = ["posts": page, "nextCursor": rows.count > 40
                    ? ["created_at": Self.timestamp, "post_id": page.last!["id"]!] : NSNull()]
            } else if url.path == "/api/native/story/viewers" {
                payload = ["viewers": [["viewer_id": "00000000-0000-4000-8000-000000000003",
                    "viewed_at": Self.timestamp, "viewer": ["id": "00000000-0000-4000-8000-000000000003",
                    "username": "lettore", "display_name": "Lettore sintetico"]]], "nextCursor": NSNull()]
            } else if url.path == "/api/native/stories" {
                let expires = ISO8601DateFormatter().string(from: Date().addingTimeInterval(3600))
                let items: [[String: Any]] = Self.control.storiesFixture ? (1...2).map { index in
                    ["id": "story-fixture-\(index)", "author_id": index == 1 ? "00000000-0000-4000-8000-000000000002" : Self.userId,
                     "body": Self.control.offscreenFixture ? String(repeating: "a\n", count: 60) : "Testo storia sintetica \(index)", "media_path": "fixture/story-\(index).png",
                     "media_type": Self.control.videoFixture ? "video/mp4" : "image/png", "alt": "Foto sintetica \(index)",
                     "content_warning": Self.control.offscreenFixture ? "" : (index == 1 ? "Avviso storia sintetica" : "Avviso seconda storia"),
                     "created_at": Self.timestamp, "expires_at": expires,
                     "author": ["id": Self.userId, "username": "collaudo", "display_name": index == 1 ? "Storia prova" : "Seconda storia"],
                     "media": [], "viewed": false]
                } : []
                if Self.control.storyPagesFixture {
                    let remaining: [[String: Any]] = Self.posts().filter { row in
                        params["post_id"].map { boundary in (row["id"] as! String) < boundary } ?? true
                    }.map { row in
                        var copy = row
                        copy["kind"] = "story"; copy["expires_at"] = expires; copy["viewed"] = false
                        copy["author"] = NSNull()
                        return copy
                    }
                    let page = Array(remaining.prefix(40))
                    payload = ["stories": page, "nextCursor": remaining.count > 40
                        ? ["created_at": Self.timestamp, "post_id": page.last!["id"]!] : NSNull()]
                } else {
                    payload = ["stories": items, "nextCursor": NSNull()]
                }
            } else if url.path == "/api/native/upload" {
                if ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "chat-compose" {
                    let body = try Self.requestBody(request)
                    guard let header = request.value(forHTTPHeaderField: "Content-Type"),
                          let boundary = header.components(separatedBy: "boundary=").last,
                          body.range(of: Data("encrypted-chat".utf8)) != nil,
                          let start = body.range(of: Data("Content-Type: application/octet-stream\r\n\r\n".utf8)),
                          let end = body.range(of: Data("\r\n--\(boundary)--\r\n".utf8)),
                          start.upperBound < end.lowerBound else { throw URLError(.badServerResponse) }
                    let ciphertext = body.subdata(in: start.upperBound..<end.lowerBound)
                    guard !ciphertext.starts(with: [0xff, 0xd8]) else { throw URLError(.badServerResponse) }
                    Self.control.seedDirectImage(ciphertext)
                    payload = ["path": "encrypted-fixture", "mime": "application/octet-stream"]
                } else {
                    payload = ["path": "fixture-photo-\(Self.control.requests.count)", "mime": "image/jpeg"]
                }
            } else if url.path == "/api/native/story" || url.path == "/api/native/story/view" || url.path == "/api/native/post" || url.path == "/api/native/auth/logout" {
                if url.path == "/api/native/post", ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "advanced-lost" {
                    throw URLError(.networkConnectionLost)
                }
                payload = ["ok": true]
            } else {
                throw URLError(.unsupportedURL)
            }
            let data = Self.control.malformedResponse ? Data("{\"invalid\":".utf8)
                : try JSONSerialization.data(withJSONObject: payload)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Cache-Control": "private, no-store"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
    override func stopLoading() {}
}
#endif
