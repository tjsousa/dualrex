import Foundation

@MainActor public enum RexActions {
    public static func rule(for process: String, rules: [ContextRule]) -> ContextRule? {
        rules.first { $0.process == process }
    }

    public static func execute(_ output: BindingOutput, on connection: RexConnection, isCurrent: () -> Bool = { true }, run: @escaping RexRun = RexCLI.run) async throws {
        guard isCurrent() else { return }
        switch output {
        case .scroll(_, let y):
            guard y != 0 else { return }
            let count = y > 0 ? -max(1, Int(y / 8)) : max(1, Int(-y / 8))
            _ = try await run(connection.server, ["-C", connection.client.client_id, "do", "client.scroll.lines", "count=\(count)"])
        case .key(let key):
            guard let chord = key.rexChord else { throw RexError.unavailable("This key has no Rex equivalent.") }
            _ = try await run(connection.server, ["-C", connection.client.client_id, "do", "pane.send_key", "key=" + chord])
        case .action(let action, _, let rules):
            if !rules.isEmpty {
                let terminal: RexTerminal?
                do { terminal = try await RexTerminal.resolve([connection], run: run).1 }
                catch RexError.ambiguousFocus { terminal = nil }
                if let terminal {
                    struct ProcessInfo: Decodable {
                        struct Process: Decodable { let name: String? }
                        let foreground: Process?
                    }
                    let data = try await run(connection.server,
                        ["block", "call", "-s", terminal.session, "-b", terminal.block, "process"])
                    let process = try JSONDecoder().decode(ProcessInfo.self, from: data).foreground?.name ?? ""
                    guard isCurrent() else { return }
                    if let rule = rule(for: process, rules: rules) {
                        try await terminal.requireCurrent(on: connection, run: run)
                        guard isCurrent() else { return }
                        if let key = rule.key {
                            guard let chord = key.rexChord else { throw RexError.unavailable("This context rule key has no Rex equivalent.") }
                            _ = try await run(connection.server, ["send-key", "-s", terminal.session, "-b", terminal.block, chord])
                        } else if let text = rule.text {
                            _ = try await run(connection.server, try terminal.writeArguments(text: text, submit: rule.submit == true))
                        }
                        return
                    }
                }
            }
            let resolved = action == .rexQuickTerminal && connection.client.info?.platform == "ios"
                ? RexCommand("client.composer.open") : action.rexCommand
            guard let command = resolved else { throw RexError.unavailable("This action needs an input or dictation adapter.") }
            guard isCurrent() else { return }
            do {
                _ = try await run(connection.server,
                    ["-C", connection.client.client_id, "do", command.action] + command.arguments)
            } catch {
                // Only boundary failures wrap; a timeout or permission refusal must not repeat an operation.
                let title = action == .rexNextTab ? "Show Next Tab" : "Show Previous Tab"
                guard connection.client.info?.platform == "ios", [.rexNextTab, .rexPreviousTab].contains(action),
                      error.localizedDescription.contains("\"\(title)\" isn't available here right now.") else { throw error }
                _ = try await run(connection.server, ["-C", connection.client.client_id,
                    "do", "client.tab.goto", action == .rexNextTab ? "index=1" : "index=-1"])
            }
        }
    }
}
