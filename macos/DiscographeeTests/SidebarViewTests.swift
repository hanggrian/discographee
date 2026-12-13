import AppKit
import SwiftUI
import XCTest

@MainActor
final class SidebarViewTests: XCTestCase {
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
            SidebarView(library: library),
            size: NSSize(width: 300, height: 640),
        )
    }

    func testRendersEmptySidebar() {
        let host = host()

        XCTAssertNotNil(host.find(NSVisualEffectView.self))
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.2), 20)
    }

    func testRendersFileList() {
        TestSupport.addFiles(["01 - Snow.mp3", "02 - Oakwood.mp3"], to: folder)
        library.open(folder)
        let host = host()

        XCTAssertEqual(library.files.count, 2)
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.4), 40)
    }

    func testRendersNoResultsState() {
        TestSupport.addFiles(["01 - Snow.mp3", "02 - Oakwood.mp3"], to: folder)
        library.open(folder)
        let host = host()
        let listing = host.render()

        library.searchText = "zzz"
        TestSupport.settle()

        XCTAssertTrue(library.filteredFiles.isEmpty)
        XCTAssertGreaterThan(TestSupport.differingPixels(listing, host.render()), 0)
    }
}
