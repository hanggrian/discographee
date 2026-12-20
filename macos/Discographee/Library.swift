import Combine
import Foundation

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

@MainActor
final class Library: ObservableObject {
    enum Dialog: String, Identifiable {
        case noMusicBrainzID
        case musicBrainzFailure

        var id: String { rawValue }

        var title: String {
            switch self {
            case .noMusicBrainzID: "No MusicBrainz ID found"
            case .musicBrainzFailure: "MusicBrainz lookup failed"
            }
        }

        var message: String {
            switch self {
            case .noMusicBrainzID:
                "Discographee could not find a MusicBrainz ID for these files."
            case .musicBrainzFailure:
                "Discographee could not load metadata from MusicBrainz."
            }
        }
    }

    private enum PendingAction {
        case openFolder(URL)
        case clearFiles
    }

    @Published private(set) var folder: URL?
    @Published private(set) var files: [TrackFile] = []
    @Published private(set) var toast: Toast?
    @Published private(set) var artworkURL: URL?
    @Published private(set) var hasUnsavedChanges = false
    @Published private(set) var isSyncing = false
    @Published private(set) var isDownloadingArtwork = false
    @Published var searchText = ""
    @Published var selectedFile: TrackFile? {
        didSet { updateArtwork() }
    }
    @Published var isImportingFolder = false
    @Published var dialog: Dialog?
    @Published var showsSaveChangesDialog = false

    private static let audioExtensions: Set<String> = [
        "aac",
        "flac",
        "m4a",
        "mp3",
        "mp4",
        "ogg",
        "wav",
        "wma",
    ]

    private var fileObservers: [AnyCancellable] = []
    private var toastTask: Task<Void, Never>?
    private var pendingAction: PendingAction?

