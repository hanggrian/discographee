import SwiftUI

struct TrackDetailsView: View {
    @ObservedObject var file: TrackFile

    var body: some View {
        GeometryReader { proxy in
            form
                // Content scrolls under the transparent titlebar. SwiftUI does
                // not add the window's scroll edge effect for hosted views.
                .overlay(alignment: .top) {
                    scrollEdge(height: proxy.safeAreaInsets.top)
                }
        }
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                fileInfoBar
                    .padding(.top, 36)
                    .padding(.bottom, 2)

                Form {
                    Section {
                        TextField("Filename", text: binding(.filename))
                    }

                    Section {
                        ForEach(TrackFile.metadataFields, id: \.field) { row in
                            TextField(row.title, text: binding(row.field))
                        }
                    }

                    Section {
                        HStack(spacing: 24) {
                            NumberField(title: "Number", text: binding(.trackNumber))
                                .frame(maxWidth: .infinity)
                            NumberField(title: "Total", text: binding(.trackTotal))
                                .frame(maxWidth: .infinity)
                            NumberField(title: "Disc", text: binding(.discNumber))
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Section("Lyrics") {
                        TextEditor(text: binding(.lyrics))
                            .scrollContentBackground(.hidden)
                            .frame(height: 240)
                    }
                }.formStyle(.grouped)
            }.padding(.bottom, 24)
            .padding(.horizontal, 12)
            .frame(maxWidth: 576)
            .frame(maxWidth: .infinity)
        }
    }

    private var fileInfoBar: some View {
        let info = file.fileInfo
        return HStack(spacing: 6) {
            Text(channelsLabel(info))
                .lineLimit(1)

            Spacer(minLength: 12)

            Text(info.streamLabel ?? "")
                .lineLimit(1)

            if let quality = info.quality {
                QualityChip(quality: quality)
            }
        }.font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 22)
    }

    private func channelsLabel(_ info: FileInfo) -> String {
        if let channels = info.channelLabel, let duration = FileInfo.formatDuration(info.length) {
            return "\(channels) (\(duration))"
        }
        return info.channelLabel ?? ""
    }

    private func binding(_ field: TrackFile.Field) -> Binding<String> {
        Binding(
            get: { file.tagValue(field) },
            set: { file.setTagValue(field, $0) },
        )
    }

    private func scrollEdge(height: CGFloat) -> some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .frame(height: height)
            .offset(y: -height)
            .allowsHitTesting(false)
            .opacity(height > 0 ? 1 : 0)
    }
}

private struct QualityChip: View {
    let quality: FileInfo.Quality

    var body: some View {
        Text(quality.rawValue.uppercased())
            .font(.caption2.weight(.heavy))
            .tracking(0.5)
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 1)
            .background(tint.opacity(0.2), in: Capsule())
    }

    private var tint: Color {
        switch quality {
        case .low: .red
        case .high: .blue
        case .max: .yellow
        }
    }
}
