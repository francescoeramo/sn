import Foundation

protocol APIClientProtocol: Sendable {
    func login(email: String, password: String) async throws -> LoginResponse
    func refresh(refreshToken: String) async throws -> TokenPair
    func verifyMfa(accessToken: String, factorId: String, code: String) async throws -> TokenPair
    func logout(accessToken: String) async throws
    func bootstrap(accessToken: String) async throws -> Bootstrap
    func posts(accessToken: String, before: String, postId: String?) async throws -> FeedPage
    func relationship(accessToken: String, id: String) async throws -> Relationship
    func changeRelationship(accessToken: String, change: RelationshipChange) async throws
    func followRequests(accessToken: String, before: String?) async throws -> FollowRequestsPage
    func person(accessToken: String, id: String) async throws -> PersonProfile
    func personPosts(accessToken: String, id: String, before: PostCursor?) async throws -> ProfilePostsPage
    func publishComment(accessToken: String, postId: String, text: String, parentId: String?) async throws
    func readChatMessages(accessToken: String, other: String, receipts: [DirectChatReadReceipt]) async throws
    func chatThread(accessToken: String, other: String, before: PostCursor?) async throws -> Data
    func setChatTemporary(accessToken: String, other: String, ttl: Int) async throws
    func deleteChatMessage(accessToken: String, other: String, id: String, everyone: Bool) async throws
    func uploadChatAttachment(accessToken: String, ciphertext: Data) async throws -> UploadedMedia
    func sendChatText(accessToken: String, encryptedMessage: Data) async throws
    func registerChatDevice(accessToken: String, publicDevice: Data) async throws
    func mentionPreference(accessToken: String) async throws -> Bool
    func setMentionPreference(accessToken: String, enabled: Bool) async throws
    func postDetail(accessToken: String, id: String) async throws -> FeedPost
    func shareContacts(accessToken: String, after: String?) async throws -> NativeContactsPage
    func blocks(accessToken: String, after: String?) async throws -> NativeBlocksPage
    func chatGroup(accessToken: String, id: String) async throws -> NativeChatGroupEntry.Group
    func event(accessToken: String, id: String) async throws -> NativeEvent
    func sharedItems(accessToken: String, destination: NativeShareDestination, id: String, before: PostCursor?) async throws -> NativeSharesPage
    func share(accessToken: String, input: NativeShareInput) async throws
    func notifications(accessToken: String, before: NativeNotificationCursor?) async throws -> NativeNotificationsPage
    func markNotificationRead(accessToken: String, id: String) async throws
    func chatGroups(accessToken: String, invites: Bool, after: String?) async throws -> NativeChatGroupsPage
    func createChatGroup(accessToken: String, name: String) async throws
    func respondToChatGroup(accessToken: String, id: String, accept: Bool) async throws
    func circles(accessToken: String, after: String?) async throws -> NativeCirclesPage
    func circlePosts(accessToken: String, id: String, before: PostCursor?) async throws -> ProfilePostsPage
    func respondToCircle(accessToken: String, id: String, accept: Bool) async throws
    func albumInvitations(accessToken: String, before: String?) async throws -> AlbumPeoplePage<AlbumInvitation>
    func respondToAlbumInvitation(accessToken: String, postId: String, accept: Bool) async throws
    func albumCollaborators(accessToken: String, postId: String, after: String?) async throws -> AlbumPeoplePage<AlbumCollaborator>
    func changeAlbumCollaborator(accessToken: String, change: AlbumCollaboratorChange) async throws
    func addAlbumItem(accessToken: String, postId: String, path: String, caption: String) async throws
    func removeAlbumItem(accessToken: String, itemId: String) async throws
    func closeAlbum(accessToken: String, postId: String) async throws
    func album(accessToken: String, postId: String, before: AlbumCursor?) async throws -> AlbumPage
    func searchPosts(accessToken: String, term: String, before: PostCursor?) async throws -> ProfilePostsPage
    func pollStatus(accessToken: String, postId: String) async throws -> PollStatus
    func voteInPoll(accessToken: String, postId: String, optionId: String) async throws
    func postReaction(accessToken: String, postId: String) async throws -> PostReaction?
    func setPostReaction(accessToken: String, postId: String, reaction: PostReaction?) async throws
    func savedPosts(accessToken: String, before: PostCursor?) async throws -> ProfilePostsPage
    func setBookmark(accessToken: String, postId: String, saved: Bool) async throws
    func postComments(accessToken: String, id: String, before: CommentCursor?) async throws -> PostCommentsPage
    func ownProfile(accessToken: String) async throws -> FeedProfile
    func updateProfile(accessToken: String, text: ProfileText) async throws -> FeedProfile
    func profilePosts(accessToken: String, before: PostCursor?) async throws -> ProfilePostsPage
    func stories(accessToken: String, before: PostCursor?) async throws -> NativeStoriesPage
    func avatar(accessToken: String, id: String) async throws -> Data
    func updateAvatar(accessToken: String, jpeg: Data?) async throws
    func media(accessToken: String, path: String) async throws -> Data
    func upload(accessToken: String, jpeg: Data) async throws -> UploadedMedia
    func uploadVideo(accessToken: String, mp4: Data) async throws -> UploadedMedia
    func validateStory(accessToken: String, id: String) async throws
    func viewStory(accessToken: String, id: String) async throws
    func storyViewers(accessToken: String, id: String, before: PostCursor?) async throws -> StoryViewersPage
    func publishStory(accessToken: String, post: NewPost) async throws
    func publish(accessToken: String, post: NewPost) async throws
}

