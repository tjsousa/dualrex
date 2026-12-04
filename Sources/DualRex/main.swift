import DualRexCore
import AppKit
import GameController
import ServiceManagement

final class Menu: NSObject, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let toggle = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "e")
    let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")

    override init() {
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        for i in [toggle, login] { i.target = self }
        menu.items = [status, .separator(), toggle, login, .separator(),
                      NSMenuItem(title: "Quit DualRex", action: #selector(NSApp.terminate), keyEquivalent: "q")]
        item.menu = menu
        refresh()
    }

    func refresh() {
        let symbol = engine.enabled ? "gamecontroller.fill" : "gamecontroller"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "DualRex")
        status.title = engine.connected.map { "\($0) connected" } ?? "No controller"
        if !CGPreflightPostEventAccess() { status.title = "Needs Accessibility access" }
        toggle.state = engine.enabled ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) { refresh() }

    @objc func toggleEnabled() { engine.enabled.toggle(); refresh() }

    @objc func toggleLogin() {
        let app = SMAppService.mainApp
        try? app.status == .enabled ? app.unregister() : app.register()
        refresh()
    }
}

let engine: MappingEngine
do { engine = MappingEngine(layout: try Layout.bundled()) }
catch { fatalError("Cannot load default layout: \(error.localizedDescription)") }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
if !CGPreflightPostEventAccess() { CGRequestPostEventAccess() }
let menu = Menu()

GCController.shouldMonitorBackgroundEvents = true
NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) {
    engine.connect($0.object as! GCController); menu.refresh()
}
NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { notification in
    if let controller = notification.object as? GCController { engine.disconnect(controller) }; menu.refresh()
}
GCController.controllers().forEach(engine.connect)
GCController.startWirelessControllerDiscovery()
app.run()
