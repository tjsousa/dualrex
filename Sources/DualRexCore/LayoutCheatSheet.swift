import AppKit
import PDFKit

@MainActor enum LayoutCheatSheet {
    static func document(for layout: Layout,
                         profile: ControllerProfile = .dualSense, context: String = "", artwork: (image: NSImage, attribution: String)? = nil) -> PDFDocument? {
        let image: NSImage
        let attribution: String
        var artwork = artwork
        if profile == .dualShock, artwork == nil,
           let url = Bundle.module.url(forResource: "dualshock-layout", withExtension: "svg"),
           let drawing = NSImage(contentsOf: url) {
            artwork = (drawing, "DualShock 4 illustration: Tokyoship · Wikimedia Commons · CC BY 3.0 · creativecommons.org/licenses/by/3.0")
        }
        if !profile.playStation {
            let resource: String
            switch profile {
            case .xbox: resource = "xbox-one"
            case .nintendo: resource = "switch-pro"
            default: resource = "8bitdo-pro2"
            }
            guard let url = Bundle.module.url(forResource: resource, withExtension: "jpg"),
                  let photo = NSImage(contentsOf: url) else { return nil }
            image = photo
            attribution = profile == .generic
                ? "8BitDo Pro 2 · Follow button positions · Kyu3a / Wikimedia Commons · Cropped and annotated · CC BY-SA 4.0 · creativecommons.org/licenses/by-sa/4.0"
                : "Photo: Evan-Amos / Wikimedia Commons · Public domain"
        } else if let artwork {
            image = artwork.image
            attribution = artwork.attribution
        } else {
            guard let url = Bundle.module.url(forResource: "dualsense-front", withExtension: "jpg"),
                  let defaultImage = NSImage(contentsOf: url) else { return nil }
            image = defaultImage
            attribution = "Photo: Chris Woodrich / Wikimedia Commons · CC BY-SA 4.0"
        }
        let document = PDFDocument()
        for layer in [false, true] {
            let view = CheatSheetPage(layout: layout, l2: layer, image: image, attribution: attribution, dualShock: artwork != nil)
            view.profile = profile
            view.context = context
            guard let page = PDFDocument(data: view.dataWithPDF(inside: view.bounds))?.page(at: 0) else { return nil }
            document.insert(page, at: document.pageCount)
        }
        return document
    }
}

@MainActor private final class CheatSheetPage: NSView {
    private let layout: Layout
    private let l2: Bool
    private let image: NSImage
    private let attribution: String
    var context = ""
    var profile = ControllerProfile.dualSense
    private let dualShock: Bool

    override var isFlipped: Bool { true }

