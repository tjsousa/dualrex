import Foundation

public struct RexTerminal: Equatable {
    public let session: String
    public let block: String

    public init(session: String, block: String) { self.session = session; self.block = block }

    public struct SessionView: Decodable {
        struct Window: Decodable {
            struct Layer: Decodable {
                struct Block: Decodable {
                    let block_id: String
                    let owner: String?
                }
                let blocks: [Block]?
            }
            let window_id: String
            let focused_block_id: String?
            let layers: [Layer]?
        }
        let session_id: String
        let active_window_id: String?
        let windows: [Window]?
    }

    public static func owned(by client: String, in views: [SessionView]) -> [Self] {
        views.flatMap { view in
            (view.windows ?? []).filter { $0.window_id == view.active_window_id }.flatMap { window in
                (window.layers ?? []).flatMap { $0.blocks ?? [] }.compactMap { block in
                    block.owner == client && block.block_id == window.focused_block_id
                        ? Self(session: view.session_id, block: block.block_id) : nil
                }
            }
        }
    }

    public func pasteArguments(text: String) throws -> [String] {
        let object: [String: Any] = ["session_id": session, "block_id": block,
                                    "event": ["type": "paste", "payload": ["text": text]]]
        let data = try JSONSerialization.data(withJSONObject: object)
        return ["api", "call", "-s", session, "block.event", String(decoding: data, as: UTF8.self)]
    }
    public func writeArguments(text: String, submit: Bool) throws -> [String] {
        let object: [String: Any] = ["block_id": block, "args": ["data": text + (submit ? "\r" : "")]]
        let data = try JSONSerialization.data(withJSONObject: object)
        return ["api", "call", "-s", session, "com.superlogical.terminal.write", String(decoding: data, as: UTF8.self)]
    }

    public static func owned(on connection: RexConnection, run: @escaping RexRun = RexCLI.run) async throws -> [Self] {
        try await withThrowingTaskGroup(of: [Self].self) { group in
            for session in connection.client.session_ids ?? [] {
                group.addTask {
                    let data = try await run(connection.server, ["session", "inspect", session, "--json"])
                    let view = try JSONDecoder().decode(SessionView.self, from: data)
                    return owned(by: connection.client.client_id, in: [view])
                }
            }
            var found: [Self] = []
            for try await terminals in group { found += terminals }
            return found
        }
    }

    public func requireCurrent(on connection: RexConnection, run: @escaping RexRun = RexCLI.run) async throws {
        struct Clients: Decodable { let clients: [RexClient] }
        let data = try await run(connection.server, ["client", "ls", "--json"])
        let clients = try JSONDecoder().decode(Clients.self, from: data).clients
        guard let client = clients.first(where: { $0.client_id == connection.client.client_id && $0.connection_state == "connected" }),
              try await Self.owned(on: RexConnection(server: connection.server, client: client), run: run) == [self] else {
            throw RexError.ambiguousFocus
        }
    }

    public static func resolve(_ connections: [RexConnection], run: @escaping RexRun = RexCLI.run) async throws -> (RexConnection, Self) {
        var found: [(RexConnection, Self)] = []
        for connection in connections {
            found += try await owned(on: connection, run: run).map { (connection, $0) }
        }
        guard found.count == 1, let result = found.first else {
            throw RexError.ambiguousFocus
        }
        return result
    }
}
