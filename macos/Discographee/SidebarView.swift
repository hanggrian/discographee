import AppKit
import SwiftUI

struct SidebarView: View {
    @ObservedObject var library: Library

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ArtworkView(
                    url: library.artworkURL,
                    isDownloading: library.isDownloadingArtwork,
                    sidebarWidth: proxy.size.width,
                    download: library.downloadArtwork,
                ).padding(.top, 18)
                .padding(.bottom, 18)

                SearchField(text: $library.searchText)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)

                if library.filteredFiles.isEmpty, !library.searchText.isEmpty {
                    noResults
                } else {
                    List(selection: $library.selectedFile) {
                        ForEach(library.filteredFiles) { file in
                            TrackRow(file: file) {
                                library.remove(file)
                            }.tag(file)
                        }
                    }.listStyle(.sidebar)
                    .onAppear(perform: ensureSelection)
                    .onChange(of: library.filteredFiles) { _, _ in ensureSelection() }
                    .onChange(of: library.selectedFile) { _, selected in
                        if selected == nil {
                            ensureSelection()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }.background {
            // SwiftUI materials only blend within the window. The sidebar's
            // behind-window vibrancy has no SwiftUI equivalent.
            SidebarMaterial()
                .ignoresSafeArea(edges: .top)
        }
    }

    private var noResults: some View {
        VStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)

            Text("No Results Found")
                .font(.headline)

            Text("Try a different query.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
    }

    /// Keeps exactly one item selected whenever the list is non-empty
    private func ensureSelection() {
        let files = library.filteredFiles
        guard !files.isEmpty else {
            library.selectedFile = nil
            return
        }
        if let selected = library.selectedFile, files.contains(where: { $0 === selected }) {
            return
        }
        library.selectedFile = files.first
    }
}

/// A single track row, exposed for the headless widget tests
struct TrackRow: View {
    @ObservedObject var file: TrackFile
    let remove: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 6) {
            if file.isModified {
                // GTK marks edited files with a record dot before the name
                Image(systemName: "circle.fill")
                    .font(.system(size: 6))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Unsaved changes")
            }
            Text(file.displayName)
                .lineLimit(1)
        }.frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .trailing) {
            if isHovering {
                Button(action: remove) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }.buttonStyle(.plain)
                .help("Remove from list")
                .accessibilityLabel("Remove from list")
            }
        }
        // SwiftUI hover does not fire inside this AppKit-hosted list
        .background(HoverArea { isHovering = $0 })
    }
}

private struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
