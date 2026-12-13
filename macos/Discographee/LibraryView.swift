import SwiftUI

struct LibraryView: View {
    let folder: URL
    let files: [URL]
    let openFolder: () -> Void
    let clearFiles: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(folder.lastPathComponent)
                        .font(.headline)
                    Text(fileCountDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Open Folder…", action: openFolder)
                Button("Clear", action: clearFiles)
            }.padding(16)

            Divider()

            List(files, id: \.self) { file in
                Label(file.lastPathComponent, systemImage: "music.note")
                    .lineLimit(1)
            }.listStyle(.inset)
        }
    }

    private var fileCountDescription: String {
        files.count == 1 ? "1 audio file" : "\(files.count) audio files"
    }
}
