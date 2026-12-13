import AppKit
import SwiftUI
import XCTest

@MainActor
final class HoverAreaTests: XCTestCase {
    func testTrackingAreaCoversVisibleBounds() {
        let view = HoverArea.HoverView()
        view.updateTrackingAreas()

        XCTAssertEqual(view.trackingAreas.count, 1)
        XCTAssertTrue(view.trackingAreas[0].options.contains(.mouseEnteredAndExited))
        XCTAssertTrue(view.trackingAreas[0].options.contains(.activeInKeyWindow))
        XCTAssertTrue(view.trackingAreas[0].options.contains(.inVisibleRect))
    }

    func testDoesNotInterceptHitTesting() {
        let view = HoverArea.HoverView()
        view.frame = NSRect(x: 0, y: 0, width: 100, height: 100)

        XCTAssertNil(view.hitTest(NSPoint(x: 50, y: 50)))
    }

    func testReportsEnterAndExit() {
        let view = HoverArea.HoverView()
        var events: [Bool] = []
        view.onChange = { events.append($0) }

        view.mouseEntered(with: TestSupport.enterExitEvent(.mouseEntered))
        view.mouseExited(with: TestSupport.enterExitEvent(.mouseExited))

        XCTAssertEqual(events, [true, false])
    }

    func testHostedAreaIsPlacedInViewTree() {
        let host =
            TestSupport.HostedView(
                Color.clear.frame(width: 120, height: 40).background(HoverArea { _ in }),
                size: NSSize(width: 120, height: 40),
            )

        XCTAssertNotNil(host.find(HoverArea.HoverView.self))
    }
}
