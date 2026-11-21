import SwiftUI
import UIKit

private struct StoryPlayerControlStyle: LabelStyle {
    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        #if DEBUG
        if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
           ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"]?.hasPrefix("video") == true { configuration.title }
        else { configuration.icon }
        #else
        configuration.icon
        #endif
    }
}

struct StorySelection: Identifiable {
    let id = UUID()
    let stories: [NativeStory]
    let selectedId: String
}

struct StoriesSection: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let onCompose: () -> Void
    let onSelect: (StorySelection) -> Void

    var body: some View {
        Section {
            Button("Nuova storia", systemImage: "plus.circle", action: onCompose)
            if let message = coordinator.storiesError {
                Text(message)
                Button("Riprova a caricare le storie") { Task { await coordinator.loadStories(refresh: true) } }
                    .disabled(coordinator.isLoadingStories)
            }
            if !coordinator.storiesHaveLoaded && coordinator.isLoadingStories {
                ProgressView("Caricamento storie…")
            } else {
                let active = coordinator.stories.filter { $0.isActive(at: Date()) }
                if active.isEmpty { Text("Nessuna storia attiva.").font(.footnote) }
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(active) { story in
                            Button {
                                onSelect(StorySelection(stories: active, selectedId: story.id))
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: story.viewed ? "person.crop.circle" : "person.crop.circle.badge.clock")
                                        .font(.title2)
                                    Text(story.authorName).font(.subheadline)
                                }.frame(minWidth: 64, minHeight: 64)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Storia di \(story.authorName)")
                            .accessibilityValue(story.viewed ? "Già vista" : "Non vista")
                        }
                    }
                }
            }
            if coordinator.storiesCursor != nil {
                Button("Carica le storie precedenti") { Task { await coordinator.loadStories() } }
                    .disabled(coordinator.isLoadingStories)
            }
        } header: {
            Text("Storie").foregroundStyle(Color(uiColor: .label))
        }
        .task(id: coordinator.connectionGeneration) { await coordinator.loadStories(refresh: true) }
    }
}

struct StoryPlayer: View {
    @Environment(\.dismiss) private var dismiss
    let stories: [NativeStory]
    @State private var index: Int

    init(stories: [NativeStory], selectedId: String) {
        self.stories = stories // Freeze order until dismissal, independently of list refreshes.
        _index = State(initialValue: stories.firstIndex { $0.id == selectedId } ?? 0)
    }

    var body: some View {
        NavigationStack {
            if stories.indices.contains(index) {
                StorySlide(story: stories[index], canGoBack: index > 0,
                           previous: { if index > 0 { index -= 1 } }, next: {
                    if index + 1 < stories.count { index += 1 } else { dismiss() }
                })
                .id(stories[index].id)
                #if DEBUG
                .safeAreaInset(edge: .top) {
                    if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
                        Text("Collaudo M2 · dati locali").font(.caption2).padding(4)
                            .dynamicTypeSize(.large).accessibilityHidden(true)
                    }
                }
                #endif
                .navigationTitle("Storia \(index + 1) di \(stories.count)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Chiudi") { dismiss() }
                    }
                }
            }
        }
    }
}

