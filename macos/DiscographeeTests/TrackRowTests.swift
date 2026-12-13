import AppKit
import SwiftUI
import XCTest

@MainActor
final class TrackRowTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        super.tearDown()
    }

    private func makeFile(_ name: String = "Track One.mp3") -> TrackFile {
        TestSupport.addFiles([name], to: folder)
        return TrackFile(url: folder.appendingPathComponent(name))
    }

    private func host(_ file: TrackFile) -> TestSupport.HostedView {
        TestSupport.HostedView(
            TrackRow(file: file, remove: {}),
            size: NSSize(width: 240, height: 32),
        )
    }

    func testRendersTrackName() {
        let host = host(makeFile())

        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.4), 20)
    }

    func testShowsModifiedIndicatorAfterEditing() {
        let file = makeFile()
        let host = host(file)
        let clean = host.render()

        file.setTagValue(.title, "Changed")
        TestSupport.settle()

        XCTAssertTrue(file.isModified)
        XCTAssertGreaterThan(TestSupport.differingPixels(clean, host.render()), 0)
    }

    func testHoverRevealsRemoveButton() {
        let host = host(makeFile())
        let rest = host.render()
        let hover = try? XCTUnwrap(host.find(HoverArea.HoverView.self))

        hover?.mouseEntered(with: TestSupport.enterExitEvent(.mouseEntered))
        TestSupport.settle()

        let entered = host.render()
        XCTAssertGreaterThan(TestSupport.differingPixels(rest, entered), 0)

        hover?.mouseExited(with: TestSupport.enterExitEvent(.mouseExited))
        TestSupport.settle()

        XCTAssertGreaterThan(TestSupport.differingPixels(entered, host.render()), 0)
    }
}
