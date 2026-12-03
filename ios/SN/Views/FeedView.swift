import SwiftUI
import UIKit
import ImageIO

private enum ComposerPresentation: String, Identifiable {
    case post, story
    var id: String { rawValue }
}

enum ProfileRoute: Hashable { case requests, saved, albumInvitations, circles, chatGroups, notifications, blockedAccounts, person(String) }

struct FeedView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var coordinator: AuthCoordinator
    let me: Me?
    @State private var feedPath: [String] = []
    @State private var profilePath: [ProfileRoute] = []
    @State private var editingProfile = false
    @State private var editingAvatar = false
    @State private var tabAvatar: UIImage?
    @State private var composing: ComposerPresentation?
    @State private var storySelection: StorySelection?

    var body: some View {
        TabView {
            NavigationStack(path: $feedPath) {
                List {
                    if coordinator.sessionStorageNeedsRetry {
                        Section { SessionStorageNotice() }
                    }
                    if let message = coordinator.lastErrorMessage {
                        Section {
                            Text(message).foregroundStyle(.primary)
                            Button("Riprova") { Task { await coordinator.probe() } }
                        }
                    }
                    StoriesSection(onCompose: { composing = .story }, onSelect: { storySelection = $0 })
                        .listRowBackground(SNAppearance.paper)
                    if coordinator.homePosts.isEmpty {
                        ContentUnavailableView {
                            Label(coordinator.offline ? "Connessione assente" : "Il tuo feed è ancora vuoto", systemImage: coordinator.offline ? "cable.connector.slash" : "text.bubble")
                        } description: {
                            Text(coordinator.offline ? "La sessione è conservata. Controlla la connessione e riprova." : "Qui troverai i post condivisi con te. Puoi iniziare scrivendone uno.")
                        }
                    }
                    ForEach(coordinator.homePosts) { post in
                        PostRow(post: post, author: coordinator.profiles.first { $0.id == post.author_id })
                            .listRowInsets(EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20))
                            .listRowBackground(SNAppearance.paper)
                    }
                    if coordinator.nextCursor != nil {
                        Button {
                            Task { await coordinator.loadMore() }
                        } label: {
                            HStack {
                                Text("Carica i post precedenti")
                                if coordinator.isLoadingMore { ProgressView() }
                            }
                        }
                        .disabled(coordinator.isLoadingMore || coordinator.isProbing)
                    } else if !coordinator.homePosts.isEmpty {
                        Label("Sei in pari", systemImage: "checkmark")
                            .foregroundStyle(.primary)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(SNAppearance.paper)
                .toolbarBackground(SNAppearance.paper, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .refreshable {
                    coordinator.refreshAvatars()
                    await coordinator.probe()
                    await coordinator.loadStories(refresh: true)
                }
                .navigationDestination(for: String.self) { PersonProfileView(id: $0) }
                .navigationTitle("SN")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        Text("SN")
                            .font(.system(.title2, design: .serif).weight(.bold))
                            .accessibilityAddTraits(.isHeader)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        NavigationLink { PostSearchView() } label: {
                            Text("Cerca")
                        }.accessibilityLabel("Cerca post")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Nuovo post", systemImage: "square.and.pencil") { composing = .post }
                    }
                }
                .sheet(item: $composing) { ComposePostView(isStory: $0 == .story) }
            }
            .tabItem { Image(systemName: "house").accessibilityLabel("Feed") }
            NavigationStack(path: $profilePath) {
                List {
                    if coordinator.sessionStorageNeedsRetry {
                        Section { SessionStorageNotice() }
                    }
                    Section {
                        if let id = me?.id { ProfileAvatar(id: id, size: 64) }
                        Text(me?.displayName ?? me?.username ?? "Il tuo profilo").font(.title2.bold())
                        if let me { Text("@\(me.username)").foregroundStyle(.primary) }
                        if let bio = coordinator.profiles.first(where: { $0.id == me?.id })?.bio, !bio.isEmpty {
                            Text(bio)
                        }
                    }
                    Section {
                        NavigationLink("Notifiche", value: ProfileRoute.notifications)
                        NavigationLink("Account bloccati", value: ProfileRoute.blockedAccounts)
                        NavigationLink("Richieste di follow", value: ProfileRoute.requests)
                        NavigationLink("Salvati", value: ProfileRoute.saved)
                        NavigationLink("Inviti agli album", value: ProfileRoute.albumInvitations)
                        NavigationLink("Cerchie", value: ProfileRoute.circles)
                        NavigationLink("Gruppi chat", value: ProfileRoute.chatGroups)
                        if let id = me?.id {
                            NavigationLink("Messaggi") { ChatDeviceSetupView(userID: id) }
                        }
                        Button("Foto profilo") { editingAvatar = true }
                    }
                    Section {
                        if let message = coordinator.profileError {
                            Text(message).foregroundStyle(.primary)
                            Button("Riprova") {
                                Task { await coordinator.loadProfile(refresh: true) }
                            }.disabled(coordinator.isLoadingProfile)
                        }
                        if !coordinator.profileHasLoaded && coordinator.isLoadingProfile {
                            ProgressView("Caricamento dei tuoi post…")
                        } else if coordinator.profileHasLoaded && coordinator.profilePosts.isEmpty {
                            Text("Non hai ancora pubblicato post.").foregroundStyle(.primary)
                        }
                        ForEach(coordinator.profilePosts) { post in
                            PostRow(post: post, author: nil)
                        }
                        if coordinator.profileNextCursor != nil {
                            Button {
                                Task { await coordinator.loadProfile() }
                            } label: {
                                HStack {
                                    Text("Carica i post precedenti")
                                    if coordinator.isLoadingProfile { ProgressView() }
                                }
                            }.disabled(coordinator.isLoadingProfile)
                        } else if coordinator.profileHasLoaded && !coordinator.profilePosts.isEmpty {
                            Label("Hai caricato tutti i tuoi post", systemImage: "checkmark")
                                .foregroundStyle(.primary)
                        }
                    } header: {
                        Text("I tuoi post").foregroundStyle(Color(uiColor: .label))
                    }
                    Section {
                        NavigationLink("Sessione e accesso") { SessionView(me: me) }
                    }
                }
                .refreshable { await coordinator.loadProfile(refresh: true) }
                .task(id: "\(coordinator.profileGeneration)-\(coordinator.connectionGeneration)") {
                    await coordinator.loadProfile(refresh: true)
                }
                .navigationDestination(for: ProfileRoute.self) { route in
                    switch route {
                    case .notifications: NotificationsView()
                    case .blockedAccounts: BlockedAccountsView()
                    case .requests: FollowRequestsView()
                    case .saved: SavedPostsView()
                    case .albumInvitations: AlbumInvitationsView()
                    case .circles: CircleDirectoryView()
                    case .chatGroups: ChatGroupDirectoryView()
                    case .person(let id): PersonProfileView(id: id)
                    }
                }
                .navigationTitle("Profilo")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Modifica profilo", systemImage: "pencil") { editingProfile = true }
                    }
                }
                .sheet(isPresented: $editingProfile) { EditProfileView() }
                .sheet(isPresented: $editingAvatar) {
                    if let id = me?.id { ProfileAvatarEditor(id: id) }
                }
            }
            .tabItem {
                if let tabAvatar {
                    Image(uiImage: tabAvatar).renderingMode(.original).accessibilityLabel("Profilo")
                } else {
                    Image(systemName: "person.crop.circle").accessibilityLabel("Profilo")
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { coordinator.refreshAvatars() }
        }
        .task(id: "\(me?.id ?? "")-\(coordinator.avatarGeneration)-\(coordinator.connectionGeneration)") {
            tabAvatar = nil
            guard let id = me?.id, let bytes = try? await coordinator.avatar(id: id),
                  !Task.isCancelled, let image = PhotoPreparation.thumbnail(data: bytes, maxPixelSize: 192)
            else { return }
            tabAvatar = circularTabAvatar(image)
        }
        .sheet(item: $storySelection, onDismiss: { coordinator.finishStoryPlayback() }) { selected in
            StoryPlayer(stories: selected.stories, selectedId: selected.selectedId)
        }
    }
}

