import AppKit
import PDFKit

@MainActor enum LayoutCheatSheet {
    static func document(for layout: Layout,
                         artwork: (image: NSImage, attribution: String)? = nil) -> PDFDocument? {
        let image: NSImage
        let attribution: String
        if let artwork {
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
        text("CONTROLS", x: 48, y: 34, size: 31, weight: .bold, color: .labelColor)
        text(l2 ? "HOLD L2 +" : "DEFAULT", x: 360, y: 45, size: 15, weight: .bold, color: .secondaryLabelColor)
        text("\(layout.name) · \(l2 ? "2" : "1") / 2", x: 890, y: 45, size: 12, weight: .medium, color: .secondaryLabelColor)
        NSColor(white: 0.78, alpha: 1).setFill(); NSRect(x: 48, y: 78, width: 1024, height: 2).fill()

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
        leader(from: NSPoint(x: 560, y: 189), to: dualShock ? point(301,95) : point(305,74))
        drawBinding(.touchpad, x: 560, y: 132, alignment: .center)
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
        text(action?.title ?? key?.rexChord?.uppercased() ?? "Unassigned", x: x, y: y + 15,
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

    private func drawStick(_ stick: StickActions, x: CGFloat) {
        for (index, (arrow, action)) in [("←", stick.left), ("→", stick.right),
                                         ("↑", stick.up), ("↓", stick.down)].enumerated() {
            text("\(arrow)  \(action.title)", x: x, y: 701 + CGFloat(index) * 20,
                 size: 12, weight: .medium, color: .labelColor, limit: 34)
        }
    }

    private func buttonName(_ button: Button) -> String {
        switch button {
        case .cross: "Cross"; case .circle: "Circle"; case .square: "Square"; case .triangle: "Triangle"
        case .up: "D-pad up"; case .down: "D-pad down"; case .left: "D-pad left"; case .right: "D-pad right"
        case .l1: "L1"; case .r1: "R1"; case .r2: "R2"
        case .create: dualShock ? "Share" : "Create"; case .options: "Options"; case .l3: "Press left stick · L3"; case .r3: "Press right stick · R3"; case .touchpad: "Touchpad"
        }
    }
}
