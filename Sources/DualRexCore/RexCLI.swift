import Foundation

public enum RexError: LocalizedError {
    case unavailable(String)
    case ambiguousFocus
    public var errorDescription: String? {
        switch self {
        case .unavailable(let message): return message
        case .ambiguousFocus: return "Rex must report exactly one focused terminal owned by the selected device. Open a terminal there, then retry."
        }
    }
}

public typealias RexRun = (String, [String]) async throws -> Data

public enum RexCLI {
    public static let executable = "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"
    public static var installed: Bool { FileManager.default.isExecutableFile(atPath: executable) }

    public static func run(server: String = "", _ arguments: [String]) async throws -> Data {
        try await Task.detached {
            guard installed else { throw RexError.unavailable("Install Rex in /Applications to use Rex actions.") }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = ["--autostart=false", "--timeout", "4s", "--color", "never"]
                + (server.isEmpty ? [] : ["-S", server]) + arguments
            process.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("REX_") }
            let output = Pipe()
            process.standardOutput = output; process.standardError = output
            try process.run()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw RexError.unavailable(String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
            }
            return data
        }.value
    }
}

public struct RexClient: Decodable {
    public struct Info: Decodable {
        public let kind: String
        public let platform: String?
        public let label: String?
        public let name: String?
    }
    public struct Principal: Decodable {
        public let node: String?
        public let login_name: String?
    }
    public let principal: Principal?
    public let session_ids: [String]?
    public let client_id: String
    public let connection_state: String
    public let info: Info?
    public var title: String { "\(info?.label ?? info?.name ?? "Rex") · \(info?.platform ?? "unknown device")" }
}

public struct RexConnection {
    public let server: String
    public let client: RexClient
    public init(server: String, client: RexClient) { self.server = server; self.client = client }
    public var deviceID: String {
        if let node = client.principal?.node, let login = client.principal?.login_name {
            return "tailscale:\(login.utf8.count):\(login):\(node)"
        }
        return "connection:\(server.utf8.count):\(server):\(client.client_id)"
    }
    public func matches(_ other: Self) -> Bool { server == other.server && client.client_id == other.client.client_id }

    public static func discover(server: String = "") async throws -> [Self] {
        struct List: Decodable { let clients: [RexClient] }
        let data = try await RexCLI.run(server: server, ["client", "ls", "--json"])
        return try JSONDecoder().decode(List.self, from: data).clients.filter {
            $0.connection_state == "connected" && $0.info?.kind == "app"
        }.map { Self(server: server, client: $0) }
    }
}
