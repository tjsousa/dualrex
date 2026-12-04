import Foundation
import CoreGraphics

public protocol LayoutProvider {
    func currentLayout() -> Layout
}

public enum Button: String, Codable, CaseIterable {
    case cross, circle, square, triangle, left, right, up, down
    case l1, r1, options, create, l3, r3, r2, touchpad
}

public enum Modifier: String, Codable, CaseIterable {
    case control, option, shift, command

    var flag: CGEventFlags {
        switch self {
        case .control: return .maskControl
        case .option: return .maskAlternate
        case .shift: return .maskShift
        case .command: return .maskCommand
        }
    }
}

public struct Key: Codable, Equatable {
    public var code: CGKeyCode
    public var modifiers: [Modifier]
    public init(code: CGKeyCode, modifiers: [Modifier] = []) {
        self.code = code; self.modifiers = modifiers
    }
    var flags: CGEventFlags { modifiers.reduce([]) { $0.union($1.flag) } }
}

public struct LongPress: Codable, Equatable {
    public var key: Key
    public var after: TimeInterval
    public init(key: Key, after: TimeInterval = 0.4) { self.key = key; self.after = after }
}

public struct Binding: Codable, Equatable {
    public var button: Button
    public var key: Key
    public var l2: Key?
    public var longPress: LongPress?
    public var repeats: Bool
    public init(button: Button, key: Key, l2: Key? = nil, longPress: LongPress? = nil, repeats: Bool = false) {
        self.button = button; self.key = key; self.l2 = l2
        self.longPress = longPress; self.repeats = repeats
    }
}

public struct Flick: Codable, Equatable {
    public var left: Key
    public var right: Key
    public var up: Key
    public var down: Key
}

public struct Layout: Codable, Equatable {
    public var id: String
    public var name: String
    public var apps: [String]
    public var bindings: [Binding]
    public var scroll: Bool
    public var flick: Flick?

    public func validate() throws {
        func require(_ condition: Bool, _ message: String) throws {
            if !condition { throw LayoutError.invalid(message) }
        }
        try require(!id.isEmpty && id.count <= 80 && id.unicodeScalars.allSatisfy {
            CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_").contains($0)
        }, "Layout ID must contain 1–80 letters, digits, hyphens or underscores.")
        try require(!name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 120, "Invalid layout name.")
        try require(apps.count <= 100 && apps.allSatisfy { !$0.isEmpty && $0.count <= 255 }, "Invalid app bundle IDs.")
        try require(Set(bindings.map(\.button)).count == bindings.count, "Each button can only be mapped once.")
        var keys: [Key] = []
        for binding in bindings {
            keys.append(binding.key)
            if let key = binding.l2 { keys.append(key) }
            if let hold = binding.longPress {
                try require(hold.after.isFinite && (0.1...10).contains(hold.after), "Long press must be between 0.1 and 10 seconds.")
                try require(!binding.repeats, "A button cannot both repeat and use long press.")
                keys.append(hold.key)
            }
        }
        if let flick { keys += [flick.left, flick.right, flick.up, flick.down] }
        for key in keys {
            try require(key.code < 128 && ![54, 55, 56, 57, 58, 59, 60, 61, 62, 63].contains(key.code), "Use a regular key with modifiers, not a modifier key alone.")
            try require(Set(key.modifiers).count == key.modifiers.count, "Duplicate key modifiers.")
        }
    }

    public static func decode(_ data: Data) throws -> Layout {
        guard data.count <= 1_048_576 else { throw LayoutError.invalid("Layout exceeds 1 MB.") }
        let layout = try JSONDecoder().decode(Layout.self, from: data)
        try layout.validate()
        return layout
    }

    public func encoded() throws -> Data {
        try validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public static func bundled() throws -> Layout {
        guard let url = Bundle.module.url(forResource: "rex-claude", withExtension: "json", subdirectory: "Layouts") else {
            throw LayoutError.invalid("The bundled layout is missing.")
        }
        return try decode(Data(contentsOf: url))
    }
}

public enum LayoutError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? { if case let .invalid(message) = self { return message }; return nil }
}
