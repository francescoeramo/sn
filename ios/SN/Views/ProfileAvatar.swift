import PhotosUI
import SwiftUI
import UIKit

@MainActor
func circularTabAvatar(_ image: UIImage) -> UIImage {
    let edge: CGFloat = 26
    let size = CGSize(width: edge, height: edge)
    let scale = edge / min(image.size.width, image.size.height)
    let width = image.size.width * scale
    let height = image.size.height * scale
    return UIGraphicsImageRenderer(size: size).image { _ in
        UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).addClip()
        image.draw(in: CGRect(x: (edge - width) / 2, y: (edge - height) / 2, width: width, height: height))
    }.withRenderingMode(.alwaysOriginal)
}

struct ProfileAvatar: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    let id: String
    let size: CGFloat
    @State private var photo: UIImage?

    var body: some View {
        Group {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Image(systemName: "person.crop.circle")
                    .resizable().scaledToFit()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
        .task(id: "\(id)-\(coordinator.avatarGeneration)-\(coordinator.feedGeneration)-\(coordinator.connectionGeneration)") {
            photo = nil
            guard let bytes = try? await coordinator.avatar(id: id), !Task.isCancelled else { return }
            photo = PhotoPreparation.thumbnail(data: bytes, maxPixelSize: 192)
        }
    }
}

struct ProfileAvatarEditor: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var selection: PhotosPickerItem?
    @State private var draft: Data?
    @State private var hasAvatar = false
    @State private var preparing = false
    @State private var saving = false
    @State private var confirmRemoval = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                HStack {
                    Spacer()
                    if let draft, let image = PhotoPreparation.thumbnail(data: draft, maxPixelSize: 192) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 96, height: 96).clipShape(Circle())
                            .accessibilityLabel("Anteprima foto profilo")
                    } else {
                        ProfileAvatar(id: id, size: 96)
                    }
                    Spacer()
                }
                PhotosPicker(selection: $selection, matching: .images) {
                    Label("Scegli foto", systemImage: "photo")
                }
                if preparing { ProgressView("Preparazione…") }
                if saving { ProgressView("Salvataggio…") }
                Button("Salva foto") { Task { await save(draft) } }
                    .disabled(draft == nil || preparing)
                if hasAvatar {
                    Button("Rimuovi foto", role: .destructive) { confirmRemoval = true }
                }
                if let message { Text(message).font(.footnote) }
            }
            .disabled(saving)
            .navigationTitle("Foto profilo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Chiudi") { dismiss() }.disabled(saving)
                }
            }
            .confirmationDialog("Rimuovere la foto profilo?", isPresented: $confirmRemoval,
                                titleVisibility: .visible) {
                Button("Rimuovi foto", role: .destructive) { Task { await save(nil) } }
            }
            .task {
                if let data = try? await coordinator.avatar(id: id), !Task.isCancelled {
                    hasAvatar = !data.isEmpty
                }
            }
            .task(id: selection) {
                guard let selection else { return }
                draft = nil
                preparing = true
                message = nil
                do {
                    guard let data = try await selection.loadTransferable(type: Data.self) else {
                        throw PhotoPreparation.PreparationError.invalidImage
                    }
                    draft = try await PhotoPreparation.prepareJPEG(data: data, maxPixelSize: 192, maxBytes: 65_536)
                } catch {
                    guard !Task.isCancelled else { return }
                    message = "Non riesco a preparare la foto."
                }
                preparing = false
            }
        }
        .interactiveDismissDisabled(saving)
    }

    private func save(_ bytes: Data?) async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            try await coordinator.updateAvatar(jpeg: bytes)
            dismiss()
        } catch is CancellationError {
            return
        } catch let error as APIError where error.mayHaveCommitted {
            if let current = try? await coordinator.avatar(id: id) {
                hasAvatar = !current.isEmpty
                if current == (bytes ?? Data()) {
                    dismiss()
                    return
                }
            }
            message = "Esito incerto. Controlla la foto attuale prima di riprovare."
        } catch {
            message = "Non riesco ad aggiornare la foto profilo."
        }
    }
}
