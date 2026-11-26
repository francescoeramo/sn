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
        if !isStory, ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
           let screen = ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"], screen.hasPrefix("advanced-") {
            initial.body = "Pubblicazione di collaudo"
            if screen == "advanced-poll" {
                initial.pollEnabled = true
                initial.pollOptions = ["Prima scelta", "Seconda scelta", "Terza scelta"]
                initial.pollDuration = 0
            } else {
                let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180)).image { context in
                    UIColor.systemBlue.setFill()
                    context.fill(CGRect(x: 0, y: 0, width: 320, height: 180))
                }
                let revision = initial.selectPhoto(present: true)
                _ = initial.finishPhotos([image.jpegData(compressionQuality: 0.8)!, image.jpegData(compressionQuality: 0.8)!], revision: revision)
                initial.photos[0].alt = "Prima foto sintetica"
                initial.photos[0].caption = "Prima didascalia"
                initial.photos[1].alt = "Seconda foto sintetica"
                initial.photos[1].caption = "Seconda didascalia"
                initial.collaborationEnabled = screen == "advanced-collaboration"
                if initial.collaborationEnabled { initial.collaborators = [M1HTTPFixture.peerId] }
            }
        }
        #endif
        _draft = State(initialValue: initial)
    }

    @State private var clearingPickerSelection = false
    @State private var selections: [PhotosPickerItem] = []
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
                Section(draft.isStory ? "Foto o video" : "Foto · ordine di pubblicazione") {
                    if draft.isStory && draft.attachment == nil && !draft.preparing {
                        Text("Scegli una foto o un video entro 20 secondi per pubblicare la storia.").font(.footnote)
                    }
                    let pickerLabel = draft.isStory ? "Scegli foto o video" : "Scegli una foto"
                    if draft.isStory {
                        PhotosPicker(selection: $selection, matching: .any(of: [.images, .videos])) {
                            Label(pickerLabel, systemImage: "photo")
                        }
                    } else {
                        let carouselLabel = draft.photos.isEmpty ? "Scegli fino a 10 foto" : "Sostituisci le foto"
                        PhotosPicker(selection: $selections, maxSelectionCount: 10, selectionBehavior: .ordered, matching: .images) {
                            Label(carouselLabel, systemImage: "photo.on.rectangle")
                        }.disabled(draft.pollEnabled)
                        ForEach($draft.photos) { $photo in
                            if let image = UIImage(data: photo.jpeg) {
                                Image(uiImage: image).resizable().scaledToFit()
                                    .accessibilityLabel(photo.alt.isEmpty ? "Foto selezionata" : photo.alt)
                            }
                            TextField("Descrizione VoiceOver", text: $photo.alt, axis: .vertical)
                            TextField("Didascalia della foto", text: $photo.caption, axis: .vertical)
                            Text("Descrizione \(photo.alt.utf16.count)/300 · Didascalia \(photo.caption.utf16.count)/2200")
                                .font(.caption)
                            HStack {
                                Button { movePhoto(photo.id, offset: -1) } label: { Text("Sposta prima").frame(minHeight: 44) }
                                    .disabled(draft.photos.first?.id == photo.id)
                                Button { movePhoto(photo.id, offset: 1) } label: { Text("Sposta dopo").frame(minHeight: 44) }
                                    .disabled(draft.photos.last?.id == photo.id)
                            }.buttonStyle(.borderless)
                                .frame(minHeight: 44)
                            Button("Rimuovi foto", role: .destructive) { draft.photos.removeAll { $0.id == photo.id } }
                        }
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
                if !draft.isStory {
                    Section("Sondaggio") {
                        Toggle("Aggiungi un sondaggio", isOn: $draft.pollEnabled)
                            .disabled(!draft.photos.isEmpty || draft.collaborationEnabled || draft.preparing)
                        if draft.pollEnabled {
                            Text("Scrivi la domanda nel testo del post. Da 2 a 4 risposte diverse, entro 100 caratteri ciascuna.")
                                .font(.footnote)
                            ForEach(draft.pollOptions.indices, id: \.self) { index in
                                TextField("Risposta \(index + 1)", text: $draft.pollOptions[index], axis: .vertical)
                                    .lineLimit(1...)
                            }
                            if draft.pollOptions.count < 4 {
                                Button("Aggiungi risposta") { draft.pollOptions.append("") }
                            }
                            if draft.pollOptions.count > 2 {
                                Button("Rimuovi ultima risposta", role: .destructive) { draft.pollOptions.removeLast() }
                            }
                            let selectedDuration = pollDurationLabel
                            Menu {
                                Picker("Durata", selection: $draft.pollDuration) {
                                    Text("1 ora").tag(3600)
                                    Text("24 ore").tag(86400)
                                    Text("3 giorni").tag(259200)
                                    Text("7 giorni").tag(604800)
                                    Text("Senza scadenza").tag(0)
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Durata").font(.subheadline)
                                        Text(selectedDuration).lineLimit(nil)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }.foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.up.chevron.down")
                                }
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Durata del sondaggio")
                            .accessibilityValue(selectedDuration)

                        }
                    }
                    Section("Collaborazione") {
                        Toggle("Apri alle collaborazioni", isOn: $draft.collaborationEnabled)
                            .disabled(draft.pollEnabled)
                        if draft.collaborationEnabled {
                            Text("Le persone invitate potranno aggiungere foto dopo aver accettato. Inviti e contributi si gestiscono nella versione web. La visibilità resta quella del post. Massimo 10 inviti.")
                                .font(.footnote)
                            let contacts = coordinator.profiles.filter { coordinator.mutualContactIds.contains($0.id) }
                            if contacts.isEmpty { Text("Non ci sono contatti reciproci disponibili da invitare.").font(.footnote) }
                            ForEach(contacts) { contact in
                                Toggle(contact.display_name + " · @" + contact.username, isOn: Binding(
                                    get: { draft.collaborators.contains(contact.id) },
                                    set: { selected in
                                        if selected { draft.collaborators.insert(contact.id) }
                                        else { draft.collaborators.remove(contact.id) }
                                    }))
                                    .disabled(!draft.collaborators.contains(contact.id) && draft.collaborators.count >= 10)
                            }
                        }
                    }
                }
                Section {
                    Text(draft.isStory ? "La storia scade dopo 24 ore e segue la visibilità del tuo profilo." : "Il post seguirà la visibilità del tuo profilo.").font(.footnote).foregroundStyle(.primary)

                }
            }
            .disabled(sending || uncertain)
            .safeAreaInset(edge: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    #if DEBUG
                    if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1" {
                        Text("Collaudo M2 · dati locali").font(.caption2).padding(4)
                            .frame(maxWidth: .infinity)
                            .dynamicTypeSize(.large).accessibilityHidden(true)
                    }
                    #endif
                    if sending { ProgressView("Pubblicazione…") }
                    if let error, !uncertain { Text(error).font(.footnote).foregroundStyle(.red) }
                    if uncertain {
                        Text(draft.isStory
                            ? "Esito non confermato. Chiudi e aggiorna le storie prima di pubblicare di nuovo, per evitare duplicati."
                            : draft.collaborationEnabled
                                ? "Esito non confermato. Chiudi e controlla post e inviti nella versione web prima di pubblicare di nuovo, per evitare duplicati."
                                : "Esito non confermato. Chiudi e aggiorna il feed prima di pubblicare di nuovo, per evitare duplicati.")
                            .font(.footnote)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, sending || error != nil || uncertain ? 8 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background)
            }
            .navigationTitle(draft.isStory ? "Nuova storia" : "Nuovo post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(uncertain ? "Chiudi" : "Annulla") {
                        if uncertain || !draft.hasChanges { dismiss() }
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
            .onChange(of: selections) { _, selected in
                if clearingPickerSelection { clearingPickerSelection = false; return }
                photoTask?.cancel()
                let revision = draft.selectPhoto(present: !selected.isEmpty)
                error = nil
                guard !selected.isEmpty else { return }
                photoTask = Task {
                    do {
                        var photos: [Data] = []
                        for item in selected {
                            guard let data = try await item.loadTransferable(type: Data.self) else {
                                throw PhotoPreparation.PreparationError.invalidImage
                            }
                            photos.append(try await PhotoPreparation.prepareJPEG(data: data))
                            try Task.checkCancellation()
                        }
                        if draft.finishPhotos(photos, revision: revision) {
                            clearingPickerSelection = true
                            selections = []
                        }
                    } catch {
                        guard !Task.isCancelled else { return }
                        if draft.finishPhotos([], revision: revision) {
                            clearingPickerSelection = true
                            selections = []
                            self.error = "Foto non preparate. Scegli nuovamente le foto e riprova."
                        }
                    }
                }
            }
            .onDisappear { photoTask?.cancel() }
        }
    }

    private var pollDurationLabel: String {
        switch draft.pollDuration {
        case 3600: "1 ora"
        case 86400: "24 ore"
        case 259200: "3 giorni"
        case 604800: "7 giorni"
        default: "Senza scadenza"
        }
    }

    private func movePhoto(_ id: UUID, offset: Int) {
        guard let index = draft.photos.firstIndex(where: { $0.id == id }),
              draft.photos.indices.contains(index + offset) else { return }
        draft.photos.swapAt(index, index + offset)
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
            for index in draft.photos.indices {
                draft.photos[index].uploadedPath = try await coordinator.uploadPhoto(
                    jpeg: draft.photos[index].jpeg, uploaded: draft.photos[index].uploadedPath)
            }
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
                    contentWarning: draft.warning,
                    media: draft.photos.isEmpty ? nil : draft.photos.map {
                        PostMediaInput(media_path: $0.uploadedPath!, alt: $0.alt, caption: $0.caption)
                    }, poll: draft.poll,
                    collaborators: draft.collaborationEnabled ? draft.collaborators.sorted() : nil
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
