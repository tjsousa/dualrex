import XCTest
@testable import DualRexCore

@MainActor final class LayoutCheatSheetTests: XCTestCase {
    func testDynamicSheetUsesActiveLayoutAndProducesBothLayers() throws {
        var layout = try Layout.bundled()
        layout.name = "Test Layout"
        let document = try XCTUnwrap(LayoutCheatSheet.document(for: layout))
        XCTAssertEqual(document.pageCount, 2)
        XCTAssertTrue(document.page(at: 0)?.string?.contains("Test Layout") == true)
        XCTAssertTrue(document.page(at: 1)?.string?.contains("Rex Quick Input") == true)
    }
}