struct PostRow: View {
    let post: FeedPost
    let author: FeedProfile?
    var onRemoveBookmark: (() -> Void)? = nil
    var showCommentsOnOpen = false
    @EnvironmentObject private var coordinator: AuthCoordinator
    @State private var revealed = false
    @State private var showingComments = false
    @State private var showingShare = false
    @State private var showingAlbum = false
    @State private var showingReaction = false
    @State private var reaction: PostReaction?

    private var contentVisible: Bool { post.content_warning?.isEmpty != false || revealed }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let author {
                NavigationLink(value: author.id) {
                    HStack(spacing: 10) {
                        ProfileAvatar(id: author.id, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(author.display_name.isEmpty ? author.username : author.display_name).font(.headline)
                            Text("@\(author.username)").font(.subheadline)
                        }
                    }
                    .foregroundStyle(.primary)
                    .frame(minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .accessibilityHint("Apre il profilo dell’autore.")
            }
            if let date = post.date {
                Text(date, format: .dateTime.day().month(.abbreviated).hour().minute())
                    .font(.caption).foregroundStyle(.primary)
            }
            if let warning = post.content_warning, !warning.isEmpty {
                Text(warning).font(.headline)
                Button { revealed.toggle() } label: {
                    Text(revealed ? "Nascondi contenuto" : "Mostra contenuto")
                        .frame(minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityHint(revealed ? "Nasconde testo e foto del post." : "Mostra testo e foto del post.")
            }
            if contentVisible {
                if !post.body.isEmpty { Text(post.body).textSelection(.enabled) }
                if let poll = post.poll {
                    PostPollView(post: post, poll: poll)
                }
                if !post.attachments.isEmpty {
                    PostAttachmentsView(attachments: post.attachments)
                }
            }
            if post.kind == "post" {
                HStack(spacing: 8) {
                    if contentVisible {
                        Button { showingComments.toggle() } label: {
                            PostActionIcon(symbol: showingComments ? "bubble.fill" : "bubble")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(showingComments ? "Nascondi commenti" : "Mostra commenti")
                        .accessibilityIdentifier("post-comments")
                        .disabled(coordinator.publishingCommentIds.contains(post.id))

                        Button { showingReaction.toggle() } label: {
                            PostActionIcon(symbol: reaction?.symbol ?? "face.smiling")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(reaction.map { "Reazione privata: \($0.label)" } ?? "Reazione privata")
                        .accessibilityIdentifier("post-reaction")
                        .disabled(coordinator.updatingReactions.contains(post.id))

                        if post.collaboration?.post_id == post.id {
                            Button { showingAlbum = true } label: {
                                PostActionIcon(symbol: "photo.on.rectangle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Album condiviso")
                            .accessibilityIdentifier("post-album")
                        }
                        Button { showingShare = true } label: {
                            PostActionIcon(symbol: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Condividi post")
                    }
                    Spacer(minLength: 0)
                    BookmarkButton(post: post, onRemove: onRemoveBookmark)
                }
                if contentVisible && showingComments {
                    PostCommentsList(post: post).id(coordinator.feedGeneration)
                }
                if contentVisible && showingReaction {
                    PostReactionPicker(post: post, reaction: $reaction).id(coordinator.feedGeneration)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $showingShare) {
            ShareComposer(post: post, commentID: nil)
        }
        .sheet(isPresented: $showingAlbum) {
            NavigationStack {
                PostAlbumView(post: post)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fine") { showingAlbum = false }
                        }
                    }
            }
            #if DEBUG
            .safeAreaInset(edge: .top) {
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
                    Text("Collaudo M3 · dati locali").font(.caption2)
                }
            }
            #endif
        }
        .onAppear { if showCommentsOnOpen { showingComments = true } }
        .onChange(of: post.content_warning) { _, _ in revealed = false }
        .onChange(of: contentVisible) { _, visible in
            if !visible {
                showingComments = false
                showingReaction = false
                reaction = nil
            }
        }
        .onChange(of: coordinator.feedGeneration) { _, _ in reaction = nil }
    }
}

private struct PostActionIcon: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.body.weight(.medium))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

private struct PostReactionPicker: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    @Binding var reaction: PostReaction?
    @State private var loaded = false
    @State private var error: String?
    @State private var request = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if scenePhase == .active {
                if loaded {
                    Menu {
                        ForEach(PostReaction.allCases) { choice in
                            Button { Task { await update(choice) } } label: {
                                Label(choice.label, systemImage: choice.symbol)
                            }
                        }
                        if reaction != nil {
                            Button("Rimuovi reazione", role: .destructive) { Task { await update(nil) } }
                        }
                    } label: {
                        PostActionIcon(symbol: "ellipsis.circle")
                            .accessibilityLabel("Scegli reazione")
                    }
                    .buttonStyle(.borderless)
                    .disabled(coordinator.updatingReactions.contains(post.id))
                } else if error == nil {
                    ProgressView("Caricamento reazione…")
                }
                if let error {
                    Text(error).font(.footnote)
                    if !loaded {
                        Button("Rileggi reazione") { reload() }.buttonStyle(.borderless)
                    }
                }
            }
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                reaction = try await coordinator.postReaction(post: post)
                loaded = true
            } catch {
                guard !Task.isCancelled else { return }
                self.error = "Reazione non disponibile."
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
    }

    private func update(_ choice: PostReaction?) async {
        error = nil
        do {
            try await coordinator.setPostReaction(post: post, reaction: choice)
            reaction = choice
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            reaction = nil
            loaded = false
            self.error = "Esito incerto. Rileggi la reazione."
        } catch {
            self.error = "Non riesco ad aggiornare la reazione."
        }
    }

    private func reload() {
        reaction = nil
        loaded = false
        error = nil
        request += 1
    }
}

private struct BookmarkButton: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let post: FeedPost
    let onRemove: (() -> Void)?
    @State private var message: String?

    var body: some View {
        let saving = coordinator.updatingBookmarks.contains(post.id)
        let remove = onRemove != nil
        Button {
            Task {
                message = nil
                do {
                    try await coordinator.setBookmark(post: post, saved: !remove)
                    if remove { onRemove?() }
                    message = nil
                } catch is CancellationError {
                    return
                } catch let error as APIError where error.mayHaveCommitted {
                    message = "Esito incerto. Controlla la raccolta Salvati."
                } catch {
                    message = "Non riesco ad aggiornare i salvati."
                }
            }
        } label: {
            PostActionIcon(symbol: remove ? "bookmark.slash" :
                            coordinator.confirmedBookmarks.contains(post.id) ? "bookmark.fill" : "bookmark")
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(remove ? "Rimuovi dai salvati" :
                            coordinator.confirmedBookmarks.contains(post.id) ? "Post salvato" : "Salva post")
        .accessibilityIdentifier("post-bookmark")
        .disabled(saving)
        if let message { Text(message).font(.footnote) }
    }
}

private struct SavedPostsView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator

    var body: some View {
        SavedPostsList().id(coordinator.feedGeneration)
            .navigationTitle("Salvati")
            .navigationDestination(for: String.self) { PersonProfileView(id: $0) }
    }
}

private struct SavedPostsList: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var posts: [FeedPost] = []
    @State private var cursor: PostCursor?
    @State private var loaded = false
    @State private var failed = false
    @State private var request = 0

    var body: some View {
        List {
            if scenePhase == .active {
                ForEach(posts) { post in
                    PostRow(post: post, author: coordinator.profiles.first { $0.id == post.author_id }) {
                        posts.removeAll { $0.id == post.id }
                        reload()
                    }
                }
                if failed {
                    Text("Salvati non disponibili.")
                    Button("Riprova") { reload() }
                } else if !loaded {
                    ProgressView("Caricamento dei salvati…")
                } else if cursor != nil {
                    Button("Carica altri salvati") {
                        loaded = false
                        request += 1
                    }
                } else if posts.isEmpty {
                    Text("Non hai ancora salvato post.")
                }
            }
        }
        .task(id: request) {
            guard scenePhase == .active else { return }
            do {
                let page = try await coordinator.savedPosts(before: cursor)
                try Task.checkCancellation()
                let existing = Set(posts.map(\.id))
                posts.append(contentsOf: page.posts.filter { !existing.contains($0.id) })
                cursor = page.nextCursor
                loaded = true
            } catch {
                guard !Task.isCancelled else { return }
                posts = []
                cursor = nil
                failed = true
            }
        }
        .onChange(of: scenePhase) { _, _ in reload() }
        .toolbar {
            Button("Aggiorna salvati", systemImage: "arrow.clockwise") { reload() }
        }
    }

    private func reload() {
        posts = []
        cursor = nil
        loaded = false
        failed = false
        request += 1
    }
}

private struct PostCommentsList: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    @State private var comments: [PostComment] = []
    @State private var replyToID: String?
    @State private var sharingComment: PostComment?
    @FocusState private var composerFocused: Bool
    @State private var cursor: CommentCursor?
    @State private var loaded = false
    @State private var error = false
    @State private var request = 0
    @State private var draft = ""
    @State private var sendError: String?
    @State private var uncertain = false

