import AppKit
import SwiftUI
import XCTest

@MainActor
final class ContentViewTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")
    private var library: Library!

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
        library = Library()
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        library = nil
        super.tearDown()
    }

    private func host() -> TestSupport.HostedView {
        TestSupport.HostedView(
            ContentView(library: library, openFolder: {}),
            size: NSSize(width: 700, height: 520),
        )
    }

    func testRendersEmptyStateBeforeOpeningFolder() {
        let host = host()

        XCTAssertNil(library.folder)
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.35), 100)
    }

    func testSwitchesToDetailsAfterOpeningFolder() {
        let host = host()
        let empty = host.render()

        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)
        library.open(folder)
        TestSupport.settle(0.4)

        XCTAssertEqual(library.files.count, 1)
        XCTAssertGreaterThan(TestSupport.differingPixels(empty, host.render()), 0)
    }

    func testShowsToastAfterOpeningFolder() {
        let host = host()
        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)

        library.open(folder)
        TestSupport.settle()

        XCTAssertEqual(library.toast?.message, "Opened 1 file")
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.3), 100)
    }
}
