import XCTest
@testable import DualRexCore

final class StoreTests: XCTestCase {
    func testImportSelectPersistAndSkipMalformedFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { try? FileManager.default.removeItem(at: folder); defaults.removePersistentDomain(forName: suite) }
        let store = try LayoutStore(folder: folder, defaults: defaults)
        var safari = try Layout.bundled(); safari.id = "safari"; safari.name = "Safari"; safari.apps = ["com.apple.Safari"]
        try store.importLayout(safari.encoded())
        XCTAssertEqual(store.currentLayout(), safari)
        try Data("broken".utf8).write(to: folder.appendingPathComponent("broken.json"))
        let restored = try LayoutStore(folder: folder, defaults: defaults)
        XCTAssertEqual(try restored.reload().count, 1)
        XCTAssertEqual(restored.currentLayout(), safari)
        restored.select("rex-claude")
        XCTAssertEqual(restored.currentLayout().id, "rex-claude")
        XCTAssertThrowsError(try restored.importLayout(Data("{}".utf8)))
        XCTAssertEqual(restored.currentLayout().id, "rex-claude")
        let copy = try restored.importLayout(safari.encoded())
        XCTAssertNotEqual(copy.id, safari.id)
        XCTAssertEqual(try restored.reload().count, 1)
    }

    func testSaveUpdatesArbitrarilyNamedFileWithoutDuplicates() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = try LayoutStore(folder: folder, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        defer { try? FileManager.default.removeItem(at: folder) }
        var layout = try Layout.bundled(); layout.id = "custom"
        try layout.encoded().write(to: folder.appendingPathComponent("download.json"))
        try store.reload()
        layout.name = "Edited"; try store.save(layout)
        XCTAssertTrue(try store.reload().isEmpty)
        XCTAssertEqual(store.currentLayout().name, "Edited")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), ["download.json"])
    }

    func testGistAndURLValidation() throws {
        XCTAssertEqual(try LayoutStore.importURL("https://gist.github.com/person/abc").absoluteString,
                       "https://gist.github.com/person/abc/raw")
        XCTAssertThrowsError(try LayoutStore.importURL("file:///tmp/layout.json"))
        XCTAssertThrowsError(try LayoutStore.importURL("http://example.com/layout.json"))
    }
}
