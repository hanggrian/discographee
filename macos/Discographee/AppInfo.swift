import Foundation

enum AppInfo {
    static let name = "Discographee"
    static let summary = "Sync album metadata"
    static let description = "Discographee is a simple app for browsing music discographies."
    static let copyright = "Copyright © 2026 Hendra Anggrian"
    static let website = URL(string: "https://hanggrian.github.io/discographee/")!
    static let issues = URL(string: "https://github.com/hanggrian/discographee/issues/")!

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
}
