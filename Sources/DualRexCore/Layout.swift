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
    case control, option, shift, command, fn

    var flag: CGEventFlags {
        switch self {
        case .control: return .maskControl
        case .option: return .maskAlternate
        case .shift: return .maskShift
        case .command: return .maskCommand
        case .fn: return .maskSecondaryFn
        }
    }
}

public struct Key: Codable, Equatable {
    public var code: CGKeyCode
    public var modifiers: [Modifier]
    public var local: Bool?
    public init(code: CGKeyCode, modifiers: [Modifier] = [], local: Bool? = nil) {
        self.code = code; self.modifiers = modifiers; self.local = local
    }
    var flags: CGEventFlags { modifiers.reduce([]) { $0.union($1.flag) } }
}

public struct LongPress: Codable, Equatable {
    public var key: Key
    public var after: TimeInterval
    public var action: LayoutAction?
    public var rules: [ContextRule]?
    public init(key: Key, after: TimeInterval = 0.4, action: LayoutAction? = nil) {
        self.key = key; self.after = after; self.action = action
    }
}

public struct LayoutAction: RawRepresentable, Codable, Hashable, CaseIterable {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(from decoder: Decoder) throws { rawValue = try decoder.singleValueContainer().decode(String.self) }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer(); try container.encode(rawValue)
    }
    public static let cycleTarget = Self(rawValue: "cycleTarget")
    public static let paste = Self(rawValue: "paste")
    public static let rexQuickTerminal = Self(rawValue: "rexQuickTerminal")
    public static let quickInput = Self(rawValue: "quickInput")
    public static let dictationHold = Self(rawValue: "dictationHold")
    public static let dictationToggle = Self(rawValue: "dictationToggle")
    public static let rexPreviousTab = Self(rawValue: "rexPreviousTab")
    public static let rexNextTab = Self(rawValue: "rexNextTab")
    public static let rexMoveTab = Self(rawValue: "rexMoveTab")
    public static let rexMoveTabBackward = Self(rawValue: "rexMoveTabBackward")
    public static let rexNewTab = Self(rawValue: "rexNewTab")
    public static let rexCloseTab = Self(rawValue: "rexCloseTab")
    public static let rexSplitRight = Self(rawValue: "rexSplitRight")
    public static let rexSplitDown = Self(rawValue: "rexSplitDown")
    public static let rexClosePane = Self(rawValue: "rexClosePane")
    public static let rexPreviousPane = Self(rawValue: "rexPreviousPane")
    public static let rexNextPane = Self(rawValue: "rexNextPane")
    public static let rexPreviousSession = Self(rawValue: "rexPreviousSession")
    public static let rexNextSession = Self(rawValue: "rexNextSession")
    public static let rexZoom = Self(rawValue: "rexZoom")
    public static let rexActivity = Self(rawValue: "rexActivity")
    public static let rexGoTo = Self(rawValue: "rexGoTo")
    public static let rexFloat = Self(rawValue: "rexFloat")
    public static let rexDirectory = Self(rawValue: "rexDirectory")
    public static let rexOpenPicker = Self(rawValue: "rexOpenPicker")
    public static let rexCopy = Self(rawValue: "rexCopy")
    public static let rexMode = Self(rawValue: "rexMode")
    public static let rexMovePaneLeft = Self(rawValue: "rexMovePaneLeft")
    public static let rexMovePaneRight = Self(rawValue: "rexMovePaneRight")
    public static let rexMovePaneUp = Self(rawValue: "rexMovePaneUp")
    public static let rexMovePaneDown = Self(rawValue: "rexMovePaneDown")
    public static let claudeAttention = Self(rawValue: "claudeAttention")
    public static let cheatsheet = Self(rawValue: "cheatsheet")
    public static let allCases: [Self] = [.claudeAttention, .rexMovePaneLeft, .rexMovePaneRight, .rexMovePaneUp, .rexMovePaneDown, .cheatsheet, .cycleTarget, .paste, .rexQuickTerminal, .quickInput, .dictationHold, .dictationToggle, .rexPreviousTab, .rexNextTab, .rexMoveTab, .rexMoveTabBackward, .rexNewTab, .rexCloseTab, .rexSplitRight, .rexSplitDown, .rexClosePane, .rexPreviousPane, .rexNextPane, .rexPreviousSession, .rexNextSession, .rexZoom, .rexActivity, .rexGoTo, .rexFloat, .rexDirectory, .rexOpenPicker, .rexCopy, .rexMode]
}

