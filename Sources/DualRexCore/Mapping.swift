import GameController
import CoreGraphics

private let modKeys: [(CGEventFlags, CGKeyCode)] = [(.maskControl, 59), (.maskAlternate, 58), (.maskShift, 56), (.maskCommand, 55), (.maskSecondaryFn, 63)]

// Modifier events must stay held with the key for Wispr push-to-talk.
public func sendControllerKey(_ key: Key, down: Bool, repeated: Bool = false) {
    for event in controllerEvents(key, down: down, repeated: repeated) {
        event.post(tap: .cghidEventTap)
    }
}

func controllerEvents(_ key: Key, down: Bool, repeated: Bool = false) -> [CGEvent] {
    // Standalone Fn and right Command produce flagsChanged, including the side-specific Command bit.
    if key.modifiers.isEmpty, key.code == 63 || key.code == 54 {
        guard !repeated, let event = CGEvent(keyboardEventSource: nil, virtualKey: key.code, keyDown: down) else { return [] }
        let rightCommand = CGEventFlags.maskCommand.union(CGEventFlags(rawValue: 0x10))
        event.type = .flagsChanged
        event.flags = down ? (key.code == 63 ? .maskSecondaryFn : rightCommand) : []
        return [event]
    }
    var events: [CGEvent] = []
    let mods = modKeys.filter { key.flags.contains($0.0) }
    var held: CGEventFlags = down ? [] : key.flags
    func post(_ code: CGKeyCode, _ pressed: Bool) {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: pressed) else { return }
        if code != key.code { event.type = .flagsChanged }
        event.flags = held
        if repeated { event.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        events.append(event)
    }
    if repeated { held = key.flags; post(key.code, true) }
    else if down {
        for (flag, code) in mods { held.insert(flag); post(code, true) }
        post(key.code, true)
    } else {
        post(key.code, false)
        for (flag, code) in mods.reversed() { held.remove(flag); post(code, false) }
    }
    return events
}

final class ButtonMapping {
    let binding: Binding
    let emit: (BindingOutput, Bool, Bool) -> Void
    var held: BindingOutput?
    var waiting = false
    var timer: Timer?

    init(_ binding: Binding, output: @escaping (BindingOutput, Bool, Bool) -> Void) {
        self.binding = binding; emit = output
    }

    private func normal() -> BindingOutput {
        binding.action.map { .action($0, fallback: binding.key, rules: binding.rules ?? []) } ?? .key(binding.key)
    }

    func press(layered: Bool) {
        cancel()
        if layered, let key = binding.l2 {
            held = binding.l2Action.map { .action($0, fallback: key, rules: binding.l2Rules ?? []) } ?? .key(key)
            emit(held!, true, false)
        } else if let long = binding.longPress {
            waiting = true
            timer = Timer.scheduledTimer(withTimeInterval: long.after, repeats: false) { [weak self] _ in
                guard let self else { return }
                self.waiting = false
                if let action = long.action {
                    let output = BindingOutput.action(action, fallback: long.key, rules: long.rules ?? [])
                    self.held = output
                    self.emit(output, true, false)
                } else { self.tap(.key(long.key)) }
            }
        } else {
            let value = normal()
            held = value; emit(value, true, false)
            if binding.repeats {
                timer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    self.timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                        self?.emit(value, true, true)
                    }
                }
            }
        }
    }

    func release() {
        if waiting { tap(normal()) }
        cancel()
    }

    func cancel() {
        timer?.invalidate(); timer = nil; waiting = false
        if let held { emit(held, false, false) }
        held = nil
    }

    private func tap(_ value: BindingOutput) { emit(value, true, false); emit(value, false, false) }
    deinit { cancel() }
}

public final class MappingEngine {
    public var suspended = false { didSet { if oldValue != suspended { rebuild() } } }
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

    public var onOutput: ((BindingOutput, InputPhase) -> Void)? {
        willSet { cancelExternalInput(); cleanup.forEach { $0() }; cleanup.removeAll() }
        didSet { rebuild() }
    }
    public var onCancel: (() -> Void)?

    private func output(_ value: BindingOutput, down: Bool, repeated: Bool) {
        if let onOutput { onOutput(value, repeated ? .repeatPress : (down ? .press : .release)) }
        else if case let .key(key) = value { sendControllerKey(key, down: down, repeated: repeated) }
    }

