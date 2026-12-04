import AppKit
import GameController
import ServiceManagement

public final class DualRexApplication: NSObject, NSMenuDelegate {
    public let store: LayoutStore
    public let engine: MappingEngine
    public var provider: LayoutProvider
    public var additionalItems: [NSMenuItem] = []
    public var onLayoutsChanged: (() -> Void)?
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggle = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "e")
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
        item.button?.image = NSImage(systemSymbolName: engine.enabled ? "gamecontroller.fill" : "gamecontroller", accessibilityDescription: "DualRex")
        status.title = engine.connected.map { "\($0) connected" } ?? "No controller"
        if !CGPreflightPostEventAccess() { status.title = "Needs Accessibility access" }
        toggle.state = engine.enabled ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        let layouts = NSMenuItem(title: "Layout: \(engine.layout.name)", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for layout in store.layouts {
            let choice = NSMenuItem(title: layout.name, action: #selector(selectLayout), keyEquivalent: "")
            choice.target = self; choice.representedObject = layout.id
            choice.state = layout.id == engine.layout.id ? .on : .off
            submenu.addItem(choice)
        }
        layouts.submenu = submenu
        let importItem = NSMenuItem(title: "Import layout from URL…", action: #selector(importLayout), keyEquivalent: "")
        let reveal = NSMenuItem(title: "Reveal layouts folder", action: #selector(revealLayouts), keyEquivalent: "")
        for entry in [toggle, login, importItem, reveal] { entry.target = self }
        item.menu?.items = [status, .separator(), toggle, login, layouts, importItem, reveal]
            + additionalItems + [.separator(), NSMenuItem(title: "Quit DualRex", action: #selector(NSApp.terminate), keyEquivalent: "q")]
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
        if let id = sender.representedObject as? String { store.select(id); refresh() }
    }
    @objc private func revealLayouts() { NSWorkspace.shared.open(store.folder) }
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
