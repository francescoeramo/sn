import Combine
import Foundation

/// Coordina sessione nativa, rinnovo single-flight (R3) ed epoch di logout (R6).
/// Le operazioni di login/MFA non vengono mai ritentate automaticamente (R4).
@MainActor
final class AuthCoordinator: ObservableObject {
    enum State: Equatable {
        case loading
        case signedOut
        case mfaRequired(factorId: String)
        case signedIn(me: Me?)
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var offline = false
    @Published var lastErrorMessage: String?
    @Published private(set) var isProbing = false
    @Published private(set) var isAuthenticating = false
    @Published private(set) var sessionStorageNeedsRetry = false
    @Published private(set) var lastVerifiedAt: Date?

    @Published private(set) var feed: [FeedPost] = []
    @Published private(set) var mutualContactIds: Set<String> = []
    @Published private(set) var profiles: [FeedProfile] = []
    @Published private(set) var nextCursor: String?
    private var nextPostId: String?
    @Published private(set) var feedGeneration = 0
    private var feedRefreshPending = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var connectionGeneration = 0
    @Published private(set) var profilePosts: [FeedPost] = []
    @Published private(set) var profileNextCursor: PostCursor?
    @Published private(set) var isLoadingProfile = false
    @Published private(set) var profileHasLoaded = false
    @Published private(set) var profileError: String?
    @Published private(set) var profileGeneration = 0
    private var profileRefreshPending = false
    @Published private(set) var stories: [NativeStory] = []
    @Published private(set) var storiesCursor: PostCursor?
    @Published private(set) var storiesHaveLoaded = false
    @Published private(set) var isLoadingStories = false
    @Published private(set) var storiesError: String?
    private var storiesRefreshPending = false
    private var viewAttempts: Set<String> = []
    private var pendingViewed: Set<String> = []
    func validateStory(id: String) async throws {
        let requestEpoch = epoch
        do { try await read { [api] token in try await api.validateStory(accessToken: token, id: id) } }
        catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            handleFeedError(error)
            throw error
        }
    }
    func invalidateStory(_ story: NativeStory) {
        stories.removeAll { $0.id == story.id }
        pendingViewed.remove(story.id)
        if let path = story.attachment?.media_path {
            mediaRevisions[path, default: 0] += 1
            imageTasks[path]?.cancel()
            imageTasks.removeValue(forKey: path)
            imageCache.removeObject(forKey: path as NSString)
        }
    }
    func ownsStory(_ story: NativeStory) -> Bool { story.author_id == currentUserId }
    func recordStoryView(_ story: NativeStory) async -> String? {
        guard story.isActive(at: Date()), !ownsStory(story), !story.viewed,
              viewAttempts.insert(story.id).inserted else { return nil }
        do {
            try await write { [api] token in try await api.viewStory(accessToken: token, id: story.id) }
            pendingViewed.insert(story.id)
            return nil
        } catch is CancellationError { return nil }
        catch { return "Visualizzazione non confermata. Non verrà reinviata automaticamente." }
    }
    func finishStoryPlayback() {
        stories = stories.map { story in
            var copy = story
            if pendingViewed.contains(story.id) { copy.viewed = true }
            return copy
        }.enumerated().sorted {
            if $0.element.viewed != $1.element.viewed { return !$0.element.viewed }
            return $0.offset < $1.offset
        }.map(\.element)
        pendingViewed.removeAll()
    }
    func loadStoryViewers(id: String, cursor: PostCursor?) async throws -> StoryViewersPage {
        let requestEpoch = epoch
        do {
            return try await read { [api] token in try await api.storyViewers(accessToken: token, id: id, before: cursor) }
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            handleFeedError(error)
            throw error
        }
    }
    func uploadStoryVideo(data: Data, uploaded: String?) async throws -> String {
        if let uploaded { return uploaded }
        return try await write { [api] token in try await api.uploadVideo(accessToken: token, mp4: data).path }
    }
    private var storiesGeneration = 0
    private let imageCache: NSCache<NSString, NSData> = {
        let cache = NSCache<NSString, NSData>()
        cache.totalCostLimit = 16 * 1024 * 1024
        cache.countLimit = 24
        return cache
    }()
    private var mediaRevisions: [String: Int] = [:]
    private var imageTasks: [String: Task<Data, Error>] = [:]
    private var followedIds: Set<String> = []
    private var relationshipDeniedIds: Set<String> = []
    private(set) var currentUserId: String?
    private var circlePostIds: Set<String> = []

    var regularPosts: [FeedPost] { feed.filter { $0.kind == "post" && !circlePostIds.contains($0.id) && ($0.circle_links?.isEmpty ?? true) } }

    var homePosts: [FeedPost] { regularPosts.filter { !relationshipDeniedIds.contains($0.author_id) && ($0.author_id == currentUserId || followedIds.contains($0.author_id)) } }

    private let api: APIClientProtocol
    private let store: TokenStore
    private let defaults: UserDefaults
    private var tokens: TokenPair?
    private var pendingMfaFactorId: String?
    private var refreshTask: Task<TokenPair, Error>?
    /// R6: incrementato a ogni transizione di sessione. Un refresh che completa dopo non rientra.
    private var epoch = 0
    private let meKey = "sn.me"

    init(api: APIClientProtocol, store: TokenStore, defaults: UserDefaults = .standard) {
        self.api = api
        self.store = store
        self.defaults = defaults
    }

    // MARK: - Avvio

