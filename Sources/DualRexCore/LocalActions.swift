import AppKit

public final class LocalActions: ActionAdapter {
    private var pending: Task<Void, Never>?
    private var generation = UUID()
    private var queued = 0
    public var onError: (String) -> Void

    public init(onError: @escaping (String) -> Void) { self.onError = onError }

    public func handle(_ output: BindingOutput, phase: InputPhase) {
        switch output {
        case .scroll(let x, let y):
            CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0)?.post(tap: .cghidEventTap)
        case .key(let key):
            sendControllerKey(key, down: phase != .release, repeated: phase == .repeatPress)
        case .action(let action, let fallback, _):
            if action == .claudeAttention {
                guard phase == .press else { return }
                guard let url = URL(string: "claude://code/needs-input?source=desktop_action"),
                      NSWorkspace.shared.open(url) else {
                    onError("Could not open Claude sessions waiting for input.")
                    return
                }
                return
            }
            if action == .paste {
                sendControllerKey(Key(code: 9, modifiers: [.command]), down: phase != .release, repeated: phase == .repeatPress)
                return
            }
            if [.dictationHold, .dictationToggle, .quickInput].contains(action) {
                sendControllerKey(fallback, down: phase != .release, repeated: phase == .repeatPress)
                return
            }
            guard phase != .release, action != .cycleTarget else { return }
            guard action.rexCommand != nil else {
                if phase == .press { onError("No adapter is installed for action “" + action.rawValue + "”.") }
                return
            }
            if phase == .repeatPress && queued > 1 { return }
            guard queued < 64 else { return }
            queued += 1
            let token = generation
            let previous = pending
            pending = Task { @MainActor [weak self] in
                await previous?.value
                guard let self, self.generation == token else { return }
                defer { if self.generation == token { self.queued -= 1 } }
                do {
                    let clients = try await RexConnection.discover().filter { $0.client.info?.platform == "macos" }
                    guard clients.count == 1, let client = clients.first else {
                        throw RexError.unavailable("Open one local Rex client. DualRex will not choose between multiple clients.")
                    }
                    guard self.generation == token else { return }
                    try await RexActions.execute(output, on: client, isCurrent: { self.generation == token })
                } catch {
                    guard self.generation == token else { return }
                    self.onError(error.localizedDescription)
                }
            }
        }
    }

    public func cancel() {
        generation = UUID(); queued = 0; pending = nil
    }
}
