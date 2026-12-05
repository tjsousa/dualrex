import GameController
import CoreGraphics

private let modKeys: [(CGEventFlags, CGKeyCode)] = [(.maskControl, 59), (.maskAlternate, 58), (.maskShift, 56), (.maskCommand, 55)]

// Modifier events must stay held with the key for Wispr push-to-talk.
private func send(_ key: Key, down: Bool, repeated: Bool = false) {
    let mods = modKeys.filter { key.flags.contains($0.0) }
    var held: CGEventFlags = down ? [] : key.flags
    func post(_ code: CGKeyCode, _ pressed: Bool) {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: pressed) else { return }
        if code != key.code { event.type = .flagsChanged }
        event.flags = held
        if repeated { event.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        event.post(tap: .cghidEventTap)
    }
    if repeated { held = key.flags; post(key.code, true) }
    else if down {
        for (flag, code) in mods { held.insert(flag); post(code, true) }
        post(key.code, true)
    } else {
        post(key.code, false)
        for (flag, code) in mods.reversed() { held.remove(flag); post(code, false) }
    }
}

final class ButtonMapping {
    let binding: Binding
    let emit: (Key, Bool, Bool) -> Void
    var held: Key?
    var waiting = false
    var timer: Timer?

    init(_ binding: Binding, emit: @escaping (Key, Bool, Bool) -> Void) {
        self.binding = binding; self.emit = emit
    }

    func press(layered: Bool) {
        cancel()
        if layered, let key = binding.l2 {
            held = key; emit(key, true, false)
        } else if let long = binding.longPress {
            waiting = true
            timer = Timer.scheduledTimer(withTimeInterval: long.after, repeats: false) { [weak self] _ in
                guard let self else { return }
                self.waiting = false; self.tap(long.key)
            }
        } else {
            held = binding.key; emit(binding.key, true, false)
            if binding.repeats {
                timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    self.timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                        guard let self else { return }
                        self.emit(self.binding.key, true, true)
                    }
                }
            }
        }
    }

    func release() {
        if waiting { tap(binding.key) }
        cancel()
    }

    func cancel() {
        timer?.invalidate(); timer = nil; waiting = false
        if let held { emit(held, false, false) }
        held = nil
    }

    private func tap(_ key: Key) { emit(key, true, false); emit(key, false, false) }
    deinit { cancel() }
}

public final class MappingEngine {
    public var enabled = true { didSet { if oldValue != enabled { rebuild() } } }
    public private(set) var layout: Layout
    public private(set) var controllers: [GCController] = []
    private var cleanup: [() -> Void] = []
    public private(set) var selectedController: GCController?
    public var activeController: GCController? {
        guard let selectedController else { return controllers.first }
        return controllers.first { $0 === selectedController }
    }
    public var connected: String? { activeController.map { $0.vendorName ?? "Controller" } }

    public func selectController(_ controller: GCController?) {
        guard controller == nil || controllers.contains(where: { $0 === controller }) else { return }
        guard selectedController !== controller else { return }
        selectedController = controller
        rebuild()
    }

    public init(layout: Layout) { self.layout = layout }

    public func apply(_ layout: Layout) {
        guard self.layout != layout else { return }
        self.layout = layout; rebuild()
    }

    public func connect(_ controller: GCController) {
        guard controller.extendedGamepad != nil, !controllers.contains(where: { $0 === controller }) else { return }
        controllers.append(controller); rebuild()
    }

    public func disconnect(_ controller: GCController) {
        controllers.removeAll { $0 === controller }; rebuild()
    }

    private func rebuild() {
        cleanup.forEach { $0() }; cleanup.removeAll()
        if enabled, let activeController { setup(activeController) }
    }

    private func setup(_ controller: GCController) {
        guard let gamepad = controller.extendedGamepad else { return }
        controller.handlerQueue = .main
        for binding in layout.bindings {
            guard let button = input(binding.button, on: gamepad) else { continue }
            if binding.button == .create {
                let previousGestureState = button.preferredSystemGestureState
                button.preferredSystemGestureState = .disabled
                cleanup.append { button.preferredSystemGestureState = previousGestureState }
            }
            let mapping = ButtonMapping(binding, emit: send)
            button.pressedChangedHandler = { [weak self] _, _, pressed in
                guard let self, self.enabled else { return }
                if pressed { mapping.press(layered: gamepad.leftTrigger.isPressed) }
                else { mapping.release() }
            }
            cleanup.append { mapping.cancel(); button.pressedChangedHandler = nil }
        }
        if layout.scroll { scroll(gamepad.leftThumbstick) }
        if let keys = layout.flick { flick(gamepad.rightThumbstick, keys: keys) }
    }

    private func input(_ button: Button, on g: GCExtendedGamepad) -> GCControllerButtonInput? {
        switch button {
        case .cross: return g.buttonA
        case .circle: return g.buttonB
        case .square: return g.buttonX
        case .triangle: return g.buttonY
        case .left: return g.dpad.left
        case .right: return g.dpad.right
        case .up: return g.dpad.up
        case .down: return g.dpad.down
        case .l1: return g.leftShoulder
        case .r1: return g.rightShoulder
        case .options: return g.buttonMenu
        case .create: return g.buttonOptions
        case .l3: return g.leftThumbstickButton
        case .r3: return g.rightThumbstickButton
        case .r2: return g.rightTrigger
        case .touchpad: return (g as? GCDualSenseGamepad)?.touchpadButton
        }
    }

    private func scroll(_ stick: GCControllerDirectionPad) {
        var timer: Timer?
        func speed(_ value: Float) -> Int32 {
            let magnitude = abs(value)
            guard magnitude > 0.15 else { return 0 }
            let t = (magnitude - 0.15) / (1 - 0.15)
            return Int32((value < 0 ? -1 : 1) * t * t * 28)
        }
        stick.valueChangedHandler = { [weak self] _, x, y in
            let dy = speed(y), dx = speed(-x)
            timer?.invalidate(); timer = nil
            guard self?.enabled == true, dx != 0 || dy != 0 else { return }
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { _ in
                CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0)?
                    .post(tap: .cghidEventTap)
            }
        }
        cleanup.append { timer?.invalidate(); timer = nil; stick.valueChangedHandler = nil }
    }

    private func flick(_ stick: GCControllerDirectionPad, keys: Flick) {
        var armed = true
        stick.valueChangedHandler = { [weak self] _, x, y in
            if abs(x) < 0.3 && abs(y) < 0.3 { armed = true; return }
            guard self?.enabled == true, armed else { return }
            let key: Key?
            if x > 0.7 { key = keys.right }
            else if x < -0.7 { key = keys.left }
            else if y < -0.7 { key = keys.down }
            else if y > 0.7 { key = keys.up }
            else { key = nil }
            if let key { armed = false; send(key, down: true); send(key, down: false) }
        }
        cleanup.append { stick.valueChangedHandler = nil }
    }

    deinit { cleanup.forEach { $0() } }
}