    func restore() async {
        guard let stored = store.load() else {
            cachedMe = nil
            state = .signedOut
            return
        }
        let restoreEpoch = epoch
        tokens = stored
        if let factorId = stored.pendingMfaFactorId {
            pendingMfaFactorId = factorId
            offline = false
            state = .mfaRequired(factorId: factorId)
            return
        }
        if stored.isExpired() {
            do {
                _ = try await performRefresh(expectedEpoch: restoreEpoch)
            } catch let error as APIError {
                guard restoreEpoch == epoch else { return }
                if error.isDefinitiveSessionFailure {
                    resetToSignedOut()
                    return
                }
                markOffline(error)
                return
            } catch is CancellationError {
                // Logout ha invalidato l'epoch durante il rinnovo: nessun rientro.
                return
            } catch {
                guard restoreEpoch == epoch else { return }
                offline = true
                state = .signedIn(me: cachedMe)
                return
            }
        }
        guard restoreEpoch == epoch else { return }
        await probe()
    }

    // MARK: - Login / MFA

    func login(email: String, password: String) async {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let requestEpoch = epoch
        lastErrorMessage = nil
        do {
            let response = try await api.login(email: email, password: password)
            guard let pair = response.tokenPair() else { throw APIError.invalidResponse }
            guard requestEpoch == epoch else {
                // A completed login may have created a server session after local logout.
                try? await api.logout(accessToken: pair.accessToken)
                return
            }
            if response.mfaRequired == true, let factorId = response.factorId {
                tokens = pair
                pendingMfaFactorId = factorId
                persist(pair)
                state = .mfaRequired(factorId: factorId)
                return
            }
            commit(pair)
            await probe()
        } catch let error as APIError {
            guard requestEpoch == epoch else { return }
            lastErrorMessage = ErrorMessages.message(for: error)
        } catch {
            guard requestEpoch == epoch else { return }
            lastErrorMessage = ErrorMessages.message(for: .transport)
        }
    }

    func verifyMfa(code: String) async {
        guard !isAuthenticating else { return }
        guard let code = MfaCode.normalized(code) else {
            lastErrorMessage = ErrorMessages.message(for: .server(status: 400, message: "", code: "mfa_invalid"))
            return
        }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let requestEpoch = epoch
        lastErrorMessage = nil
        guard let factorId = pendingMfaFactorId, tokens != nil else {
            state = .signedOut
            return
        }
        do {
            let accessToken = try await validAccessToken()
            guard requestEpoch == epoch else { return }
            let pair = try await api.verifyMfa(accessToken: accessToken, factorId: factorId, code: code)
            guard requestEpoch == epoch else {
                try? await api.logout(accessToken: pair.accessToken)
                return
            }
            commit(pair)
            pendingMfaFactorId = nil
            await probe()
        } catch let error as APIError {
            guard requestEpoch == epoch else { return }
            if error.isDefinitiveSessionFailure { resetToSignedOut() }
            lastErrorMessage = ErrorMessages.message(for: error)
        } catch {
            guard requestEpoch == epoch else { return }
            lastErrorMessage = ErrorMessages.message(for: .transport)
        }
    }

    // MARK: - Logout (F2, F4, R6)

    func logout() async {
        let pending = refreshTask
        refreshTask = nil
        epoch += 1
        // F4: uscita locale immediata, anche se il rinnovo è ancora sospeso.
        var revocationToken = tokens?.accessToken
        tokens = nil
        pendingMfaFactorId = nil
        store.clear()
        sessionStorageNeedsRetry = false
        offline = false
        lastErrorMessage = nil
        clearFeed()
        state = .signedOut
        // F2: attende la rotazione solo per revocare sul server la sessione più recente.
        if let pending {
            let refreshed = try? await pending.value
            if let pair = refreshed {
                revocationToken = pair.accessToken
            }
        }
        if let revocationToken {
            try? await api.logout(accessToken: revocationToken)
        }
    }

    // MARK: - Chiamata protetta (prova di sessione)

    /// R4: solo una lettura idempotente può fare refresh + un retry.
    func probe() async {
        guard !isProbing, !isLoadingMore else { return }
        guard tokens != nil else {
            state = .signedOut
            return
        }
        let probeEpoch = epoch
        let requestGeneration = feedGeneration
        isProbing = true
        lastVerifiedAt = nil
        defer {
            if probeEpoch == epoch {
                isProbing = false
                resumePendingFeedRefresh()
            }
        }
        do {
            let bootstrap = try await bootstrapWithRefresh()
            guard probeEpoch == epoch else { return }
            guard requestGeneration == feedGeneration else {
                feedRefreshPending = true
                return
            }
            currentUserId = bootstrap.userId
            followedIds = Set(bootstrap.follows.filter { $0.follower_id == bootstrap.userId && $0.accepted }.map(\.following_id))
            circlePostIds = Set(bootstrap.circlePosts.map(\.post_id))
            feed = bootstrap.posts.filter { !relationshipDeniedIds.contains($0.author_id) }
            mutualContactIds = Set(bootstrap.follows.filter {
                $0.following_id == bootstrap.userId && $0.accepted && followedIds.contains($0.follower_id)
            }.map(\.follower_id)).subtracting(relationshipDeniedIds)
            profiles = bootstrap.profiles
            nextCursor = bootstrap.nextCursor
            nextPostId = bootstrap.nextPostId ?? bootstrap.posts.last?.id
            cachedMe = bootstrap.me
            connectionRecovered()
            lastErrorMessage = nil
            lastVerifiedAt = Date()
            state = .signedIn(me: bootstrap.me)
        } catch let error as APIError {
            guard probeEpoch == epoch else { return }
            if error.isDefinitiveSessionFailure {
                resetToSignedOut()
            } else {
                guard requestGeneration == feedGeneration else { feedRefreshPending = true; return }
                markOffline(error)
            }
        } catch is CancellationError {
            // R6: un rinnovo che completa dopo il logout non deve riattivare l'utente.
            return
        } catch {
            guard probeEpoch == epoch else { return }
            guard requestGeneration == feedGeneration else { feedRefreshPending = true; return }
            offline = true
            lastErrorMessage = ErrorMessages.message(for: .transport)
            state = .signedIn(me: cachedMe)
        }
    }

