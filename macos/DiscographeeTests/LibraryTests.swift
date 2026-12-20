import XCTest

@MainActor
final class LibraryTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")
    private var library: Library!

    override func setUp() {
        super.setUp()
        folder = TestSupport.makeTemporaryFolder()
        library = Library()
        UserDefaults.standard.set(false, forKey: SettingsKeys.includeSubfolders)
    }

    override func tearDown() {
        TestSupport.removeTemporaryFolder(folder)
        UserDefaults.standard.removeObject(forKey: SettingsKeys.includeSubfolders)
        library = nil
        super.tearDown()
    }

    private func openFolder(_ names: [String]) {
        TestSupport.addFiles(names, to: folder)
        library.open(folder)
        TestSupport.settle()
    }

    func testStartsEmpty() {
        XCTAssertNil(library.folder)
        XCTAssertTrue(library.files.isEmpty)
        XCTAssertNil(library.selectedFile)
        XCTAssertFalse(library.hasUnsavedChanges)
    }

    func testOpenFolderLoadsFilesAndSelectsFirst() {
        openFolder(["01 - Snow.mp3", "02 - Oakwood.mp3"])

        XCTAssertEqual(library.folder?.standardizedFileURL, folder.standardizedFileURL)
        XCTAssertEqual(library.files.map(\.displayName), ["01 - Snow", "02 - Oakwood"])
        XCTAssertIdentical(library.selectedFile, library.files[0])
        XCTAssertEqual(library.toast?.message, "Opened 2 files")
    }

    func testOpenFolderIncludesSubfoldersWhenSettingEnabled() throws {
        let subfolder = folder.appendingPathComponent("Disc 2", isDirectory: true)
        try FileManager.default.createDirectory(
            at: subfolder,
            withIntermediateDirectories: true,
        )
        TestSupport.addFiles(["01 - Snow.mp3"], to: folder)
        TestSupport.addFiles(["02 - Oakwood.mp3"], to: subfolder)

        library.open(folder)
        XCTAssertEqual(library.files.map(\.displayName), ["01 - Snow"])

        UserDefaults.standard.set(true, forKey: SettingsKeys.includeSubfolders)
        library.open(folder)
        XCTAssertEqual(library.files.map(\.displayName), ["01 - Snow", "02 - Oakwood"])
    }

    func testIgnoresFoldersWithoutAudioFiles() {
        openFolder(["01 - Snow.mp3"])
        let previous = library.files

        let empty = TestSupport.makeTemporaryFolder()
        defer { TestSupport.removeTemporaryFolder(empty) }
        TestSupport.addFiles(["notes.txt"], to: empty)
        library.open(empty)

        XCTAssertEqual(library.files, previous)
        XCTAssertEqual(library.toast?.message, "No audio files found")
    }

    func testSearchFiltersFiles() {
        openFolder(["01 - Snow.mp3", "02 - Oakwood.mp3"])

        library.searchText = "oak"
        XCTAssertEqual(library.filteredFiles.map(\.displayName), ["02 - Oakwood"])

        library.searchText = ""
        XCTAssertEqual(library.filteredFiles.count, 2)
    }

    func testRemoveMovesSelectionAndClearsLastFile() {
        openFolder(["01 - Snow.mp3", "02 - Oakwood.mp3"])

        library.remove(library.files[0])
        XCTAssertEqual(library.files.count, 1)
        XCTAssertIdentical(library.selectedFile, library.files[0])

        library.remove(library.files[0])
        XCTAssertTrue(library.files.isEmpty)
        XCTAssertNil(library.folder)
        XCTAssertNil(library.selectedFile)
    }

    func testClearResetsState() {
        openFolder(["01 - Snow.mp3"])

        library.clear()

        XCTAssertNil(library.folder)
        XCTAssertTrue(library.files.isEmpty)
        XCTAssertNil(library.selectedFile)
    }

    func testUnsavedChangesGuardPendingAction() {
        openFolder(["01 - Snow.mp3"])
        library.files[0].setTagValue(.title, "Changed")
        TestSupport.settle()

        XCTAssertTrue(library.hasUnsavedChanges)

        library.requestClear()
        XCTAssertTrue(library.showsSaveChangesDialog)
        XCTAssertFalse(library.files.isEmpty)

        library.cancelSaveChanges()
        XCTAssertFalse(library.showsSaveChangesDialog)
        XCTAssertFalse(library.files.isEmpty)

        library.requestClear()
        library.resolveSaveChanges(discard: true)
        XCTAssertTrue(library.files.isEmpty)
        XCTAssertFalse(library.showsSaveChangesDialog)
    }
}
