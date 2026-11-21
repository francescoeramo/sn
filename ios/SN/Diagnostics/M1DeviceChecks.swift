#if DEBUG && canImport(UIKit)
import Foundation
import UIKit
@preconcurrency import AVFoundation

/// Explicit launch-only verification on real iOS. Synthetic HTTP and an isolated store.
@MainActor
enum M1DeviceChecks {
    static func run() async {
        var checks: [[String: Any]] = []
        func record(_ name: String, _ passed: Bool) { checks.append(["name": name, "passed": passed]) }
        let coordinator = M1HTTPFixture.coordinator()
        await coordinator.restore()
        record("feed_first_40", coordinator.homePosts.count == 40)
        await coordinator.loadMore()
        record("feed_second_80_same_timestamp", coordinator.homePosts.count == 80)
        await coordinator.loadMore()
        record("feed_third_85_unique", coordinator.homePosts.count == 85 && Set(coordinator.homePosts.map(\.id)).count == 85)
        let terminalRequests = M1HTTPFixture.control.requests.count
        await coordinator.loadMore()
        record("feed_terminal_no_more_requests", coordinator.nextCursor == nil && M1HTTPFixture.control.requests.count == terminalRequests)
        await coordinator.loadProfile()
        record("profile_first_40_independent", coordinator.profilePosts.count == 40 && coordinator.homePosts.count == 85)
        await coordinator.loadProfile()
        record("profile_second_80_same_timestamp", coordinator.profilePosts.count == 80)
        await coordinator.loadProfile()
        record("profile_third_85_terminal", coordinator.profilePosts.count == 85 && coordinator.profileNextCursor == nil)
        M1HTTPFixture.control.setOffline(true)
        await coordinator.probe()
        if case .signedIn = coordinator.state { record("offline_keeps_session_and_posts", coordinator.offline && coordinator.homePosts.count == 85) }
        else { record("offline_keeps_session_and_posts", false) }
        M1HTTPFixture.control.setOffline(false)
        await coordinator.recoverConnection()
        record("foreground_automatic_recovery", !coordinator.offline && coordinator.lastErrorMessage == nil && coordinator.connectionGeneration > 0)
        record("http_bearer_no_cookies_no_cache", M1HTTPFixture.control.validRequests)

        var draft = PostDraft()
        draft.body = "Collaudo"
        let old = draft.selectPhoto(present: true)
        let latest = draft.selectPhoto(present: true)
        record("late_photo_does_not_unlock_publish", !draft.finishPhoto(Data([1]), revision: old) && !draft.canPublish)
        draft.finishPhoto(Data([2]), revision: latest)
        draft.uploadedPath = "fixture-upload"
        draft.alt = "Descrizione sintetica"
        draft.selectPhoto(present: false)
        record("remove_photo_clears_media_upload_alt", draft.jpeg == nil && draft.uploadedPath == nil && draft.alt.isEmpty)
        draft.warningEnabled = true
        draft.contentWarning = String(repeating: "😀", count: 80)
        record("warning_160_utf16_allowed", draft.canPublish)
        draft.contentWarning += "😀"
        record("warning_over_160_utf16_rejected", !draft.canPublish)

        var storyDraft = PostDraft(isStory: true)
        storyDraft.body = String(repeating: "😀", count: 64)
        record("story_requires_photo", !storyDraft.canPublish)
        let storyRevision = storyDraft.selectPhoto(present: true)
        storyDraft.finishPhoto(Data([1]), revision: storyRevision)
        record("story_128_utf16_allowed_with_photo", storyDraft.canPublish)
        storyDraft.body += "😀"
        record("story_over_128_utf16_rejected", !storyDraft.canPublish)
        do {
            let path = try await coordinator.uploadPhoto(jpeg: Data([255, 216, 255]), uploaded: nil)
            try await coordinator.sendStory(body: "Collaudo", alt: "Foto sintetica", path: path!)
            record("story_synthetic_upload_publish_refresh", M1HTTPFixture.control.requests.suffix(3) ==
                ["/api/native/upload", "/api/native/story", "/api/native/stories"])
        } catch { record("story_synthetic_upload_publish_refresh", false) }

        M1HTTPFixture.control.setStoryPages(true)
        await coordinator.loadStories(refresh: true)
        record("stories_first_40", coordinator.stories.count == 40)
        await coordinator.loadStories()
        record("stories_second_80_timestamp_ties", coordinator.stories.count == 80)
        await coordinator.loadStories()
        record("stories_third_85_unique_terminal", coordinator.stories.count == 85 && Set(coordinator.stories.map(\.id)).count == 85 && coordinator.storiesCursor == nil)
        let readsAtEnd = M1HTTPFixture.control.requests.count
        await coordinator.loadStories()
        record("stories_terminal_no_more_requests", M1HTTPFixture.control.requests.count == readsAtEnd)
        M1HTTPFixture.control.setStoryPages(false)

        for (name, suffix, data) in [("mp4", "mp4", StoryVideoFixture.clip), ("hevc_hdr_mov", "mov", StoryVideoFixture.hdrMovie)] {
            do {
                let selected = try PrivateStoryFile(extension: suffix)
                try selected.write(data)
                let imported = try StoryMovie.importFile(selected.url)
                let result = try await StoryVideoPreparation.prepare(imported.file)
                record("video_import_" + name, !result.isEmpty)
            } catch { record("video_import_" + name, false) }
        }

        do {
            var source: PrivateStoryFile? = try PrivateStoryFile(extension: "mp4")
            try source!.write(StoryVideoFixture.clip)
            let sourceURL = source!.url
            let attributes = try FileManager.default.attributesOfItem(atPath: sourceURL.path)
            record("video_file_complete_protection", attributes[.protectionKey] as? FileProtectionType == .complete)
            let converted = try await StoryVideoPreparation.prepare(source!)
            record("video_transcoded_h264_under_20MB", !converted.isEmpty && converted.count <= StoryVideoPreparation.maximumBytes)
            // The synthetic MP4 contains a title, a loci location atom and its original encoder.
            let markers = ["SN-SYNTHETIC-SOURCE", "loci", "Lavf"]
            record("video_original_metadata_removed", markers.allSatisfy {
                StoryVideoFixture.clip.range(of: Data($0.utf8)) != nil && converted.range(of: Data($0.utf8)) == nil
            })
            let controller = StoryVideoController()
            try controller.load(converted)
            let audioTracks = try await controller.player.currentItem!.asset.loadTracks(withMediaType: .audio)
            record("video_audio_track_preserved", !audioTracks.isEmpty)
            controller.toggleAudio()
            record("video_audio_control", !controller.muted && !controller.player.isMuted)
            controller.toggleAudio() // Keep the synthetic tone muted during automatic diagnostics.
            controller.play(true)
            for _ in 0..<40 where controller.elapsed < 0.2 {
                try await Task.sleep(for: .milliseconds(100))
            }
            controller.play(false)
            let frozen = controller.player.currentTime().seconds
            try await Task.sleep(for: .milliseconds(350))
            record("video_pause_preserves_position", frozen.isFinite && frozen > 0 && abs(controller.player.currentTime().seconds - frozen) < 0.08)
            controller.stop()
            try controller.load(converted, startingAt: frozen)
            controller.play(true)
            for _ in 0..<30 where controller.elapsed < frozen + 0.15 { try await Task.sleep(for: .milliseconds(100)) }
            record("video_reopen_resumes_position", controller.elapsed >= frozen + 0.1)
            controller.play(true)
            for _ in 0..<40 where !controller.ended {
                try await Task.sleep(for: .milliseconds(100))
            }
            record("video_advances_at_end", controller.ended)
            controller.stop()
            record("video_stop_clears_item", controller.player.currentItem == nil && !controller.ready)
            try controller.load(Data([1, 2, 3]))
            for _ in 0..<30 where !controller.failed { try await Task.sleep(for: .milliseconds(100)) }
            record("video_playback_decode_failure_visible", controller.failed)
            controller.stop()
            do {
                let cancellationSource = source!
                let cancelled = Task { try await StoryVideoPreparation.prepare(cancellationSource) }
                cancelled.cancel()
                do { _ = try await cancelled.value; record("video_cancelled_export", false) }
                catch is CancellationError { record("video_cancelled_export", true) }
                catch { record("video_cancelled_export", false) }
            }
            source = nil
            record("video_source_removed", !FileManager.default.fileExists(atPath: sourceURL.path))
            let long = try PrivateStoryFile(extension: "mp4")
            try long.write(StoryVideoFixture.tooLong)
            do { _ = try await StoryVideoPreparation.prepare(long); record("video_over_20s_rejected", false) }
            catch StoryVideoPreparation.Failure.duration { record("video_over_20s_rejected", true) }
            catch { record("video_over_20s_rejected", false) }
            let invalid = try PrivateStoryFile(extension: "mp4")
            try invalid.write(Data([1, 2, 3]))
            do { _ = try await StoryVideoPreparation.prepare(invalid); record("video_invalid_bytes_rejected", false) }
            catch { record("video_invalid_bytes_rejected", true) }
        } catch { record("video_preparation_pipeline", false) }

        let image = UIGraphicsImageRenderer(size: CGSize(width: 3200, height: 2000)).image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3200, height: 2000))
        }
        if let original = image.jpegData(compressionQuality: 0.9) {
            do {
                let jpeg = try await PhotoPreparation.prepareJPEG(data: original)
                let prepared = UIImage(data: jpeg)
                record("photo_resized_1600_and_under_3MiB", prepared.map {
                    max($0.size.width * $0.scale, $0.size.height * $0.scale) <= 1600
                } == true && jpeg.count <= 3 * 1024 * 1024)
            } catch { record("photo_resized_1600_and_under_3MiB", false) }
            let cancelled = Task { try await PhotoPreparation.prepareJPEG(data: original) }
            cancelled.cancel()
            do {
                _ = try await cancelled.value
                record("cancelled_photo_preparation_has_no_result", false)
            } catch is CancellationError { record("cancelled_photo_preparation_has_no_result", true) }
            catch { record("cancelled_photo_preparation_has_no_result", false) }
        } else { record("photo_resized_1600_and_under_3MiB", false) }
        do {
            _ = try await PhotoPreparation.prepareJPEG(data: Data([1, 2, 3]))
            record("invalid_photo_bytes_rejected", false)
        } catch { record("invalid_photo_bytes_rejected", true) }

        let store = KeychainTokenStore(service: "it.sn.app.m1-verification", account: UUID().uuidString)
        defer { store.clear() }
        let pair = TokenPair(accessToken: "synthetic-access", refreshToken: "synthetic-refresh",
            expiresAt: Int(Date().timeIntervalSince1970) + 3600, tokenType: "bearer")
        do {
            try store.save(pair)
            record("isolated_keychain_roundtrip", store.load() == pair)
            var pendingPair = pair
            pendingPair.pendingMfaFactorId = "synthetic-factor"
            try store.save(pendingPair)
            record("isolated_keychain_update_preserves_mfa", store.load() == pendingPair)
            let rotated = TokenPair(accessToken: "synthetic-rotated-access", refreshToken: "synthetic-rotated-refresh",
                expiresAt: pair.expiresAt + 3600, tokenType: "bearer")
            try store.save(rotated)
            record("isolated_keychain_rotation_clears_pending_mfa", store.load() == rotated)
            store.clear()
            record("isolated_keychain_clear", store.load() == nil)
        } catch { record("isolated_keychain_roundtrip", false) }
        await coordinator.logout()
        record("logout_clears_feed_profile", coordinator.feed.isEmpty && coordinator.profilePosts.isEmpty && coordinator.state == .signedOut)

        let pendingMfa = M1HTTPFixture.coordinator(screen: "mfa")
        await pendingMfa.restore()
        record("restored_mfa_keeps_feed_closed", pendingMfa.state == .mfaRequired(factorId: "fixture-factor") && pendingMfa.feed.isEmpty)
        await pendingMfa.verifyMfa(code: " 123456 ")
        record("pasted_mfa_code_opens_fixture_feed", pendingMfa.homePosts.count == 40)
        await pendingMfa.logout()
        record("mfa_logout_returns_to_login", pendingMfa.state == .signedOut)
        let failedStorage = M1HTTPFixture.coordinator(screen: "storage")
        await failedStorage.restore()
        record("storage_failure_keeps_memory_session", failedStorage.sessionStorageNeedsRetry && !failedStorage.offline && failedStorage.homePosts.count == 40)
        let storageRequests = M1HTTPFixture.control.requests.count
        failedStorage.retrySessionStorage()
        record("storage_retry_never_sends_auth_requests", M1HTTPFixture.control.requests.count == storageRequests && failedStorage.sessionStorageNeedsRetry)
        await failedStorage.logout()
        record("logout_clears_storage_warning", !failedStorage.sessionStorageNeedsRetry)

        let report: [String: Any] = ["platform": "ios-device", "transport": "URLSession with synthetic URLProtocol",
            "run_id": ProcessInfo.processInfo.environment["SN_M1_CHECK_RUN_ID"] ?? "",
            "real_user_data": false, "status": checks.allSatisfy { $0["passed"] as? Bool == true } ? "passed" : "failed",
            "timestamp": ISO8601DateFormatter().string(from: Date()), "checks": checks]
        do {
            let folder = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
                .write(to: folder.appendingPathComponent("m1-device-checks.json"), options: [.atomic, .completeFileProtection])
        } catch { print("M1: rapporto di collaudo non disponibile.") }
        M1HTTPFixture.control.reset()
    }
}
#endif
