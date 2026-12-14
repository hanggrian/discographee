import XCTest

@MainActor
final class FileInfoTests: XCTestCase {
    func testFormatsDurations() {
        XCTAssertNil(FileInfo.formatDuration(nil))
        XCTAssertEqual(FileInfo.formatDuration(0), "0:00")
        XCTAssertEqual(FileInfo.formatDuration(65.4), "1:05")
        XCTAssertEqual(FileInfo.formatDuration(252), "4:12")
        XCTAssertEqual(FileInfo.formatDuration(3661), "1:01:01")
    }

    func testQualityValuesMatchCore() {
        XCTAssertEqual(FileInfo.Quality(rawValue: "low"), .low)
        XCTAssertEqual(FileInfo.Quality(rawValue: "high"), .high)
        XCTAssertEqual(FileInfo.Quality(rawValue: "max"), .max)
        XCTAssertNil(FileInfo.Quality(rawValue: "unknown"))
    }

    func testMissingFileOnlyKnowsTheExtension() {
        let info = FileInfo(path: "/tmp/discographee-missing-\(UUID().uuidString).mp3")

        XCTAssertEqual(info.format, "MP3")
        XCTAssertEqual(info.streamLabel, "MP3")
        XCTAssertNil(info.channelLabel)
        XCTAssertNil(info.quality)
        XCTAssertNil(info.length)
    }

    func testMP3StreamLabelHidesSampleRate() {
        let folder = TestSupport.makeTemporaryFolder()
        defer { TestSupport.removeTemporaryFolder(folder) }
        TestSupport.addMP3("track.mp3", to: folder)

        let info = FileInfo(path: folder.appendingPathComponent("track.mp3").path)

        XCTAssertEqual(info.sampleRate, 44100)
        XCTAssertEqual(info.bitrate, 128)
        XCTAssertEqual(info.streamLabel, "128 kbps MP3")
    }
}
