import AppKit
import XCTest

@MainActor
final class MainMenuTests: XCTestCase {
    private var menu: NSMenu!

    override func setUp() {
        super.setUp()
        _ = NSApplication.shared
        menu = MainMenu.make(target: AppDelegate())
    }

    override func tearDown() {
        menu = nil
        super.tearDown()
    }

    private func submenu(_ title: String) throws -> NSMenu {
        let item = try XCTUnwrap(menu.items.first { $0.title == title })
        return try XCTUnwrap(item.submenu)
    }

    private func item(_ title: String, in menu: NSMenu) throws -> NSMenuItem {
        try XCTUnwrap(menu.items.first { $0.title == title })
    }

    func testBuildsTopLevelMenus() {
        XCTAssertEqual(
            menu.items.map(\.title),
            [AppInfo.name, "File", "Edit", "View", "Window", "Help"],
        )
    }

    func testFileMenuContainsFolderAndSaveActions() throws {
        let file = try submenu("File")

        XCTAssertEqual(try item("Open Folder…", in: file).keyEquivalent, "o")
        XCTAssertEqual(
            try item("Open Folder…", in: file).keyEquivalentModifierMask,
            [.command],
        )

        let sync = try item("Sync Metadata", in: file)
        XCTAssertEqual(sync.action, #selector(AppDelegate.syncMetadata(_:)))

        let save = try item("Save Files", in: file)
        XCTAssertEqual(save.keyEquivalent, "s")
        XCTAssertEqual(save.action, #selector(AppDelegate.saveFiles(_:)))
    }

    func testApplicationMenuContainsSettingsAndQuit() throws {
        let app = try submenu(AppInfo.name)

        XCTAssertEqual(try item("Settings…", in: app).keyEquivalent, ",")
        XCTAssertEqual(try item("Quit \(AppInfo.name)", in: app).keyEquivalent, "q")
        XCTAssertEqual(try item("About \(AppInfo.name)", in: app).action, #selector(AppDelegate.showAboutPanel(_:)))
    }

    func testHelpMenuLinksToProject() throws {
        let help = try submenu("Help")

        XCTAssertEqual(try item("\(AppInfo.name) Website", in: help).action, #selector(AppDelegate.openWebsite(_:)))
        XCTAssertEqual(try item("Report an Issue", in: help).action, #selector(AppDelegate.reportIssue(_:)))
    }

    func testWindowMenuIsRegisteredWithApplication() throws {
        XCTAssertNotNil(try submenu("Window"))
        XCTAssertNotNil(NSApp.windowsMenu)
        XCTAssertNotNil(NSApp.helpMenu)
        XCTAssertNotNil(NSApp.servicesMenu)
    }
}
