import Foundation

enum Artwork {
    private static let prioritizedNames = ["cover.png", "cover.jpg", "folder.png", "folder.jpg"]

    /// Finds the artwork image of a folder like the GTK front end does,
    /// preferring well-known file names
    static func find(in folder: URL) -> URL? {
        let contents =
            (try? FileManager.default.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles],
            )) ?? []

        var byLowerName: [String: URL] = [:]
        for url in contents.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            byLowerName[url.lastPathComponent.lowercased()] = url
        }

        for name in prioritizedNames {
            if let url = byLowerName[name], url.isRegularFile {
                return url
            }
        }

        let imageExtensions: Set<String> = ["png", "jpg"]
        return contents.first {
            imageExtensions.contains($0.pathExtension.lowercased()) && $0.isRegularFile
        }
    }
}

private extension URL {
    var isRegularFile: Bool {
        (try? resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
    }
}
