import Foundation
import Combine

enum FollowStatus: String, Codable, Sendable { case none, pending, accepted }
enum RelationshipAction: String, Codable, Sendable { case follow, unfollow, accept, reject, block, unblock }
struct Relationship: Codable, Sendable {
    let target_id: String
    let is_self: Bool
    let blocked: Bool
    let outgoing: FollowStatus
    let incoming: FollowStatus
}
struct RelationshipChange: Codable, Sendable {
    let target_id: String
    let action: RelationshipAction
}
struct FollowRequest: Decodable, Identifiable, Sendable {
    let follower_id: String
    let profile: FeedProfile
    var id: String { follower_id }
}
struct FollowRequestsPage: Decodable, Sendable {
    let requests: [FollowRequest]
    let nextCursor: String?
}

/// Unknown write outcomes require a read, never a second guessed write.
@MainActor
final class RelationshipState: ObservableObject {
    @Published private(set) var value: Relationship?
    @Published private(set) var loading = false
    @Published private(set) var saving = false
    @Published private(set) var uncertain = false
    @Published private(set) var message: String?
    private var revision = 0

    func clear() {
        revision += 1
        value = nil
        loading = false
        // A pending write keeps its lock until its actual completion.
        uncertain = uncertain || saving
        message = nil
    }
    func load(id: String, read: () async throws -> Relationship) async {
        guard !saving, !loading else { return }
        revision += 1
        let version = revision
        loading = true
        value = nil
        defer { if version == revision { loading = false } }
        do {
            let result = try await read()
            try Task.checkCancellation()
            guard version == revision else { return }
            guard result.target_id == id else { throw APIError.invalidResponse }
            value = result
            uncertain = false
            message = nil
        } catch is CancellationError {
        } catch {
            guard version == revision else { return }
            message = "Non riesco a leggere la relazione. Controlla la connessione e riprova."
        }
    }
    func change(write: () async throws -> Void) async -> Bool {
        guard value != nil, !saving, !loading, !uncertain else { return false }
        revision += 1
        let version = revision
        saving = true
        message = nil
        defer { saving = false }
        do {
            try await write()
            guard version == revision else { return false }
            value = nil
            uncertain = true
            return true
        } catch {
            guard version == revision else { return false }
            uncertain = true
            let apiError = (error as? APIError) ?? .transport
            message = apiError.mayHaveCommitted
                ? "L’operazione potrebbe essere riuscita. Rileggi la relazione prima di modificarla ancora."
                : "Non è stato possibile completare l’operazione. Rileggi la relazione e riprova."
            return false
        }
    }
}
