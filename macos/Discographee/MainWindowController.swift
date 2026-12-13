import AppKit
import Combine
import SwiftUI

@MainActor
final class MainWindowController: NSWindowController {
    private static let frameAutosaveName = "DiscographeeMainWindow"

    let library = Library()
    private var cancellables: Set<AnyCancellable> = []

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false,
        )
        super.init(window: window)

        window.title = AppInfo.name
        window.minSize = NSSize(width: 400, height: 480)
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        let hostingController = NSHostingController(rootView: makeContentView())
        // Keep the window independent of the SwiftUI content's fitting size.
        // Otherwise, switching between empty and library states resizes it.
        hostingController.sizingOptions = []
        window.contentViewController = hostingController
        // Assigning the controller still adopts the view's fitting size once
        window.setContentSize(NSSize(width: 1000, height: 700))
        if !window.setFrameUsingName(Self.frameAutosaveName) {
            window.center()
        }
        window.setFrameAutosaveName(Self.frameAutosaveName)
        observeLibrary()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func presentOpenPanel() {
        guard let window else { return }

        let panel = NSOpenPanel()
        panel.title = "Open Folder"
        panel.message = "Choose an album folder to edit its metadata."
        panel.prompt = "Open"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.library.open(url)
        }
    }

    func clearFiles() {
        library.clear()
    }

    private func makeContentView() -> ContentView {
        ContentView(
            library: library,
            openFolder: { [weak self] in self?.presentOpenPanel() },
            clearFiles: { [weak self] in self?.clearFiles() },
        )
    }

    private func observeLibrary() {
        library
            .$folder
            .combineLatest(library.$files)
            .receive(on: RunLoop.main)
            .sink { [weak self] folder, files in
                guard let self, let window = self.window else { return }
                window.representedURL = folder
                if folder != nil {
                    window.subtitle = files.count == 1 ? "1 file" : "\(files.count) files"
                } else {
                    window.subtitle = ""
                }
            }.store(in: &cancellables)
    }
}
