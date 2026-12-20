import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKeys.includeSubfolders) private var includeSubfolders = false
    @AppStorage(SettingsKeys.shortReleaseDate) private var shortReleaseDate = false
    @AppStorage(SettingsKeys.coverArtSize) private var coverArtSize = CoverArtSize.px1200.rawValue

    var body: some View {
        Form {
            Section("General") {
                Toggle("Include subfolders", isOn: $includeSubfolders)
                Text("When opening a folder, include files from its subfolders")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Metadata") {
                Toggle("Short release date", isOn: $shortReleaseDate)
                Text("Only the year of the release date is pulled from MusicBrainz")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Artwork") {
                Picker("Cover art size", selection: $coverArtSize) {
                    ForEach(CoverArtSize.allCases) { size in
                        Text(size.label)
                            .tag(size.rawValue)
                    }
                }
                Text("Cover art pixels size downloaded from the Cover Art Archive")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
    }
}
