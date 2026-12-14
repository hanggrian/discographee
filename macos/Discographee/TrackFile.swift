import Foundation

/// An audio file in the list. It mirrors the GTK front end's file model: tags
/// are loaded lazily, edited values live in a draft, and saving persists them.
@MainActor
final class TrackFile: ObservableObject, Identifiable, Hashable {
    enum Field: String, CaseIterable {
        case filename = "__filename__"
        case lyrics = "__lyrics__"
        case title
        case artist
        case album
        case albumArtist = "albumartist"
        case genre
        case date
        case trackNumber = "tracknumber"
        case trackTotal = "tracktotal"
        case discNumber = "discnumber"
        case albumId = "musicbrainz_albumid"
        case albumArtistId = "musicbrainz_albumartistid"
        case artistId = "musicbrainz_artistid"
        case trackId = "musicbrainz_trackid"
        case releaseTrackId = "musicbrainz_releasetrackid"
        case releaseGroupId = "musicbrainz_releasegroupid"
    }

    /// Rows of the metadata form, in the GTK order
    static let metadataFields: [(title: String, field: Field)] = [
        ("Title", .title),
        ("Artist", .artist),
        ("Album", .album),
        ("Album artist", .albumArtist),
        ("Genre", .genre),
        ("Release date", .date),
    ]

    @Published private(set) var url: URL
    @Published private(set) var draftTags: [String: String] = [:]
    @Published private(set) var isModified = false
    @Published private var originalTags: [String: String] = [:]
    @Published private var originalLyrics = ""

    private var tagsLoaded = false
    private var lyricsLoaded = false
    private var info: FileInfo?

    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }

    var name: String { url.lastPathComponent }

    var displayName: String {
        let base = url.deletingPathExtension().lastPathComponent
        return base.isEmpty ? name : base
    }

    var folder: URL { url.deletingLastPathComponent() }

    var fileInfo: FileInfo {
        if let info {
            return info
        }
        let info = FileInfo(path: url.path)
        self.info = info
        return info
    }

    init(url: URL) {
        self.url = url
    }

    nonisolated static func == (lhs: TrackFile, rhs: TrackFile) -> Bool {
        lhs === rhs
    }

    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    func loadTags() {
        guard !tagsLoaded else { return }
        originalTags = Core.readTags(url.path)
        tagsLoaded = true
    }

    func loadLyrics() {
        guard !lyricsLoaded else { return }
        originalLyrics = Core.readLyrics(url.path) ?? ""
        lyricsLoaded = true
    }

    func originalValue(_ field: Field) -> String {
        switch field {
        case .filename:
            return name
        case .lyrics:
            loadLyrics()
            return originalLyrics
        default:
            loadTags()
            return originalTags[field.rawValue] ?? ""
        }
    }

    func tagValue(_ field: Field) -> String {
        draftTags[field.rawValue] ?? originalValue(field)
    }

    func setTagValue(_ field: Field, _ value: String) {
        loadTags()
        if value == originalValue(field) {
            draftTags.removeValue(forKey: field.rawValue)
        } else {
            draftTags[field.rawValue] = value
        }
        isModified = !draftTags.isEmpty
    }

    /// Persists the drafts to disk, returning an error message or nil
    @discardableResult
    func save() -> String? {
        guard !draftTags.isEmpty else { return nil }

        var changes: [String: Any] = [:]
        var tags: [String: String] = [:]
        for (key, value) in draftTags {
            switch Field(rawValue: key) {
            case .filename:
                changes["filename"] = value.trimmingCharacters(in: .whitespacesAndNewlines)
            case .lyrics:
                changes["lyrics"] = value
            case .some:
                tags[key] = value.trimmingCharacters(in: .whitespacesAndNewlines)
            case nil:
                continue
            }
        }
        if !tags.isEmpty {
            changes["tags"] = tags
        }
        guard !changes.isEmpty else { return nil }

        let oldPath = url.path
        guard let result = Core.saveFile(oldPath, changes: changes) else {
            return "Could not save the file"
        }

        if let newPath = result["path"] as? String, newPath != oldPath {
            url = URL(fileURLWithPath: newPath)
            info = nil
            draftTags.removeValue(forKey: Field.filename.rawValue)
        }
        if let error = result["error"] as? String, !error.isEmpty {
            return error
        }

        for (key, value) in tags {
            originalTags[key] = value
        }
        if let lyrics = changes["lyrics"] as? String {
            originalLyrics = lyrics
        }
        draftTags.removeAll()
        isModified = false
        return nil
    }
}
