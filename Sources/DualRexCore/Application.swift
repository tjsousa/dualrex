import AppKit
import GameController
import ServiceManagement

public final class DualRexApplication: NSObject, NSMenuDelegate {
    public let store: LayoutStore
    public let engine: MappingEngine
    public var provider: LayoutProvider
    /// Pro hooks: a choice above the layouts (e.g. Automatic), whether it is active, extra layout
    /// tools, extra settings, and one item next to the cheatsheet (e.g. Unlock Pro).
    public var layoutChoices: [NSMenuItem] = []
    public var choiceActive: () -> Bool = { false }
    public var onSelectLayout: (() -> Void)?
    public var layoutTools: [NSMenuItem] = []
    public var settingsItems: [NSMenuItem] = []
    public var extraItems: [NSMenuItem] = []
    public var onLayoutsChanged: (() -> Void)?
    public static let cheatsheet = URL(string: "https://github.com/tjsousa/dualrex/blob/main/docs/cheatsheet.pdf")!
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: "", action: #selector(openAccessibility), keyEquivalent: "")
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
        let trusted = CGPreflightPostEventAccess()
        item.button?.image = Self.statusImage
        item.button?.appearsDisabled = !engine.enabled || engine.connected == nil || !trusted
        item.button?.toolTip = "DualRex"
        status.title = !trusted ? "Allow Accessibility access…" : engine.connected.map { "\($0) connected" } ?? "No controller connected"
        status.image = NSImage(systemSymbolName: trusted ? (engine.connected == nil ? "gamecontroller" : "gamecontroller.fill") : "exclamationmark.triangle", accessibilityDescription: nil)
        status.target = trusted ? nil : self
        toggle.title = engine.enabled ? "Pause" : "Resume"
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off

        let automatic = choiceActive()
        let layouts = store.layouts.enumerated().map { index, layout in
            let choice = NSMenuItem(title: layout.name, action: #selector(selectLayout), keyEquivalent: index < 9 ? "\(index + 1)" : "")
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
            Self.action("Import from URL…", "square.and.arrow.down", #selector(importLayout), self),
            Self.action("Show Layouts Folder", "folder", #selector(revealLayouts), self)] { tools.addItem(entry) }
        let more = NSMenuItem(title: "Manage Layouts", action: nil, keyEquivalent: ""); more.submenu = tools
        more.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
        more.indentationLevel = 1

        let settings = NSMenu()
        for entry in [login] + settingsItems { settings.addItem(entry) }
        let settingsItem = NSMenuItem(title: "Settings", action: nil, keyEquivalent: ""); settingsItem.submenu = settings
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        for entry in [toggle, login] { entry.target = self }
        toggle.image = NSImage(systemSymbolName: engine.enabled ? "pause.circle" : "play.circle", accessibilityDescription: nil)

        item.menu?.items = [status, .separator(), Self.header("Layouts")] + layoutChoices + layouts + [more, .separator(),
            toggle, Self.action("Controls Cheatsheet", "doc.richtext", #selector(openCheatsheet), self)] + extraItems
            + [settingsItem, .separator(), NSMenuItem(title: "Quit DualRex", action: #selector(NSApp.terminate), keyEquivalent: "q")]
    }

    /// The app icon's sound-bar arc, drawn as a template so it follows the menu bar's colour.
    public static let statusImage: NSImage = {
        let bars: [(top: CGFloat, bottom: CGFloat)] = [(5, 15.5), (3.5, 12), (4, 12.5), (5.5, 11), (6, 10.5), (5.5, 11), (3.5, 12), (4, 12.5), (5, 15.5)]
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for (i, bar) in bars.enumerated() {
                let x = 1.5 + CGFloat(i) * 1.75
                NSBezierPath(roundedRect: NSRect(x: x, y: 18 - bar.bottom, width: 1.25, height: bar.bottom - bar.top), xRadius: 0.625, yRadius: 0.625).fill()
            }
            return true
        }
        image.isTemplate = true; image.accessibilityDescription = "DualRex"
        return image
    }()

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
    @objc private func revealLayouts() { NSWorkspace.shared.open(store.folder) }
    @objc private func openCheatsheet() { NSWorkspace.shared.open(Self.cheatsheet) }
    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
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

    public static func notice(_ title: String, _ detail: String) {
        let alert = NSAlert(); alert.messageText = title; alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true); alert.runModal()
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }
}
