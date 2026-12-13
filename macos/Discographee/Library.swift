import Combine
import Foundation

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let message: String
}

@MainActor
final class Library: ObservableObject {
    @Published private(set) var folder: URL?
    @Published private(set) var files: [URL] = []
    @Published private(set) var toast: Toast?
    @Published var selectedFile: URL?
    @Published var isImportingFolder = false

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

    private var toastTask: Task<Void, Never>?

    @discardableResult
    func open(_ folder: URL) -> Bool {
        let folder = folder.standardizedFileURL
        guard folder.isDirectory else { return false }

        // Only replace the current list if the folder contains audio
        let audioFiles = Self.audioFiles(in: folder)
        guard !audioFiles.isEmpty else {
            showToast("No audio files found")
            return false
        }

        self.folder = folder
        files = audioFiles
        selectedFile = audioFiles.first
        showToast(
            audioFiles.count == 1
                ? "Opened 1 file"
                : "Opened \(audioFiles.count) files",
        )
        return true
    }

    func remove(_ file: URL) {
        guard let index = files.firstIndex(of: file) else { return }
        files.remove(at: index)
        guard !files.isEmpty else {
            clear()
            return
        }
        if selectedFile == file {
            selectedFile = files[min(index, files.count - 1)]
        }
    }

    func clear() {
        folder = nil
        files = []
        selectedFile = nil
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

    private static func audioFiles(in folder: URL) -> [URL] {
        let contents =
            (try? FileManager.default.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles],
            )) ?? []
        return contents
            .filter { audioExtensions.contains($0.pathExtension.lowercased()) }
            .sorted {
                $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) ==
                    .orderedAscending
            }
    }
}

extension URL {
    var isDirectory: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
    }
}