    func loadMore() async {
        guard !isLoadingMore, !isProbing, let cursor = nextCursor else { return }
        let requestEpoch = epoch
        isLoadingMore = true
        let requestGeneration = feedGeneration
        let postId = nextPostId
        defer {
            if requestEpoch == epoch {
                isLoadingMore = false
                resumePendingFeedRefresh()
            }
        }
        do {
            let page = try await read { [api] token in
                try await api.posts(accessToken: token, before: cursor, postId: postId)
            }
            guard requestEpoch == epoch else { return }
            guard requestGeneration == feedGeneration else {
                feedRefreshPending = true
                return
            }
            var known = Set(feed.map(\.id))
            feed.append(contentsOf: page.posts.filter { !relationshipDeniedIds.contains($0.author_id) && known.insert($0.id).inserted })
            nextCursor = page.nextCursor
            nextPostId = page.nextPostId ?? page.posts.last?.id
            connectionRecovered()
            lastErrorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            guard requestEpoch == epoch else { return }
            if (error as? APIError)?.isDefinitiveSessionFailure == true {
                handleFeedError(error)
                return
            }
            guard requestGeneration == feedGeneration else { feedRefreshPending = true; return }
            handleFeedError(error)
        }
    }

    /// Own archive has an independent cursor; it never consumes the home feed window.
    func loadProfile(refresh: Bool = false) async {
        guard tokens != nil else { return }
        if isLoadingProfile {
            if refresh { profileRefreshPending = true }
            return
        }
        guard refresh || !profileHasLoaded || profileNextCursor != nil else { return }
        let replacing = refresh || !profileHasLoaded
        let cursor = replacing ? nil : profileNextCursor
        let requestEpoch = epoch
        let requestGeneration = profileGeneration
        isLoadingProfile = true
        defer {
            if requestEpoch == epoch {
                isLoadingProfile = false
                if profileRefreshPending {
                    profileRefreshPending = false
                    Task { await self.loadProfile(refresh: true) }
                }
            }
        }
        do {
            let page = try await read { [api] token in
                try await api.profilePosts(accessToken: token, before: cursor)
            }
            guard requestEpoch == epoch else { return }
            guard requestGeneration == profileGeneration else {
                profileRefreshPending = true
                return
            }
            var known = replacing ? Set<String>() : Set(profilePosts.map(\.id))
            let additions = page.posts.filter { known.insert($0.id).inserted }
            profilePosts = replacing ? additions : profilePosts + additions
            profileNextCursor = page.nextCursor
            profileHasLoaded = true
            profileError = nil
            connectionRecovered()
            lastErrorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            guard requestEpoch == epoch else { return }
            // A superseded read must not overwrite the successful publication's state.
            // Definitive session failures still take priority over a queued refresh.
            if (error as? APIError)?.isDefinitiveSessionFailure != true,
               requestGeneration != profileGeneration {
                profileRefreshPending = true
                return
            }
            profileError = ErrorMessages.message(for: (error as? APIError) ?? .transport)
            handleFeedError(error)
        }
    }

    func loadStories(refresh: Bool = false) async {
        guard tokens != nil else { return }
        if isLoadingStories {
            if refresh { storiesRefreshPending = true }
            return
        }
        guard refresh || !storiesHaveLoaded || storiesCursor != nil else { return }
        let replacing = refresh || !storiesHaveLoaded
        let cursor = replacing ? nil : storiesCursor
        let requestEpoch = epoch
        let generation = storiesGeneration
        isLoadingStories = true
        defer {
            if requestEpoch == epoch {
                isLoadingStories = false
                if storiesRefreshPending {
                    storiesRefreshPending = false
                    Task { await self.loadStories(refresh: true) }
                }
            }
        }
        do {
            let page = try await read { [api] token in
                try await api.stories(accessToken: token, before: cursor)
            }
            guard requestEpoch == epoch else { return }
            guard generation == storiesGeneration else {
                storiesRefreshPending = true
                return
            }
            var known = replacing ? Set<String>() : Set(stories.map(\.id))
            let now = Date()
            let additions = page.stories.filter { !relationshipDeniedIds.contains($0.author_id) && $0.isActive(at: now) && known.insert($0.id).inserted }
            stories = replacing ? additions : stories.filter { $0.isActive(at: now) } + additions
            storiesCursor = page.nextCursor
            storiesHaveLoaded = true
            storiesError = nil
            connectionRecovered()
        } catch is CancellationError {
            return
        } catch {
            guard requestEpoch == epoch else { return }
            if (error as? APIError)?.isDefinitiveSessionFailure != true,
               generation != storiesGeneration {
                storiesRefreshPending = true
                return
            }
            storiesError = ErrorMessages.message(for: (error as? APIError) ?? .transport)
            handleFeedError(error)
        }
    }

    @Published private(set) var avatarGeneration = 0
    private var avatarKeys: Set<String> = []

    func avatar(id: String) async throws -> Data {
        guard !relationshipDeniedIds.contains(id) else { throw CancellationError() }
        let key = "avatar:" + id
        avatarKeys.insert(key)
        return try await cachedImage(path: key) { [api] token in
            try await api.avatar(accessToken: token, id: id)
        }
    }

    func updateAvatar(jpeg: Data?) async throws {
        let requestEpoch = epoch
        defer { if requestEpoch == epoch { invalidateOwnAvatar() } }
        try await write { [api] token in try await api.updateAvatar(accessToken: token, jpeg: jpeg) }
    }

