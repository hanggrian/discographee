import SwiftUI

struct ArtworkView: View {
    let url: URL?
    let isDownloading: Bool
    let download: () -> Void

    var body: some View {
        if let url {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 196, height: 196)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: .black.opacity(0.3), radius: 6, y: 1)
                        .shadow(color: .black.opacity(0.15), radius: 12, y: 2)
                        .accessibilityLabel("Album artwork")
                } else {
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Button(action: download) {
            ZStack {
                if isDownloading {
                    ProgressView()
                        .controlSize(.large)
                } else {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 72, weight: .light))
                        .foregroundStyle(.secondary)
                }
            }.frame(width: 196, height: 196)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
        .disabled(isDownloading)
        .help("Download cover art")
        .accessibilityLabel("Download cover art")
    }
}
