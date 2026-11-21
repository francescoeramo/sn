import SwiftUI
import AVKit
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers
@preconcurrency import AVFoundation

/// Every file belongs to one operation and is removed when its owner is released.
final class PrivateStoryFile: @unchecked Sendable {
    let url: URL
    init(extension suffix: String) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("sn-story-video", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete])
        url = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(suffix)
    }
    func write(_ data: Data) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        var location = url
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        try location.setResourceValues(values)
    }
    deinit { try? FileManager.default.removeItem(at: url) }
    static func removeAbandonedFiles() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("sn-story-video", isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
    }
}

struct StoryMovie: Transferable, Sendable {
    let file: PrivateStoryFile
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            try importFile(received.file)
        }
    }
    static func importFile(_ url: URL) throws -> StoryMovie {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max
        guard size > 0, size <= 64 * 1024 * 1024 else { throw StoryVideoPreparation.Failure.sourceTooLarge }
        // AVURLAsset needs a recognized movie extension; never retain the source name.
        let suffix = url.pathExtension.lowercased()
        let file = try PrivateStoryFile(extension: ["mov", "mp4", "m4v"].contains(suffix) ? suffix : "mov")
        try FileManager.default.copyItem(at: url, to: file.url)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: file.url.path)
        return StoryMovie(file: file)
    }

}

// AVFoundation supports cancelExport from the cancellation handler while export runs.
private final class ExportSessionBox: @unchecked Sendable {
    let session: AVAssetExportSession
    init(_ session: AVAssetExportSession) { self.session = session }
}

enum StoryVideoPreparation {
    static let maximumBytes = 20_000_000
    enum Failure: LocalizedError {
        case sourceTooLarge, duration, conversion
        var errorDescription: String? {
            switch self {
            case .sourceTooLarge: return "Scegli un video sorgente entro 64 MiB."
            case .duration: return "Scegli un video di durata massima 20 secondi."
            case .conversion: return "Non riesco a convertire questo video in MP4 entro 20 MB. Scegline un altro."
            }
        }
    }
    static func prepare(_ source: PrivateStoryFile) async throws -> Data {
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            let asset = AVURLAsset(url: source.url)
            let durationTime = try await asset.load(.duration)
            let duration = durationTime.seconds
            guard duration.isFinite, duration > 0, duration <= 20 else { throw Failure.duration }
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            guard let firstVideo = videoTracks.first else { throw Failure.conversion }
            // Copy media samples and display transform, never source container metadata.
            let clean = AVMutableComposition()
            let audioTracks = try await asset.loadTracks(withMediaType: .audio)
            for (track, type) in [(firstVideo, AVMediaType.video)] + audioTracks.prefix(1).map({ ($0, AVMediaType.audio) }) {
                try Task.checkCancellation()
                guard let destination = clean.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid) else { throw Failure.conversion }
                let available = try await track.load(.timeRange)
                let range = CMTimeRangeGetIntersection(available, otherRange: CMTimeRange(start: .zero, duration: durationTime))
                if range.duration.seconds > 0 { try destination.insertTimeRange(range, of: track, at: range.start) }
                if type == .video { destination.preferredTransform = try await track.load(.preferredTransform) }
            }
            guard let exporter = AVAssetExportSession(asset: clean, presetName: AVAssetExportPreset640x480) else { throw Failure.conversion }
            let job = ExportSessionBox(exporter)
            let output = try PrivateStoryFile(extension: "mp4")
            job.session.fileLengthLimit = Int64(maximumBytes)
            job.session.shouldOptimizeForNetworkUse = true
            job.session.metadata = []
            job.session.metadataItemFilter = AVMetadataItemFilter.forSharing()
            if #available(iOS 18, *) {
                try await withTaskCancellationHandler {
                    try await job.session.export(to: output.url, as: .mp4)
                } onCancel: { job.session.cancelExport() }
            } else {
                job.session.outputURL = output.url
                job.session.outputFileType = .mp4
                try await withTaskCancellationHandler {
                    await withCheckedContinuation { continuation in
                        job.session.exportAsynchronously { continuation.resume() }
                    }
                    try Task.checkCancellation()
                    guard job.session.status == .completed else { throw Failure.conversion }
                } onCancel: { job.session.cancelExport() }
            }
            try Task.checkCancellation()
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: output.url.path)
            let bytes = try Data(contentsOf: output.url)
            guard !bytes.isEmpty, bytes.count <= maximumBytes else { throw Failure.conversion }
            let converted = AVURLAsset(url: output.url)
            let finalDuration = try await converted.load(.duration).seconds
            guard finalDuration > 0, finalDuration <= 20, abs(finalDuration - duration) < 0.2 else { throw Failure.conversion }
            let tracks = try await converted.loadTracks(withMediaType: .video)
            guard let track = tracks.first else { throw Failure.conversion }
            let formats = try await track.load(.formatDescriptions)
            guard formats.contains(where: { CMFormatDescriptionGetMediaSubType($0) == kCMVideoCodecType_H264 }) else { throw Failure.conversion }
            try Task.checkCancellation()
            return bytes
        }
        return try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
    }
}

