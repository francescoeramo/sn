import Foundation

struct FeedProfile: Decodable, Identifiable, Sendable {
    let id: String
    let username: String
    let display_name: String
    let bio: String
}

struct FeedMedia: Decodable, Identifiable, Sendable {
    let id: String
    let media_path: String
    let media_type: String?
    let alt: String
    let position: Int
    var caption: String? = nil
}

struct FeedPost: Decodable, Identifiable, Sendable {
    let id: String
    let author_id: String
    let body: String
    let kind: String
    let media_path: String?
    let media_type: String?
    let alt: String
    let created_at: String
    let content_warning: String?
    let media: [FeedMedia]?
    let circle_links: [CirclePostLink]?
    var poll: FeedPoll? = nil
    var author: FeedProfile? = nil
    var collaboration: PostCollaboration? = nil

    var attachments: [FeedMedia] {
        if let media, !media.isEmpty { return media.sorted { $0.position < $1.position } }
        guard let media_path else { return [] }
        return [FeedMedia(id: id, media_path: media_path, media_type: media_type, alt: alt, position: 0)]
    }
    var date: Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: created_at) ?? ISO8601DateFormatter().date(from: created_at)
    }
}

struct FeedPage: Decodable, Sendable {
    let posts: [FeedPost]
    let nextCursor: String?
    var nextPostId: String? = nil
}

struct PostCursor: Codable, Equatable, Sendable {
    let created_at: String
    let post_id: String
}

struct ProfilePostsPage: Decodable, Sendable {
    let posts: [FeedPost]
    let nextCursor: PostCursor?
}

enum PostReaction: String, Codable, CaseIterable, Identifiable, Sendable {
    case heart = "❤️", laugh = "😂", agree = "👍", disagree = "👎"
    case angry = "😠", celebrate = "🎉", surprised = "😮", thanks = "🙏"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .heart: "heart.fill"
        case .agree: "hand.thumbsup.fill"
        case .disagree: "hand.thumbsdown.fill"
        case .celebrate: "party.popper.fill"
        case .thanks: "hands.clap.fill"
        case .laugh: "face.smiling.inverse"
        case .angry: "exclamationmark.circle.fill"
        case .surprised: "exclamationmark.bubble.fill"
        }
    }

    var label: String {
        switch self {
        case .heart: "Cuore"
        case .laugh: "Risata"
        case .agree: "Pollice su"
        case .disagree: "Pollice giù"
        case .angry: "Rabbia"
        case .celebrate: "Festa"
        case .surprised: "Sorpresa"
        case .thanks: "Grazie"
        }
    }
}

struct PostReactionState: Decodable, Sendable {
    let emoji: PostReaction?

    private enum CodingKeys: String, CodingKey { case emoji }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        emoji = try values.decode(PostReaction?.self, forKey: .emoji)
    }
}

struct PostComment: Decodable, Identifiable, Sendable {
    struct Parent: Decodable, Sendable {
        let id: String
        let body: String
    }

    var parent: Parent? = nil
    let id: String
    let author_id: String
    let body: String
    let created_at: String
}

struct CommentCursor: Decodable, Equatable, Sendable {
    let created_at: String
    let comment_id: String
}

struct PostCommentsPage: Decodable, Sendable {
    let comments: [PostComment]
    let nextCursor: CommentCursor?
}

struct UploadedMedia: Decodable, Sendable {
    let path: String
    let mime: String
}

struct NewPost: Encodable, Sendable {
    var body: String
    var media_path: String?
    var alt: String
    var content_warning: String = ""
    var kind = "post"
    var media: [PostMediaInput]? = nil
    var poll: PostPollInput? = nil
    var collaborators: [String]? = nil

    enum CodingKeys: String, CodingKey { case body, media_path, alt, content_warning, kind, media, poll, collaborators }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(body, forKey: .body)
        try values.encode(media_path, forKey: .media_path) // Required nullable field, including text-only posts.
        try values.encode(alt, forKey: .alt)
        try values.encode(content_warning, forKey: .content_warning)
        try values.encode(kind, forKey: .kind)
        try values.encodeIfPresent(media, forKey: .media)
        try values.encodeIfPresent(poll, forKey: .poll)
        try values.encodeIfPresent(collaborators, forKey: .collaborators)
    }
}

struct CirclePostLink: Decodable, Sendable {
    let post_id: String
}

struct FeedFollow: Decodable, Sendable {
    let follower_id: String
    let following_id: String
    let accepted: Bool
}

struct ProfileText: Codable, Equatable, Sendable {
    var display_name: String
    var bio: String
    var normalized: ProfileText {
        ProfileText(display_name: display_name.trimmingCharacters(in: .whitespacesAndNewlines),
                    bio: bio.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    var isValid: Bool {
        let value = normalized
        return !value.display_name.isEmpty && value.display_name.utf16.count <= 60 && value.bio.utf16.count <= 300
    }
}

struct PersonProfile: Decodable, Sendable {
    let id: String
    let username: String
    let display_name: String
    let bio: String
    let is_private: Bool
}

struct PostMediaInput: Encodable, Sendable {
    let media_path: String
    var media_type = "image/jpeg"
    let alt: String
    let caption: String
}
struct PostPollInput: Encodable, Sendable {
    let options: [String]
    let duration: Int?
    enum CodingKeys: String, CodingKey { case options, duration }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(options, forKey: .options)
        try values.encode(duration, forKey: .duration)
    }
}

struct DirectChatReadReceipt: Encodable, Hashable, Sendable {
    let id: String
    let revision: Int

