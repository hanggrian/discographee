import SwiftUI

/// Port of GTK's `album_art_frame`: a 196 pt card while empty that grows to the
/// sidebar width once a cover is present, with the flat download button as a
/// smaller child inside the card.
struct ArtworkView: View {
    let url: URL?
    let isDownloading: Bool
    let sidebarWidth: CGFloat
    let download: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering = false

    private var side: CGFloat {
        url == nil ? min(196, sidebarWidth) : sidebarWidth
    }

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .accessibilityLabel("Album artwork")
                    } else if phase.error != nil {
                        emptyArtwork
                    } else {
                        card
                    }
                }
            } else {
                emptyArtwork
            }
        }.frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.3), radius: 6, y: 1)
        .shadow(color: .black.opacity(0.15), radius: 12, y: 2)
        .shadow(color: .black.opacity(0.1), radius: 32, y: 6)
    }

    private var emptyArtwork: some View {
        ZStack {
            card
            downloadButton
        }
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(colorScheme == .dark ? .white.opacity(0.05) : .black.opacity(0.05))
    }

    private var downloadButton: some View {
        Button(action: download) {
            ZStack {
                if isDownloading {
                    ProgressView()
                        .controlSize(.large)
                        .frame(width: 48, height: 48)
                } else {
                    Image(systemName: "arrow.down.to.line")
                        .font(.system(size: 96, weight: .bold))
                        .foregroundStyle(.primary)
                }
            }.frame(width: 116, height: 116)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(colorScheme == .dark
                        ? .white.opacity(isHovering ? 0.1 : 0)
                        : .black.opacity(isHovering ? 0.1 : 0)),
            ).contentShape(RoundedRectangle(cornerRadius: 8))
            .background(HoverArea { isHovering = $0 })
        }.buttonStyle(.plain)
        .disabled(isDownloading)
        .help("Download cover art")
        .accessibilityLabel("Download cover art")
    }
}