    init() {
        $files
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshState() }
            .store(in: &fileObservers)
    }

    var filteredFiles: [TrackFile] {
        guard !searchText.isEmpty else { return files }
        return files.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    func requestOpen(_ folder: URL) {
        if hasUnsavedChanges {
            pendingAction = .openFolder(folder)
            showsSaveChangesDialog = true
        } else {
            open(folder)
        }
    }

    func open(_ folder: URL) {
        let folder = folder.standardizedFileURL
        guard folder.isDirectory else { return }

        // Only replace the current list if the folder contains audio
        let urls =
            Self.audioFiles(
                in: folder,
                includeSubfolders:
                    UserDefaults.standard.bool(
                        forKey: SettingsKeys.includeSubfolders,
                    ),
            )
        guard !urls.isEmpty else {
            showToast("No audio files found")
            return
        }

        self.folder = folder
        files = urls.map(TrackFile.init)
        observeFiles()
        searchText = ""
        selectedFile = files.first
        updateArtwork()
        showToast(
            urls.count == 1
                ? "Opened 1 file"
                : "Opened \(urls.count) files",
        )
    }

    func remove(_ file: TrackFile) {
        guard let index = files.firstIndex(where: { $0 === file }) else { return }
        files.remove(at: index)
        guard !files.isEmpty else {
            clear()
            return
        }
        if selectedFile === file {
            selectedFile = files[min(index, files.count - 1)]
        }
    }

    func requestClear() {
        if hasUnsavedChanges {
            pendingAction = .clearFiles
            showsSaveChangesDialog = true
        } else {
            clear()
        }
    }

    func clear() {
        folder = nil
        files = []
        selectedFile = nil
        searchText = ""
        updateArtwork()
    }

    func resolveSaveChanges(discard: Bool) {
        showsSaveChangesDialog = false
        if discard {
            performPendingAction()
        } else if saveAll() {
            performPendingAction()
        }
    }

    func cancelSaveChanges() {
        showsSaveChangesDialog = false
        pendingAction = nil
    }

    @discardableResult
    func saveAll() -> Bool {
        var saved = 0
        var failed = 0
        for file in files where file.isModified {
            if file.save() == nil {
                saved += 1
            } else {
                failed += 1
            }
        }
        refreshState()

        if failed > 0 {
            showToast(failed == 1 ? "Could not save 1 file" : "Could not save \(failed) files")
            return false
        }
        if saved > 0 {
            showToast(saved == 1 ? "Saved 1 file" : "Saved \(saved) files")
        }
        return true
    }

    // MARK: - MusicBrainz

    func syncMetadata() {
        guard !isSyncing else { return }

        var albumIDs: [String] = []
        var trackIDs: [String] = []
        for file in files {
            file.loadTags()
            let albumID = file.tagValue(.albumId).trimmingCharacters(in: .whitespaces)
            let trackID = file.tagValue(.trackId).trimmingCharacters(in: .whitespaces)
            if !albumID.isEmpty, !albumIDs.contains(albumID) {
                albumIDs.append(albumID)
            }
            if !trackID.isEmpty, !trackIDs.contains(trackID) {
                trackIDs.append(trackID)
            }
        }

        // Album-focused: one lookup, preferring the album ID over track IDs
        if let albumID = albumIDs.first {
            startLookup(entity: "release", mbid: albumID)
        } else if let trackID = trackIDs.first {
            startLookup(entity: "recording", mbid: trackID)
        } else if let terms = musicBrainzSearchTerms() {
            startSearch(artist: terms.artist, album: terms.album)
        } else {
            dialog = .noMusicBrainzID
        }
    }

    private func startLookup(entity: String, mbid: String) {
        isSyncing = true
        Task {
            let data =
                await Task.detached {
                    entity == "release"
                        ? Core.lookupRelease(mbid)
                        : Core.lookupRecording(mbid)
                }.value
            finishSync(entity: entity, data: data)
        }
    }

    private func startSearch(artist: String, album: String) {
        isSyncing = true
        Task {
            let results =
                await Task.detached {
                    Core.searchReleases(artist: artist, album: album)
                }.value
            guard let mbid = results.first?["id"] as? String else {
                isSyncing = false
                dialog = .noMusicBrainzID
                return
            }
            // Reuse the normal lookup path with the discovered ID
            startLookup(entity: "release", mbid: mbid)
        }
    }

    private func finishSync(entity: String, data: [String: Any]?) {
        isSyncing = false
        guard let data else {
            dialog = .musicBrainzFailure
            return
        }

        let count = entity == "release" ? applyRelease(data) : applyRecording(data)
        refreshState()
        showToast(
            count == 1
                ? "Applied MusicBrainz metadata to 1 file"
                : "Applied MusicBrainz metadata to \(count) files",
        )
    }

    private func applyRelease(_ data: [String: Any]) -> Int {
        var remaining = data["tracks"] as? [[String: Any]] ?? []
        let artist = (data["artists"] as? [String] ?? []).joined(separator: ", ")
        let genre = (data["genres"] as? [String] ?? []).joined(separator: "; ")
        let trackTotal = data["track_total"] as? Int ?? 0
        let releaseID = data["id"] as? String ?? ""
        let releaseGroupID = data["release_group_id"] as? String ?? ""
        let releaseArtistID = (data["artist_ids"] as? [String])?.first ?? ""
        var date = data["date"] as? String ?? ""
        if !date.isEmpty, UserDefaults.standard.bool(forKey: SettingsKeys.shortReleaseDate) {
            date = String(date.prefix(4))
        }

        var assigned: [ObjectIdentifier: [String: Any]] = [:]

        // Match by track number first, then by title, then in order
        for file in files {
            let number = file.tagValue(.trackNumber).trimmingCharacters(in: .whitespaces)
            guard !number.isEmpty else { continue }
            if let index = remaining.firstIndex(where: { trackNumber(of: $0) == number }) {
                assigned[ObjectIdentifier(file)] = remaining.remove(at: index)
            }
        }
        for file in files where assigned[ObjectIdentifier(file)] == nil {
            let title = file.tagValue(.title).trimmingCharacters(in: .whitespaces).lowercased()
            guard !title.isEmpty else { continue }
            if let index = remaining.firstIndex(where: {
                ($0["title"] as? String ?? "").lowercased() == title
            }) {
                assigned[ObjectIdentifier(file)] = remaining.remove(at: index)
            }
        }
        for file in files where assigned[ObjectIdentifier(file)] == nil {
            guard !remaining.isEmpty else { continue }
            assigned[ObjectIdentifier(file)] = remaining.removeFirst()
        }

        for file in files {
            let track = assigned[ObjectIdentifier(file)]
            file.setTagValue(.album, data["title"] as? String ?? "")
            if !artist.isEmpty {
                file.setTagValue(.albumArtist, artist)
            }
            if !genre.isEmpty {
                file.setTagValue(.genre, genre)
            }
            if !date.isEmpty {
                file.setTagValue(.date, date)
            }
            if trackTotal > 0 {
                file.setTagValue(.trackTotal, String(trackTotal))
            }
            setMusicBrainzID(.albumId, releaseID, on: file)
            setMusicBrainzID(.releaseGroupId, releaseGroupID, on: file)
            setMusicBrainzID(.albumArtistId, releaseArtistID, on: file)
            if let track {
                file.setTagValue(.trackNumber, trackNumber(of: track))
                if let disc = track["disc"] as? Int {
                    file.setTagValue(.discNumber, String(disc))
                }
                if let title = track["title"] as? String, !title.isEmpty {
                    file.setTagValue(.title, title)
                }
                let trackArtist = (track["artists"] as? [String] ?? []).joined(separator: ", ")
                if !trackArtist.isEmpty {
                    file.setTagValue(.artist, trackArtist)
                }
                setMusicBrainzID(.releaseTrackId, track["id"] as? String ?? "", on: file)
                setMusicBrainzID(.trackId, track["recording_id"] as? String ?? "", on: file)
                setMusicBrainzID(
                    .artistId,
                    (track["artist_ids"] as? [String])?.first ?? "",
                    on: file,
                )
            }
        }
        return files.count
    }

    private func applyRecording(_ data: [String: Any]) -> Int {
        let artist = (data["artists"] as? [String] ?? []).joined(separator: ", ")
        let recordingID = data["id"] as? String ?? ""
        let artistID = (data["artist_ids"] as? [String])?.first ?? ""
        for file in files {
            if let title = data["title"] as? String, !title.isEmpty {
                file.setTagValue(.title, title)
            }
            if !artist.isEmpty {
                file.setTagValue(.artist, artist)
            }
            setMusicBrainzID(.trackId, recordingID, on: file)
            setMusicBrainzID(.artistId, artistID, on: file)
        }
        return files.count
    }

    private func setMusicBrainzID(_ field: TrackFile.Field, _ value: String, on file: TrackFile) {
        guard !value.isEmpty else { return }
        file.setTagValue(field, value)
    }

    private func trackNumber(of track: [String: Any]) -> String {
        if let number = track["number"] as? Int {
            return String(number)
        }
        if let number = track["number"] as? String {
            return number
        }
        if let number = track["number"] as? Double {
            return String(Int(number))
        }
        return ""
    }

    /// Searches MusicBrainz using the first file that has an album and artist
    private func musicBrainzSearchTerms() -> (artist: String, album: String)? {
        for file in files {
            file.loadTags()
            let album = file.tagValue(.album).trimmingCharacters(in: .whitespaces)
            let albumArtist = file.tagValue(.albumArtist).trimmingCharacters(in: .whitespaces)
            let artist =
                (albumArtist.isEmpty ? file.tagValue(.artist) : albumArtist)
                    .trimmingCharacters(in: .whitespaces)
            if !album.isEmpty, !artist.isEmpty {
                return (artist, album)
            }
        }
        return nil
    }

    // MARK: - Cover art

    func downloadArtwork() {
        guard !isDownloadingArtwork, artworkURL == nil, let file = selectedFile else { return }
        file.loadTags()

        let size =
            UserDefaults.standard.string(forKey: SettingsKeys.coverArtSize)
                ?? CoverArtSize.px1200.rawValue
        let folder = file.folder.path
        let releaseID = file.tagValue(.albumId).trimmingCharacters(in: .whitespaces)
        let groupID = file.tagValue(.releaseGroupId).trimmingCharacters(in: .whitespaces)
        let terms = coverSearchTerms(file)
        guard !releaseID.isEmpty || !groupID.isEmpty || terms != nil else {
            dialog = .noMusicBrainzID
            return
        }

        // The core tries the release, its release group, then search results
        isDownloadingArtwork = true
        Task {
            let path =
                await Task.detached {
                    Core.downloadCover(
                        releaseID: releaseID,
                        releaseGroupID: groupID,
                        artist: terms?.artist ?? "",
                        album: terms?.album ?? "",
                        size: size,
                        folder: folder,
                    )
                }.value
            finishCoverDownload(path)
        }

    }

    private func coverSearchTerms(_ file: TrackFile) -> (artist: String, album: String)? {
        let album = file.tagValue(.album).trimmingCharacters(in: .whitespaces)
        let albumArtist = file.tagValue(.albumArtist).trimmingCharacters(in: .whitespaces)
        let artist =
            (albumArtist.isEmpty ? file.tagValue(.artist) : albumArtist)
                .trimmingCharacters(in: .whitespaces)
        if !album.isEmpty, !artist.isEmpty {
            return (artist, album)
        }
        return musicBrainzSearchTerms()
    }

    private func finishCoverDownload(_ path: String?) {
        isDownloadingArtwork = false
        guard path != nil else {
            showToast("Could not download the artwork")
            return
        }
        updateArtwork()
        showToast("Artwork downloaded")
    }

    // MARK: - State

    private func observeFiles() {
        fileObservers.removeAll()
        refreshState()
        for file in files {
            file
                .objectWillChange
                .receive(on: RunLoop.main)
                .sink { [weak self] _ in
                    DispatchQueue.main.async { self?.refreshState() }
                }.store(in: &fileObservers)
        }
    }

    private func refreshState() {
        hasUnsavedChanges = files.contains { $0.isModified }
    }

    private func performPendingAction() {
        let action = pendingAction
        pendingAction = nil
        switch action {
        case .openFolder(let folder): open(folder)
        case .clearFiles: clear()
        case nil: break
        }
    }

    private func updateArtwork() {
        artworkURL = selectedFile.flatMap { Artwork.find(in: $0.folder) }
    }

    private func showToast(_ message: String) {
        let toast = Toast(message: message)
        toastTask?.cancel()
        self.toast = toast
        toastTask =
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled, let self, self.toast?.id == toast.id else { return }
                self.toast = nil
            }
    }

    private static func audioFiles(in folder: URL, includeSubfolders: Bool) -> [URL] {
        let fileManager = FileManager.default
        let contents: [URL]
        if includeSubfolders {
            contents =
                fileManager.enumerator(
                    at: folder,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles],
                )?.allObjects.compactMap { $0 as? URL } ?? []
        } else {
            contents =
                (try? fileManager.contentsOfDirectory(
                    at: folder,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles],
                )) ?? []
        }
        return contents
            .filter {
                audioExtensions.contains($0.pathExtension.lowercased())
                    && (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
            }.sorted {
                $0.path.localizedStandardCompare($1.path) == .orderedAscending
            }
    }
}

extension URL {
    var isDirectory: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }
}
