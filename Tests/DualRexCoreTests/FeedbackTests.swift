import XCTest
@testable import DualRexCore

@MainActor final class FeedbackTests: XCTestCase {
    func testRepeatedFailureIsThrottledButCanBeShownAgain() {
        let feedback = ActionFeedback()
        let now = Date()
        XCTAssertTrue(feedback.accepts("Unavailable", now: now))
        XCTAssertFalse(feedback.accepts("Unavailable", now: now.addingTimeInterval(1)))
        XCTAssertTrue(feedback.accepts("Unavailable", now: now.addingTimeInterval(3)))
        XCTAssertTrue(feedback.accepts("Disconnected", now: now.addingTimeInterval(3)))
    }
}
