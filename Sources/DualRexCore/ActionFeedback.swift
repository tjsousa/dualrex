import Foundation
import os

@MainActor final class ActionFeedback {
    static let shared = ActionFeedback()
    private let log = Logger(subsystem: "com.tjsousa.dualrex", category: "ControllerActions")
    private var previous: String?
    private var lastShown = Date.distantPast

    func accepts(_ message: String, now: Date = Date()) -> Bool {
        guard message != previous || now.timeIntervalSince(lastShown) >= 2 else { return false }
        previous = message; lastShown = now
        return true
    }

    func report(_ title: String, detail: String) {
        guard accepts(title + "\n" + detail) else { return }
        // Controller failures must not steal focus or interrupt repeated input.
        log.error("\(title, privacy: .public): \(detail, privacy: .private)")
    }
}
