import AppKit
import Combine
import SwiftUI

@MainActor
final class MainWindowController: NSWindowController, NSToolbarDelegate, NSToolbarItemValidation {
    let library = Library()
    private var cancellables: Set<AnyCancellable> = []
    private var toolbar: NSToolbar?
    private var sidebarItem: NSSplitViewItem?

    init() {
        let window =
            NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false,
            )
        super.init(window: window)

        window.title = AppInfo.name
        window.minSize = NSSize(width: 648, height: 421)
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        // Always start at the default size, like GTK's default-width and
        // default-height, and keep AppKit state restoration from
        // resurrecting stale window sizes.
        window.isRestorable = false
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        let toolbar = NSToolbar(identifier: "MainToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        self.toolbar = toolbar
        window.toolbar = toolbar
        window.toolbarStyle = .unified

        let sidebarItem =
            NSSplitViewItem(sidebarWithViewController: hostingController(
                SidebarView(library: library),
            ))
        sidebarItem.minimumThickness = 200
        sidebarItem.maximumThickness = 400
        sidebarItem.canCollapse = true
        self.sidebarItem = sidebarItem

        let detailItem = NSSplitViewItem(viewController: hostingController(makeContentView()))
        // 448 pt keeps the Number/Total/Disc row on one line. Below 447
        // the "Number" label wraps into two lines
        detailItem.minimumThickness = 448

        let splitController = NSSplitViewController()
        splitController.addSplitViewItem(sidebarItem)
        splitController.addSplitViewItem(detailItem)
        window.contentViewController = splitController
        window.setFrame(NSRect(x: 0, y: 0, width: 1000, height: 700), display: false)
        window.center()
        observeLibrary()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func openFolder() {
        // Presented by ContentView's SwiftUI fileImporter
        library.isImportingFolder = true
    }

    func clearFiles() {
        library.requestClear()
    }

    /// Hosts SwiftUI content without letting its fitting size participate in
    /// the window's Auto Layout, which would otherwise raise the window's
    /// minimum height to whatever the current content wants.
    private func hostingController(_ content: some View) -> NSViewController {
        let controller = NSViewController()
        let container = NoIntrinsicSizeView()
        controller.view = container

        let hostingView = NSHostingView(rootView: content)
        hostingView.frame = container.bounds
        hostingView.autoresizingMask = [.width, .height]
        container.addSubview(hostingView)
        return controller
    }

    private func makeContentView() -> ContentView {
        ContentView(
            library: library,
            openFolder: { [weak self] in self?.openFolder() },
        )
    }

    private func observeLibrary() {
        library
            .$selectedFile
            .combineLatest(library.$files)
            .receive(on: RunLoop.main)
            .sink { [weak self] file, files in
                guard let self, let window = self.window else { return }
                let folder = file?.folder ?? library.folder
                window.title = folder?.lastPathComponent ?? AppInfo.name
                window.subtitle =
                    files.isEmpty
                        ? ""
                        : files.count == 1 ? "1 audio file" : "\(files.count) audio files"
                updateChrome(hasFolder: !files.isEmpty)
            }.store(in: &cancellables)

        library
            .$hasUnsavedChanges
            .combineLatest(library.$isSyncing)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _ in
                self?.toolbar?.validateVisibleItems()
            }.store(in: &cancellables)
    }

    /// Shows the header only while a folder is open. The empty state runs
    /// without a header and with the sidebar collapsed.
    private func updateChrome(hasFolder: Bool) {
        guard let window, let toolbar else { return }
        sidebarItem?.isCollapsed = !hasFolder
        window.toolbar = hasFolder ? toolbar : nil
        window.titleVisibility = hasFolder ? .visible : .hidden
        updateMinimumSize()
    }

    private func updateMinimumSize() {
        guard let window else { return }
        // 430 pt fits exactly three list rows under the artwork of a
        // sidebar at its 200 pt minimum, plus the 10 pt inset below the
        // last row to match the pill's left inset, without resizing the
        // window when the sidebar width changes. AppKit raises the
        // interactive minimum by the 20 pt toolbar chrome on top of
        // minSize.
        let hasFolder = !library.files.isEmpty
        window.minSize = NSSize(width: 648, height: hasFolder ? 410 : 421)
        let minHeight: CGFloat = hasFolder ? 430 : 421
        // minSize only constrains interactive resizing, so grow a window
        // restored shorter than the current minimum
        if window.frame.height < minHeight {
            var frame = window.frame
            frame.origin.y -= minHeight - frame.height
            frame.size.height = minHeight
            window.setFrame(frame, display: true)
        }
    }

    // MARK: - Toolbar

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            .toggleSidebar,
            .sidebarTrackingSeparator,
            .flexibleSpace,
            .openFolder,
            .fileActions,
            .saveFiles,
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool,
    ) -> NSToolbarItem? {
        switch itemIdentifier {
        case .toggleSidebar,
             .sidebarTrackingSeparator:
            // System-provided items
            return nil
        case .openFolder:
            return makeItem(
                identifier: .openFolder,
                label: "Open Folder",
                systemImage: "folder",
                action: #selector(openFolderAction(_:)),
            )
        case .fileActions:
            return makeFileActionsGroup()
        case .saveFiles:
            return makeItem(
                identifier: .saveFiles,
                label: "Save",
                systemImage: "square.and.arrow.down",
                action: #selector(saveFilesAction(_:)),
            )
        default:
            return nil
        }
    }

    func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        switch item.itemIdentifier {
        case .clearFiles:
            return !library.files.isEmpty
        case .syncMetadata:
            return !library.isSyncing
        case .saveFiles:
            return library.hasUnsavedChanges
        default:
            return true
        }
    }

    @objc private func openFolderAction(_ sender: Any?) {
        openFolder()
    }

    @objc private func clearFilesAction(_ sender: Any?) {
        clearFiles()
    }

    private func makeItem(
        identifier: NSToolbarItem.Identifier,
        label: String,
        systemImage: String,
        action: Selector?,
    ) -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = label
        item.paletteLabel = label
        item.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: label)
        item.target = self
        item.action = action
        return item
    }

    private func makeFileActionsGroup() -> NSToolbarItemGroup {
        let clearImage =
            NSImage(systemSymbolName: "trash", accessibilityDescription: "Clear files")!
        let syncImage =
            NSImage(
                systemSymbolName: "arrow.triangle.2.circlepath",
                accessibilityDescription: "Sync metadata",
            )!
        let group =
            NSToolbarItemGroup(
                itemIdentifier: .fileActions,
                images: [clearImage, syncImage],
                selectionMode: .momentary,
                labels: ["Clear files", "Sync metadata"],
                target: self,
                action: #selector(fileActionsClicked(_:)),
            )
        group.label = "File Actions"
        group.paletteLabel = "File Actions"
        return group
    }

    @objc private func fileActionsClicked(_ sender: NSToolbarItemGroup) {
        switch sender.selectedIndex {
        case 0: clearFiles()
        case 1: library.syncMetadata()
        default: break
        }
    }

    @objc private func saveFilesAction(_ sender: Any?) {
        library.saveAll()
    }
}

private final class NoIntrinsicSizeView: NSView {
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }
}

extension NSToolbarItem.Identifier {
    static let openFolder = NSToolbarItem.Identifier("OpenFolder")
    static let fileActions = NSToolbarItem.Identifier("FileActions")
    static let clearFiles = NSToolbarItem.Identifier("ClearFiles")
    static let syncMetadata = NSToolbarItem.Identifier("SyncMetadata")
    static let saveFiles = NSToolbarItem.Identifier("SaveFiles")
}
