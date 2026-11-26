import Foundation
import Combine

/// One visited profile, kept separate from the signed-in person's archive.
@MainActor
final class PersonTimeline: ObservableObject {
    @Published private(set) var profile: PersonProfile?
    @Published private(set) var posts: [FeedPost] = []
    @Published private(set) var cursor: PostCursor?
    @Published private(set) var loading = false
    @Published private(set) var loaded = false
    @Published private(set) var message: String?
    private var revision = 0

    func clear() {
        revision += 1
        profile = nil
        posts = []
        cursor = nil
        loaded = false
        loading = false
        message = nil
    }

    func load(id: String, refresh: Bool,
              profile readProfile: (String) async throws -> PersonProfile,
              page readPage: (String, PostCursor?) async throws -> ProfilePostsPage) async {
        if refresh { clear() }
        guard !loading, refresh || (loaded && cursor != nil) else { return }
        let requestRevision = revision
        loading = true
        defer { if revision == requestRevision { loading = false } }
        do {
            // Recheck metadata for each page as well as the post-level RLS check.
            let person = try await readProfile(id)
            try Task.checkCancellation()
            guard revision == requestRevision else { return }
            let page = try await readPage(id, cursor)
            try Task.checkCancellation()
            guard revision == requestRevision else { return }
            guard person.id == id, page.posts.allSatisfy({ $0.author_id == id && $0.kind == "post" }) else {
                throw APIError.invalidResponse
            }
            profile = person
            var known = Set(posts.map(\.id))
            posts += page.posts.filter { known.insert($0.id).inserted }
            cursor = page.nextCursor
            loaded = true
            message = nil
        } catch is CancellationError {
        } catch {
            guard revision == requestRevision else { return }
            // Do not retain a previous page after access is denied or lost.
            profile = nil
            posts = []
            cursor = nil
            loaded = false
            message = "Non riesco a caricare il profilo. Potrebbe non essere disponibile. Controlla la connessione e riprova."
        }
    }
}
