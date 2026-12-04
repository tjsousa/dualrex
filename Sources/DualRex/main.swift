import AppKit
import DualRexCore

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
do {
    let menu = DualRexApplication(store: try LayoutStore())
    if !CGPreflightPostEventAccess() { CGRequestPostEventAccess() }
    withExtendedLifetime(menu) { app.run() }
} catch { DualRexApplication.notice("Cannot start DualRex", error.localizedDescription) }
