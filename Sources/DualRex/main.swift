import AppKit
import DualRexCore

MainActor.assumeIsolated {
    DualRexApplication.exitIfAccessibilityProbe()

    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    do {
        let menu = DualRexApplication(store: try LayoutStore())
        if !DualRexApplication.accessAllowed { DualRexApplication.askForAccess() }
        withExtendedLifetime(menu) { app.run() }
    } catch { DualRexApplication.notice("Cannot start DualRex", error.localizedDescription) }
}