    static func visible(frame: CGRect, viewport: CGRect) -> Bool {
        guard frame.width > 0, frame.height > 0, viewport.width > 0, viewport.height > 0 else { return false }
        let overlap = frame.intersection(viewport)
        guard !overlap.isNull else { return false }
        return overlap.width * overlap.height >= frame.width * min(frame.height, viewport.height) * 0.6
    }
}

enum DirectChatDelivery: Equatable {
    case sent, delivered, read

    init(deliveredAt: String?, readAt: String?) {
        self = readAt != nil ? .read : deliveredAt != nil ? .delivered : .sent
    }

    var label: String {
        switch self {
        case .sent: "Inviato"
        case .delivered: "Consegnato"
        case .read: "Letto"
        }
    }
}

struct NativeNotificationCursor: Decodable, Sendable {
    let created_at: String
    let id: String
}

struct NativeNotification: Decodable, Identifiable, Sendable {
    struct Actor: Decodable, Sendable {
        let id: String
        let display_name: String
        let username: String?
    }

    let id: String
    let kind: String
    var read: Bool
    let created_at: String
    let actor: Actor?
    let post: RelatedPost?

    let event: RelatedPost?
    let group: RelatedPost?

    struct RelatedPost: Decodable, Sendable { let id: String }

    var date: Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: created_at) ?? ISO8601DateFormatter().date(from: created_at)
    }
}

struct NativeNotificationsPage: Decodable, Sendable {
    let items: [NativeNotification]
    let nextCursor: NativeNotificationCursor?
}

struct NativeChatGroupEntry: Decodable, Identifiable, Sendable {
    let id: String
    let role: String?
    let group: Group?
    let inviter: AlbumPerson?

    struct Group: Decodable, Sendable { let name: String }
}

struct NativeChatGroupsPage: Decodable, Sendable {
    let items: [NativeChatGroupEntry]
    let nextCursor: String?
}

struct NativeCircle: Decodable, Identifiable, Sendable {
    let id: String
    let name: String
    let description: String
    let archived_at: String?
}

struct NativeCircleMembership: Decodable, Identifiable, Sendable {
    let circle_id: String
    let role: String
    let status: String
    let circle: NativeCircle?
    var id: String { circle_id }
}

struct NativeCirclesPage: Decodable, Sendable {
    let items: [NativeCircleMembership]
    let nextCursor: String?
}

struct PostCollaboration: Decodable, Sendable {
    let post_id: String
}

struct AlbumPerson: Decodable, Sendable {
    let username: String
    let display_name: String
    var name: String { display_name.isEmpty ? username : display_name }
}

struct AlbumInvitation: Decodable, Identifiable, Sendable {
    let post_id: String
    let inviter: AlbumPerson?
    let preview: String?
    var id: String { post_id }
}

struct AlbumCollaborator: Decodable, Identifiable, Sendable {
    let user_id: String
    let status: String
    let can_media: Bool
    let profile: AlbumPerson?
    var id: String { user_id }
}

struct AlbumPeoplePage<Item: Decodable & Sendable>: Decodable, Sendable {
    let items: [Item]
    let nextCursor: String?
}

struct AlbumCollaboratorChange: Encodable, Sendable {
    enum Action: String, Encodable, Sendable {
        case invite = "invite-collaborator"
        case remove = "remove-collaborator"
        case permissions = "set-collaborator-permission"
    }

    let type: Action
    let post_id: String
    let user_id: String
    var can_media: Bool? = nil
}

struct AlbumCursor: Decodable, Sendable {
    let created_at: String
    let item_id: String
}

struct AlbumItem: Decodable, Identifiable, Sendable {
    let id: String
    let media_path: String
    let caption: String
    var canRemove: Bool? = nil
}

struct AlbumPage: Decodable, Sendable {
    let closed: Bool
    var canClose: Bool? = nil
    var canManage: Bool? = nil
    var canContribute: Bool? = nil
    let items: [AlbumItem]
    let nextCursor: AlbumCursor?
}

struct PollStatus: Decodable, Sendable {
    let closed: Bool
    let selected: String?
    let results: [Result]

    struct Result: Decodable, Sendable {
        let option_id: String
        let votes: Int
    }

    var canVote: Bool { !closed && selected == nil }

    func percentage(for optionId: String) -> Int {
        let total = results.reduce(0.0) { $0 + Double($1.votes) }
        guard total > 0 else { return 0 }
        let votes = results.first { $0.option_id == optionId }?.votes ?? 0
        return Int((100 * Double(votes) / total).rounded())
    }
}

struct FeedPoll: Decodable, Sendable {
    let post_id: String
    let closes_at: String?
    let options: [Option]
    struct Option: Decodable, Identifiable, Sendable {
        let id: String
        let body: String
        let position: Int
    }
}

struct NativeContactsPage: Decodable, Sendable {
    let items: [FeedProfile]
    let nextCursor: String?
}

struct NativeBlocksPage: Decodable, Sendable {
    let items: [String]
    let nextCursor: String?
}

enum NativeShareDestination: String, Codable, Hashable, Sendable {
    case chat, circle
}

struct NativeShareInput: Encodable, Sendable {
    let target_type: String
    let target_id: String
    let destination_type: NativeShareDestination
    let destination_id: String
    let note: String
}

struct NativeSharedItem: Decodable, Identifiable, Sendable {
    let id: String
    let user_id: String
    let target_type: String
    let post_id: String
    let comment_id: String?
    let note: String
}

struct NativeSharesPage: Decodable, Sendable {
    let items: [NativeSharedItem]
    let nextCursor: PostCursor?
}

struct NativeEvent: Decodable, Sendable {
    let title: String
    let description: String
    let location: String
    let starts_at: String
    let ends_at: String?
    let cancelled_at: String?
}
