import PhotosUI
import SwiftUI
import UIKit

struct AlbumPhotoComposer: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    let post: FeedPost
    let onChange: () -> Void
    @State private var selection: PhotosPickerItem?
    @State private var jpeg: Data?
    @State private var uploadedPath: String?
    @State private var caption = ""
    @State private var preparing = false
    @State private var sending = false
    @State private var uncertain = false
    @State private var message: String?

    private var text: String { caption.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let pickerLabel = jpeg == nil ? "Scegli foto" : "Cambia foto"
        NavigationStack {
            Form {
                PhotosPicker(selection: $selection, matching: .images) {
                    Label(pickerLabel, systemImage: "photo")
                }
                .disabled(sending || uncertain)
                #if DEBUG
                if ProcessInfo.processInfo.environment["SN_M1_UI_FIXTURE"] == "1",
                   ProcessInfo.processInfo.environment["SN_M1_FIXTURE_SCREEN"] == "album-contribute" {
                    Text("Collaudo M1 · dati locali")
                    Button("Usa foto sintetica") {
                        Task {
                            let image = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 180)).image { context in
                                UIColor.systemOrange.setFill()
                                context.fill(CGRect(x: 0, y: 0, width: 320, height: 180))
                            }
                            if let data = image.jpegData(compressionQuality: 0.8) {
                                jpeg = try? await PhotoPreparation.prepareJPEG(data: data)
                            }
                            caption = "Contributo sintetico"
                        }
                    }
                    .disabled(preparing || sending || uncertain)
                }
                #endif
                if preparing { ProgressView("Preparazione foto…") }
                if let jpeg, let preview = PhotoPreparation.thumbnail(data: jpeg) {
                    Image(uiImage: preview)
                        .resizable().scaledToFit().frame(maxHeight: 180)
                        .accessibilityLabel("Anteprima della foto")
                }
                TextField("Didascalia facoltativa", text: $caption, axis: .vertical)
                    .disabled(sending || uncertain)
                if text.utf16.count > 240 { Text("Usa al massimo 240 caratteri.") }
                if sending { ProgressView("Aggiunta all’album…") }
                if let message { Text(message).font(.footnote) }
                Button("Aggiungi all’album") { Task { await send() } }
                    .disabled(preparing || sending || uncertain || jpeg == nil || text.utf16.count > 240)
            }
            .navigationTitle("Nuova foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi") { dismiss() }.disabled(sending)
                }
            }
        }
        .interactiveDismissDisabled(sending)
        .task(id: selection) {
            guard let selection else { return }
            jpeg = nil
            uploadedPath = nil
            message = nil
            preparing = true
            do {
                guard let source = try await selection.loadTransferable(type: Data.self) else {
                    throw PhotoPreparation.PreparationError.invalidImage
                }
                let result = try await PhotoPreparation.prepareJPEG(data: source)
                try Task.checkCancellation()
                jpeg = result
            } catch {
                guard !Task.isCancelled else { return }
                message = "Non riesco a preparare la foto. Scegline un’altra."
            }
            preparing = false
        }
    }

    private func send() async {
        guard !sending, let jpeg else { return }
        sending = true
        defer { sending = false }
        message = nil
        do {
            guard let path = try await coordinator.uploadPhoto(jpeg: jpeg, uploaded: uploadedPath) else {
                throw APIError.invalidResponse
            }
            uploadedPath = path
            try await coordinator.addAlbumItem(post: post, path: path, caption: text)
            onChange()
            dismiss()
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            uncertain = true
            message = "Esito incerto. Chiudi e controlla se la foto è nell’album."
            onChange()
        } catch {
            message = "Non riesco ad aggiungere la foto."
        }
    }
}
