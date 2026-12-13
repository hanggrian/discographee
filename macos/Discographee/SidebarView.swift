import AppKit
import SwiftUI

struct SidebarView: View {
    @ObservedObject var library: Library

    var body: some View {
        VStack(spacing: 0) {
            ArtworkView(
                url: library.artworkURL,
                isDownloading: library.isDownloadingArtwork,
                download: library.downloadArtwork,
            ).frame(maxWidth: .infinity)
            .padding(.top, 18)
            .padding(.bottom, 18)
            // Ignore the sidebar's leading safe area so the artwork
            // centers on the full pane like the GTK front end
            .ignoresSafeArea(.container, edges: .leading)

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

private struct TrackRow: View {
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

private struct HoverArea: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> HoverView {
        let view = HoverView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ nsView: HoverView, context: Context) {
        nsView.onChange = onChange
    }

    final class HoverView: NSView {
        var onChange: ((Bool) -> Void)?
        private var trackingArea: NSTrackingArea?

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let trackingArea {
                removeTrackingArea(trackingArea)
            }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self,
            )
            addTrackingArea(area)
            trackingArea = area
        }

        override func mouseEntered(with event: NSEvent) {
            onChange?(true)
        }

        override func mouseExited(with event: NSEvent) {
            onChange?(false)
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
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
