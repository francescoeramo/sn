import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Client HTTP verso il server SN. Il bearer è passato esplicitamente dai chiamanti:
/// il client non conosce cookie né stato di sessione.
struct APIClient: APIClientProtocol {
    let baseURL: URL
    var session: URLSession = APIClient.nativeSession

    /// Enforce memory-only transport even if a server response omits no-store.
    private static let nativeSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    private var encoder: JSONEncoder { JSONEncoder() }
    private var decoder: JSONDecoder { JSONDecoder() }

    func login(email: String, password: String) async throws -> LoginResponse {
        let body = try encoder.encode(LoginRequest(email: email, password: password))
        let data = try await request(path: "/api/native/auth/login", method: "POST", token: nil, body: body)
        return try decode(LoginResponse.self, from: data)
    }

    func refresh(refreshToken: String) async throws -> TokenPair {
        let body = try encoder.encode(RefreshRequest(refreshToken: refreshToken))
        let data = try await request(path: "/api/native/auth/refresh", method: "POST", token: nil, body: body)
        return try decode(TokenPair.self, from: data)
    }

    func verifyMfa(accessToken: String, factorId: String, code: String) async throws -> TokenPair {
        let body = try encoder.encode(MfaRequest(factorId: factorId, code: code))
        let data = try await request(path: "/api/native/auth/mfa", method: "POST", token: accessToken, body: body)
        return try decode(TokenPair.self, from: data)
    }

    func logout(accessToken: String) async throws {
        let body = try encoder.encode(EmptyBody())
        _ = try await request(path: "/api/native/auth/logout", method: "POST", token: accessToken, body: body)
    }

    func bootstrap(accessToken: String) async throws -> Bootstrap {
        let data = try await request(path: "/api/native/bootstrap", method: "GET", token: accessToken, body: nil)
        return try decode(Bootstrap.self, from: data)
    }

    func posts(accessToken: String, before: String, postId: String?) async throws -> FeedPage {
        var components = URLComponents()
        components.path = "/api/posts"
        components.queryItems = [URLQueryItem(name: "before", value: before)]
        if let postId { components.queryItems?.append(URLQueryItem(name: "post_id", value: postId)) }
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(FeedPage.self, from: data)
    }

    func avatar(accessToken: String, id: String) async throws -> Data {
        let path = query("/api/native/avatar", name: "id", value: id)
        return try await request(path: path, method: "GET", token: accessToken, body: nil)
    }

    func updateAvatar(accessToken: String, jpeg: Data?) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let path = jpeg == nil ? "/api/native/avatar/remove" : "/api/native/avatar"
        let data = try await request(path: path, method: "POST", token: accessToken,
                                     body: jpeg, contentType: "image/jpeg")
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func media(accessToken: String, path: String) async throws -> Data {
        try await request(path: query("/api/media", name: "path", value: path), method: "GET", token: accessToken, body: nil)
    }

    func relationship(accessToken: String, id: String) async throws -> Relationship {
        try decode(Relationship.self, from: await request(path: query("/api/native/relationship", name: "id", value: id), method: "GET", token: accessToken, body: nil))
    }
    func changeRelationship(accessToken: String, change: RelationshipChange) async throws {
        let data = try await request(path: "/api/native/relationship", method: "POST", token: accessToken, body: encoder.encode(change))
        struct Receipt: Decodable { let ok: Bool }
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }
    func followRequests(accessToken: String, before: String?) async throws -> FollowRequestsPage {
        let path = before.map { query("/api/native/requests", name: "before", value: $0) } ?? "/api/native/requests"
        return try decode(FollowRequestsPage.self, from: await request(path: path, method: "GET", token: accessToken, body: nil))
    }

    func person(accessToken: String, id: String) async throws -> PersonProfile {
        try decode(PersonProfile.self, from: await request(path: query("/api/native/person", name: "id", value: id), method: "GET", token: accessToken, body: nil))
    }

