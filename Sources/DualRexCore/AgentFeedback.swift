import AppKit
import CoreHaptics
import GameController
import os

enum AgentSignal: String { case attention, ready }

// Track each record independently so one agent cannot suppress another.
struct AgentTransitions {
    private var states: [String: String] = [:]
    mutating func receive(_ data: Data) -> AgentSignal? {
        guard let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              event["type"] as? String == "session_event",
              let payload = event["payload"] as? [String: Any],
              let session = payload["session_id"] as? String,
              let inner = payload["event"] as? [String: Any],
              inner["type"] as? String == "block_event",
              let block = inner["payload"] as? [String: Any],
              let blockID = block["block_id"] as? String,
              let body = block["payload"] as? [String: Any] else { return nil }
        let prefix = session + "/" + blockID + "/"
        if block["name"] as? String == "program_status_removed" {
            for id in body["ids"] as? [String] ?? [] { states.removeValue(forKey: prefix + id) }
            return nil
        }
        guard block["name"] as? String == "program_status_changed",
              let record = body["record"] as? [String: Any],
              let state = record["state"] as? String else { return nil }
        let key = prefix + (body["id"] as? String ?? "")
        if states.count >= 4096, states[key] == nil { states.removeAll() }
        let previous = states.updateValue(state, forKey: key)
        guard previous != state else { return nil }
        if state == "blocked" || state == "error" { return .attention }
        if state == "done", previous == "working" || previous == "blocked" { return .ready }
        return nil
    }
}

@MainActor final class AgentFeedback: NSObject {
    var steamConnected: () -> Bool = { false }
    var onSettingsChanged: (() -> Void)?
    private var allowed = false
    private let defaults: UserDefaults
    private var retryTimer: Timer?
    private var requestedServer = ""
    private var process: Process?
    private var source: String?
    private var generation = UUID()
    private var patterns: [CHHapticEngine] = []
    private var players: [any CHHapticPatternPlayer] = []
    private var playback: Task<Void, Never>?
    private let log = Logger(subsystem: "com.tjsousa.dualrex", category: "AgentFeedback")
    private lazy var attentionItem = item("Needs Attention", #selector(toggleAttention))
    private lazy var readyItem = item("Response Ready", #selector(toggleReady))
    private lazy var testItem = item("Test Controller Feedback", #selector(testFeedback))
    private lazy var parent: NSMenuItem = {
        let menu = NSMenu()
        menu.items = [attentionItem, readyItem, .separator(), testItem]
        let result = NSMenuItem(title: "Controller Feedback", action: nil, keyEquivalent: "")
        result.submenu = menu
        return result
    }()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
        defaults.register(defaults: ["feedback.attention": true, "feedback.ready": true])
        NotificationCenter.default.addObserver(self, selector: #selector(stop),
            name: NSApplication.willTerminateNotification, object: nil)
        retryTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.update(enabled: self.allowed, server: self.requestedServer)
            }
        }
    }

