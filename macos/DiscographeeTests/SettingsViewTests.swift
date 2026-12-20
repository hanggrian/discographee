import AppKit
import SwiftUI
import XCTest

@MainActor
final class SettingsViewTests: XCTestCase {
    func testCoverArtSizes() {
        XCTAssertEqual(CoverArtSize.allCases, [.px250, .px500, .px1200])
        XCTAssertEqual(CoverArtSize.px250.label, "250 px")
        XCTAssertEqual(CoverArtSize.px500.label, "500 px")
        XCTAssertEqual(CoverArtSize.px1200.label, "1200 px")
        XCTAssertEqual(CoverArtSize(rawValue: "1200"), .px1200)
    }

    func testStoredKeysMatchGTKSettings() {
        XCTAssertEqual(SettingsKeys.includeSubfolders, "includeSubfolders")
        XCTAssertEqual(SettingsKeys.shortReleaseDate, "shortReleaseDate")
        XCTAssertEqual(SettingsKeys.coverArtSize, "coverArtSize")
    }

    func testUsesFixed420PointWidth() {
        UserDefaults.standard.removeObject(forKey: SettingsKeys.includeSubfolders)
        UserDefaults.standard.removeObject(forKey: SettingsKeys.shortReleaseDate)
        UserDefaults.standard.removeObject(forKey: SettingsKeys.coverArtSize)

        let host = TestSupport.HostedView(SettingsView(), size: NSSize(width: 420, height: 400))

        XCTAssertEqual(host.fittingSize.width, 420)
        XCTAssertGreaterThan(TestSupport.drawnPixels(host.render(), threshold: 0.2), 50)
    }

    func testStoredValuesDoNotBreakLayout() {
        UserDefaults.standard.set(true, forKey: SettingsKeys.includeSubfolders)
        UserDefaults.standard.set(true, forKey: SettingsKeys.shortReleaseDate)
        UserDefaults.standard.set(CoverArtSize.px500.rawValue, forKey: SettingsKeys.coverArtSize)
        defer {
            UserDefaults.standard.removeObject(forKey: SettingsKeys.includeSubfolders)
            UserDefaults.standard.removeObject(forKey: SettingsKeys.shortReleaseDate)
            UserDefaults.standard.removeObject(forKey: SettingsKeys.coverArtSize)
        }

        let host = TestSupport.HostedView(SettingsView(), size: NSSize(width: 420, height: 400))

        XCTAssertEqual(host.fittingSize.width, 420)
    }
}
