import Foundation

/// Stream information of an audio file, read from the core library
struct FileInfo {
    enum Quality: String {
        case low
        case high
        case max
    }

    let format: String
    let channels: Int?
    let length: Double?
    let sampleRate: Int?
    let bitsPerSample: Int?
    let bitrate: Int?
    let quality: Quality?

    init(path: String) {
        let data = Core.readFileInfo(path) ?? [:]
        format = data["format"] as? String ?? ""
        channels = data["channels"] as? Int
        length = data["length"] as? Double
        sampleRate = data["sample_rate"] as? Int
        bitsPerSample = data["bits_per_sample"] as? Int
        bitrate = data["bitrate"] as? Int
        quality = (data["quality"] as? String).flatMap(Quality.init(rawValue:))
    }

    /// Human-readable stream description, e.g. "44.1 kHz / 16 bit FLAC"
    var streamLabel: String? {
        var parts: [String] = []
        if let sampleRate = Self.formatSampleRate(sampleRate) {
            parts.append(sampleRate)
        }
        if let bitsPerSample {
            parts.append("\(bitsPerSample) bit")
        }
        if format == "MP3", let bitrate {
            parts.append("\(bitrate) kbps")
        }

        let description = parts.joined(separator: " / ")
        if !format.isEmpty {
            return description.isEmpty ? format : "\(description) \(format)"
        }
        return description.isEmpty ? nil : description
    }

    var channelLabel: String? {
        switch channels {
        case 1: return "Mono"
        case 2: return "Stereo"
        case let channels?: return "\(channels) channels"
        case nil: return nil
        }
    }

    static func formatDuration(_ seconds: Double?) -> String? {
        guard let seconds else { return nil }
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return "\(hours):\(String(format: "%02d", minutes)):\(String(format: "%02d", secs))"
        }
        return "\(minutes):\(String(format: "%02d", secs))"
    }

    private static func formatSampleRate(_ rate: Int?) -> String? {
        guard let rate else { return nil }
        let khz = Double(rate) / 1000
        if khz == khz.rounded() {
            return "\(Int(khz)) kHz"
        }
        return String(format: "%.1f kHz", khz)
    }
}
