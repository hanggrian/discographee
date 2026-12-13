import AppKit
import SwiftUI
import XCTest

@MainActor
final class ArtworkViewTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        super.tearDown()
    }

    private func artwork(url: URL?, sidebarWidth: CGFloat, isDownloading: Bool = false) -> some View {
        ArtworkView(
            url: url,
            isDownloading: isDownloading,
            sidebarWidth: sidebarWidth,
            download: {},
        )
    }

    private var cover: URL {
        let url = folder.appendingPathComponent("cover.jpg")
        TestSupport.addFiles(["cover.jpg"], to: folder)
        return url
    }

    func testEmptyArtworkRequests196Points() {
        let host =
            TestSupport.HostedView(
                artwork(url: nil, sidebarWidth: 300),
                size: NSSize(width: 300, height: 300),
            )

        XCTAssertEqual(host.fittingSize, NSSize(width: 196, height: 196))
    }

    func testEmptyArtworkShrinksWithNarrowSidebar() {
        let host =
            TestSupport.HostedView(
                artwork(url: nil, sidebarWidth: 150),
                size: NSSize(width: 150, height: 150),
            )

        XCTAssertEqual(host.fittingSize, NSSize(width: 150, height: 150))
    }

    func testFilledArtworkMatchesSidebarWidth() {
        for width in [200.0, 300.0, 400.0] {
            let host = TestSupport.HostedView(
                artwork(url: cover, sidebarWidth: width),
                size: NSSize(width: width, height: width),
            )

            XCTAssertEqual(host.fittingSize, NSSize(width: width, height: width))
        }
    }

    func testEmptyArtworkRendersDownloadButton() {
        let host =
            TestSupport.HostedView(
                artwork(url: nil, sidebarWidth: 196),
                size: NSSize(width: 196, height: 196),
            )

        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render()), 100)
        XCTAssertNotNil(host.find(HoverArea.HoverView.self))
    }

    func testHoverHighlightsDownloadButton() {
        let host =
            TestSupport.HostedView(
                artwork(url: nil, sidebarWidth: 196),
                size: NSSize(width: 196, height: 196),
            )
        let before = host.render()
        let hover = try? XCTUnwrap(host.find(HoverArea.HoverView.self))

        hover?.mouseEntered(with: TestSupport.enterExitEvent(.mouseEntered))
        TestSupport.settle()

        let entered = host.render()
        XCTAssertGreaterThan(TestSupport.differingPixels(before, entered), 0)

        hover?.mouseExited(with: TestSupport.enterExitEvent(.mouseExited))
        TestSupport.settle()

        XCTAssertGreaterThan(TestSupport.differingPixels(entered, host.render()), 0)
    }

    func testDownloadingArtworkStillShowsEmptyFrame() {
        let host =
            TestSupport.HostedView(
                artwork(url: nil, sidebarWidth: 300, isDownloading: true),
                size: NSSize(width: 300, height: 300),
            )

        XCTAssertEqual(host.fittingSize, NSSize(width: 196, height: 196))
    }
}