    private func invalidateOwnAvatar() {
        guard let currentUserId else { return }
        let path = "avatar:" + currentUserId
        mediaRevisions[path, default: 0] += 1
        imageTasks.removeValue(forKey: path)?.cancel()
        imageCache.removeObject(forKey: path as NSString)
        avatarGeneration += 1
    }

    func refreshAvatars() {
        for path in avatarKeys {
            mediaRevisions[path, default: 0] += 1
            imageTasks.removeValue(forKey: path)?.cancel()
            imageCache.removeObject(forKey: path as NSString)
        }
        avatarKeys.removeAll()
        avatarGeneration += 1
    }

    /// Private media are reused only in memory for this session, never on disk.
    func image(path: String) async throws -> Data {
        try await cachedImage(path: path) { [api] token in
            try await api.media(accessToken: token, path: path)
        }
    }

    private func cachedImage(path: String, fetch: @escaping @Sendable (String) async throws -> Data) async throws -> Data {
        guard tokens != nil else { throw APIError.unauthorized(code: "session_invalid") }
        if let cached = imageCache.object(forKey: path as NSString) {
            return cached as Data // A cache hit is not evidence of recovered connectivity.
        }
        let requestEpoch = epoch
        let revision = mediaRevisions[path, default: 0]
        let task: Task<Data, Error>
        if let pending = imageTasks[path] {
            task = pending
        } else {
            task = Task { [weak self] in
                guard let self else { throw CancellationError() }
                return try await self.read(fetch)
            }
            imageTasks[path] = task
        }
        do {
            let data = try await task.value
            guard requestEpoch == epoch, revision == mediaRevisions[path, default: 0] else { throw CancellationError() }
            imageTasks[path] = nil
            imageCache.setObject(data as NSData, forKey: path as NSString, cost: data.count)
            connectionRecovered()
            return data
        } catch {
            guard requestEpoch == epoch, revision == mediaRevisions[path, default: 0] else { throw CancellationError() }
            imageTasks[path] = nil
            if let apiError = error as? APIError,
               apiError.isConnectivityFailure || apiError.isDefinitiveSessionFailure {
                handleFeedError(apiError)
            }
            throw error
        }
    }

    /// Retry only a read while the foreground view owns this cancellable task.
    /// A usable network path alone does not prove the SN server is reachable.
    func recoverConnection() async {
        let recoveryEpoch = epoch
        var delay: UInt64 = 3
        while offline && tokens != nil && recoveryEpoch == epoch && !Task.isCancelled {
            do { try await Task.sleep(nanoseconds: delay * 1_000_000_000) }
            catch { return }
            guard recoveryEpoch == epoch, !Task.isCancelled else { return }
            await probe()
            delay = min(delay * 2, 30)
        }
    }

    private func connectionRecovered() {
        if offline {
            offline = false
            lastErrorMessage = nil
            connectionGeneration += 1
        }
    }

    /// Writes are never automatically retried: a lost response may already have committed.
    func uploadPhoto(jpeg: Data?, uploaded: String?) async throws -> String? {
        var path = uploaded
        if path == nil, let jpeg {
            let result = try await write { [api] token in
                try await api.upload(accessToken: token, jpeg: jpeg)
            }
            path = result.path
        }
        return path
    }

