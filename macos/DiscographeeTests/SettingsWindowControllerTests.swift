import AppKit
import SwiftUI
import XCTest

@MainActor
final class SettingsWindowControllerTests: XCTestCase {
    func testBuildsSettingsWindow() {
        let controller = SettingsWindowController()
        defer { controller.window?.close() }
        TestSupport.settle(0.3)

        let window = try? XCTUnwrap(controller.window)

        XCTAssertEqual(window?.title, "Settings")
        XCTAssertEqual(window?.frame.width, 420)
        XCTAssertTrue(window?.contentViewController is NSHostingController<SettingsView>)
    }
}
