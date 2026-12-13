import AppKit
import XCTest

@MainActor
final class MainWindowControllerTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")
    private var controller: MainWindowController!

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
        controller = MainWindowController()
        TestSupport.settle()
    }

    override func tearDown() {
        controller.window?.close()
        controller = nil
        TestSupport.removeTemporaryFolder(folder)
        super.tearDown()
    }

    private var splitController: NSSplitViewController {
        controller.window?.contentViewController as! NSSplitViewController
    }

    func testStartsWithDefaultWindowSize() {
        // A stale saved frame must not shrink or grow the window on launch
        UserDefaults.standard.set(
            "100 100 640 480 0 0 1440 900 ",
            forKey: "NSWindow Frame DiscographeeMainWindow",
        )
        defer {
            UserDefaults.standard.removeObject(forKey: "NSWindow Frame DiscographeeMainWindow")
        }
        let relaunched = MainWindowController()
        defer { relaunched.window?.close() }
        TestSupport.settle()

        XCTAssertEqual(relaunched.window?.frame.size, NSSize(width: 1000, height: 700))
    }

    func testStartsWithCollapsedSidebarAndNoToolbar() {
        let window = try? XCTUnwrap(controller.window)

        XCTAssertEqual(window?.title, AppInfo.name)
        XCTAssertTrue(splitController.splitViewItems[0].isCollapsed)
        XCTAssertNil(window?.toolbar)
        XCTAssertEqual(window?.minSize.width, 648)
        XCTAssertEqual(window?.minSize.height, 421)
    }

    func testOpeningFolderShowsToolbarAndHeader() {
        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)
        controller.library.open(folder)
        TestSupport.settle()

        let window = try? XCTUnwrap(controller.window)

        XCTAssertNotNil(window?.toolbar)
        XCTAssertFalse(splitController.splitViewItems[0].isCollapsed)
        XCTAssertEqual(window?.title, folder.lastPathComponent)
        XCTAssertEqual(window?.subtitle, "1 audio file")
        XCTAssertEqual(window?.minSize.height, 430)
        XCTAssertGreaterThanOrEqual(window?.frame.height ?? 0, 424)
    }

    func testToolbarItemsMatchActions() {
        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)
        controller.library.open(folder)
        TestSupport.settle()

        XCTAssertEqual(
            controller.window?.toolbar?.items.map(\.itemIdentifier),
            [
                .toggleSidebar,
                .sidebarTrackingSeparator,
                .flexibleSpace,
                .openFolder,
                .fileActions,
                .saveFiles,
            ],
        )
    }

    func testClearingFolderCollapsesSidebarAgain() {
        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)
        controller.library.open(folder)
        TestSupport.settle()

        controller.library.clear()
        TestSupport.settle()

        XCTAssertTrue(splitController.splitViewItems[0].isCollapsed)
        XCTAssertNil(controller.window?.toolbar)
        XCTAssertEqual(controller.window?.minSize.height, 421)
    }
}
