import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var library: Library
    let openFolder: () -> Void

    @State private var isDropTargeted = false

    var body: some View {
        ZStack {
            if isDropTargeted {
                DropTargetOverlay()
            } else {
                content
            }
        }.frame(minWidth: 400, maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) {
            if let toast = library.toast {
                ToastView(toast: toast)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }.animation(.easeInOut(duration: 0.2), value: library.toast)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            return library.open(url)
        } isTargeted: {
            isDropTargeted = $0
        }.fileImporter(
            isPresented: $library.isImportingFolder,
            allowedContentTypes: [.folder],
        ) { result in
            if case .success(let url) = result {
                library.open(url)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if library.folder == nil {
            EmptyStateView(openFolder: openFolder)
        } else {
            Color.clear
        }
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
            ).background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                Label(
                    "Drop an album folder to add them to the file list",
                    systemImage: "folder.badge.plus",
                )
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.tint)
            }.padding(16)
            .allowsHitTesting(false)
    }
}
