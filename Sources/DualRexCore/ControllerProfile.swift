import Foundation

public enum ControllerProfile: String, CaseIterable {
    case dualSense = "DualSense", dualShock = "DualShock 4", xbox = "Xbox", nintendo = "Switch Pro", generic = "Gamepad"

    public init(name: String?) {
        let n = name?.lowercased() ?? "dualsense"
        if n.contains("dualshock") || n.contains("dual shock") { self = .dualShock }
        else if n.contains("dualsense") { self = .dualSense }
        else if n.contains("xbox") { self = .xbox }
        else if n.contains("switch") || n.contains("nintendo") { self = .nintendo }
        else { self = .generic }
    }

    var playStation: Bool { self == .dualSense || self == .dualShock }
    public var trigger: String { playStation ? "L2" : self == .nintendo ? "ZL" : "LT" }
    public func label(_ b: Button) -> String {
        if playStation {
            if b == .create && self == .dualShock { return "Share" }
            return b.rawValue.count == 2 ? b.rawValue.uppercased() : b.rawValue.capitalized
        }
        let n = self == .nintendo
        switch b {
        case .cross: return n ? "B" : self == .generic ? "South" : "A"
        case .circle: return n ? "A" : self == .generic ? "East" : "B"
        case .square: return n ? "Y" : self == .generic ? "West" : "X"
        case .triangle: return n ? "X" : self == .generic ? "North" : "Y"
        case .create: return n ? "−" : "View"
        case .options: return n ? "+" : "Menu"
        case .l1: return n ? "L" : "LB"
        case .r1: return n ? "R" : "RB"
        case .r2: return n ? "ZR" : "RT"
        case .l3: return "Left stick press"
        case .r3: return "Right stick press"
        default: return b.rawValue.capitalized
        }
    }
}

extension Layout {
    func adapted(hasTouchpad: Bool) -> Layout {
        guard !hasTouchpad, let pad = bindings.first(where: { $0.button == .touchpad }) else { return self }
        var copy = self
        copy.bindings.removeAll { $0.button == .touchpad }
        for (button, key, action) in [(Button.create, Optional(pad.key), pad.action), (.options, pad.l2, pad.l2Action)] {
            guard let key, let i = copy.bindings.firstIndex(where: { $0.button == button }),
                  copy.bindings[i].longPress == nil, !copy.bindings[i].repeats else { continue }
            copy.bindings[i].longPress = LongPress(key: key, action: action)
        }
        return copy
    }
}
