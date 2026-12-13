import XCTest

@MainActor
final class ArtworkTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        super.tearDown()
    }

    func testReturnsNilWithoutImages() {
        TestSupport.addFiles(["01 - Snow.mp3", "notes.txt"], to: folder)

        XCTAssertNil(Artwork.find(in: folder))
    }

    func testPrefersPNGOverJPEG() {
        TestSupport.addFiles(["folder.jpg", "cover.jpg", "cover.png"], to: folder)

        XCTAssertEqual(Artwork.find(in: folder)?.lastPathComponent, "cover.png")
    }

    func testPrefersPrioritizedNames() {
        TestSupport.addFiles(["artwork.jpg", "folder.jpg"], to: folder)

        XCTAssertEqual(Artwork.find(in: folder)?.lastPathComponent, "folder.jpg")
    }

    func testMatchesNamesCaseInsensitively() {
        TestSupport.addFiles(["COVER.JPG"], to: folder)

        XCTAssertEqual(Artwork.find(in: folder)?.lastPathComponent, "COVER.JPG")
    }

    func testFallsBackToAnyImage() {
        TestSupport.addFiles(["front.jpg", "01 - Snow.mp3"], to: folder)

        XCTAssertEqual(Artwork.find(in: folder)?.lastPathComponent, "front.jpg")
    }

    func testIgnoresDirectoriesNamedLikeImages() throws {
        try FileManager.default.createDirectory(
            at: folder.appendingPathComponent("cover.jpg"),
            withIntermediateDirectories: true,
        )
        TestSupport.addFiles(["front.png"], to: folder)

        XCTAssertEqual(Artwork.find(in: folder)?.lastPathComponent, "front.png")
    }
}
