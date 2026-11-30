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
        let symbol = enabled ? "gamecontroller.fill" : "gamecontroller"
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "DualRex")
        status.title = connected.map { "\($0) connected" } ?? "No controller"
        if !CGPreflightPostEventAccess() { status.title = "Needs Accessibility access" }
        toggle.state = enabled ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) { refresh() }

    @objc func toggleEnabled() { enabled.toggle(); refresh() }

    @objc func toggleLogin() {
        let app = SMAppService.mainApp
        try? app.status == .enabled ? app.unregister() : app.register()
        refresh()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
if !CGPreflightPostEventAccess() { CGRequestPostEventAccess() }
let menu = Menu()

GCController.shouldMonitorBackgroundEvents = true
NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) {
    setup($0.object as! GCController); menu.refresh()
}
NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { _ in
    connected = GCController.controllers().first?.vendorName; menu.refresh()
}
GCController.controllers().forEach(setup)
GCController.startWirelessControllerDiscovery()
app.run()
