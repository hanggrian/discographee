import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var library: Library
    let openFolder: () -> Void
    let clearFiles: () -> Void

    @State private var isDropTargeted = false

    var body: some View {
        ZStack {
            if let folder = library.folder {
                LibraryView(
                    folder: folder,
                    files: library.files,
                    openFolder: openFolder,
                    clearFiles: clearFiles,
                )
            } else {
                EmptyStateView(openFolder: openFolder)
            }

            if isDropTargeted {
                DropTargetOverlay()
            }
        }
        .frame(minWidth: 400, minHeight: 480)
        .overlay(alignment: .bottom) {
            if let toast = library.toast {
                ToastView(toast: toast)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: library.toast)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let url: URL?
            if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else if let item = item as? NSURL {
                url = item as URL
            } else {
                url = nil
            }

            guard let url else { return }
            Task { @MainActor in
                library.open(url)
            }
        }
        return true
    }
}

private struct ToastView: View {
    let toast: Toast

    var body: some View {
        Text(toast.message)
            .font(.callout)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.separator))
            .shadow(radius: 8, y: 2)
            .allowsHitTesting(false)
            .accessibilityAddTraits(.isStaticText)
    }
}

private struct DropTargetOverlay: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .strokeBorder(
                Color.accentColor,
                style: StrokeStyle(lineWidth: 3, dash: [8]),
            )
            .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                Label(
                    "Drop an album folder to add them to the file list",
                    systemImage: "folder.badge.plus",
                )
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            .padding(16)
            .allowsHitTesting(false)
    }
}
