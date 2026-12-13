import Foundation

/// Thin bridge to the shared C core library
enum Core {
    static func readTags(_ path: String) -> [String: String] {
        guard let object = takeJSON(dc_read_tags_json(path)) else { return [:] }
        return object.compactMapValues { $0 as? String }
    }

    static func readFileInfo(_ path: String) -> [String: Any]? {
        takeJSON(dc_read_file_info_json(path))
    }

    static func readLyrics(_ path: String) -> String? {
        takeJSON(dc_read_lyrics_json(path))?["lyrics"] as? String
    }

    static func saveFile(_ path: String, changes: [String: Any]) -> [String: Any]? {
        guard let payload = encode(changes) else { return nil }
        return takeJSON(dc_save_file_json(path, payload))
    }

    static func searchReleases(artist: String, album: String) -> [[String: Any]] {
        let object = takeJSON(dc_mb_search_release_json(artist, album))
        return object?["releases"] as? [[String: Any]] ?? []
    }

    static func lookupRelease(_ mbid: String) -> [String: Any]? {
        takeJSON(dc_mb_lookup_release_json(mbid))
    }

    static func lookupRecording(_ mbid: String) -> [String: Any]? {
        takeJSON(dc_mb_lookup_recording_json(mbid))
    }

    static func downloadCover(
        releaseID: String,
        releaseGroupID: String,
        artist: String,
        album: String,
        size: String,
        folder: String,
    ) -> String? {
        takeJSON(
            dc_mb_download_cover_search_json(
                releaseID,
                releaseGroupID,
                artist,
                album,
                size,
                folder,
            ),
        )?["path"] as? String
    }

    private static func encode(_ object: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func takeJSON(_ pointer: UnsafeMutablePointer<CChar>?) -> [String: Any]? {
        guard let pointer else { return nil }
        defer { dc_free(pointer) }
        guard let data = String(cString: pointer).data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
}
