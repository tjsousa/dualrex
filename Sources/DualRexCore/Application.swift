import AppKit
import GameController
import ServiceManagement

public final class DualRexApplication: NSObject, NSMenuDelegate {
    public let store: LayoutStore
    public let engine: MappingEngine
    public var provider: LayoutProvider
    /// Pro hooks: a choice above the layouts (e.g. Automatic), whether it is active, extra layout
    /// tools, extra settings, and items below Settings (e.g. Unlock Pro).
    public var layoutChoices: [NSMenuItem] = []
    public var choiceActive: () -> Bool = { false }
    public var onSelectLayout: (() -> Void)?
    public var layoutTools: [NSMenuItem] = []
    public var settingsItems: [NSMenuItem] = []
    public var proActive = false
    public var extraItems: [NSMenuItem] = []
    public var onLayoutsChanged: (() -> Void)?
    public static let cheatsheet = URL(string: "https://github.com/tjsousa/dualrex/blob/main/docs/cheatsheet.pdf")!
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var rexConfigFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/rex", isDirectory: true)
    }
    private var accessWatch: Timer?
    private lazy var lastAccessAllowed = Self.accessAllowed
    private var accessProbeRunning = false
    private let toggle = NSMenuItem(title: "Pause", action: #selector(toggleEnabled), keyEquivalent: "p")
    private let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
    private var observers: [NSObjectProtocol] = []
    private var shownNotices: Set<String> = []

    public init(store: LayoutStore) {
        self.store = store; provider = store; engine = MappingEngine(layout: store.currentLayout())
        super.init()
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        GCController.shouldMonitorBackgroundEvents = true
        observers.append(NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            if let controller = note.object as? GCController { self?.engine.connect(controller); self?.refresh() }
        })
        observers.append(NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            if let controller = note.object as? GCController { self?.engine.disconnect(controller); self?.refresh() }
        })
        GCController.controllers().forEach(engine.connect)
        GCController.startWirelessControllerDiscovery()
        reloadLayouts()
    }

    public func refresh() {
        engine.apply(provider.currentLayout())
        let trusted = lastAccessAllowed
        let ready = trusted && engine.connected != nil && engine.enabled
        item.button?.image = ready ? Self.activeImage : Self.idleImage
        item.button?.appearsDisabled = !ready
        item.button?.toolTip = ready ? "DualRex · Ready" : "DualRex"
        watchAccess()
        toggle.title = engine.enabled ? "Pause" : "Resume"
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        // Keep the native checked state for accessibility and draw its tick in the icon column.
        login.onStateImage = NSImage(size: NSSize(width: 1, height: 1))
        login.image = login.state == .on
            ? NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)
            : nil

        let automatic = choiceActive()
        let layouts = store.layouts.enumerated().map { index, layout in
            let choice = NSMenuItem(title: layout.name, action: #selector(selectLayout), keyEquivalent: index < 9 ? "\(index + 1)" : "")
            if layout.id == "rex-claude" { choice.toolTip = "Bundled layout for Rex and Claude." }
            choice.target = self; choice.representedObject = layout.id; choice.indentationLevel = 1
            choice.state = !automatic && layout.id == engine.layout.id ? .on : .off
            return choice
        }
        // Reused items still sit in the previous refresh's menus; AppKit aborts if they're added twice.
        for entry in [toggle, login] + layoutChoices + layoutTools + settingsItems + extraItems {
            entry.menu?.removeItem(entry)
        }
        layoutChoices.forEach { $0.indentationLevel = 1 }
        let tools = NSMenu()
        for entry in layoutTools + [
            Self.action("Import…", "square.and.arrow.down", #selector(importLayout), self),
            Self.action("Show in Finder", "folder", #selector(revealLayouts), self), .separator(),
            Self.action("Default CheatSheet", "doc.richtext", #selector(openCheatsheet), self)] { tools.addItem(entry) }
        let more = NSMenuItem(title: "Manage", action: nil, keyEquivalent: ""); more.submenu = tools
        more.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
        more.indentationLevel = 1

        let settings = NSMenu()
        let reset = Self.action("Reset Accessibility Permission…", "arrow.counterclockwise", #selector(resetAccess), self)
        let remove = Self.action("Remove Rex Setup…", "trash", #selector(removeRexSetup), self)
        let picker = NSMenu()
        let singleAutomaticController = engine.controllers.count == 1 && engine.selectedController == nil
        if !singleAutomaticController {
            let automaticController = NSMenuItem(title: "Automatic", action: #selector(selectController), keyEquivalent: "")
            automaticController.target = self
            automaticController.state = engine.selectedController == nil ? .on : .off
            picker.addItem(automaticController)
        }
        for (index, controller) in engine.controllers.enumerated() {
            let name = controller.vendorName ?? "Controller"
            let sameName = engine.controllers.filter { ($0.vendorName ?? "Controller") == name }
            let title = sameName.count > 1 ? "\(name) (\(index + 1))" : name
            let choice = NSMenuItem(title: title, action: #selector(selectController), keyEquivalent: "")
            choice.target = self
            choice.representedObject = controller
            choice.state = singleAutomaticController || engine.selectedController === controller ? .on : .off
            picker.addItem(choice)
        }
        let controllerSettings = NSMenuItem(title: "Active Controller", action: nil, keyEquivalent: "")
        controllerSettings.submenu = picker
        for entry in [login, remove, reset] + settingsItems { settings.addItem(entry) }
        settings.addItem(controllerSettings)
        let settingsItem = NSMenuItem(title: "Settings", action: nil, keyEquivalent: ""); settingsItem.submenu = settings
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        for entry in [toggle, login] { entry.target = self }
        toggle.image = NSImage(systemSymbolName: engine.enabled ? "pause.circle" : "play.circle", accessibilityDescription: nil)

        let about = Self.action("About DualRex", "info.circle", #selector(showAbout), self)
        let accessibility = trusted
            ? Self.readyStatus("Accessibility Granted")
            : Self.action("Grant Accessibility…", "exclamationmark.triangle", #selector(requestAccess), self)
        let controller = engine.connected.map {
            let name = $0
            let status = Self.readyStatus(name.hasPrefix("DualSense") ? "DualSense Connected" : "Controller Connected")
            status.toolTip = name
            return status
        } ?? Self.action(engine.selectedController == nil ? "Connect Controller…" : "Reconnect Controller…",
                         "gamecontroller", #selector(openBluetooth), self)
        let rex = hasRexSetup
            ? Self.readyStatus("Rex Detected")
            : Self.action("Set Up Rex…", "terminal", #selector(showRexSetup), self)
        let controls = [accessibility, controller, rex, toggle]
        controls.forEach { $0.indentationLevel = 1 }
        item.menu?.items = [about, .separator(), Self.header("Controls")] + controls
            + [.separator(), Self.header("Layouts")] + layoutChoices + layouts
            + [more, .separator(), settingsItem] + extraItems
            + [.separator(), NSMenuItem(title: "Quit", action: #selector(NSApp.terminate), keyEquivalent: "q")]
    }

    /// The app icon's sound-bar arc, drawn as a template so it follows the menu bar's colour:
    /// bold when DualRex is sending keys, thin when it's paused or waiting on setup.
    public static let activeImage = glyph(width: 1.4)
    public static let idleImage = glyph(width: 0.95)

    static func glyph(width: CGFloat) -> NSImage {
        let bars: [(top: CGFloat, bottom: CGFloat)] = [(5, 15.5), (3.5, 12), (4, 12.5), (5.5, 11), (6, 10.5), (5.5, 11), (3.5, 12), (4, 12.5), (5, 15.5)]
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for (i, bar) in bars.enumerated() {
                let x = 2.125 + CGFloat(i) * 1.75 - width / 2
                NSBezierPath(roundedRect: NSRect(x: x, y: 18 - bar.bottom, width: width, height: bar.bottom - bar.top),
                             xRadius: width / 2, yRadius: width / 2).fill()
            }
            return true
        }
        image.isTemplate = true; image.accessibilityDescription = "DualRex"
        return image
    }

    private var hasRexSetup: Bool {
        guard let setupURL = Bundle.module.url(forResource: "rex-init", withExtension: "lua"),
              let setup = try? String(contentsOf: setupURL, encoding: .utf8),
              let config = try? String(contentsOf: rexConfigFolder.appendingPathComponent("init.lua"), encoding: .utf8)
        else { return false }
        let required = rexBindings(in: setup)
        return !required.isEmpty && required.isSubset(of: rexBindings(in: config))
    }

    private func rexBindings(in script: String) -> Set<[String]> {
        let binding = #/^\s*rex\.bind\(\s*"([^"]+)"\s*,\s*"([^"]+)"\s*\)/#
        return Set(script.split(whereSeparator: \.isNewline).compactMap { line in
            guard let match = line.prefixMatch(of: binding) else { return nil }
            return [String(match.1), String(match.2)]
        })
    }

    @objc private func showRexSetup() {
        let alert = NSAlert()
        alert.messageText = "Rex Setup"
        alert.informativeText = "Copy the optional bindings for the Default layout, then merge the ones you want into init.lua."
        alert.addButton(withTitle: "Copy Setup")
        alert.addButton(withTitle: "Open Rex Config Folder")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            do {
                guard let url = Bundle.module.url(forResource: "rex-init", withExtension: "lua") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                let setup = try String(contentsOf: url, encoding: .utf8)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(setup, forType: .string)
            } catch { Self.notice("Cannot copy Rex setup", error.localizedDescription) }
        case .alertSecondButtonReturn: openRexConfigFolder()
        default: break
        }
    }

    private func openRexConfigFolder() {
        do {
            try FileManager.default.createDirectory(at: rexConfigFolder, withIntermediateDirectories: true)
            NSWorkspace.shared.open(rexConfigFolder)
        } catch { Self.notice("Cannot open Rex config folder", error.localizedDescription) }
    }

    @objc private func removeRexSetup() {
        let alert = NSAlert()
        alert.messageText = "Remove Rex Setup"
        alert.informativeText = "Remove the DualRex bindings you added to init.lua, then reload Rex’s configuration."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Open Rex Config Folder")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertSecondButtonReturn else { return }
        openRexConfigFolder()
    }

    @objc private func resetAccess() {
        let alert = NSAlert()
        alert.messageText = "Reset Accessibility Permission"
        alert.informativeText = "Controller shortcuts stop until you grant DualRex Accessibility access again. macOS may ask you to reopen the app."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Reset Permission")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertSecondButtonReturn,
              let bundleID = Bundle.main.bundleIdentifier else { return }
        do {
            let reset = Process()
            reset.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            reset.arguments = ["reset", "Accessibility", bundleID]
            try reset.run()
            reset.waitUntilExit()
            guard reset.terminationStatus == 0 else {
                Self.notice("Cannot reset Accessibility", "Remove DualRex from Accessibility in System Settings.")
                return
            }
            refresh()
            requestAccess()
        } catch { Self.notice("Cannot reset Accessibility", error.localizedDescription) }
    }

    private func watchAccess() {
        guard accessWatch == nil else { return }
        accessWatch = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.probeAccess()
        }
    }

    private func probeAccess() {
        guard !accessProbeRunning, let executable = Bundle.main.executableURL else { return }
        let probe = Process()
        probe.executableURL = executable
        probe.arguments = [Self.accessProbeArgument]
        probe.terminationHandler = { [weak self] process in
            let status = process.terminationStatus
            let exited = process.terminationReason == .exit
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.accessProbeRunning = false
                guard exited, status == 0 || status == 1 else { return }
                let trusted = status == 0
                guard trusted != self.lastAccessAllowed else { return }
                self.lastAccessAllowed = trusted
                self.refresh()
            }
        }
        accessProbeRunning = true
        do { try probe.run() }
        catch { accessProbeRunning = false }
    }

    private static let accessProbeArgument = "--probe-accessibility"

    public static func exitIfAccessibilityProbe() {
        if CommandLine.arguments == [CommandLine.arguments[0], accessProbeArgument] {
            exit(accessAllowed ? 0 : 1)
        }
    }

    public static func action(_ title: String, _ symbol: String, _ selector: Selector, _ target: AnyObject) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        entry.target = target; entry.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return entry
    }

    private static func readyStatus(_ title: String) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        entry.image = NSImage(systemSymbolName: "checkmark.circle", accessibilityDescription: nil)
        return entry
    }

    static func header(_ title: String) -> NSMenuItem {
        if #available(macOS 14, *) { return .sectionHeader(title: title) }
        return NSMenuItem(title: title, action: nil, keyEquivalent: "")
    }

    public func reloadLayouts() {
        do {
            let notices = Set(try store.reload())
            let fresh = notices.subtracting(shownNotices)
            shownNotices = notices
            if !fresh.isEmpty {
                DispatchQueue.main.async { Self.notice("Skipped layouts", fresh.sorted().joined(separator: "\n")) }
            }
        } catch { Self.notice("Cannot read layouts", error.localizedDescription) }
        onLayoutsChanged?()
        refresh()
    }

    public func menuWillOpen(_ menu: NSMenu) { reloadLayouts() }
    @objc private func selectController(_ sender: NSMenuItem) {
        let controller = sender.representedObject as? GCController
        if controller != nil, engine.controllers.count == 1, engine.selectedController == nil { return }
        engine.selectController(controller)
        refresh()
    }
    @objc private func toggleEnabled() { engine.enabled.toggle(); refresh() }
    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            try service.status == .enabled ? service.unregister() : service.register()
        } catch { Self.notice("Cannot change launch at login", error.localizedDescription) }
        refresh()
    }
    @objc private func selectLayout(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { store.select(id); onSelectLayout?(); refresh() }
    }
    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let alignment = NSMutableParagraphStyle()
        alignment.alignment = .center
        alignment.paragraphSpacing = 6
        let credits = NSMutableAttributedString(string: (proActive ? "Pro active" : "Free edition") + "\n",
                                                attributes: [.font: NSFont.systemFont(ofSize: NSFont.systemFontSize)])
        credits.append(NSAttributedString(string: "Sponsor on GitHub ↗", attributes: [
            .link: URL(string: "https://github.com/sponsors/tjsousa")!,
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        ]))
        credits.addAttribute(.paragraphStyle, value: alignment, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "DualRex",
            .credits: credits,
            .init(rawValue: "Copyright"): "© 2026 Clear Algorithm, Lda."
        ])
    }
    @objc private func revealLayouts() { NSWorkspace.shared.open(store.folder) }
    @objc private func openCheatsheet() { NSWorkspace.shared.open(Self.cheatsheet) }
    @objc private func requestAccess() {
        Self.askForAccess()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc private func openBluetooth() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
    }
    @objc private func importLayout() {
        let alert = NSAlert()
        alert.messageText = "Import layout from URL"
        alert.informativeText = "Paste an HTTPS JSON URL or a single-file gist URL."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 420, height: 24))
        field.placeholderString = "https://…"; alert.accessoryView = field
        alert.addButton(withTitle: "Import"); alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true); alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            let url = try LayoutStore.importURL(field.stringValue)
            Task { @MainActor in
                do {
                    let data = try await LayoutStore.download(url)
                    try store.importLayout(data)
                    onLayoutsChanged?(); refresh()
                } catch { Self.notice("Cannot import layout", error.localizedDescription) }
            }
        } catch { Self.notice("Cannot import layout", error.localizedDescription) }
    }

    /// The Accessibility API's own check, which reflects a grant without relaunching
    /// (CGPreflightPostEventAccess keeps its first answer for the life of the process).
    public static var accessAllowed: Bool { AXIsProcessTrusted() }
    /// Shows macOS's prompt, which also adds DualRex to the Accessibility list.
    public static func askForAccess() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
    }

    public static func notice(_ title: String, _ detail: String) {
        let alert = NSAlert(); alert.messageText = title; alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true); alert.runModal()
    }

    deinit { accessWatch?.invalidate(); observers.forEach(NotificationCenter.default.removeObserver) }
}
