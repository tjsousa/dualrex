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
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var accessWatch: Timer?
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
        let trusted = Self.accessAllowed
        let ready = trusted && engine.connected != nil && engine.enabled
        item.button?.image = ready ? Self.activeImage : Self.idleImage
        item.button?.appearsDisabled = !ready
        showStatus(trusted: trusted)
        item.button?.toolTip = "DualRex · \(status.title)"
        watchAccess(trusted)
        toggle.title = engine.enabled ? "Pause" : "Resume"
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off

        let automatic = choiceActive()
        let layouts = store.layouts.enumerated().map { index, layout in
            let choice = NSMenuItem(title: layout.name, action: #selector(selectLayout), keyEquivalent: index < 9 ? "\(index + 1)" : "")
            if layout.id == "rex-claude" { choice.toolTip = "Bundled layout for Rex and Claude." }
            choice.target = self; choice.representedObject = layout.id; choice.indentationLevel = 1
            choice.state = !automatic && layout.id == engine.layout.id ? .on : .off
            return choice
        }
        // Reused items still sit in the previous refresh's menus; AppKit aborts if they're added twice.
        for entry in [status, toggle, login] + layoutChoices + layoutTools + settingsItems + extraItems {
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
        for entry in [login] + settingsItems { settings.addItem(entry) }
        let settingsItem = NSMenuItem(title: "Settings", action: nil, keyEquivalent: ""); settingsItem.submenu = settings
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        for entry in [toggle, login] { entry.target = self }
        toggle.image = NSImage(systemSymbolName: engine.enabled ? "pause.circle" : "play.circle", accessibilityDescription: nil)

        let about = Self.action("About DualRex", "info.circle", #selector(showAbout), self)
        item.menu?.items = [status, about, .separator(), Self.header("Layouts")] + layoutChoices + layouts + [more, .separator(),
            toggle, settingsItem] + extraItems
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

    /// The first menu line is a setup checklist: whatever is missing, with the action that fixes it.
    private func showStatus(trusted: Bool) {
        let controller = engine.connected
        let (title, symbol, color, action): (String, String, NSColor, Selector?) =
            !trusted ? ("Allow Accessibility…", "exclamationmark.triangle.fill", .systemOrange, #selector(requestAccess))
            : controller == nil ? (engine.enabled ? "No controller connected" : "Paused · No controller connected", "gamecontroller", .secondaryLabelColor, #selector(openBluetooth))
            : !engine.enabled ? ("Paused · \(controller ?? "Controller") connected", "pause.circle.fill", .secondaryLabelColor, nil)
            : ("Ready · \(controller ?? "Controller") connected", "checkmark.circle.fill", .systemGreen, nil)
        status.title = title
        status.toolTip = action == #selector(openBluetooth) ? "Open Bluetooth settings to connect a controller." : nil
        status.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(paletteColors: [color]))
        status.action = action; status.target = action == nil ? nil : self
    }

    /// While Accessibility is off, check every couple of seconds so the menu and icon update by themselves.
    private func watchAccess(_ trusted: Bool) {
        if trusted { accessWatch?.invalidate(); accessWatch = nil; return }
        guard accessWatch == nil else { return }
        accessWatch = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            if Self.accessAllowed { self?.refresh() }
        }
    }

    public static func action(_ title: String, _ symbol: String, _ selector: Selector, _ target: AnyObject) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        entry.target = target; entry.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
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
