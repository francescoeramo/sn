import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ComposePostView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var draft = PostDraft()
    init(isStory: Bool = false) {
        var initial = PostDraft(isStory: isStory)
        #if DEBUG
        if isStory, ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
           ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "story-compose" {
            initial.body = "Una foto di collaudo"
            initial.warningEnabled = true
            initial.contentWarning = "Avviso di collaudo"
            let image = UIGraphicsImageRenderer(size: CGSize(width: 640, height: 480)).image { context in
                UIColor.systemBlue.setFill()
                context.fill(CGRect(x: 0, y: 0, width: 640, height: 480))
            }
            let revision = initial.selectPhoto(present: true)
            initial.finishPhoto(image.jpegData(compressionQuality: 0.8), revision: revision)
            initial.alt = "Rettangolo blu sintetico"
        }
        #endif
        _draft = State(initialValue: initial)
    }

    @State private var selection: PhotosPickerItem?
    @State private var photoTask: Task<Void, Never>?
    @State private var sending = false
    @State private var error: String?
    @State private var uncertain = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(draft.isStory ? "Descrizione della storia" : "Cosa vuoi condividere?", text: $draft.body, axis: .vertical)
                        .lineLimit(5...12)
                    Text("\(draft.body.trimmingCharacters(in: .whitespacesAndNewlines).utf16.count)/\(draft.bodyLimit)").font(.caption).foregroundStyle(.primary)
                }
                Section {
                    Toggle("Aggiungi un avviso sui contenuti", isOn: $draft.warningEnabled)
                    if draft.warningEnabled {
                        TextField("Argomento da segnalare", text: $draft.contentWarning, axis: .vertical)
                            .lineLimit(1...4)
                        Text("\(draft.warning.utf16.count)/160").font(.caption).foregroundStyle(.primary)
                        if draft.warning.isEmpty {
                            Text("Scrivi un breve avviso oppure disattivalo.")
                                .font(.footnote).foregroundStyle(.primary)
                        } else if draft.warning.utf16.count > 160 {
                            Text("Accorcia l’avviso a 160 caratteri per pubblicare.")
                                .font(.footnote).foregroundStyle(.red)
                        }
                    }
                } footer: {
                    if draft.warningEnabled {
                        Text("Testo e foto resteranno nascosti finché chi legge sceglierà Mostra contenuto.")
                    }
                }
                Section(draft.isStory ? "Foto o video" : "Foto") {
                    if draft.isStory && draft.attachment == nil && !draft.preparing {
                        Text("Scegli una foto o un video entro 20 secondi per pubblicare la storia.").font(.footnote)
                    }
                    let pickerLabel = draft.isStory ? "Scegli foto o video" : "Scegli una foto"
                    PhotosPicker(selection: $selection, matching: draft.isStory ? .any(of: [.images, .videos]) : .images) {
                        Label(pickerLabel, systemImage: "photo")
                    }
                    if draft.preparing { ProgressView("Preparazione della foto…") }
                    if selection != nil && draft.attachment == nil {
                        Button("Rimuovi foto", role: .destructive) { selection = nil }
                    }
                    if draft.video != nil {
                        Label("Video MP4 pronto · massimo 20 s e 20 MB", systemImage: "video")
                        Button("Rimuovi video", role: .destructive) {
                            selection = nil
                            draft.selectPhoto(present: false)
                        }
                    }
                    if let jpeg = draft.jpeg, let image = UIImage(data: jpeg) {
                        Image(uiImage: image).resizable().scaledToFit().accessibilityLabel("Foto selezionata")
                        TextField("Descrizione per chi usa VoiceOver", text: $draft.alt, axis: .vertical)
                        Text("\(draft.alt.utf16.count)/300").font(.caption).foregroundStyle(.primary)
                        if draft.alt.utf16.count > 300 {
                            Text("Accorcia la descrizione della foto a 300 caratteri per pubblicare.")
                                .font(.footnote).foregroundStyle(.red)
                        }
                        Button("Rimuovi foto", role: .destructive) {
                            selection = nil
                            draft.selectPhoto(present: false)
                        }
                    }
                }
                Section {
                    Text(draft.isStory ? "La storia scade dopo 24 ore e segue la visibilità del tuo profilo." : "Il post seguirà la visibilità del tuo profilo.").font(.footnote).foregroundStyle(.primary)
                    if let error { Text(error).foregroundStyle(.red) }
                    if sending { ProgressView("Pubblicazione…") }
                    if uncertain {
                        Text(draft.isStory
                            ? "L’esito dell’invio non è confermato. Chiudi e aggiorna le storie prima di pubblicare di nuovo, per evitare duplicati."
                            : "L’esito dell’invio non è confermato. Chiudi e aggiorna il feed prima di pubblicare di nuovo, per evitare duplicati.")
                    }
                }
            }
            .disabled(sending || uncertain)
            #if DEBUG
            .safeAreaInset(edge: .top) {
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
                    Text("Collaudo M2 · dati locali").font(.caption2).padding(4)
                        .dynamicTypeSize(.large).accessibilityHidden(true)
                }
            }
            #endif
            .navigationTitle(draft.isStory ? "Nuova storia" : "Nuovo post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") {
                        if !draft.hasChanges { dismiss() }
                        else { confirmDiscard = true }
                    }.disabled(sending)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Pubblica") { Task { await publish() } }
                        .disabled(sending || draft.preparing || uncertain || !draft.canPublish)
                }
            }
            .interactiveDismissDisabled(sending || draft.hasChanges)
            .confirmationDialog(draft.isStory ? "Scartare questa storia?" : "Scartare questo post?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button(draft.isStory ? "Scarta storia" : "Scarta post", role: .destructive) { dismiss() }
            }
            .onChange(of: selection) { _, selected in
                photoTask?.cancel()
                let revision = draft.selectPhoto(present: selected != nil)
                error = nil
                guard let selected else { return }
                photoTask = Task { await preparePhoto(selected, revision: revision) }
            }
            .onDisappear { photoTask?.cancel() }
        }
    }

    private func preparePhoto(_ selected: PhotosPickerItem, revision: Int) async {
        var preparationStage = "lettura dalla libreria"
        do {
            if draft.isStory && selected.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) {
                guard let movie = try await selected.loadTransferable(type: StoryMovie.self) else { throw StoryVideoPreparation.Failure.conversion }
                preparationStage = "conversione del video"
                let data = try await StoryVideoPreparation.prepare(movie.file)
                try Task.checkCancellation()
                draft.finishVideo(data, revision: revision)
                return
            }
            guard let data = try await selected.loadTransferable(type: Data.self) else {
                throw PhotoPreparation.PreparationError.invalidImage
            }
            let result = try await PhotoPreparation.prepareJPEG(data: data)
            try Task.checkCancellation()
            draft.finishPhoto(result, revision: revision)
        } catch {
            guard !Task.isCancelled else { return }
            if draft.finishPhoto(nil, revision: revision) {
                if let message = (error as? LocalizedError)?.errorDescription {
                    self.error = message
                } else {
                    let code = (error as NSError).code
                    self.error = "Preparazione non riuscita: \(preparationStage) (codice \(code)). Riprova scegliendo l’allegato."
                }
            }
        }
    }

    private func publish() async {
        guard !sending, draft.canPublish else { return }
        sending = true
        error = nil
        defer { sending = false }
        do {
            if let video = draft.video {
                draft.uploadedPath = try await coordinator.uploadStoryVideo(data: video, uploaded: draft.uploadedPath)
            } else {
                draft.uploadedPath = try await coordinator.uploadPhoto(jpeg: draft.jpeg, uploaded: draft.uploadedPath)
            }
        } catch {
            self.error = "Allegato non caricato. Verifica la connessione e riprova."
            return
        }
        do {
            if draft.isStory {
                guard let path = draft.uploadedPath else { return }
                try await coordinator.sendStory(body: draft.body, alt: draft.alt, path: path,
                                                contentWarning: draft.warning)
            } else {
                try await coordinator.sendPost(
                    body: draft.body, alt: draft.alt, path: draft.uploadedPath,
                    contentWarning: draft.warning
                )
            }
            dismiss()
            if !draft.isStory { await coordinator.probe() }
        } catch let error as APIError {
            self.error = ErrorMessages.message(for: error)
            uncertain = error.mayHaveCommitted
        } catch { uncertain = true }
    }
}