    init(layout: Layout, l2: Bool, image: NSImage, attribution: String, dualShock: Bool) {
        self.dualShock = dualShock
        self.layout = layout; self.l2 = l2; self.image = image; self.attribution = attribution
        super.init(frame: NSRect(x: 0, y: 0, width: 1120, height: 840))
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill(); bounds.fill()
        text(layout.name, x: 48, y: 22, size: 25, weight: .bold, color: .labelColor, limit: 24)
        text([profile.rawValue, context].filter { !$0.isEmpty }.joined(separator: "   ·   "), x: 48, y: 58,
             size: 12, weight: .medium, color: .secondaryLabelColor, limit: 74)
        text(l2 ? "HOLD \(profile.trigger)" : "STANDARD", x: 1072, y: 31, size: 17, weight: .semibold,
             color: .labelColor, alignment: .trailing)
        text(l2 ? "2 / 2" : "1 / 2", x: 1072, y: 58, size: 12, weight: .medium,
             color: .secondaryLabelColor, alignment: .trailing)
        NSColor(white: 0.87, alpha: 1).setFill()
        NSRect(x: 48, y: 90, width: 1024, height: 1).fill()

        if !profile.playStation {
            drawGamepad()
            return
        }
        // Coordinates in the SVG and in a 600-point-wide reference of the photo.
        let scale: CGFloat = 500 / 600
        let rect = NSRect(x: 310, y: 242, width: 500, height: 500 * image.size.height / image.size.width)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
        }
        let left: [(Button, CGFloat, CGFloat)] = dualShock ? [
            (.create,189,72), (.l1,133,35), (.up,128,96), (.left,101,125),
            (.right,156,125), (.down,128,154)
        ] : [
            (.create,177,51), (.l1,139,29), (.up,135,80), (.left,107,106),
            (.right,164,106), (.down,138,132)
        ]
        let right: [(Button, CGFloat, CGFloat)] = dualShock ? [
            (.options,413,72), (.r2,454,34), (.r1,484,43), (.triangle,472,86),
            (.circle,513,125), (.cross,472,165), (.square,432,125)
        ] : [
            (.options,434,51), (.r2,452,27), (.r1,480,34), (.triangle,479,69),
            (.circle,521,107), (.cross,483,144), (.square,441,106)
        ]
        for (buttons, isLeft) in [(left, true), (right, false)] {
            for (index, (button, x, y)) in buttons.enumerated() {
                let row = 132 + CGFloat(index) * 68
                let start = NSPoint(x: isLeft ? 285 : 835, y: row + 23)
                let end = point(x, y)
                if button == .options || button == .create {
                    leader(from: start, to: end, via: [NSPoint(x: end.x, y: start.y)])
                } else if button == .right {
                    leader(from: start, to: end, via: [NSPoint(x: 326, y: start.y), NSPoint(x: end.x - 26, y: end.y + 3)])
                } else if button == .triangle {
                    leader(from: start, to: end, via: [NSPoint(x: 794, y: start.y), NSPoint(x: end.x + 47, y: end.y + 8)])
                } else if button == .square {
                    leader(from: start, to: end, via: [NSPoint(x: 790, y: start.y), NSPoint(x: end.x, y: end.y + 62)])
                } else {
                    leader(from: start, to: end, fromLeft: isLeft)
                }
                drawBinding(button, x: isLeft ? 278 : 842, y: row, alignment: isLeft ? .trailing : .leading)
            }
        }
        if layout.bindings.contains(where: { $0.button == .touchpad }) {
        leader(from: NSPoint(x: 560, y: 189), to: dualShock ? point(301,95) : point(305,74))
        drawBinding(.touchpad, x: 560, y: 132, alignment: .center)
        }
        for stick in (dualShock ? [point(213,198), point(389,198)] : [point(226,165), point(405,165)]) {
            leader(from: NSPoint(x: stick.x, y: 635), to: stick)
        }
        drawBinding(.l3, x: 305, y: 643, alignment: .leading)
        drawBinding(.r3, x: 650, y: 643, alignment: .leading)
        if l2 {
            if layout.l2LeftStick != nil { text("Move Tabs", x: 305, y: 701, size: 13, weight: .medium, color: .labelColor) }
            if layout.l2RightStick != nil { text("Move Panes", x: 650, y: 701, size: 13, weight: .medium, color: .labelColor) }
        } else {
            if layout.scroll {
                text("Move to scroll", x: 305, y: 701, size: 13, weight: .medium, color: .labelColor)

            }
            if layout.flick != nil { text("Move to select window", x: 650, y: 701, size: 13, weight: .medium, color: .labelColor) }
        }
        text(attribution, x: 48, y: 800, size: 10, weight: .regular, color: .secondaryLabelColor, limit: 170)
    }

    private func leader(from start: NSPoint, to end: NSPoint, fromLeft: Bool? = nil, via: [NSPoint] = []) {
        let line = NSBezierPath()
        line.move(to: start)
        if let fromLeft {
            let bend: CGFloat = fromLeft ? 326 : 794
            line.line(to: NSPoint(x: bend, y: start.y))
        }
        for bend in via { line.line(to: bend) }
        line.line(to: end)
        NSColor.white.setStroke()
        line.lineWidth = 3
        line.stroke()
        NSColor(white: 0.35, alpha: 1).setStroke()
        line.lineWidth = 1
        line.stroke()
        NSColor(white: 0.25, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: end.x - 2, y: end.y - 2, width: 4, height: 4)).fill()
    }

    private enum TextAlignment { case leading, center, trailing }

    private func text(_ value: String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight,
                      color: NSColor, limit: Int = 100, alignment: TextAlignment = .leading) {
        let color: NSColor = color == .white ? .white : color == .labelColor ? NSColor(white: 0.13, alpha: 1) : NSColor(white: 0.38, alpha: 1)
        let clipped = value.count > limit ? String(value.prefix(limit - 1)) + "…" : value
        let label = NSAttributedString(string: clipped, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
        ])
        let width = label.size().width
        let offset: CGFloat
        switch alignment {
        case .leading: offset = 0
        case .center: offset = width / 2
        case .trailing: offset = width
        }
        label.draw(at: NSPoint(x: x - offset, y: y))
    }

    private func drawBinding(_ button: Button, x: CGFloat, y: CGFloat, alignment: TextAlignment) {
        let binding = layout.bindings.first { $0.button == button }
        let hasOverride = l2 && binding?.l2 != nil
        let action = hasOverride ? binding?.l2Action : binding?.action
        let key = hasOverride ? binding?.l2 : binding?.key
        text(buttonName(button), x: x, y: y, size: 10, weight: .semibold, color: .secondaryLabelColor, alignment: alignment)
        text(action?.title ?? shortcutTitle(button, key) ?? key?.rexChord?.uppercased() ?? "Unassigned", x: x, y: y + 15,
             size: 14, weight: .semibold, color: .labelColor, limit: 28, alignment: alignment)
        var details: [String] = []
        if !hasOverride, let hold = binding?.longPress {
            details.append("Hold: " + (hold.action?.title ?? hold.key.rexChord?.uppercased() ?? "Shortcut"))
        }
        if action != nil, let rules = hasOverride ? binding?.l2Rules : binding?.rules, !rules.isEmpty {
            details.append("Changes in " + rules.map(\.process).joined(separator: ", "))
        }
        for (index, detail) in details.enumerated() {
            text(detail, x: x, y: y + 33 + CGFloat(index) * 12,
                 size: 10, weight: .regular, color: .secondaryLabelColor, limit: 34, alignment: alignment)
        }
    }

    private func shortcutTitle(_ button: Button, _ key: Key?) -> String? {
        guard layout.localOnly == true, layout.isBuiltIn, let key else { return nil }
        let codex = layout.id == "dualrex-codex"
        switch key.code {
        case 123 where button == .l1, 124 where button == .r1:
            return button == .l1 ? "Previous chat" : "Next chat"
        case 3: return "Full screen"
        case 41, 1: return "Side chat"
        case 33: return key.modifiers.contains(.control) ? "Previous pane" : (codex ? "Previous tab" : "Previous session")
        case 30: return key.modifiers.contains(.control) ? "Next pane" : (codex ? "Next tab" : "Next session")
        case 45: return "New chat"
        case 40: return key.modifiers.contains(.shift) ? "Search" : "Command palette"
        case 0: return "Next needing attention"
        case 31: return codex ? "Project picker" : "Open folder"
        case 46: return "Model picker"
        case 11: return "Sidebar"
        case 8: return "Copy"
        case 9: return "Paste"
        default: return nil
        }
    }

    // Button centres in each source photo at 480 points wide, measured from the top left.
    private func drawGamepad() {
        typealias Anchor = (Button, CGFloat, CGFloat)
        let left, right: [Anchor]
        let sticks: [NSPoint]
        let width: CGFloat
        let top: CGFloat
        switch profile {
        case .xbox:
            width = 460; top = 184
            left = [(.create,190,130),(.l1,65,101),(.up,187,185),(.left,179,210),(.right,218,197),(.down,207,222)]
            right = [(.options,246,112),(.r2,277,28),(.r1,302,40),(.triangle,302,65),(.circle,339,87),(.cross,328,118),(.square,290,99)]
            sticks = [NSPoint(x:129,y:139), NSPoint(x:305,y:154)]
        case .nintendo:
            width = 505; top = 212
            left = [(.create,219,70),(.l1,152,45),(.up,188,119),(.left,167,131),(.right,204,136),(.down,181,149)]
            right = [(.options,310,88),(.r2,346,64),(.r1,379,83),(.triangle,360,100),(.circle,384,127),(.cross,348,140),(.square,325,115)]
            sticks = [NSPoint(x:155,y:72), NSPoint(x:290,y:145)]
        case .generic:
            width = 554; top = 194
            left = [(.create,220,126),(.l1,120,78),(.up,130,105),(.left,109,124),(.right,151,124),(.down,130,144)]
            right = [(.options,257,126),(.r2,332,74),(.r1,368,84),(.triangle,347,101),(.circle,380,127),(.cross,348,154),(.square,316,127)]
            sticks = [NSPoint(x:174,y:179), NSPoint(x:295,y:179)]
        default: return
        }
        let rect = NSRect(x: (1120-width)/2, y: top, width: width, height: width * image.size.height/image.size.width)
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: rect.minX + x * width/480, y: top + y * width/480)
        }
        NSGraphicsContext.saveGraphicsState()
        if profile == .generic {
            // Clip the tabletop and packaging outside the Pro 2 silhouette.
            let outline = NSBezierPath()
            outline.move(to: point(130,72))
            outline.line(to: point(346,73))
            func curve(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat,_ c: CGFloat,_ d: CGFloat) {
                outline.curve(to: point(x,y), controlPoint1: point(a,b), controlPoint2: point(c,d))
            }
            curve(420,151,388,73,421,106)
            curve(406,279,419,194,419,253)
            curve(340,287,396,310,353,316)
            curve(306,213,330,268,332,227)
            outline.line(to: point(269,210))
            outline.line(to: point(255,199))
            outline.line(to: point(212,199))
            outline.line(to: point(198,210))
            outline.line(to: point(166,212))
            curve(132,281,138,219,140,261)
            curve(78,275,119,309,87,295)
            curve(59,145,73,230,60,182)
            curve(130,72,59,103,91,72)
            outline.close()
            outline.addClip()
        }
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
        for (side, leading) in [(left,true),(right,false)] {
            for (i, entry) in side.enumerated() {
                let (button,x,y) = entry
                let center = point(x,y)
                let row = 120 + CGFloat(i) * 70 + (leading && i >= 2 ? 56 : 0)
                let start = NSPoint(x: leading ? 285 : 835, y: row + 23)
                var bends = [NSPoint(x: leading ? 316 : 804,y:start.y)]
                switch button {
                case .options, .create: bends = [NSPoint(x:center.x,y:start.y)]
                case .square: bends.append(point(x + (profile == .xbox ? 29 : profile == .generic ? 4 : -9), y + 57))
                case .triangle where profile == .xbox: bends.append(point(359, 63))
                case .right: bends.append(point(x - 17, y + (profile == .xbox ? 7 : 0)))
                default: break
                }
                leader(from:start,to:center,via:bends)
                drawBinding(button,x: leading ? 278 : 842,y: row,alignment: leading ? .trailing : .leading)
            }
        }
        for (i, stick) in sticks.enumerated() {
            let p = point(stick.x,stick.y)
            let x: CGFloat = i == 0 ? 445 : 630
            let route = i == 0 && profile != .generic ? [point(241,266),point(241,stick.y+32)] : []
            leader(from:NSPoint(x:x,y:630),to:p,via:route)
            drawBinding(i == 0 ? .l3 : .r3,x:i == 0 ? 305 : 650,y:643,alignment:.leading)
        }
        text(attribution, x:48, y:800, size:10, weight:.regular, color:.secondaryLabelColor, limit:170)
        if l2 {
            if let stick = layout.l2LeftStick { drawStick(stick,x:305) }
            if let stick = layout.l2RightStick { drawStick(stick,x:650) }
        } else {
            if layout.scroll { text("Move to scroll",x:305,y:701,size:13,weight:.medium,color:.labelColor) }
            if layout.flick != nil { text("Move to select window",x:650,y:701,size:13,weight:.medium,color:.labelColor) }
        }
    }

    private func drawStick(_ stick: StickActions, x: CGFloat) {
        for (index, (arrow, action)) in [("←", stick.left), ("→", stick.right),
                                         ("↑", stick.up), ("↓", stick.down)].enumerated() {
            text("\(arrow)  \(action.title)", x: x, y: 701 + CGFloat(index) * 20,
                 size: 12, weight: .medium, color: .labelColor, limit: 34)
        }
    }

    private func buttonName(_ button: Button) -> String {
        if !profile.playStation { return profile.label(button) }
        return switch button {
        case .cross: "Cross"; case .circle: "Circle"; case .square: "Square"; case .triangle: "Triangle"
        case .up: "D-pad up"; case .down: "D-pad down"; case .left: "D-pad left"; case .right: "D-pad right"
        case .l1: "L1"; case .r1: "R1"; case .r2: "R2"
        case .create: dualShock ? "Share" : "Create"; case .options: "Options"; case .l3: "Press left stick · L3"; case .r3: "Press right stick · R3"; case .touchpad: "Touchpad"
        }
    }
}
