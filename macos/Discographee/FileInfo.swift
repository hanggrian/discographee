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
    let streamLabel: String?

    init(path: String) {
        let data = Core.readFileInfo(path) ?? [:]
        format = data["format"] as? String ?? ""
        channels = data["channels"] as? Int
        length = data["length"] as? Double
        sampleRate = data["sample_rate"] as? Int
        bitsPerSample = data["bits_per_sample"] as? Int
        bitrate = data["bitrate"] as? Int
        quality = (data["quality"] as? String).flatMap(Quality.init(rawValue:))
        streamLabel = data["stream_label"] as? String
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
}
