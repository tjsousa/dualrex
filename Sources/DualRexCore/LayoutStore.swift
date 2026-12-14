import Foundation

public final class LayoutStore: LayoutProvider {
    public let folder: URL
    public private(set) var layouts: [Layout] = []
    public private(set) var selectedID: String
    private var sources: [String: URL] = [:]
    private let bundled: [Layout]
    private let defaults: UserDefaults

    public init(folder: URL? = nil, defaults: UserDefaults = .standard) throws {
        self.folder = folder ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DualRex/Layouts", isDirectory: true)
        self.defaults = defaults
        bundled = try Layout.builtInIDs.map { try Layout.bundled($0) }
        selectedID = defaults.string(forKey: "layout") ?? bundled[0].id
        try FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true)
        layouts = bundled
    }

    @discardableResult public func reload() throws -> [String] {
        var loaded = bundled
        var paths: [String: URL] = [:]
        var notices: [String] = []
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "json" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        for file in files {
            do {
                let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 1_048_576 else { throw LayoutError.invalid("Layout exceeds 1 MB.") }
                let layout = try Layout.decode(Data(contentsOf: file))
                guard !loaded.contains(where: { $0.id == layout.id }) else { throw LayoutError.invalid("Duplicate layout ID.") }
                loaded.append(layout); paths[layout.id] = file
            } catch { notices.append("\(file.lastPathComponent): \(error.localizedDescription)") }
        }
        layouts = loaded; sources = paths
        return notices
    }

    public func currentLayout() -> Layout { layouts.first { $0.id == selectedID } ?? bundled[0] }

    public func select(_ id: String) {
        guard layouts.contains(where: { $0.id == id }) else { return }
        selectedID = id; defaults.set(id, forKey: "layout")
    }

    public func save(_ layout: Layout) throws {
        guard !layout.isBuiltIn else { throw LayoutError.invalid("Save the bundled layout as a new layout.") }
        let data = try layout.encoded()
        let existing = layouts.firstIndex { $0.id == layout.id }
        let source = sources[layout.id]
        let destination = source ?? folder.appendingPathComponent("\(layout.id).json")
        if source == nil && FileManager.default.fileExists(atPath: destination.path) {
            throw LayoutError.invalid("A file already exists at \(destination.lastPathComponent). Rename it before saving.")
        }
        try data.write(to: destination, options: .atomic)
        sources[layout.id] = destination
        if let existing { layouts[existing] = layout } else { layouts.append(layout) }
        select(layout.id)
    }

    @discardableResult public func importLayout(_ data: Data) throws -> Layout {
        var layout = try Layout.decode(data)
        if layouts.contains(where: { $0.id == layout.id }) { layout.id = UUID().uuidString }
        try save(layout)
        return layout
    }

    public static func importURL(_ text: String) throws -> URL {
        guard var url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil else {
            throw LayoutError.invalid("Enter an HTTPS URL for a JSON layout or a single-file gist.")
        }
        if host == "gist.github.com", url.pathComponents.count == 3 {
            url.appendPathComponent("raw")
        }
        return url
    }

    public static func download(_ url: URL, session: URLSession = .shared) async throws -> Data {
        let request = URLRequest(url: url, timeoutInterval: 30)
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              http.url?.scheme == "https" else { throw LayoutError.invalid("The layout could not be downloaded over HTTPS.") }
        guard response.expectedContentLength <= 1_048_576 else { throw LayoutError.invalid("Layout exceeds 1 MB.") }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 1_048_576 else { throw LayoutError.invalid("Layout exceeds 1 MB.") }
            data.append(byte)
        }
        return data
    }
}