    private func scrollOutput(x: Int32, y: Int32) {
        if let onOutput { onOutput(.scroll(x: x, y: y), .repeatPress) }
        else { CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0)?.post(tap: .cghidEventTap) }
    }

    private var externalMappings: [Button: ButtonMapping] = [:]
    private var externalScrollTimer: Timer?
    private var externalFlickArmed = true
    private var leftStickArmed = true

    public func externalButton(_ button: Button, pressed: Bool, layered: Bool) {
        if !pressed {
            externalMappings.removeValue(forKey: button)?.release()
            return
        }
        guard enabled, !suspended, activeController == nil, selectedController == nil,
              externalMappings[button] == nil,
              let binding = layout.bindings.first(where: { $0.button == button }) else { return }
        let mapping = ButtonMapping(binding, output: { [weak self] in self?.output($0, down: $1, repeated: $2) })
        externalMappings[button] = mapping
        mapping.press(layered: layered)
    }

    public func externalStick(left: Bool, x: Float, y: Float, layered: Bool = false) {
        guard enabled, !suspended, activeController == nil, selectedController == nil else { return }
        stickInput(left: left, x: x, y: y, layered: layered)
    }

    public func stickLayerChanged() {
        externalScrollTimer?.invalidate(); externalScrollTimer = nil
        leftStickArmed = true; externalFlickArmed = true
    }

    private func stickInput(left: Bool, x: Float, y: Float, layered: Bool) {
        guard enabled, !suspended else { return }
        let actions = left ? layout.l2LeftStick : layout.l2RightStick
        if layered, let actions {
            if left { externalScrollTimer?.invalidate(); externalScrollTimer = nil }
            if abs(x) < 0.3 && abs(y) < 0.3 {
                if left { leftStickArmed = true } else { externalFlickArmed = true }
                return
            }
            guard left ? leftStickArmed : externalFlickArmed else { return }
            guard max(abs(x), abs(y)) > 0.7 else { return }
            let action: LayoutAction
            if abs(x) >= abs(y) { action = x > 0 ? actions.right : actions.left }
            else { action = y > 0 ? actions.up : actions.down }
            if left { leftStickArmed = false } else { externalFlickArmed = false }
            let value = BindingOutput.action(action, fallback: Key(code: 0), rules: [])
            output(value, down: true, repeated: false); output(value, down: false, repeated: false)
            return
        }
        if left {
            externalScrollTimer?.invalidate()
            externalScrollTimer = nil
            guard layout.scroll else { return }
            func speed(_ value: Float) -> Int32 {
                let magnitude = abs(value)
                guard magnitude > 0.15 else { return 0 }
                let t = (magnitude - 0.15) / 0.85
                return Int32((value < 0 ? -1 : 1) * t * t * 28)
            }
            let dy = speed(y), dx = speed(-x)
            guard dx != 0 || dy != 0 else { return }
            externalScrollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                self?.scrollOutput(x: dx, y: dy)
            }
        } else if let keys = layout.flick {
            if abs(x) < 0.3 && abs(y) < 0.3 { externalFlickArmed = true; return }
            guard externalFlickArmed else { return }
            let key: Key?
            if x > 0.7 { key = keys.right }
            else if x < -0.7 { key = keys.left }
            else if y < -0.7 { key = keys.down }
            else if y > 0.7 { key = keys.up }
            else { key = nil }
            if let key {
                externalFlickArmed = false
                output(.key(key), down: true, repeated: false)
                output(.key(key), down: false, repeated: false)
            }
        }
    }

    public func cancelExternalInput() {
        externalMappings.values.forEach { $0.cancel() }
        externalMappings.removeAll()
        externalScrollTimer?.invalidate()
        externalScrollTimer = nil
        externalFlickArmed = true
        leftStickArmed = true
    }

    public func cancelInput() { rebuild() }

    private func rebuild() {
        cancelExternalInput()
        cleanup.forEach { $0() }; cleanup.removeAll()
        onCancel?()
        if enabled, !suspended, let activeController { setup(activeController) }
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
            let mapping = ButtonMapping(binding, output: { [weak self] in self?.output($0, down: $1, repeated: $2) })
            button.pressedChangedHandler = { [weak self] _, _, pressed in
                guard let self, self.enabled, !self.suspended else { return }
                if pressed {
                    mapping.press(layered: gamepad.leftTrigger.isPressed)
                }
                else { mapping.release() }
            }
            cleanup.append { mapping.cancel(); button.pressedChangedHandler = nil }
        }
        gamepad.leftTrigger.pressedChangedHandler = { [weak self] _, _, _ in self?.stickLayerChanged() }
        cleanup.append { gamepad.leftTrigger.pressedChangedHandler = nil }
        for (stick, left) in [(gamepad.leftThumbstick, true), (gamepad.rightThumbstick, false)] {
            stick.valueChangedHandler = { [weak self] _, x, y in
                self?.stickInput(left: left, x: x, y: y, layered: gamepad.leftTrigger.isPressed)
            }
            cleanup.append { stick.valueChangedHandler = nil }
        }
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
        case .touchpad: return (g as? GCDualSenseGamepad)?.touchpadButton ?? (g as? GCDualShockGamepad)?.touchpadButton
        }
    }

    deinit { cancelExternalInput(); cleanup.forEach { $0() } }
}
