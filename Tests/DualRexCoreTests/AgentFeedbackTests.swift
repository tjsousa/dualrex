import XCTest
@testable import DualRexCore

final class AgentFeedbackTests: XCTestCase {
    @MainActor func testDefaultsEnableBothSignalsAndPreserveOptOut() throws {
        let suite = "DualRexFeedbackTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = AgentFeedback(defaults: defaults)
        XCTAssertTrue(defaults.bool(forKey: "feedback.attention"))
        XCTAssertTrue(defaults.bool(forKey: "feedback.ready"))
        defaults.set(false, forKey: "feedback.attention")
        defaults.set(false, forKey: "feedback.ready")
        let second = AgentFeedback(defaults: defaults)
        XCTAssertFalse(defaults.bool(forKey: "feedback.attention"))
        XCTAssertFalse(defaults.bool(forKey: "feedback.ready"))
        withExtendedLifetime((first, second)) {}
    }

    private func event(_ state: String, block: String = "one") throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "type": "session_event", "payload": [
                "session_id": "session", "event": [
                    "type": "block_event", "payload": [
                        "block_id": block, "name": "program_status_changed",
                        "payload": ["id": "", "record": ["state": state]]
                    ]
                ]
            ]
        ])
    }

    func testIndependentAgentsAndDuplicateSuppression() throws {
        var transitions = AgentTransitions()
        XCTAssertNil(transitions.receive(try event("done"))) // No stale completion on initial observation.
        XCTAssertNil(transitions.receive(try event("working")))
        XCTAssertEqual(transitions.receive(try event("blocked")), .attention)
        XCTAssertNil(transitions.receive(try event("blocked")))
        XCTAssertEqual(transitions.receive(try event("blocked", block: "two")), .attention)
        XCTAssertEqual(transitions.receive(try event("done")), .ready)
        XCTAssertNil(transitions.receive(try event("done")))
        XCTAssertEqual(transitions.receive(try event("error", block: "two")), .attention)
        XCTAssertNil(transitions.receive(Data("invalid".utf8)))
    }
}
