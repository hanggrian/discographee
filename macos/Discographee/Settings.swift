import Foundation

enum SettingsKeys {
    static let includeSubfolders = "includeSubfolders"
    static let shortReleaseDate = "shortReleaseDate"
    static let coverArtSize = "coverArtSize"
}

enum CoverArtSize: String, CaseIterable, Identifiable {
    case px250 = "250"
    case px500 = "500"
    case px1200 = "1200"

    var id: String { rawValue }

    var label: String { "\(rawValue) px" }
}
