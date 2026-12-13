import AppKit
import SwiftUI
import XCTest

@MainActor
final class EmptyStateViewTests: XCTestCase {
    func testRendersContent() {
        let host =
            TestSupport.HostedView(
                EmptyStateView(openFolder: {}),
                size: NSSize(width: 640, height: 400),
            )

        XCTAssertGreaterThan(host.fittingSize.width, 0)
        XCTAssertGreaterThan(host.fittingSize.height, 0)
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.35), 100)
    }
}