@MainActor
final class StoryVideoController: ObservableObject {
    let player = AVPlayer()
    @Published var ready = false
    @Published var ended = false
    @Published var failed = false
    @Published var duration: Double = 20
    @Published var muted = true
    @Published var elapsed: Double = 0
    private var revision = 0
    private var file: PrivateStoryFile?
    private var tick: Any?
    private var end: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    func load(_ data: Data, startingAt: Double = 0) throws {
        stop()
        let file = try PrivateStoryFile(extension: "mp4")
        try file.write(data)
        self.file = file
        diagnosticFileState()
        let item = AVPlayerItem(url: file.url)
        let currentRevision = revision
        player.replaceCurrentItem(with: item)
        let position = startingAt.isFinite ? min(max(startingAt, 0), 20) : 0
        if position > 0 {
            player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
            elapsed = position
        }
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let failed = item.status == .failed
            Task { @MainActor in
                guard let self, self.revision == currentRevision else { return }
                self.failed = failed
            }
        }
        muted = true
        player.isMuted = true
        tick = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self, self.revision == currentRevision else { return }
                self.elapsed = time.seconds.isFinite ? time.seconds : 0
                if let total = self.player.currentItem?.duration.seconds, total.isFinite, total > 0 {
                    self.duration = min(total, 20)
                }
                if self.elapsed >= 20 { self.player.pause(); self.ended = true }
                if self.player.currentItem?.status == .failed { self.failed = true; self.player.pause() }
            }
        }
        end = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.revision == currentRevision else { return }
                self.ended = true
            }
        }
    }
    func toggleAudio() { muted.toggle(); player.isMuted = muted }
    func play(_ enabled: Bool) { if enabled && !ended { player.play() } else { player.pause() } }
    private func diagnosticFileState() {
        #if DEBUG
        guard ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
              let run = ProcessInfo.processInfo.environment["SN_M2_UI_RUN_ID"],
              let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let state: [String: Any] = ["run_id": run, "has_private_file": file.map { FileManager.default.fileExists(atPath: $0.url.path) } ?? false]
        if let data = try? JSONSerialization.data(withJSONObject: state) {
            try? data.write(to: directory.appendingPathComponent("m2-video-state.json"), options: .atomic)
        }
        #endif
    }
    func stop() {
        revision += 1
        player.pause()
        if let tick { player.removeTimeObserver(tick) }; tick = nil
        if let end { NotificationCenter.default.removeObserver(end) }; end = nil
        statusObservation = nil
        player.replaceCurrentItem(with: nil)
        file = nil
        diagnosticFileState()
        ready = false; ended = false; failed = false; elapsed = 0; duration = 20
    }
}

struct StoryVideoSurface: UIViewRepresentable {
    @ObservedObject var controller: StoryVideoController
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var videoLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    final class Coordinator {
        var observation: NSKeyValueObservation?
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.videoLayer.videoGravity = .resizeAspect
        view.videoLayer.player = controller.player
        context.coordinator.observation = view.videoLayer.observe(\.isReadyForDisplay, options: [.new]) { layer, _ in
            let visible = layer.isReadyForDisplay
            let displayedItem = layer.player?.currentItem
            let itemID = displayedItem.map(ObjectIdentifier.init)
            Task { @MainActor in
                guard let current = controller.player.currentItem, ObjectIdentifier(current) == itemID else { return }
                controller.ready = visible
            }
        }
        return view
    }
    func updateUIView(_ view: Surface, context: Context) { view.videoLayer.player = controller.player }
    static func dismantleUIView(_ view: Surface, coordinator: Coordinator) {
        coordinator.observation = nil
        view.videoLayer.player = nil
    }
}
