import XCTest
@testable import DualRexCore

final class AgentFeedbackTests: XCTestCase {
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