private struct StorySlide: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let story: NativeStory
    let canGoBack: Bool
    let previous: () -> Void
    let next: () -> Void
    @State private var revealed = false
    @State private var paused = false
    @State private var held = false
    @State private var image: UIImage?
    @State private var failed = false
    @State private var attempt = 0
    @State private var playback = StoryPlayback()
    @StateObject private var video = StoryVideoController()
    @State private var photoVisible = false
    @State private var videoResumePosition: Double = 0
    @State private var viewport = CGRect.zero
    @State private var mediaFrame = CGRect.zero
    private var mediaVisible: Bool {
        let shown = viewport.intersection(mediaFrame)
        return !shown.isNull && shown.width >= min(mediaFrame.width, 80) && shown.height >= min(mediaFrame.height, 80) && !mediaFrame.isEmpty
    }
    @State private var authorized = false
    @State private var unavailable = false
    @State private var validationAttempt = 0
    @State private var viewError: String?
    @State private var showingViewers = false
    private var allowed: Bool { authorized && !unavailable && (story.warning == nil || revealed) }

    var body: some View {
        VStack(spacing: 16) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(story.authorName).font(.headline)
                    if coordinator.ownsStory(story) && story.isActive(at: Date()) {
                        Button("Chi ha visto", systemImage: "eye") { showingViewers = true }
                            .frame(minHeight: 44)
                    }
                    if let viewError { Text(viewError).font(.footnote) }
                    if unavailable {
                        ContentUnavailableView("Storia non disponibile", systemImage: "eye.slash")
                        Button("Verifica di nuovo") { unavailable = false; validationAttempt += 1 }
                    } else if !authorized {
                        ProgressView("Verifica della storia…")
                    } else if playback.expired || !story.isActive(at: Date()) {
                        ContentUnavailableView("Storia scaduta", systemImage: "clock")
                    } else {
                        if let warning = story.warning {
                            Text(warning).font(.headline)
                            Button(revealed ? "Nascondi storia" : "Mostra storia") {
                                revealed.toggle()
                                if !revealed { videoResumePosition = 0; image = nil; photoVisible = false; video.stop(); playback = StoryPlayback() }
                            }.frame(minHeight: 44)
                        }
                        if allowed {
                            if !story.body.isEmpty { Text(story.body) }
                            if story.video != nil {
                                StoryVideoSurface(controller: video)
                                    .aspectRatio(9.0 / 16, contentMode: .fit)
                                    .frame(maxHeight: 420)
                                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { mediaFrame = $0 }
                                    .accessibilityLabel(story.alt?.isEmpty == false ? story.alt! : "Video della storia")
                                #if DEBUG
                                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1", video.ready {
                                    Text("Video pronto").font(.caption).accessibilityHidden(true)
                                }
                                #endif
                                if video.failed || failed {
                                    Button("Ricarica video") { video.stop(); attempt += 1 }.frame(minHeight: 44)
                                } else if !video.ready { ProgressView("Caricamento video…") }
                                Button(video.muted ? "Attiva audio" : "Disattiva audio", systemImage: "speaker.wave.2") {
                                    video.toggleAudio()
                                }.frame(minHeight: 44)
                            } else if story.photo == nil {
                                Text("Questo allegato non è ancora disponibile nell’app.")
                            } else if let image {
                                Image(uiImage: image).resizable().scaledToFit()
                                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { mediaFrame = $0 }
                                    .accessibilityLabel(story.photo?.alt.isEmpty == false ? story.photo!.alt : "Foto della storia")
                                    .onAppear { photoVisible = true }
                                    .onDisappear { photoVisible = false }
                                    .onLongPressGesture(minimumDuration: 0.1, pressing: { held = $0 }, perform: {})
                            } else if failed {
                                Button("Ricarica foto") { attempt += 1 }.frame(minHeight: 44)
                            } else { ProgressView("Caricamento foto…") }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { viewport = $0 }
            VStack(spacing: 12) {
                ProgressView(value: story.video != nil ? min(video.elapsed / max(video.duration, 0.1), 1) : playback.progress).accessibilityLabel("Tempo della storia")
                if voiceOver { Text("Avanza con i pulsanti quando hai finito di leggere.").font(.footnote) }
                HStack(spacing: 12) {
                    Button("Precedente", systemImage: "backward.end", action: previous)
                        .disabled(!canGoBack)
                        .frame(maxWidth: .infinity)
                    Button(paused ? "Riprendi" : "Pausa", systemImage: paused ? "play" : "pause") { paused.toggle() }
                        .frame(maxWidth: .infinity)
                    Button("Successiva", systemImage: "forward.end", action: next)
                        .frame(maxWidth: .infinity)
                }
                .labelStyle(StoryPlayerControlStyle())
                .buttonStyle(.bordered)
                .controlSize(.large)
            }.padding()
        }
        .task(id: "\(scenePhase == .active)-\(validationAttempt)") {
            guard scenePhase == .active else { return }
            while !Task.isCancelled && story.isActive(at: Date()) {
                do {
                    try await coordinator.validateStory(id: story.id)
                    try Task.checkCancellation()
                    authorized = true
                } catch is CancellationError { return }
                catch {
                    authorized = false; unavailable = true; image = nil; photoVisible = false
                    coordinator.invalidateStory(story)
                    video.stop(); showingViewers = false
                    return
                }
                do { try await Task.sleep(for: .seconds(15)) } catch { return }
            }
        }
        .sheet(isPresented: $showingViewers) { StoryViewersView(story: story) }
        .onDisappear { video.stop() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                if story.video != nil && video.player.currentItem != nil { videoResumePosition = video.elapsed }
                video.stop(); image = nil; photoVisible = false; authorized = false
            }
        }
        .onChange(of: paused || held || showingViewers || scenePhase != .active || !allowed || !mediaVisible) { _, stopped in
            video.play(!stopped)
        }
        .onChange(of: video.ended) { _, ended in if ended && !voiceOver && scenePhase == .active && !showingViewers && mediaVisible { next() } }
        .task(id: "\(photoVisible)-\(video.ready)-\(allowed)-\(scenePhase == .active)-\(mediaVisible)") {
            guard story.mayRecordView(at: Date(), ready: mediaVisible && (photoVisible || video.ready),
                revealed: allowed, active: scenePhase == .active), !showingViewers else { return }
            viewError = await coordinator.recordStoryView(story)
        }
        .task(id: "\(allowed)-\(scenePhase == .active)-\(attempt)") {
            guard story.isActive(at: Date()), allowed, scenePhase == .active,
                  image == nil, !video.ready, let media = story.attachment else { return }
            failed = false
            do {
                let data = try await coordinator.image(path: media.media_path)
                try Task.checkCancellation()
                guard story.isActive(at: Date()), allowed, scenePhase == .active else { image = nil; video.stop(); return }
                if story.video != nil {
                    try video.load(data, startingAt: videoResumePosition)
                    video.play(!paused && !held && !showingViewers && mediaVisible)
                } else {
                    image = PhotoPreparation.thumbnail(data: data)
                    failed = image == nil
                }
            } catch is CancellationError { return }
            catch { failed = true }
        }
        .task(id: "\(scenePhase == .active)-\(voiceOver)") {
            guard scenePhase == .active else { return }
            var previousTime = ProcessInfo.processInfo.systemUptime
            while !Task.isCancelled {
                let time = ProcessInfo.processInfo.systemUptime
                let advance = playback.advance(by: time - previousTime, now: Date(), story: story,
                    ready: story.video == nil && photoVisible && mediaVisible, revealed: allowed, paused: paused || held || showingViewers, active: true, voiceOver: voiceOver)
                previousTime = time
                if playback.expired { image = nil; photoVisible = false; video.stop(); showingViewers = false; coordinator.invalidateStory(story); return }
                if advance { next(); return }
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            }
        }
    }
}
