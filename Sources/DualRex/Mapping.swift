import GameController
import CoreGraphics

let cmd: CGEventFlags = .maskCommand, alt: CGEventFlags = .maskAlternate
let ctrl: CGEventFlags = .maskControl, shift: CGEventFlags = .maskShift
let hyper: CGEventFlags = [ctrl, alt, cmd]
let modKeys: [(CGEventFlags, CGKeyCode)] = [(ctrl, 59), (alt, 58), (shift, 56), (cmd, 55)]

// Off from the menu bar: buttons do nothing, so the controller can be used in games.
var enabled = true
var connected: String?

// Held for as long as the button is, so Wispr push-to-talk works.
func send(_ key: CGKeyCode, _ flags: CGEventFlags, down: Bool) {
    guard enabled || !down else { return }
    let mods = modKeys.filter { flags.contains($0.0) }
    var held: CGEventFlags = down ? [] : flags
    func post(_ k: CGKeyCode, _ d: Bool) {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: d)!
        if k != key { e.type = .flagsChanged }
        e.flags = held
        e.post(tap: .cghidEventTap)
    }
    if down {
        for (f, k) in mods { held.insert(f); post(k, true) }
        post(key, true)
    } else {
        post(key, false)
        for (f, k) in mods.reversed() { held.remove(f); post(k, false) }
    }
}

typealias Key = (code: CGKeyCode, flags: CGEventFlags)
var layer: GCControllerButtonInput?   // L2: held, it switches buttons to their second key

// The key sent on press is the one released, even if L2 changed in between.
func tap(_ k: Key) { send(k.code, k.flags, down: true); send(k.code, k.flags, down: false) }

// Held keys repeat like a keyboard's: after `delay`, every `rate` seconds.
func autorepeat(_ code: CGKeyCode) {
    guard enabled else { return }
    let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: true)!
    e.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
    e.post(tap: .cghidEventTap)
}

// The key sent on press is the one released, even if L2 changed in between.
func map(_ b: GCControllerButtonInput?, _ code: CGKeyCode, _ flags: CGEventFlags = [], l2: Key? = nil, repeats: Bool = false) {
    var down: Key?
    var timer: Timer?
    b?.pressedChangedHandler = { _, _, pressed in
        if pressed {
            let layered = layer?.isPressed == true && l2 != nil
            let k: Key = layered ? l2! : (code, flags)
            down = k; send(k.code, k.flags, down: true)
            if repeats && !layered {
                timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { _ in
                    timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in autorepeat(k.code) }
                }
            }
        } else if let k = down {
            timer?.invalidate(); timer = nil
            down = nil; send(k.code, k.flags, down: false)
        }
    }
}

// Tap sends `short` on release; holding past `after` sends `long` instead. With L2 it sends `l2` at once.
func map(_ b: GCControllerButtonInput?, short: Key, long: Key, after: TimeInterval = 0.4, l2: Key) {
    var timer: Timer?
    var state = 0  // 0 idle, 1 waiting, 2 long sent, 3 L2 held down
    b?.pressedChangedHandler = { _, _, pressed in
        if pressed {
            if layer?.isPressed == true { state = 3; send(l2.code, l2.flags, down: true); return }
            state = 1
            timer = Timer.scheduledTimer(withTimeInterval: after, repeats: false) { _ in state = 2; tap(long) }
        } else {
            timer?.invalidate(); timer = nil
            if state == 1 { tap(short) }
            if state == 3 { send(l2.code, l2.flags, down: false) }
            state = 0
        }
    }
}

// Left stick: scroll wheel, faster the further it's pushed. Scrolls whatever is under the pointer.
let deadzone: Float = 0.15, maxSpeed: Float = 28  // pixels per tick at full tilt, 60 ticks a second
var scrollTimer: Timer?
func scroll(_ stick: GCControllerDirectionPad) {
    func speed(_ v: Float) -> Int32 {
        let m = abs(v)
        guard m > deadzone else { return 0 }
        let t = (m - deadzone) / (1 - deadzone)
        return Int32((v < 0 ? -1 : 1) * t * t * maxSpeed)
    }
    stick.valueChangedHandler = { _, x, y in
        let dy = speed(y), dx = speed(-x)
        scrollTimer?.invalidate(); scrollTimer = nil
        guard enabled, dx != 0 || dy != 0 else { return }
        scrollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { _ in
            CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0)?
                .post(tap: .cghidEventTap)
        }
    }
}

// Right stick: one Shoji shortcut per flick; the stick must return to centre before the next.
func flick(_ stick: GCControllerDirectionPad) {
    var armed = true
    let ctrlOpt: CGEventFlags = [ctrl, alt]
    stick.valueChangedHandler = { _, x, y in
        if abs(x) < 0.3 && abs(y) < 0.3 { armed = true; return }
        guard armed else { return }
        if x > 0.7 { armed = false; tap((30, ctrlOpt)) }                       // next window
        else if x < -0.7 { armed = false; tap((33, ctrlOpt)) }                 // previous window
        else if y < -0.7 { armed = false; tap((50, ctrlOpt)) }                 // next in tile
        else if y > 0.7 { armed = false; tap((50, [ctrl, alt, shift])) }       // previous in tile
    }
}

func setup(_ c: GCController) {
    guard let g = c.extendedGamepad else { return }
    layer = g.leftTrigger

    // Face: keys; with L2, Rex layout
    map(g.buttonA, short: (36, []), long: (36, ctrl), l2: (17, hyper))  // Cross: Enter, hold: Ctrl+Enter / new tab
    map(g.buttonB, 53, l2: (13, hyper))      // Circle: Esc / close pane
    map(g.buttonX, 51, l2: (7, hyper), repeats: true)  // Square: Backspace (repeats) / close tab
    map(g.buttonY, 9, hyper, l2: (5, hyper)) // Triangle: View Activity / Go to Anything

    // Move: D-pad arrows; with L2, panes (left/right) and sessions (up/down)
    map(g.dpad.left, 123, l2: (4, hyper), repeats: true)
    map(g.dpad.right, 124, l2: (37, hyper), repeats: true)
    map(g.dpad.up, 126, l2: (0, hyper), repeats: true)
    map(g.dpad.down, 125, l2: (1, hyper), repeats: true)
    map(g.leftShoulder, 38, hyper, l2: (32, hyper))   // L1: previous tab / move tab forward
    map(g.rightShoulder, 40, hyper, l2: (15, hyper))  // R1: next tab / split right

    // Claude
    map(g.buttonMenu, 46, hyper, l2: (3, hyper))     // Options: Claude mode (Rex sends Shift+Tab) / float pane
    map(g.buttonOptions, 8, hyper, l2: (6, hyper))    // Create: copy (Claude /copy, picker row) / zoom pane

    // Tools
    map(g.leftThumbstickButton, 31, [alt, cmd], l2: (35, hyper))  // L3: rex-open picker / Insert Path…
    map(g.rightThumbstickButton, 53, alt, l2: (14, hyper))  // R3: Ghostty quick terminal (Option+Esc) / Go to Directory…

    // Voice
    map(g.rightTrigger, 53, [shift, cmd], l2: (2, hyper))  // R2 (hold): Wispr push-to-talk / split down
    map((g as? GCDualSenseGamepad)?.touchpadButton, 49, [shift, cmd]) // Touchpad: Wispr hands-free
    // Sticks: left scrolls, right flicks between Shoji windows
    scroll(g.leftThumbstick)
    flick(g.rightThumbstick)
    connected = c.vendorName ?? "Controller"
}