    var menuItem: NSMenuItem {
        attentionItem.state = defaults.bool(forKey: "feedback.attention") ? .on : .off
        readyItem.state = defaults.bool(forKey: "feedback.ready") ? .on : .off
        return parent
    }
    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let result = NSMenuItem(title: title, action: action, keyEquivalent: "")
        result.target = self
        return result
    }
    @objc private func toggleAttention() { defaults.set(!defaults.bool(forKey: "feedback.attention"), forKey: "feedback.attention"); _ = menuItem; onSettingsChanged?() }
    @objc private func toggleReady() { defaults.set(!defaults.bool(forKey: "feedback.ready"), forKey: "feedback.ready"); _ = menuItem; onSettingsChanged?() }
    @objc private func testFeedback() { play(.ready, reportUnavailable: true) }

    func update(enabled: Bool, server: String) {
        allowed = enabled
        requestedServer = server
        guard enabled, defaults.bool(forKey: "feedback.attention") || defaults.bool(forKey: "feedback.ready") else { stop(); return }
        guard source != server || process?.isRunning != true else { return }
        stop()
        guard RexCLI.installed else { return }
        let token = generation
        let child = Process()
        child.executableURL = URL(fileURLWithPath: RexCLI.executable)
        child.arguments = ["--autostart=false", "--timeout", "4s"] + (server.isEmpty ? [] : ["-S", server]) + ["events", "--all", "--json"]
        child.environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("REX_") }
        let pipe = Pipe()
        child.standardOutput = pipe
        child.standardError = FileHandle.nullDevice
        do {
            try child.run()
            process = child
            source = server
        } catch { log.error("Agent feedback connection failed: \(error.localizedDescription)"); return }
        // A single reader preserves event order and bounds each untrusted record.
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var buffer = Data()
            var transitions = AgentTransitions()
            while true {
                let chunk = pipe.fileHandleForReading.availableData
                if chunk.isEmpty { break }
                buffer.append(chunk)
                while let newline = buffer.firstIndex(of: 10) {
                    let line = Data(buffer[..<newline])
                    buffer.removeSubrange(...newline)
                    guard line.count <= 65536, let signal = transitions.receive(line) else { continue }
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == token,
                              self.defaults.bool(forKey: "feedback." + (signal == .attention ? "attention" : "ready")) else { return }
                        self.play(signal)
                    }
                }
                if buffer.count > 65536 { child.terminate(); break }
            }
            pipe.fileHandleForReading.closeFile()
        }
    }

    @objc private func stop() {
        generation = UUID()
        if process?.isRunning == true { process?.terminate() }
        process = nil
        source = nil
        playback?.cancel()
        patterns.forEach { $0.stop(completionHandler: nil) }
        patterns = []
        players = []
    }

    private func playSteam(_ signal: AgentSignal, reportUnavailable: Bool) {
        let path = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/dualrex-rumble")
        playback = Task {
            defer { playback = nil }
            let success = await Task.detached {
                let child = Process()
                child.executableURL = path
                child.arguments = [signal.rawValue]
                child.standardOutput = FileHandle.nullDevice
                child.standardError = FileHandle.nullDevice
                do { try child.run(); child.waitUntilExit(); return child.terminationStatus == 0 }
                catch { return false }
            }.value
            if !success {
                log.error("Steam Link rumble unavailable")
                if reportUnavailable {
                    DualRexApplication.notice("Controller Feedback", "Steam Link did not expose a working rumble output through SDL. This connection needs further compatibility testing.")
                }
            }
        }
    }

    private func play(_ signal: AgentSignal, reportUnavailable: Bool = false) {
        guard allowed, playback == nil else { return }
        let controllers = GCController.controllers().filter { $0.haptics?.supportedLocalities.isEmpty == false }
        if controllers.isEmpty, steamConnected() {
            playSteam(signal, reportUnavailable: reportUnavailable)
            return
        }
        guard !controllers.isEmpty else {
            if reportUnavailable { DualRexApplication.notice("Controller Feedback", "This controller connection does not expose haptics. Steam Link feedback requires a compatible rumble output connection.") }
            return
        }
        playback = Task {
            defer { playback = nil }
            do {
                for controller in controllers {
                    guard let haptics = controller.haptics,
                          let locality = haptics.supportedLocalities.contains(.default)
                            ? GCHapticsLocality.default : haptics.supportedLocalities.first,
                          let engine = haptics.createEngine(withLocality: locality) else { continue }
                    try await engine.start()
                    patterns.append(engine)
                    let events: [CHHapticEvent]
                    if signal == .attention {
                        events = [0.0, 0.25].map { CHHapticEvent(eventType: .hapticContinuous,
                            parameters: [.init(parameterID: .hapticIntensity, value: 0.7)],
                            relativeTime: $0, duration: 0.12) }
                    } else {
                        events = [CHHapticEvent(eventType: .hapticContinuous,
                            parameters: [.init(parameterID: .hapticIntensity, value: 0.3)],
                            relativeTime: 0, duration: 0.35)]
                    }
                    let player = try engine.makePlayer(with: CHHapticPattern(events: events, parameters: []))
                    players.append(player)
                    try player.start(atTime: 0)
                }
                try await Task.sleep(nanoseconds: 600_000_000)
            } catch {
                log.error("Controller feedback failed: \(error.localizedDescription)")
                if reportUnavailable { DualRexApplication.notice("Controller Feedback", error.localizedDescription) }
            }
            patterns.forEach { $0.stop(completionHandler: nil) }
            patterns = []
        players = []
        }
    }
}