    func personPosts(accessToken: String, id: String, before: PostCursor?) async throws -> ProfilePostsPage {
        var components = URLComponents()
        components.path = "/api/native/person/posts"
        components.queryItems = [URLQueryItem(name: "id", value: id)]
        if let before {
            components.queryItems! += [URLQueryItem(name: "before", value: before.created_at),
                                       URLQueryItem(name: "post_id", value: before.post_id)]
        }
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        return try decode(ProfilePostsPage.self, from: await request(path: path, method: "GET", token: accessToken, body: nil))
    }

    func publishComment(accessToken: String, postId: String, text: String, parentId: String? = nil) async throws {
        struct Input: Encodable { let post_id: String; let body: String; let parent_id: String? }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/post/comments", method: "POST", token: accessToken,
                                     body: encoder.encode(Input(post_id: postId, body: text, parent_id: parentId)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func readChatMessages(accessToken: String, other: String, receipts: [DirectChatReadReceipt]) async throws {
        struct Input: Encodable { let user_id: String; let receipts: [DirectChatReadReceipt] }
        let data = try encoder.encode(Input(user_id: other, receipts: receipts))
        _ = try await request(path: "/api/native/chat/receipts", method: "POST", token: accessToken, body: data)
    }

    func chatThread(accessToken: String, other: String, before: PostCursor?) async throws -> Data {
        var components = URLComponents()
        components.path = "/api/native/chat/thread"
        var items = [URLQueryItem(name: "user", value: other)]
        if let before {
            items += [URLQueryItem(name: "before", value: before.created_at),
                      URLQueryItem(name: "post_id", value: before.post_id)]
        }
        components.queryItems = items
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        return try await request(path: path, method: "GET", token: accessToken, body: nil)
    }

    func setChatTemporary(accessToken: String, other: String, ttl: Int) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/chat/settings", method: "POST", token: accessToken,
                                     body: JSONSerialization.data(withJSONObject: ["user_id": other, "temporary": ttl > 0, "duration": ttl == 0 ? 86400 : ttl]))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func deleteChatMessage(accessToken: String, other: String, id: String, everyone: Bool) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/chat/delete", method: "POST", token: accessToken,
                                     body: JSONSerialization.data(withJSONObject: ["user_id": other, "message_id": id, "everyone": everyone]))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func uploadChatAttachment(accessToken: String, ciphertext: Data) async throws -> UploadedMedia {
        let boundary = "SN-\(UUID().uuidString)"
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"scope\"\r\n\r\nencrypted-chat\r\n".utf8)
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"attachment.bin\"\r\nContent-Type: application/octet-stream\r\n\r\n".utf8))
        body.append(ciphertext)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        let data = try await request(path: "/api/native/upload", method: "POST", token: accessToken,
                                     body: body, contentType: "multipart/form-data; boundary=\(boundary)")
        return try decode(UploadedMedia.self, from: data)
    }

    func sendChatText(accessToken: String, encryptedMessage: Data) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let bytes = try await request(path: "/api/native/chat/thread", method: "POST",
                                      token: accessToken, body: encryptedMessage)
        guard try decode(Receipt.self, from: bytes).ok else { throw APIError.invalidResponse }
    }

    func registerChatDevice(accessToken: String, publicDevice: Data) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/chat/device", method: "POST", token: accessToken, body: publicDevice)
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func mentionPreference(accessToken: String) async throws -> Bool {
        struct Preference: Decodable { let enabled: Bool }
        let data = try await request(path: "/api/native/mention-preference", method: "GET", token: accessToken, body: nil)
        return try decode(Preference.self, from: data).enabled
    }

    func setMentionPreference(accessToken: String, enabled: Bool) async throws {
        struct Input: Encodable { let enabled: Bool }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/mention-preference", method: "POST",
                                     token: accessToken, body: JSONEncoder().encode(Input(enabled: enabled)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func postDetail(accessToken: String, id: String) async throws -> FeedPost {
        var components = URLComponents()
        components.path = "/api/native/post/detail"
        components.queryItems = [URLQueryItem(name: "id", value: id)]
        let data = try await request(path: components.string!, method: "GET", token: accessToken, body: nil)
        return try decode(FeedPost.self, from: data)
    }

    func shareContacts(accessToken: String, after: String?) async throws -> NativeContactsPage {
        let query = after.map { [URLQueryItem(name: "after", value: $0)] } ?? []
        return try await readNative(NativeContactsPage.self, path: "/api/native/contacts", query: query, token: accessToken)
    }

    func blocks(accessToken: String, after: String?) async throws -> NativeBlocksPage {
        let query = after.map { [URLQueryItem(name: "after", value: $0)] } ?? []
        return try await readNative(NativeBlocksPage.self, path: "/api/native/blocks", query: query, token: accessToken)
    }

    func chatGroup(accessToken: String, id: String) async throws -> NativeChatGroupEntry.Group {
        try await readNative(NativeChatGroupEntry.Group.self, path: "/api/native/chat/group",
                             query: [URLQueryItem(name: "id", value: id)], token: accessToken)
    }

    func event(accessToken: String, id: String) async throws -> NativeEvent {
        try await readNative(NativeEvent.self, path: "/api/native/event",
                             query: [URLQueryItem(name: "id", value: id)], token: accessToken)
    }

    func sharedItems(accessToken: String, destination: NativeShareDestination, id: String, before: PostCursor?) async throws -> NativeSharesPage {
        var query = [URLQueryItem(name: "destination", value: destination.rawValue), URLQueryItem(name: "id", value: id)]
        if let before {
            query += [URLQueryItem(name: "before", value: before.created_at),
                      URLQueryItem(name: "share_id", value: before.post_id)]
        }
        return try await readNative(NativeSharesPage.self, path: "/api/native/shares", query: query, token: accessToken)
    }

    private func readNative<T: Decodable>(_ type: T.Type, path: String, query: [URLQueryItem], token: String) async throws -> T {
        var components = URLComponents()
        components.path = path
        if !query.isEmpty { components.queryItems = query }
        let url = components.string!.replacingOccurrences(of: "+", with: "%2B")
        return try decode(type, from: await request(path: url, method: "GET", token: token, body: nil))
    }

    func share(accessToken: String, input: NativeShareInput) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/shares", method: "POST",
                                     token: accessToken, body: encoder.encode(input))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func notifications(accessToken: String, before: NativeNotificationCursor?) async throws -> NativeNotificationsPage {
        var components = URLComponents()
        components.path = "/api/native/notifications"
        if let before {
            components.queryItems = [URLQueryItem(name: "before", value: before.created_at),
                                     URLQueryItem(name: "id", value: before.id)]
        }
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(NativeNotificationsPage.self, from: data)
    }

    func markNotificationRead(accessToken: String, id: String) async throws {
        struct Input: Encodable { let id: String }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/notifications", method: "POST",
                                     token: accessToken, body: JSONEncoder().encode(Input(id: id)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func chatGroups(accessToken: String, invites: Bool, after: String?) async throws -> NativeChatGroupsPage {
        var components = URLComponents()
        components.path = "/api/native/chat/groups"
        var items = [URLQueryItem(name: "kind", value: invites ? "invites" : "groups")]
        if let after { items.append(URLQueryItem(name: "after", value: after)) }
        components.queryItems = items
        let data = try await request(path: components.string!, method: "GET", token: accessToken, body: nil)
        return try decode(NativeChatGroupsPage.self, from: data)
    }

    func createChatGroup(accessToken: String, name: String) async throws {
        struct Input: Encodable { let action = "create"; let name: String }
        try await changeChatGroup(Input(name: name), token: accessToken)
    }

    func respondToChatGroup(accessToken: String, id: String, accept: Bool) async throws {
        struct Input: Encodable { let action = "respond"; let groupId: String; let accept: Bool }
        try await changeChatGroup(Input(groupId: id, accept: accept), token: accessToken)
    }

    private struct ChatGroupReceipt: Decodable { let ok: Bool }

    private func changeChatGroup(_ input: some Encodable, token: String) async throws {
        let data = try await request(path: "/api/native/chat/groups", method: "POST", token: token,
                                     body: encoder.encode(input))
        guard try decode(ChatGroupReceipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func circles(accessToken: String, after: String?) async throws -> NativeCirclesPage {
        let path = "/api/native/circles"
        let url = after.map { query(path, name: "before", value: $0) } ?? path
        let data = try await request(path: url, method: "GET", token: accessToken, body: nil)
        return try decode(NativeCirclesPage.self, from: data)
    }

    func circlePosts(accessToken: String, id: String, before: PostCursor?) async throws -> ProfilePostsPage {
        var components = URLComponents()
        components.path = "/api/native/circles/posts"
        var items = [URLQueryItem(name: "id", value: id)]
        if let before {
            items += [URLQueryItem(name: "before", value: before.created_at),
                      URLQueryItem(name: "post_id", value: before.post_id)]
        }
        components.queryItems = items
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(ProfilePostsPage.self, from: data)
    }

    func respondToCircle(accessToken: String, id: String, accept: Bool) async throws {
        struct Input: Encodable { let circle_id: String; let accept: Bool }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/circles", method: "POST", token: accessToken,
                                     body: encoder.encode(Input(circle_id: id, accept: accept)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func albumInvitations(accessToken: String, before: String?) async throws -> AlbumPeoplePage<AlbumInvitation> {
        let path = "/api/native/album-invitations"
        let url = before.map { query(path, name: "before", value: $0) } ?? path
        let data = try await request(path: url, method: "GET", token: accessToken, body: nil)
        return try decode(AlbumPeoplePage<AlbumInvitation>.self, from: data)
    }

    func respondToAlbumInvitation(accessToken: String, postId: String, accept: Bool) async throws {
        struct Input: Encodable { let post_id: String; let accept: Bool }
        try await changeAlbumItem("/api/native/album-invitations", token: accessToken,
                                  input: Input(post_id: postId, accept: accept))
    }

    func albumCollaborators(accessToken: String, postId: String, after: String?) async throws -> AlbumPeoplePage<AlbumCollaborator> {
        var components = URLComponents()
        components.path = "/api/native/post/album/collaborators"
        var items = [URLQueryItem(name: "id", value: postId)]
        if let after { items.append(URLQueryItem(name: "before", value: after)) }
        components.queryItems = items
        let data = try await request(path: components.string!, method: "GET", token: accessToken, body: nil)
        return try decode(AlbumPeoplePage<AlbumCollaborator>.self, from: data)
    }

    func changeAlbumCollaborator(accessToken: String, change: AlbumCollaboratorChange) async throws {
        try await changeAlbumItem("/api/native/post/album/collaborators", token: accessToken, input: change)
    }

    func addAlbumItem(accessToken: String, postId: String, path: String, caption: String) async throws {
        struct Input: Encodable { let post_id: String; let media_path: String; let caption: String }
        try await changeAlbumItem("/api/native/post/album/add", token: accessToken,
                                  input: Input(post_id: postId, media_path: path, caption: caption))
    }

    func removeAlbumItem(accessToken: String, itemId: String) async throws {
        struct Input: Encodable { let item_id: String }
        try await changeAlbumItem("/api/native/post/album/remove", token: accessToken,
                                  input: Input(item_id: itemId))
    }

    private struct AlbumItemReceipt: Decodable { let ok: Bool }

    private func changeAlbumItem(_ path: String, token: String, input: some Encodable) async throws {
        let bytes = try await request(path: path, method: "POST", token: token, body: encoder.encode(input))
        guard try decode(AlbumItemReceipt.self, from: bytes).ok else { throw APIError.invalidResponse }
    }

    func closeAlbum(accessToken: String, postId: String) async throws {
        struct Input: Encodable { let post_id: String }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/post/album/close", method: "POST", token: accessToken,
                                     body: encoder.encode(Input(post_id: postId)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func album(accessToken: String, postId: String, before: AlbumCursor?) async throws -> AlbumPage {
        var components = URLComponents()
        components.path = "/api/native/post/album"
        var items = [URLQueryItem(name: "id", value: postId)]
        if let before {
            items += [URLQueryItem(name: "before", value: before.created_at),
                      URLQueryItem(name: "item_id", value: before.item_id)]
        }
        components.queryItems = items
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(AlbumPage.self, from: data)
    }

    func searchPosts(accessToken: String, term: String, before: PostCursor?) async throws -> ProfilePostsPage {
        var components = URLComponents()
        components.path = "/api/native/search"
        var items = [URLQueryItem(name: "q", value: term)]
        if let before {
            items += [URLQueryItem(name: "before", value: before.created_at),
                      URLQueryItem(name: "post_id", value: before.post_id)]
        }
        components.queryItems = items
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(ProfilePostsPage.self, from: data)
    }

    func pollStatus(accessToken: String, postId: String) async throws -> PollStatus {
        let path = query("/api/native/post/poll", name: "id", value: postId)
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(PollStatus.self, from: data)
    }

    func voteInPoll(accessToken: String, postId: String, optionId: String) async throws {
        struct Input: Encodable { let post_id: String; let option_id: String }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/post/poll", method: "POST", token: accessToken,
                                     body: encoder.encode(Input(post_id: postId, option_id: optionId)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func postReaction(accessToken: String, postId: String) async throws -> PostReaction? {
        let path = query("/api/native/post/reaction", name: "id", value: postId)
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(PostReactionState.self, from: data).emoji
    }

    func setPostReaction(accessToken: String, postId: String, reaction: PostReaction?) async throws {
        struct Input: Encodable {
            let post_id: String
            let emoji: PostReaction?
            enum CodingKeys: String, CodingKey { case post_id, emoji }
            func encode(to encoder: Encoder) throws {
                var values = encoder.container(keyedBy: CodingKeys.self)
                try values.encode(post_id, forKey: .post_id)
                try values.encode(emoji, forKey: .emoji)
            }
        }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/post/reaction", method: "POST", token: accessToken,
                                     body: encoder.encode(Input(post_id: postId, emoji: reaction)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func savedPosts(accessToken: String, before: PostCursor?) async throws -> ProfilePostsPage {
        var path = "/api/native/saved"
        if let before {
            var components = URLComponents()
            components.path = path
            components.queryItems = [URLQueryItem(name: "before", value: before.created_at),
                                     URLQueryItem(name: "post_id", value: before.post_id)]
            path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        }
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(ProfilePostsPage.self, from: data)
    }

    func setBookmark(accessToken: String, postId: String, saved: Bool) async throws {
        struct Input: Encodable { let post_id: String; let saved: Bool }
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/saved", method: "POST", token: accessToken,
                                     body: encoder.encode(Input(post_id: postId, saved: saved)))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func postComments(accessToken: String, id: String, before: CommentCursor?) async throws -> PostCommentsPage {
        var components = URLComponents()
        components.path = "/api/native/post/comments"
        var items = [URLQueryItem(name: "id", value: id)]
        if let before {
            items += [URLQueryItem(name: "before", value: before.created_at),
                      URLQueryItem(name: "comment_id", value: before.comment_id)]
        }
        components.queryItems = items
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        return try decode(PostCommentsPage.self, from: await request(path: path, method: "GET", token: accessToken, body: nil))
    }

    func ownProfile(accessToken: String) async throws -> FeedProfile {
        try decode(FeedProfile.self, from: await request(path: "/api/native/profile", method: "GET", token: accessToken, body: nil))
    }

    func updateProfile(accessToken: String, text: ProfileText) async throws -> FeedProfile {
        try decode(FeedProfile.self, from: await request(path: "/api/native/profile", method: "POST", token: accessToken, body: encoder.encode(text.normalized)))
    }

    func profilePosts(accessToken: String, before: PostCursor?) async throws -> ProfilePostsPage {
        var components = URLComponents()
        components.path = "/api/profile/posts"
        if let before {
            components.queryItems = [
                URLQueryItem(name: "before", value: before.created_at),
                URLQueryItem(name: "post_id", value: before.post_id),
            ]
        }
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        let data = try await request(path: path, method: "GET", token: accessToken, body: nil)
        return try decode(ProfilePostsPage.self, from: data)
    }

    func stories(accessToken: String, before: PostCursor?) async throws -> NativeStoriesPage {
        var components = URLComponents()
        components.path = "/api/native/stories"
        if let before {
            components.queryItems = [URLQueryItem(name: "before", value: before.created_at),
                                     URLQueryItem(name: "post_id", value: before.post_id)]
        }
        let path = components.string!.replacingOccurrences(of: "+", with: "%2B")
        return try decode(NativeStoriesPage.self, from: await request(path: path, method: "GET", token: accessToken, body: nil))
    }

    func upload(accessToken: String, jpeg: Data) async throws -> UploadedMedia {
        let boundary = "SN-\(UUID().uuidString)"
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"photo.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        let data = try await request(path: "/api/native/upload", method: "POST", token: accessToken, body: body, contentType: "multipart/form-data; boundary=\(boundary)")
        return try decode(UploadedMedia.self, from: data)
    }

    func uploadVideo(accessToken: String, mp4: Data) async throws -> UploadedMedia {
        let boundary = "SN-\(UUID().uuidString)"
        var body = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"story.mp4\"\r\nContent-Type: video/mp4\r\n\r\n".utf8)
        body.append(mp4)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return try decode(UploadedMedia.self, from: await request(path: "/api/native/upload", method: "POST", token: accessToken,
            body: body, contentType: "multipart/form-data; boundary=\(boundary)"))
    }

    func validateStory(accessToken: String, id: String) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: query("/api/native/story", name: "story_id", value: id), method: "GET", token: accessToken, body: nil)
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }
    func viewStory(accessToken: String, id: String) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/story/view", method: "POST", token: accessToken,
                                    body: JSONSerialization.data(withJSONObject: ["story_id": id]))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func storyViewers(accessToken: String, id: String, before: PostCursor?) async throws -> StoryViewersPage {
        var url = URLComponents()
        url.path = "/api/native/story/viewers"
        url.queryItems = [URLQueryItem(name: "story_id", value: id)]
        if let before { url.queryItems! += [URLQueryItem(name: "before", value: before.created_at), URLQueryItem(name: "viewer_id", value: before.post_id)] }
        let data = try await request(path: url.string!.replacingOccurrences(of: "+", with: "%2B"), method: "GET", token: accessToken, body: nil)
        return try decode(StoryViewersPage.self, from: data)
    }

    func publishStory(accessToken: String, post: NewPost) async throws {
        struct Receipt: Decodable { let ok: Bool }
        let data = try await request(path: "/api/native/story", method: "POST", token: accessToken, body: encoder.encode(post))
        guard try decode(Receipt.self, from: data).ok else { throw APIError.invalidResponse }
    }

    func publish(accessToken: String, post: NewPost) async throws {
        _ = try await request(path: "/api/native/post", method: "POST", token: accessToken, body: encoder.encode(post))
    }

    private func query(_ path: String, name: String, value: String) -> String {
        var components = URLComponents()
        components.path = path
        components.queryItems = [URLQueryItem(name: name, value: value)]
        return components.string!.replacingOccurrences(of: "+", with: "%2B")
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }

    private func request(path: String, method: String, token: String?, body: Data?, contentType: String = "application/json") async throws -> Data {
        guard let url = URL(string: path, relativeTo: baseURL) else { throw APIError.transport }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpShouldHandleCookies = false
        request.timeoutInterval = 30
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            // Rete assente o timeout: ambiguo, non implica un rifiuto del server (R4).
            throw APIError.transport
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = try? decoder.decode(APIErrorBody.self, from: data)
            if http.statusCode == 401 {
                throw APIError.unauthorized(code: body?.code)
            }
            throw APIError.server(
                status: http.statusCode,
                message: body?.error ?? "Errore del server.",
                code: body?.code
            )
        }
        return data
    }
}
