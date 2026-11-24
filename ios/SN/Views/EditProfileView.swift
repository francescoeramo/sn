import SwiftUI

struct EditProfileView: View {
    @EnvironmentObject private var coordinator: AuthCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var original: ProfileText?
    @State private var text = ProfileText(display_name: "", bio: "")
    @State private var loading = true
    @State private var saving = false
    @State private var message: String?
    @State private var uncertain = false
    @State private var confirmDiscard = false

    private var dirty: Bool { original.map { text.normalized != $0 } ?? false }

    var body: some View {
        NavigationStack {
            Form {
                if loading {
                    ProgressView("Caricamento del profilo…")
                } else if original != nil {
                    Section {
                        TextField("Nome visualizzato", text: $text.display_name, axis: .vertical)
                            .textContentType(.name)
                            .accessibilityIdentifier("profile-name")
                        Text("\(text.normalized.display_name.utf16.count)/60")
                            .font(.footnote).foregroundStyle(.primary)
                            .accessibilityLabel("Nome: \(text.normalized.display_name.utf16.count) su 60")
                    } header: { Text("Nome") }
                    Section {
                        TextField("Biografia", text: $text.bio, axis: .vertical)
                            .lineLimit(3...8)
                            .accessibilityIdentifier("profile-bio")
                        Text("\(text.normalized.bio.utf16.count)/300")
                            .font(.footnote).foregroundStyle(.primary)
                            .accessibilityLabel("Biografia: \(text.normalized.bio.utf16.count) su 300")
                    } header: { Text("Biografia") }
                    if !text.isValid {
                        Text("Inserisci un nome da 1 a 60 caratteri e una biografia entro 300.")
                    }
                }
                if let message {
                    Section {
                        Text(message).accessibilityIdentifier("profile-error")
                        if original == nil || uncertain {
                            Button(uncertain ? "Rileggi il profilo" : "Riprova") { Task { await load() } }
                        }
                    }
                }
                if saving { ProgressView("Salvataggio del profilo…") }
            }
            .disabled(saving)
            .navigationTitle("Modifica profilo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") {
                        if dirty { confirmDiscard = true } else { dismiss() }
                    }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { Task { await save() } }
                        .disabled(loading || saving || uncertain || !dirty || !text.isValid)
                }
            }
            .confirmationDialog("Scartare le modifiche?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Scarta modifiche", role: .destructive) { dismiss() }
                Button("Continua a modificare", role: .cancel) {}
            }
            .interactiveDismissDisabled(dirty || saving)
            .task { await load() }
        }
    }

    private func load() async {
        loading = true
        message = nil
        do {
            let profile = try await coordinator.ownProfile()
            try Task.checkCancellation()
            text = ProfileText(display_name: profile.display_name, bio: profile.bio)
            original = text.normalized
            uncertain = false
        } catch is CancellationError {
        } catch {
            message = "Non riesco a leggere il profilo. Controlla la connessione e riprova."
        }
        loading = false
    }

    private func save() async {
        guard !saving, !uncertain, text.isValid else { return }
        saving = true
        message = nil
        do {
            try await coordinator.updateProfile(text)
            dismiss()
        } catch is CancellationError {
        } catch {
            let apiError = (error as? APIError) ?? .transport
            uncertain = apiError.mayHaveCommitted
            message = uncertain
                ? "Il salvataggio potrebbe essere riuscito. Rileggi il profilo prima di modificarlo ancora: la rilettura sostituisce questa bozza."
                : ErrorMessages.message(for: apiError)
        }
        saving = false
    }
}
