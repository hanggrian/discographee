import AppKit
import SwiftUI
import XCTest

@MainActor
final class TrackDetailsViewTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        super.tearDown()
    }

    private func makeFile() -> TrackFile {
        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)
        return TrackFile(url: folder.appendingPathComponent("01 - Snow.mp3"))
    }

    private func host(_ file: TrackFile) -> TestSupport.HostedView {
        TestSupport.HostedView(
            TrackDetailsView(file: file),
            size: NSSize(width: 520, height: 1400),
        )
    }

    func testRendersForm() {
        let host = host(makeFile())

        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.35), 200)
    }

    func testNumberRowsRejectNonDigits() {
        let file = makeFile()
        let host = host(file)

        file.setTagValue(.trackNumber, "3x")
        file.setTagValue(.trackTotal, "1a2")
        file.setTagValue(.discNumber, "d1")
        TestSupport.settle(0.3)

        XCTAssertEqual(file.tagValue(.trackNumber), "3")
        XCTAssertEqual(file.tagValue(.trackTotal), "12")
        XCTAssertEqual(file.tagValue(.discNumber), "1")
        XCTAssertNotNil(host.view)
    }

    func testRendersEditedValues() {
        let file = makeFile()
        let host = host(file)
        let original = host.render()

        file.setTagValue(.title, "Snow (Edited)")
        file.setTagValue(.artist, "Angus & Julia Stone")
        TestSupport.settle()

        XCTAssertGreaterThan(TestSupport.differingPixels(original, host.render()), 0)
    }
}