    func relationship(id: String) async throws -> Relationship {
        let requestEpoch = epoch
        do {
            let result = try await read { [api] token in try await api.relationship(accessToken: token, id: id) }
            guard result.target_id == id else { throw APIError.invalidResponse }
            if !changingRelationships.contains(id), relationshipDeniedIds.remove(id) != nil {
                invalidateRelationshipContent(id: id)
                await probe()
                guard requestEpoch == epoch else { throw CancellationError() }
            }
            connectionRecovered()
            return result
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    func followRequests(before: String?) async throws -> FollowRequestsPage {
        let requestEpoch = epoch
        do {
            let page = try await read { [api] token in try await api.followRequests(accessToken: token, before: before) }
            guard page.requests.allSatisfy({ $0.follower_id == $0.profile.id }) else { throw APIError.invalidResponse }
            connectionRecovered()
            return page
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    private var changingRelationships: Set<String> = []
    func changeRelationship(id: String, action: RelationshipAction) async throws {
        guard id != currentUserId, !changingRelationships.contains(id) else {
            throw APIError.server(status: 409, message: "Attendi il completamento della relazione.", code: nil)
        }
        let requestEpoch = epoch
        changingRelationships.insert(id)
        defer { if requestEpoch == epoch { changingRelationships.remove(id) } }
        // Revoking access removes local snapshots before any network result can be ambiguous.
        if action == .unfollow || action == .block {
            relationshipDeniedIds.insert(id)
            invalidateRelationshipContent(id: id)
        }
        do {
            try await write { [api] token in
                try await api.changeRelationship(accessToken: token, change: RelationshipChange(target_id: id, action: action))
            }
            relationshipDeniedIds.remove(id)
            invalidateRelationshipContent(id: id)
            if isProbing || isLoadingMore { feedRefreshPending = true }
            else { await probe() }
            guard requestEpoch == epoch else { throw CancellationError() }
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            invalidateRelationshipContent(id: id)
            throw error
        }
    }

    private func invalidateRelationshipContent(id: String) {
        feedGeneration += 1
        storiesGeneration += 1
        followedIds.remove(id)
        mutualContactIds.remove(id)
        feed.removeAll { $0.author_id == id }
        for story in stories.filter({ $0.author_id == id }) { invalidateStory(story) }
        stories.removeAll { $0.author_id == id }
        // Shared media are private RAM only; deny late in-flight cache writes too.
        for path in Set(mediaRevisions.keys).union(imageTasks.keys) { mediaRevisions[path, default: 0] += 1 }
        imageTasks.values.forEach { $0.cancel() }
        imageTasks.removeAll()
        imageCache.removeAllObjects()
    }

    func person(id: String) async throws -> PersonProfile {
        let requestEpoch = epoch
        let generation = feedGeneration
        guard !relationshipDeniedIds.contains(id) else { throw CancellationError() }
        do {
            let profile = try await read { [api] token in try await api.person(accessToken: token, id: id) }
            guard generation == feedGeneration, !relationshipDeniedIds.contains(id) else { throw CancellationError() }
            guard profile.id == id else { throw APIError.invalidResponse }
            connectionRecovered()
            return profile
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    func personPosts(id: String, before: PostCursor?) async throws -> ProfilePostsPage {
        let requestEpoch = epoch
        let generation = feedGeneration
        guard !relationshipDeniedIds.contains(id) else { throw CancellationError() }
        do {
            let page = try await read { [api] token in try await api.personPosts(accessToken: token, id: id, before: before) }
            guard generation == feedGeneration, !relationshipDeniedIds.contains(id) else { throw CancellationError() }
            guard page.posts.allSatisfy({ $0.author_id == id && $0.kind == "post" }) else { throw APIError.invalidResponse }
            connectionRecovered()
            return page
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    func readChatMessages(other: String, receipts: [DirectChatReadReceipt]) async throws {
        guard mutualContactIds.contains(other) else { throw CancellationError() }
        try await write { [api] token in
            try await api.readChatMessages(accessToken: token, other: other, receipts: receipts)
        }
    }

    func chatThread(other: String, before: PostCursor?) async throws -> Data {
        guard mutualContactIds.contains(other) else { throw CancellationError() }
        let generation = feedGeneration
        let data = try await read { [api] token in
            try await api.chatThread(accessToken: token, other: other, before: before)
        }
        guard generation == feedGeneration, mutualContactIds.contains(other) else { throw CancellationError() }
        try Task.checkCancellation()
        return data
    }

    func setChatTemporary(other: String, ttl: Int) async throws {
        guard mutualContactIds.contains(other) else { throw CancellationError() }
        try await write { [api] token in
            try await api.setChatTemporary(accessToken: token, other: other, ttl: ttl)
        }
    }

    func deleteChatMessage(other: String, id: String, everyone: Bool) async throws {
        guard mutualContactIds.contains(other) else { throw CancellationError() }
        try await write { [api] token in
            try await api.deleteChatMessage(accessToken: token, other: other, id: id, everyone: everyone)
        }
    }

    func uploadChatAttachment(other: String, ciphertext: Data) async throws -> UploadedMedia {
        guard mutualContactIds.contains(other) else { throw CancellationError() }
        return try await write { [api] token in
            try await api.uploadChatAttachment(accessToken: token, ciphertext: ciphertext)
        }
    }

    func sendChatText(other: String, encryptedMessage: Data) async throws {
        guard mutualContactIds.contains(other) else { throw CancellationError() }
        try await write { [api] token in
            try await api.sendChatText(accessToken: token, encryptedMessage: encryptedMessage)
        }
    }

    func registerChatDevice(publicDevice: Data, userID: String) async throws {
        guard userID == currentUserId else { throw CancellationError() }
        try await write { [api] token in try await api.registerChatDevice(accessToken: token, publicDevice: publicDevice) }
    }

    func mentionPreference() async throws -> Bool {
        try await read { [api] token in try await api.mentionPreference(accessToken: token) }
    }

    func setMentionPreference(enabled: Bool) async throws {
        try await write { [api] token in
            try await api.setMentionPreference(accessToken: token, enabled: enabled)
        }
    }

    func postDetail(id: String) async throws -> FeedPost {
        let generation = feedGeneration
        let post = try await read { [api] token in try await api.postDetail(accessToken: token, id: id) }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return post
    }

    func shareContacts(after: String?) async throws -> NativeContactsPage {
        try await read { [api] token in try await api.shareContacts(accessToken: token, after: after) }
    }

    func blocks(after: String?) async throws -> NativeBlocksPage {
        try await read { [api] token in try await api.blocks(accessToken: token, after: after) }
    }

    func chatGroup(id: String) async throws -> NativeChatGroupEntry.Group {
        try await read { [api] token in try await api.chatGroup(accessToken: token, id: id) }
    }

    func event(id: String) async throws -> NativeEvent {
        try await read { [api] token in try await api.event(accessToken: token, id: id) }
    }

    func sharedItems(destination: NativeShareDestination, id: String, before: PostCursor?) async throws -> NativeSharesPage {
        let generation = feedGeneration
        let page = try await read { [api] token in
            try await api.sharedItems(accessToken: token, destination: destination, id: id, before: before)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        return page
    }

    func share(_ input: NativeShareInput) async throws {
        try await write { [api] token in try await api.share(accessToken: token, input: input) }
    }

    func notifications(before: NativeNotificationCursor?) async throws -> NativeNotificationsPage {
        let generation = feedGeneration
        let page = try await read { [api] token in
            try await api.notifications(accessToken: token, before: before)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return page
    }

    func markNotificationRead(id: String) async throws {
        try await write { [api] token in
            try await api.markNotificationRead(accessToken: token, id: id)
        }
    }

    func chatGroups(invites: Bool, after: String?) async throws -> NativeChatGroupsPage {
        let generation = feedGeneration
        let page = try await read { [api] token in try await api.chatGroups(accessToken: token, invites: invites, after: after) }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return page
    }

    func createChatGroup(name: String) async throws {
        try await write { [api] token in try await api.createChatGroup(accessToken: token, name: name) }
    }

    func respondToChatGroup(id: String, accept: Bool) async throws {
        try await write { [api] token in try await api.respondToChatGroup(accessToken: token, id: id, accept: accept) }
    }

    func circles(after: String?) async throws -> NativeCirclesPage {
        let generation = feedGeneration
        let page = try await read { [api] token in try await api.circles(accessToken: token, after: after) }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return page
    }

    func circlePosts(id: String, before: PostCursor?) async throws -> ProfilePostsPage {
        let generation = feedGeneration
        let page = try await read { [api] token in try await api.circlePosts(accessToken: token, id: id, before: before) }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return ProfilePostsPage(posts: page.posts.filter {
            $0.kind == "post" && !relationshipDeniedIds.contains($0.author_id)
        }, nextCursor: page.nextCursor)
    }

    func respondToCircle(id: String, accept: Bool) async throws {
        try await write { [api] token in try await api.respondToCircle(accessToken: token, id: id, accept: accept) }
    }

    func albumInvitations(before: String?) async throws -> AlbumPeoplePage<AlbumInvitation> {
        let generation = feedGeneration
        let page = try await read { [api] token in try await api.albumInvitations(accessToken: token, before: before) }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return page
    }

    func respondToAlbumInvitation(postId: String, accept: Bool) async throws {
        try await write { [api] token in
            try await api.respondToAlbumInvitation(accessToken: token, postId: postId, accept: accept)
        }
    }

    func albumCollaborators(postId: String, after: String?) async throws -> AlbumPeoplePage<AlbumCollaborator> {
        let generation = feedGeneration
        let page = try await read { [api] token in
            try await api.albumCollaborators(accessToken: token, postId: postId, after: after)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        return page
    }

    func changeAlbumCollaborator(_ change: AlbumCollaboratorChange) async throws {
        try await write { [api] token in try await api.changeAlbumCollaborator(accessToken: token, change: change) }
    }

    func addAlbumItem(post: FeedPost, path: String, caption: String) async throws {
        guard !relationshipDeniedIds.contains(post.author_id) else { throw CancellationError() }
        try await write { [api] token in
            try await api.addAlbumItem(accessToken: token, postId: post.id, path: path, caption: caption)
        }
    }

    func removeAlbumItem(id: String) async throws {
        try await write { [api] token in
            try await api.removeAlbumItem(accessToken: token, itemId: id)
        }
    }

    @Published private(set) var closingAlbumIds: Set<String> = []

    func closeAlbum(post: FeedPost) async throws {
        guard post.author_id == currentUserId,
              closingAlbumIds.insert(post.id).inserted else { throw CancellationError() }
        let requestEpoch = epoch
        defer { if requestEpoch == epoch { closingAlbumIds.remove(post.id) } }
        try await write { [api] token in
            try await api.closeAlbum(accessToken: token, postId: post.id)
        }
    }

    func album(post: FeedPost, before: AlbumCursor?) async throws -> AlbumPage {
        let generation = feedGeneration
        guard !relationshipDeniedIds.contains(post.author_id) else { throw CancellationError() }
        let page = try await read { [api] token in
            try await api.album(accessToken: token, postId: post.id, before: before)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        connectionRecovered()
        return page
    }

    func searchPosts(term: String, before: PostCursor?) async throws -> ProfilePostsPage {
        let generation = feedGeneration
        let page = try await read { [api] token in
            try await api.searchPosts(accessToken: token, term: term, before: before)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        connectionRecovered()
        return ProfilePostsPage(posts: page.posts.filter {
            $0.kind == "post" && !relationshipDeniedIds.contains($0.author_id)
        }, nextCursor: page.nextCursor)
    }

    @Published private(set) var votingPollIds: Set<String> = []

    func pollStatus(post: FeedPost) async throws -> PollStatus {
        let generation = feedGeneration
        guard !relationshipDeniedIds.contains(post.author_id) else { throw CancellationError() }
        let result = try await read { [api] token in
            try await api.pollStatus(accessToken: token, postId: post.id)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        connectionRecovered()
        return result
    }

    func voteInPoll(post: FeedPost, optionId: String) async throws {
        guard !relationshipDeniedIds.contains(post.author_id),
              votingPollIds.insert(post.id).inserted else { throw CancellationError() }
        let requestEpoch = epoch
        defer { if requestEpoch == epoch { votingPollIds.remove(post.id) } }
        try await write { [api] token in
            try await api.voteInPoll(accessToken: token, postId: post.id, optionId: optionId)
        }
    }

    @Published private(set) var updatingReactions: Set<String> = []

    func postReaction(post: FeedPost) async throws -> PostReaction? {
        let generation = feedGeneration
        guard !relationshipDeniedIds.contains(post.author_id) else { throw CancellationError() }
        let result = try await read { [api] token in
            try await api.postReaction(accessToken: token, postId: post.id)
        }
        guard generation == feedGeneration else { throw CancellationError() }
        try Task.checkCancellation()
        connectionRecovered()
        return result
    }

    func setPostReaction(post: FeedPost, reaction: PostReaction?) async throws {
        guard !relationshipDeniedIds.contains(post.author_id),
              updatingReactions.insert(post.id).inserted else { throw CancellationError() }
        let requestEpoch = epoch
        defer { if requestEpoch == epoch { updatingReactions.remove(post.id) } }
        try await write { [api] token in
            try await api.setPostReaction(accessToken: token, postId: post.id, reaction: reaction)
        }
    }

    @Published private(set) var updatingBookmarks: Set<String> = []
    @Published private(set) var confirmedBookmarks: Set<String> = []

    func savedPosts(before: PostCursor?) async throws -> ProfilePostsPage {
        let requestEpoch = epoch
        let generation = feedGeneration
        do {
            let page = try await read { [api] token in
                try await api.savedPosts(accessToken: token, before: before)
            }
            guard requestEpoch == epoch, generation == feedGeneration else { throw CancellationError() }
            try Task.checkCancellation()
            connectionRecovered()
            return ProfilePostsPage(posts: page.posts.filter {
                $0.kind == "post" && !relationshipDeniedIds.contains($0.author_id)
            }, nextCursor: page.nextCursor)
        } catch {
            guard requestEpoch == epoch, generation == feedGeneration else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    func setBookmark(post: FeedPost, saved: Bool) async throws {
        guard (!saved || !relationshipDeniedIds.contains(post.author_id)),
              updatingBookmarks.insert(post.id).inserted else { throw CancellationError() }
        let requestEpoch = epoch
        defer { if requestEpoch == epoch { updatingBookmarks.remove(post.id) } }
        try await write { [api] token in
            try await api.setBookmark(accessToken: token, postId: post.id, saved: saved)
        }
        if saved { confirmedBookmarks.insert(post.id) }
        else { confirmedBookmarks.remove(post.id) }
    }

    @Published private(set) var publishingCommentIds: Set<String> = []
    @Published private(set) var uncertainCommentIds: Set<String> = []

    func publishComment(post: FeedPost, text: String, parentId: String? = nil) async throws {
        guard !relationshipDeniedIds.contains(post.author_id),
              !uncertainCommentIds.contains(post.id),
              publishingCommentIds.insert(post.id).inserted else { throw CancellationError() }
        let requestEpoch = epoch
        defer { if requestEpoch == epoch { publishingCommentIds.remove(post.id) } }
        do {
            try await write { [api] token in
                try await api.publishComment(accessToken: token, postId: post.id, text: text, parentId: parentId)
            }
        } catch {
            if requestEpoch == epoch, (error as? APIError)?.mayHaveCommitted == true {
                uncertainCommentIds.insert(post.id)
            }
            throw error
        }
    }

    func postComments(post: FeedPost, before: CommentCursor?) async throws -> PostCommentsPage {
        let requestEpoch = epoch
        let generation = feedGeneration
        guard !relationshipDeniedIds.contains(post.author_id) else { throw CancellationError() }
        let resolvingUncertainty = before == nil && uncertainCommentIds.contains(post.id)
        do {
            let page = try await read { [api] token in
                try await api.postComments(accessToken: token, id: post.id, before: before)
            }
            guard requestEpoch == epoch, generation == feedGeneration else { throw CancellationError() }
            try Task.checkCancellation()
            if resolvingUncertainty { uncertainCommentIds.remove(post.id) }
            connectionRecovered()
            return page
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    func ownProfile() async throws -> FeedProfile {
        let requestEpoch = epoch
        let generation = feedGeneration
        do {
            let profile = try await read { [api] token in try await api.ownProfile(accessToken: token) }
            guard generation == feedGeneration else { throw CancellationError() }
            try applyOwnProfile(profile)
            connectionRecovered()
            return profile
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            if !(error is CancellationError) { handleFeedError(error) }
            throw error
        }
    }

    private var savingProfile = false
    func updateProfile(_ text: ProfileText) async throws {
        guard text.isValid, !savingProfile else { throw APIError.server(status: 400, message: "Controlla nome e biografia.", code: nil) }
        let requestEpoch = epoch
        savingProfile = true
        defer { if requestEpoch == epoch { savingProfile = false } }
        let updated = try await write { [api] token in try await api.updateProfile(accessToken: token, text: text.normalized) }
        guard ProfileText(display_name: updated.display_name, bio: updated.bio).isValid else { throw APIError.invalidResponse }
        try applyOwnProfile(updated)
    }

    private func applyOwnProfile(_ updated: FeedProfile) throws {
        guard updated.id == currentUserId,
              updated.display_name.utf16.count <= 60, updated.bio.utf16.count <= 300 else { throw APIError.invalidResponse }
        // A bootstrap started before this write must not restore the old name/bio.
        feedGeneration += 1
        profiles.removeAll { $0.id == updated.id }
        profiles.append(updated)
        let me = Me(id: updated.id, username: updated.username, displayName: updated.display_name)
        cachedMe = me
        state = .signedIn(me: me)
    }

    func sendPost(body: String, alt: String, path: String?, contentWarning: String = "", media: [PostMediaInput]? = nil,
                  poll: PostPollInput? = nil, collaborators: [String]? = nil) async throws {
        let post = NewPost(body: body, media_path: path, alt: alt, content_warning: contentWarning,
                           media: media, poll: poll, collaborators: collaborators)
        try await write { [api] token in
            try await api.publish(accessToken: token, post: post)
        }
        profileGeneration += 1
        feedGeneration += 1
        if isProbing || isLoadingMore { feedRefreshPending = true }
    }

    func sendStory(body: String, alt: String, path: String, contentWarning: String = "") async throws {
        let post = NewPost(body: body, media_path: path, alt: alt,
                           content_warning: contentWarning, kind: "story")
        try await write { [api] token in
            try await api.publishStory(accessToken: token, post: post)
        }
        storiesGeneration += 1
        await loadStories(refresh: true)
    }

    private func resumePendingFeedRefresh() {
        guard feedRefreshPending, !isProbing, !isLoadingMore, tokens != nil else { return }
        feedRefreshPending = false
        Task { await self.probe() }
    }

    /// Proactive refresh is allowed before sending, but a write is attempted only once.
    private func write<T: Sendable>(_ operation: @Sendable (String) async throws -> T) async throws -> T {
        let requestEpoch = epoch
        do {
            let token = try await validAccessToken()
            guard requestEpoch == epoch else { throw CancellationError() }
            try Task.checkCancellation()
            let result = try await operation(token)
            guard requestEpoch == epoch else { throw CancellationError() }
            connectionRecovered()
            lastErrorMessage = nil
            return result
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            guard requestEpoch == epoch else { throw CancellationError() }
            handleFeedError(error)
            throw error
        }
    }

    private func read<T: Sendable>(_ operation: @Sendable (String) async throws -> T) async throws -> T {
        let requestEpoch = epoch
        do {
            let token = try await validAccessToken()
            guard requestEpoch == epoch else { throw CancellationError() }
            try Task.checkCancellation()
            let result = try await operation(token)
            guard requestEpoch == epoch else { throw CancellationError() }
            return result
        } catch let error as APIError where error.isUnauthorized {
            try Task.checkCancellation()
            let pair = try await performRefresh(expectedEpoch: requestEpoch)
            // Cancelling one reader must not cancel the refresh shared by the session,
            // but it must prevent that reader from issuing its follow-up request.
            try Task.checkCancellation()
            let result = try await operation(pair.accessToken)
            guard requestEpoch == epoch else { throw CancellationError() }
            return result
        }
    }

    private func handleFeedError(_ error: Error) {
        if let error = error as? APIError {
            if error.isDefinitiveSessionFailure { resetToSignedOut() }
            lastErrorMessage = ErrorMessages.message(for: error)
            offline = error.isConnectivityFailure
        } else {
            lastErrorMessage = ErrorMessages.message(for: .transport)
        }
    }

    private func clearFeed() {
        avatarKeys.removeAll()
        isProbing = false
        isLoadingMore = false
        feedRefreshPending = false
        imageTasks.values.forEach { $0.cancel() }
        imageTasks.removeAll()
        mediaRevisions.removeAll()
        imageCache.removeAllObjects()
        feed = []
        circlePostIds = []
        followedIds = []
        relationshipDeniedIds = []
        currentUserId = nil
        savingProfile = false
        changingRelationships = []
        closingAlbumIds = []
        votingPollIds = []
        updatingReactions = []
        updatingBookmarks = []
        confirmedBookmarks = []
        publishingCommentIds = []
        uncertainCommentIds = []
        profiles = []
        mutualContactIds = []
        nextCursor = nil
        nextPostId = nil
        profilePosts = []
        profileNextCursor = nil
        profileHasLoaded = false
        profileError = nil
        isLoadingProfile = false
        profileRefreshPending = false
        stories = []
        viewAttempts.removeAll()
        pendingViewed.removeAll()
        storiesCursor = nil
        storiesHaveLoaded = false
        isLoadingStories = false
        storiesError = nil
        storiesRefreshPending = false
        cachedMe = nil
        lastVerifiedAt = nil
    }

    // MARK: - Interno

    private func bootstrapWithRefresh() async throws -> Bootstrap {
        try await read { [api] token in
            try await api.bootstrap(accessToken: token)
        }
    }

    private func validAccessToken() async throws -> String {
        guard let current = tokens else {
            throw APIError.unauthorized(code: "session_invalid")
        }
        if current.isExpired() {
            return try await performRefresh(expectedEpoch: epoch).accessToken
        }
        return current.accessToken
    }

    /// Single-flight: una sola richiesta di rinnovo in volo; i chiamanti attendono la stessa Task.
    private func performRefresh(expectedEpoch: Int) async throws -> TokenPair {
        guard expectedEpoch == epoch else { throw CancellationError() }
        if let inFlight = refreshTask {
            let pair = try await inFlight.value
            guard expectedEpoch == epoch else { throw CancellationError() }
            return pair
        }
        guard let current = tokens else {
            throw APIError.unauthorized(code: "session_invalid")
        }
        let task = Task<TokenPair, Error> { [api] in
            try await api.refresh(refreshToken: current.refreshToken)
        }
        refreshTask = task
        do {
            var pair = try await task.value
            guard expectedEpoch == epoch else { throw CancellationError() }
            refreshTask = nil
            pair.pendingMfaFactorId = tokens?.pendingMfaFactorId
            tokens = pair
            persist(pair)
            return pair
        } catch {
            // An old session must not clear the refresh owned by a later login.
            if expectedEpoch == epoch { refreshTask = nil }
            throw error
        }
    }

    /// Retry only the current in-memory pair; no auth request or token rotation.
    func retrySessionStorage() {
        guard sessionStorageNeedsRetry, let tokens else { return }
        persist(tokens)
    }

    private func persist(_ pair: TokenPair) {
        do {
            try store.save(pair)
            sessionStorageNeedsRetry = false
        } catch {
            sessionStorageNeedsRetry = true
        }
    }

    private func commit(_ pair: TokenPair) {
        epoch += 1
        var verified = pair
        verified.pendingMfaFactorId = nil
        tokens = verified
        persist(verified)
    }

    private func resetToSignedOut() {
        epoch += 1
        refreshTask = nil
        tokens = nil
        pendingMfaFactorId = nil
        store.clear()
        sessionStorageNeedsRetry = false
        clearFeed()
        offline = false
        state = .signedOut
    }

    private func markOffline(_ error: APIError) {
        // F5: sessione conservata, connessione assente. Nessun logout.
        offline = error.isConnectivityFailure
        lastErrorMessage = ErrorMessages.message(for: error)
        state = .signedIn(me: cachedMe)
    }

    private var cachedMe: Me? {
        get {
            guard let data = defaults.data(forKey: meKey) else { return nil }
            return try? JSONDecoder().decode(Me.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: meKey)
            } else {
                defaults.removeObject(forKey: meKey)
            }
        }
    }
}
