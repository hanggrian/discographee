import XCTest

@MainActor
final class TrackFileTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        super.tearDown()
    }

    private func makeFile(_ name: String = "Oct 04.mp3") -> TrackFile {
        TestSupport.addFiles([name], to: folder)
        return TrackFile(url: folder.appendingPathComponent(name))
    }

    func testExposesNameAndDisplayName() {
        let file = makeFile("Oct 04.mp3")

        XCTAssertEqual(file.name, "Oct 04.mp3")
        XCTAssertEqual(file.displayName, "Oct 04")
        XCTAssertEqual(file.folder.path, folder.path)
    }

    func testDisplayNameFallsBackForExtensionlessFiles() {
        let file = makeFile("no-extension")

        XCTAssertEqual(file.displayName, "no-extension")
    }

    func testDraftValuesMarkFileModified() {
        let file = makeFile()

        XCTAssertFalse(file.isModified)
        XCTAssertEqual(file.tagValue(.title), "")

        file.setTagValue(.title, "Changed")
        XCTAssertTrue(file.isModified)
        XCTAssertEqual(file.tagValue(.title), "Changed")

        file.setTagValue(.title, "")
        XCTAssertFalse(file.isModified)
    }

    func testSavingUnmodifiedFileIsNoOp() {
        XCTAssertNil(makeFile().save())
    }

    func testSavePersistsDraftsAndClearsModifiedState() throws {
        let file = makeFile()
        file.setTagValue(.title, "Changed")
        file.setTagValue(.lyrics, "First line")

        XCTAssertNil(file.save())
        XCTAssertFalse(file.isModified)

        let reloaded = TrackFile(url: try XCTUnwrap(URL(string: file.url.absoluteString)))
        XCTAssertEqual(reloaded.tagValue(.title), "Changed")
        XCTAssertEqual(reloaded.tagValue(.lyrics), "First line")
    }

    func testSaveTrimsTextFieldsButNotLyrics() throws {
        let file = makeFile()
        file.setTagValue(.title, "  Snow  ")
        file.setTagValue(.trackNumber, "  7  ")
        file.setTagValue(.lyrics, "  First line  ")

        XCTAssertNil(file.save())

        let reloaded = TrackFile(url: file.url)
        XCTAssertEqual(reloaded.tagValue(.title), "Snow")
        XCTAssertEqual(reloaded.tagValue(.trackNumber), "7")
        XCTAssertEqual(reloaded.tagValue(.lyrics), "  First line  ")
    }

    func testReadsMetadataFieldsInGTKOrder() {
        XCTAssertEqual(
            TrackFile.metadataFields.map(\.title),
            ["Title", "Artist", "Album", "Album artist", "Genre", "Release date"],
        )
    }
}
