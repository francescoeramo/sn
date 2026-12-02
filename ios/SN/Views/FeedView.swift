import SwiftUI
import UIKit
import ImageIO

private enum ComposerPresentation: String, Identifiable {
    case post, story
    var id: String { rawValue }
}

enum ProfileRoute: Hashable { case requests, saved, albumInvitations, person(String) }

struct FeedView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let me: Me?
    @State private var feedPath: [String] = []
    @State private var profilePath: [ProfileRoute] = []
    @State private var editingProfile = false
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
            .tabItem { Label("Feed", systemImage: "house") }
            NavigationStack(path: $profilePath) {
                List {
                    if coordinator.sessionStorageNeedsRetry {
                        Section { SessionStorageNotice() }
                    }
                    Section {
                        Text(me?.displayName ?? me?.username ?? "Il tuo profilo").font(.title2.bold())
                        if let me { Text("@\(me.username)").foregroundStyle(.primary) }
                        if let bio = coordinator.profiles.first(where: { $0.id == me?.id })?.bio, !bio.isEmpty {
                            Text(bio)
                        }
                    }
                    Section {
                        NavigationLink("Richieste di follow", value: ProfileRoute.requests)
                        NavigationLink("Salvati", value: ProfileRoute.saved)
                        NavigationLink("Inviti agli album", value: ProfileRoute.albumInvitations)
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
                    case .requests: FollowRequestsView()
                    case .saved: SavedPostsView()
                    case .albumInvitations: AlbumInvitationsView()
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
            }
            .tabItem { Label("Profilo", systemImage: "person.crop.circle") }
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
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let author {
                NavigationLink(value: author.id) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(author.display_name.isEmpty ? author.username : author.display_name).font(.headline)
                        Text("@\(author.username)").font(.subheadline)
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
            if post.content_warning?.isEmpty != false || revealed {
                if !post.body.isEmpty { Text(post.body).textSelection(.enabled) }
                if let poll = post.poll {
                    PostPollView(post: post, poll: poll)
                }
                ForEach(post.attachments) { media in
                    if media.media_type?.hasPrefix("image/") == true {
                        PrivatePostImage(path: media.media_path, alt: media.alt)
                        if let caption = media.caption, !caption.isEmpty { Text(caption).font(.subheadline) }
                    } else {
                        Label("Allegato non ancora disponibile nell’app", systemImage: "paperclip")
                            .font(.footnote).foregroundStyle(.primary)
                    }
                }
                if post.collaboration?.post_id == post.id {
                    NavigationLink {
                        PostAlbumView(post: post)
                    } label: {
                        Label("Album condiviso", systemImage: "photo.on.rectangle")
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                }
                if post.kind == "post" {
                    PostCommentsDisclosure(post: post)
                    PostReactionDisclosure(post: post)
                }
            }
            if post.kind == "post" {
                BookmarkButton(post: post, onRemove: onRemoveBookmark)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: post.content_warning) { _, _ in revealed = false }
    }
}

private struct PostReactionDisclosure: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let post: FeedPost
    @State private var expanded = false

    var body: some View {
        Button(expanded ? "Nascondi reazione" : "Reazione privata", systemImage: "face.smiling") {
            expanded.toggle()
        }
        .buttonStyle(.borderless)
        .disabled(coordinator.updatingReactions.contains(post.id))
        .frame(minHeight: 44)
        if expanded {
            PostReactionPicker(post: post).id(coordinator.feedGeneration)
        }
    }
}

private struct PostReactionPicker: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    @State private var reaction: PostReaction?
    @State private var loaded = false
    @State private var error: String?
    @State private var request = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if scenePhase == .active {
                if loaded {
                    Menu {
                        ForEach(PostReaction.allCases) { choice in
                            Button("\(choice.rawValue) \(choice.label)") { Task { await update(choice) } }
                        }
                        if reaction != nil {
                            Button("Rimuovi reazione", role: .destructive) { Task { await update(nil) } }
                        }
                    } label: {
                        Label(reaction.map { "Reazione: \($0.label)" } ?? "Scegli reazione",
                              systemImage: "face.smiling")
                            .frame(minHeight: 44)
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
        Button(remove ? "Rimuovi dai salvati" : "Salva post", systemImage: remove ? "bookmark.slash" : "bookmark") {
            Task {
                message = nil
                do {
                    try await coordinator.setBookmark(post: post, saved: !remove)
                    if remove { onRemove?() }
                    message = remove ? "Post rimosso dai salvati." : "Post salvato."
                } catch is CancellationError {
                    return
                } catch let error as APIError where error.mayHaveCommitted {
                    message = "Esito incerto. Controlla la raccolta Salvati."
                } catch {
                    message = "Non riesco ad aggiornare i salvati."
                }
            }
        }
        .buttonStyle(.borderless)
        .disabled(saving)
        .frame(minHeight: 44)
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

private struct PostCommentsDisclosure: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let post: FeedPost
    @State private var expanded = false

    var body: some View {
        Button(expanded ? "Nascondi commenti" : "Mostra commenti", systemImage: "bubble") {
            expanded.toggle()
        }
        .buttonStyle(.borderless)
        .disabled(coordinator.publishingCommentIds.contains(post.id))
        .frame(minHeight: 44)
        if expanded {
            PostCommentsList(post: post).id(coordinator.feedGeneration)
        }
    }
}

private struct PostCommentsList: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let post: FeedPost
    @State private var comments: [PostComment] = []
    @State private var cursor: CommentCursor?
    @State private var loaded = false
    @State private var error = false
    @State private var request = 0
    @State private var draft = ""
    @State private var sendError: String?
    @State private var uncertain = false

    private var sending: Bool { coordinator.publishingCommentIds.contains(post.id) }
    private var text: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        if scenePhase == .active {
            ForEach(comments) { comment in
                VStack(alignment: .leading, spacing: 4) {
                    if let author = coordinator.profiles.first(where: { $0.id == comment.author_id }) {
                        Text(author.display_name.isEmpty ? author.username : author.display_name).font(.headline)
                    }
                    Text(comment.body).textSelection(.enabled)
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
                TextField("Scrivi un commento", text: $draft, axis: .vertical)
                    .disabled(sending)
                if text.utf16.count > 1000 {
                    Text("Usa al massimo 1000 caratteri.").font(.footnote)
                }
                Button("Invia commento") { Task { await publish() } }
                    .buttonStyle(.borderless)
                    .disabled(sending || coordinator.uncertainCommentIds.contains(post.id) || text.isEmpty || text.utf16.count > 1000)
            }
            if sending { ProgressView("Invio del commento…") }
            if let sendError { Text(sendError).font(.footnote) }
            if coordinator.uncertainCommentIds.contains(post.id) {
                Button("Rileggi i commenti") { reload() }.buttonStyle(.borderless)
            }
        }
        Color.clear.frame(height: 0)
            .accessibilityHidden(true)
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
            try await coordinator.publishComment(post: post, text: text)
            draft = ""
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
    static func prepareJPEG(data: Data) async throws -> Data {
        try Task.checkCancellation()
        guard data.count <= 32 * 1024 * 1024 else { throw PreparationError.invalidImage }
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            guard let image = thumbnail(data: data),
                  let jpeg = image.jpegData(compressionQuality: 0.8),
                  jpeg.count <= 3 * 1024 * 1024 else {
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

    static func thumbnail(data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600,
                kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
