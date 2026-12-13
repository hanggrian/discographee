import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    static let shared = AppDelegate()

    private var mainWindowController: MainWindowController?
    private var settingsWindowController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make(target: self)
        showMainWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool,
    ) -> Bool {
        if !flag {
            showMainWindow()
        }
        return true
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        showMainWindow()
        let folders =
            filenames
                .map { URL(fileURLWithPath: $0).standardizedFileURL }
                .filter(\.isDirectory)
        if let folder = folders.first {
            mainWindowController?.library.requestOpen(folder)
        }
        sender.reply(toOpenOrPrint: folders.isEmpty ? .failure : .success)
    }

    @objc func showAboutPanel(_ sender: Any?) {
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: AppInfo.name,
            .applicationVersion: AppInfo.version,
            .version: "Build \(AppInfo.build)",
            .credits: NSAttributedString(
                string: AppInfo.description,
                attributes: [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)],
            ),
        ]
        if let icon = NSApp.applicationIconImage {
            options[.applicationIcon] = icon
        }
        NSApp.orderFrontStandardAboutPanel(options: options)
    }

    @objc func showSettings(_ sender: Any?) {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController()
        }
        settingsWindowController?.showWindow(sender)
        settingsWindowController?.window?.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func openFolder(_ sender: Any?) {
        showMainWindow()
        mainWindowController?.openFolder()
    }

    @objc func syncMetadata(_ sender: Any?) {
        showMainWindow()
        mainWindowController?.library.syncMetadata()
    }

    @objc func saveFiles(_ sender: Any?) {
        mainWindowController?.library.saveAll()
    }

    @objc func clearFiles(_ sender: Any?) {
        mainWindowController?.clearFiles()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(syncMetadata(_:)):
            return !(mainWindowController?.library.isSyncing ?? false)
        case #selector(saveFiles(_:)):
            return mainWindowController?.library.hasUnsavedChanges ?? false
        case #selector(clearFiles(_:)):
            return !(mainWindowController?.library.files.isEmpty ?? true)
        default:
            return true
        }
    }

    @objc func openWebsite(_ sender: Any?) {
        NSWorkspace.shared.open(AppInfo.website)
    }

    @objc func reportIssue(_ sender: Any?) {
        NSWorkspace.shared.open(AppInfo.issues)
    }

    private func showMainWindow() {
        if mainWindowController == nil {
            mainWindowController = MainWindowController()
        }
        mainWindowController?.showWindow(nil)
        mainWindowController?.window?.makeKeyAndOrderFront(nil)
    }
}
