import Foundation

public enum InputPhase: Equatable { case press, release, repeatPress }

public enum BindingOutput: Equatable {
    case key(Key)
    case scroll(x: Int32, y: Int32)
    case action(LayoutAction, fallback: Key, rules: [ContextRule])
}

public struct ContextRule: Codable, Equatable {
    public var process: String
    public var key: Key?
    public var text: String?
    public var submit: Bool?
    public init(process: String, key: Key? = nil, text: String? = nil, submit: Bool? = nil) {
        self.process = process; self.key = key; self.text = text; self.submit = submit
    }
}

@MainActor public protocol ActionAdapter: AnyObject {
    func handle(_ output: BindingOutput, phase: InputPhase)
    func cancel()
}

public struct RexCommand: Equatable {
    public var action: String
    public var arguments: [String]
    public init(_ action: String, arguments: [String] = []) {
        self.action = action; self.arguments = arguments
    }
}

extension Key {
    public var rexChord: String? {
        let special: [UInt16: String] = [36:"enter", 48:"tab", 49:"space", 51:"backspace", 53:"escape",
            76:"enter", 115:"home", 116:"pageup", 117:"delete", 119:"end", 121:"pagedown",
            123:"left", 124:"right", 125:"down", 126:"up"]
        let letters: [UInt16: String] = [0:"a",1:"s",2:"d",3:"f",4:"h",5:"g",6:"z",7:"x",8:"c",9:"v",11:"b",
            12:"q",13:"w",14:"e",15:"r",16:"y",17:"t",18:"1",19:"2",20:"3",21:"4",22:"6",23:"5",
            24:"=",25:"9",26:"7",27:"-",28:"8",29:"0",30:"]",31:"o",32:"u",33:"[",34:"i",35:"p",
            37:"l",38:"j",39:"'",40:"k",41:";",42:"\\",43:",",44:"/",45:"n",46:"m",47:".",50:"`",
            65:".",67:"*",69:"+",71:"clear",75:"/",78:"-",81:"=",82:"0",83:"1",84:"2",85:"3",86:"4",
            87:"5",88:"6",89:"7",91:"8",92:"9",96:"f5",97:"f6",98:"f7",99:"f3",100:"f8",101:"f9",
            103:"f11",105:"f13",106:"f16",107:"f14",109:"f10",111:"f12",113:"f15",118:"f4",120:"f2",122:"f1"]
        guard let name = special[code] ?? letters[code] else { return nil }
        let prefix = modifiers.map { modifier -> String in
            switch modifier { case .control: return "ctrl"; case .option: return "alt"; case .shift: return "shift"; case .command: return "cmd"; case .fn: return "fn" }
        }
        return (prefix + [name]).joined(separator: "+")
    }
}

extension LayoutAction {
    public var rexCommand: RexCommand? {
        let names: [Self: String] = [.rexMovePaneLeft:"pane.move.left", .rexMovePaneRight:"pane.move.right", .rexMovePaneUp:"pane.move.up", .rexMovePaneDown:"pane.move.down", .rexPreviousTab:"client.tab.previous", .rexNextTab:"client.tab.next",
            .rexMoveTab:"client.tab.move.forward", .rexMoveTabBackward:"client.tab.move.backward", .rexNewTab:"client.tab.new", .rexCloseTab:"client.tab.close",
            .rexSplitRight:"pane.split.right", .rexSplitDown:"pane.split.down", .rexClosePane:"pane.close",
            .rexPreviousPane:"pane.focus_previous", .rexNextPane:"pane.focus_next",
            .rexPreviousSession:"session.previous", .rexNextSession:"session.next", .rexZoom:"pane.zoom",
            .rexActivity:"client.sidebar.activity.toggle", .rexGoTo:"pane.go_to", .rexFloat:"pane.float",
            .rexDirectory:"pane.go_to_directory", .rexOpenPicker:"pane.go_to", .rexCopy:"pane.copy",
            .rexQuickTerminal:"client.quick_terminal.toggle"]
        if self == .rexMode { return RexCommand("pane.send_key", arguments: ["key=shift+tab"]) }
        return names[self].map { RexCommand($0) }
    }
}

extension LayoutAction {
    public var title: String {
        switch self {
        case .claudeAttention: return "Sessions Waiting for You"
        case .cheatsheet: return "Show CheatSheet"
        case .cycleTarget: return "Cycle Targets"
        case .paste: return "Paste"
        case .dictationHold: return "Hold to Dictate"
        case .dictationToggle: return "Hands-free Dictation"
        case .rexQuickTerminal: return "Rex Quick Input"
        case .quickInput: return "Local Quake Terminal"
        case .rexOpenPicker: return "Rex Picker"
        case .rexCopy: return "Copy Reply or Selection"
        case .rexMoveTab: return "Move Tab Forward"
        case .rexMode: return "Agent Mode"
        default:
            guard Self.allCases.contains(self), rawValue.hasPrefix("rex") else { return rawValue }
            let name = String(rawValue.dropFirst(3))
            return name.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
        }
    }
}