    private var sending: Bool { coordinator.publishingCommentIds.contains(post.id) }
    private var text: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var replyTarget: PostComment? { comments.first { $0.id == replyToID } }

    var body: some View {
        if scenePhase == .active {
            ForEach(comments) { comment in
                VStack(alignment: .leading, spacing: 4) {
                    if let author = coordinator.profiles.first(where: { $0.id == comment.author_id }) {
                        Text(author.display_name.isEmpty ? author.username : author.display_name).font(.headline)
                    }
                    if let parent = comment.parent {
                        Text("In risposta a: \(parent.body)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Text(comment.body).textSelection(.enabled)
                    Button("Rispondi") {
                        replyToID = comment.id
                        composerFocused = true
                    }
                        .buttonStyle(.borderless)
                        .accessibilityHint("Rispondi a questo commento.")
                        .disabled(sending || !loaded)
                    Button("Condividi commento") { sharingComment = comment }
                        .buttonStyle(.borderless)
                        .disabled(sending || !loaded)
                }
            }
            if error {
                Text("Commenti non disponibili.")
                Button("Riprova") { request += 1 }.buttonStyle(.borderless)
            } else if !loaded {
                ProgressView("Caricamento commenti…")
            } else if comments.isEmpty {
                Text("Nessun commento.")
            } else if cursor != nil {
                Button("Carica altri commenti") {
                    loaded = false
                    request += 1
                }
                .buttonStyle(.borderless)
                .disabled(sending)
            }
            if loaded {
                if replyToID != nil {
                    if let replyTarget {
                        Text("In risposta a: \(replyTarget.body)").font(.footnote).lineLimit(2)
                    } else {
                        Text("Il commento a cui stai rispondendo non è nell’elenco corrente.").font(.footnote)
                    }
                    Button("Annulla risposta") { replyToID = nil }
                        .buttonStyle(.borderless)
                        .disabled(sending)
                }
                TextField(replyToID == nil ? "Scrivi un commento" : "Scrivi una risposta", text: $draft, axis: .vertical)
                    .focused($composerFocused)
                    .disabled(sending)
                if text.utf16.count > 1000 {
                    Text("Usa al massimo 1000 caratteri.").font(.footnote)
                }
                Button(replyToID == nil ? "Invia commento" : "Invia risposta") {
                    Task { await publish() }
                }
                    .buttonStyle(.borderless)
                    .disabled(sending || coordinator.uncertainCommentIds.contains(post.id)
                              || (replyToID != nil && replyTarget == nil)
                              || text.isEmpty || text.utf16.count > 1000)
            }
            if sending { ProgressView("Invio del commento…") }
            if let sendError { Text(sendError).font(.footnote) }
            if coordinator.uncertainCommentIds.contains(post.id) {
                Button("Rileggi i commenti") { reload() }.buttonStyle(.borderless)
            }
        }
        Color.clear.frame(height: 0)
            .accessibilityHidden(true)
            .sheet(item: $sharingComment) { comment in
                ShareComposer(post: post, commentID: comment.id)
            }
            .task(id: request) {
                guard scenePhase == .active else { return }
                error = false
                do {
                    let page = try await coordinator.postComments(post: post, before: cursor)
                    try Task.checkCancellation()
                    let existing = Set(comments.map(\.id))
                    comments.append(contentsOf: page.comments.filter { !existing.contains($0.id) })
                    cursor = page.nextCursor
                    loaded = true
                    if uncertain && !sending {
                        uncertain = false
                        sendError = "Controlla se il commento è già presente prima di inviarlo di nuovo."
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    clear()
                    self.error = true
                }
            }
            .onChange(of: scenePhase) { _, phase in
                clear()
                request += 1
                if phase != .active { error = false }
            }
    }

    private func publish() async {
        sendError = nil
        do {
            try await coordinator.publishComment(post: post, text: text, parentId: replyToID)
            draft = ""
            composerFocused = false
            replyToID = nil
            reload()
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            uncertain = true
            sendError = "Esito dell’invio incerto. Rileggi i commenti prima di riprovare."
        } catch {
            sendError = "Non riesco a inviare il commento."
        }
    }

    private func reload() {
        clear()
        request += 1
    }

    private func clear() {
        comments = []
        cursor = nil
        loaded = false
    }
}

struct PrivatePostImage: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let path: String
    let alt: String
    @State private var image: UIImage?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
                    .accessibilityLabel(alt.isEmpty ? "Foto del post" : alt)
            } else if failed {
                Button("Ricarica immagine", systemImage: "arrow.clockwise") { attempt += 1 }
            } else {
                ProgressView("Caricamento immagine…").frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .task(id: "\(path)-\(attempt)-\(coordinator.connectionGeneration)") {
            guard image == nil else { return }
            failed = false
            do {
                let data = try await coordinator.image(path: path)
                try Task.checkCancellation()
                image = PhotoPreparation.thumbnail(data: data)
                failed = image == nil
            } catch is CancellationError {
                return
            } catch { failed = true }
        }
    }
}

enum PhotoPreparation {
    enum PreparationError: Error { case invalidImage }

    /// Decode/re-encode away from SwiftUI's actor; only immutable JPEG bytes cross back.
    static func prepareJPEG(data: Data, maxPixelSize: Int = 1600, maxBytes: Int = 3 * 1024 * 1024) async throws -> Data {
        try Task.checkCancellation()
        guard data.count <= 32 * 1024 * 1024 else { throw PreparationError.invalidImage }
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            guard let image = thumbnail(data: data, maxPixelSize: maxPixelSize),
                  let jpeg = image.jpegData(compressionQuality: 0.8),
                  jpeg.count <= maxBytes else {
                throw PreparationError.invalidImage
            }
            try Task.checkCancellation()
            return jpeg
        }
        return try await withTaskCancellationHandler {
            let jpeg = try await worker.value
            try Task.checkCancellation()
            return jpeg
        } onCancel: {
            worker.cancel()
        }
    }

    static func thumbnail(data: Data, maxPixelSize: Int = 1600) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
