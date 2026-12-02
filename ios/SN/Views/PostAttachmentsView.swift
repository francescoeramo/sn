import SwiftUI

struct PostAttachmentsView: View {
    @Environment(\.locale) private var locale
    let attachments: [FeedMedia]
    @State private var selection = 0

    var body: some View {
        if attachments.count == 1, let media = attachments.first {
            attachment(media)
            caption(media)
        } else if !attachments.isEmpty {
            TabView(selection: $selection) {
                ForEach(Array(attachments.enumerated()), id: \.element.id) { index, media in
                    attachment(media)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .aspectRatio(4 / 3, contentMode: .fit)
            .accessibilityLabel(locale.language.languageCode?.identifier == "en" ? "Carousel" : "Carosello")
            HStack(spacing: 5) {
                ForEach(attachments.indices, id: \.self) { index in
                    Circle()
                        .fill(index == selection ? SNAppearance.accent : Color.secondary.opacity(0.35))
                        .frame(width: 6, height: 6)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            if attachments.indices.contains(selection) { caption(attachments[selection]) }
        }
    }

    @ViewBuilder
    private func attachment(_ media: FeedMedia) -> some View {
        if media.media_type?.hasPrefix("image/") == true {
            PrivatePostImage(path: media.media_path, alt: media.alt)
        } else {
            Label("Allegato non disponibile nell’app", systemImage: "paperclip")
                .font(.footnote)
        }
    }

    @ViewBuilder
    private func caption(_ media: FeedMedia) -> some View {
        if let caption = media.caption, !caption.isEmpty {
            Text(caption).font(.subheadline)
        }
    }
}