public struct Binding: Codable, Equatable {
    public var button: Button
    public var key: Key
    public var l2: Key?
    public var action: LayoutAction?
    public var l2Action: LayoutAction?
    public var rules: [ContextRule]?
    public var l2Rules: [ContextRule]?
    public var longPress: LongPress?
    public var repeats: Bool
    public init(button: Button, key: Key, l2: Key? = nil, action: LayoutAction? = nil, l2Action: LayoutAction? = nil, longPress: LongPress? = nil, repeats: Bool = false) {
        self.button = button; self.key = key; self.l2 = l2
        self.action = action; self.l2Action = l2Action
        self.longPress = longPress; self.repeats = repeats
    }
}

public struct Flick: Codable, Equatable {
    public var left: Key
    public var right: Key
    public var up: Key
    public var down: Key
}

public struct StickActions: Codable, Equatable {
    public init(left: LayoutAction, right: LayoutAction, up: LayoutAction, down: LayoutAction) {
        self.left = left; self.right = right; self.up = up; self.down = down
    }
    public var left: LayoutAction
    public var right: LayoutAction
    public var up: LayoutAction
    public var down: LayoutAction
}

public struct Layout: Codable, Equatable {
    public var version: Int?
    public var id: String
    public var name: String
    public var apps: [String]
    public var localOnly: Bool?
    public var isBuiltIn: Bool { Self.builtInIDs.contains(id) }
    static let builtInIDs = ["rex-claude", "dualrex-codex", "dualrex-claude"]
    public var bindings: [Binding]
    public var scroll: Bool
    public var flick: Flick?
    public var l2LeftStick: StickActions?
    public var l2RightStick: StickActions?

    public func validate() throws {
        func require(_ condition: Bool, _ message: String) throws {
            if !condition { throw LayoutError.invalid(message) }
        }
        try require(version == nil || version == 1 || version == 2, "Unsupported layout version.")
        try require(!id.isEmpty && id.count <= 80 && id.unicodeScalars.allSatisfy {
            CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_").contains($0)
        }, "Layout ID must contain 1–80 letters, digits, hyphens or underscores.")
        try require(!name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && name.count <= 120, "Invalid layout name.")
        try require(apps.count <= 100 && apps.allSatisfy { !$0.isEmpty && $0.count <= 255 }, "Invalid app bundle IDs.")
        try require(Set(bindings.map(\.button)).count == bindings.count, "Each button can only be mapped once.")
        for stick in [l2LeftStick, l2RightStick].compactMap({ $0 }) {
            for action in [stick.left, stick.right, stick.up, stick.down] {
                try require(!action.rawValue.isEmpty && action.rawValue.count <= 120 && action.rawValue.unicodeScalars.allSatisfy {
                    CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-").contains($0)
                }, "Invalid stick action identifier.")
            }
        }
        var keys: [Key] = []
        for binding in bindings {
            for action in [binding.action, binding.l2Action, binding.longPress?.action].compactMap({ $0 }) {
                try require(!action.rawValue.isEmpty && action.rawValue.count <= 120 && action.rawValue.unicodeScalars.allSatisfy {
                    CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-").contains($0)
                }, "Invalid action identifier.")
            }
            for rules in [binding.rules ?? [], binding.l2Rules ?? [], binding.longPress?.rules ?? []] {
                try require(rules.count <= 30, "Too many context rules.")
                for rule in rules {
                    try require(!rule.process.isEmpty && rule.process.count <= 100, "Invalid process name.")
                    try require((rule.key != nil) != (rule.text != nil), "A context rule needs a key or text.")
                    try require((rule.text?.utf8.count ?? 0) <= 4096, "Context text is too long.")
                    if let key = rule.key { keys.append(key) }
                }
            }
            try require(binding.l2Action == nil || binding.l2 != nil, "An L2 app action needs an L2 binding.")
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

    public static func bundled(_ resource: String = "rex-claude") throws -> Layout {
        guard let url = Bundle.module.url(forResource: resource, withExtension: "json", subdirectory: "Layouts") else {
            throw LayoutError.invalid("The bundled layout is missing.")
        }
        return try decode(Data(contentsOf: url))
    }
}

public enum LayoutError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? { if case let .invalid(message) = self { return message }; return nil }
}
