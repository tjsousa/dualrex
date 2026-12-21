import XCTest
@testable import DualRexCore

final class GameSuspensionTests: XCTestCase {
    func testSuspensionReleasesHeldInputsAndBlocksNewInput() throws {
        let engine = MappingEngine(layout: try Layout.bundled())
        var phases: [InputPhase] = []
        engine.onOutput = { _, phase in phases.append(phase) }
        engine.externalButton(.r2, pressed: true, layered: false)
        XCTAssertEqual(phases, [.press])
        engine.suspended = true
        XCTAssertEqual(phases, [.press, .release])
        XCTAssertTrue(engine.enabled)
        engine.externalButton(.r2, pressed: true, layered: false)
        XCTAssertEqual(phases.count, 2)
        engine.suspended = false
        engine.externalButton(.r2, pressed: true, layered: false)
        XCTAssertEqual(phases.last, .press)
        engine.externalButton(.r2, pressed: false, layered: false)
    }

    func testManualPauseSurvivesSuspensionAndResume() throws {
        let engine = MappingEngine(layout: try Layout.bundled())
        engine.enabled = false
        engine.suspended = true
        engine.suspended = false
        var emitted = false
        engine.onOutput = { _, _ in emitted = true }
        engine.externalButton(.r2, pressed: true, layered: false)
        XCTAssertFalse(engine.enabled)
        XCTAssertFalse(emitted)
    }
}
