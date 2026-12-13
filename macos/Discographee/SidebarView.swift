import AppKit
import SwiftUI

struct SidebarView: View {
    @ObservedObject var library: Library
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
            ArtworkView(url: artworkURL)
                .frame(maxWidth: .infinity)
                .padding(.top, 18)
                .padding(.bottom, 18)
                // Ignore the sidebar's leading safe area so the artwork
                // centers on the full pane like the GTK front end
                .ignoresSafeArea(.container, edges: .leading)

            SearchField(text: $searchText)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)

            if filteredFiles.isEmpty, !searchText.isEmpty {
                noResults
            } else {
                List(filteredFiles, id: \.self, selection: $library.selectedFile) { file in
                    TrackRow(file: file) {
                        library.remove(file)
                    }
                }.listStyle(.sidebar)
                .onAppear(perform: ensureSelection)
                .onChange(of: filteredFiles) { _, _ in ensureSelection() }
                .onChange(of: library.selectedFile) { _, selected in
                    if selected == nil {
                        ensureSelection()
                    }
                }
            }
        }
        .background {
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
        guard !filteredFiles.isEmpty else {
            library.selectedFile = nil
            return
        }
        if let selected = library.selectedFile, filteredFiles.contains(selected) {
            return
        }
        library.selectedFile = filteredFiles.first
    }

    private var artworkURL: URL? {
        library.folder.flatMap { Artwork.find(in: $0) }
    }

    private var filteredFiles: [URL] {
        guard !searchText.isEmpty else { return library.files }
        return library.files.filter {
            $0.lastPathComponent.localizedCaseInsensitiveContains(searchText)
        }
    }
}

private struct TrackRow: View {
    let file: URL
    let remove: () -> Void

    @State private var isHovering = false

    var body: some View {
        Text(file.deletingPathExtension().lastPathComponent)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .trailing) {
                if isHovering {
                    Button(action: remove) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Remove from list")
                    .accessibilityLabel("Remove from list")
                }
            }
            .onHover { isHovering = $0 }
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
