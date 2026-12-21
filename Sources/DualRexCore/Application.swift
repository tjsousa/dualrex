import AppKit
import PDFKit
import GameController
import ServiceManagement

@MainActor public final class DualRexApplication: NSObject, NSMenuDelegate, NSMenuItemValidation {
    public let store: LayoutStore
    public let engine: MappingEngine
    public var provider: LayoutProvider
    public var layoutTools: [NSMenuItem] = []
    public var controlName = "Local"
    public var remoteVoice = false
    private var sheetContext = ""
    private var contextLabel: String { controlName + "   ·   " + voiceName }
    public var routingReady: () -> Bool = { true }
    public var routingItems: [NSMenuItem] = []
    private let agentFeedback = AgentFeedback()
    public var feedbackServer: () -> String = { "" }
    public var controllerSetupItems: [NSMenuItem] = []
    public var steamLinkConnected: () -> Bool = { false }
    public var steamControllerName: () -> String? = { nil }
    public var cheatsheetArtwork: () -> (image: NSImage, attribution: String)? = { nil }
    public var settingsItems: [NSMenuItem] = []
    public var proActive = false
    public var extraItems: [NSMenuItem] = []
    public var onLayoutsChanged: (() -> Void)?
    public static let cheatsheet = URL(string: "https://github.com/tjsousa/dualrex#controller-cheatsheets")!
    private let updates = AppUpdates()
    private lazy var updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkUpdates), keyEquivalent: "")
    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem === toggle { return !engine.suspended }
        return menuItem !== updateItem || updates.canCheck
    }
    @objc private func checkUpdates() { updates.check() }
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private lazy var localActions = LocalActions { Self.reportActionFailure("Rex Action", $0) }
    private var cheatsheetPanel: NSPanel?
    private var cheatsheetView: PDFView?
    private var sheetProfile: ControllerProfile?
    public var controllerProfile: ControllerProfile {
        if engine.activeController?.extendedGamepad is GCDualShockGamepad { return .dualShock }
        if engine.activeController?.extendedGamepad is GCDualSenseGamepad { return .dualSense }
        return ControllerProfile(name: steamControllerName() ?? engine.connected ?? (steamLinkConnected() ? "Gamepad" : nil))
    }
    private var cheatsheetLayout: Layout?
    public func handleLocalOutput(_ output: BindingOutput, phase: InputPhase) {
        if handleCheatsheetOutput(output, phase: phase) { return }
        if case .action(.cheatsheet, _, _) = output {
            if phase == .press { toggleCheatsheet() }
            return
        }
        if case .action(let action, _, _) = output, action == .dictationHold || action == .dictationToggle {
            localActions.handle(localVoice?.resolve(output) ?? output, phase: phase)
        } else {
            localActions.handle(output, phase: phase)
        }
    }
    public func handleCheatsheetOutput(_ output: BindingOutput, phase: InputPhase) -> Bool {
        guard cheatsheetPanel?.isVisible == true else { return false }
        guard phase == .press else { return true }
        switch output {
        case .action(.cheatsheet, _, _): cheatsheetPanel?.orderOut(nil)
        case .key(let key) where key.code == 53 && key.modifiers.isEmpty: cheatsheetPanel?.orderOut(nil)
        case .action(.rexPreviousTab, _, _), .key(Key(code: 123)):
            cheatsheetView?.goToPreviousPage(nil)
        case .action(.rexNextTab, _, _), .key(Key(code: 124)):
            cheatsheetView?.goToNextPage(nil)
        default: break
        }
        return true
    }
    private func toggleCheatsheet() {
        if let panel = cheatsheetPanel, panel.isVisible { panel.orderOut(nil); return }
        let available = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1200, height: 900)
        let panel = cheatsheetPanel ?? NSPanel(contentRect: NSRect(x: 0, y: 0,
            width: min(1120, available.width - 80), height: min(840, available.height - 80)),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        cheatsheetPanel = panel
        guard updateCheatsheet() else {
            Self.notice("CheatSheet", "The active layout cheatsheet could not be generated.")
            return
        }
        panel.center(); panel.orderFrontRegardless()
    }
    private func updateCheatsheet() -> Bool {
        guard let document = LayoutCheatSheet.document(for: engine.layout, profile: controllerProfile, context: contextLabel, artwork: cheatsheetArtwork()), document.pageCount > 0,
              let panel = cheatsheetPanel else { return false }
        let pdf = cheatsheetView ?? PDFView(frame: panel.contentView?.bounds ?? panel.contentRect(forFrameRect: panel.frame))
        pdf.autoresizingMask = [.width, .height]
        pdf.document = document
        pdf.displayMode = .singlePage
        pdf.autoScales = true
        panel.contentView = pdf
        panel.title = "DualRex \(engine.layout.name) Layout"
        cheatsheetView = pdf
        sheetContext = contextLabel
        sheetProfile = controllerProfile
        cheatsheetLayout = engine.layout
        return true
    }
    public func cancelLocalOutput() { localActions.cancel() }
    private lazy var lastAccessAllowed = Self.accessAllowed
    private var accessProbeRunning = false
    private let toggle = NSMenuItem(title: "Pause", action: #selector(toggleEnabled), keyEquivalent: "p")
    private let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLogin), keyEquivalent: "")
    private var observers: [NSObjectProtocol] = []
    private var shownNotices: Set<String> = []

    public init(store: LayoutStore) {
        self.store = store; provider = store; engine = MappingEngine(layout: store.currentLayout())
        super.init()
        engine.onOutput = { [weak self] in self?.handleLocalOutput($0, phase: $1) }
        engine.onCancel = { [weak self] in self?.cancelLocalOutput() }
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        GCController.shouldMonitorBackgroundEvents = true
        observers.append(NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                if let controller = note.object as? GCController { self?.engine.connect(controller); self?.refresh() }
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                if let controller = note.object as? GCController { self?.engine.disconnect(controller); self?.refresh() }
            }
        })
        GCController.controllers().forEach(engine.connect)
        GCController.startWirelessControllerDiscovery()
        reloadLayouts()
    }

    public func refresh() {
        agentFeedback.steamConnected = { [weak self] in self?.steamLinkConnected() == true }
        agentFeedback.onSettingsChanged = { [weak self] in self?.refresh() }
        agentFeedback.update(enabled: !engine.suspended, server: feedbackServer())
        updates.start()
        updateItem.target = self
        updateItem.isEnabled = updates.canCheck
        let hasPad = engine.activeController != nil ? controllerProfile.playStation : !steamLinkConnected()
        engine.apply(provider.currentLayout().adapted(hasTouchpad: hasPad))
        if cheatsheetPanel?.isVisible == true, cheatsheetLayout != engine.layout || sheetProfile != controllerProfile || sheetContext != contextLabel { _ = updateCheatsheet() }
        let trusted = lastAccessAllowed
        let steamConnected = steamLinkConnected()
        let usingSteam = steamConnected && engine.activeController == nil && engine.selectedController == nil
        let ready = trusted && (engine.connected != nil || usingSteam) && engine.enabled && !engine.suspended && routingReady()
        item.button?.image = ready ? Self.activeImage : Self.idleImage
        item.button?.appearsDisabled = !ready
        item.button?.toolTip = ready ? "DualRex · Ready" : "DualRex"
        // Reparenting rows while AppKit tracks the menu can leave blank space below Quit.
        guard !trackingMenu else {
            pendingMenuRefresh = true
            return
        }
        toggle.title = engine.suspended ? "Paused for Game" : (engine.enabled ? "Pause" : "Resume")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        // Keep the native checked state for accessibility and draw its tick in the icon column.
        login.onStateImage = NSImage(size: NSSize(width: 1, height: 1))
        Self.setMenuSymbol(login.state == .on ? "checkmark" : "", on: login)

        let automatic = proActive
        let layouts = store.layouts.enumerated().map { index, layout in
            let choice = NSMenuItem(title: layout.name, action: #selector(selectLayout), keyEquivalent: index < 9 ? "\(index + 1)" : "")
            if layout.id == "rex-claude" { choice.toolTip = "Bundled layout for Rex and Claude." }
            if remoteVoice && layout.localOnly == true {
                choice.action = nil
                choice.toolTip = "Choose Control → Local to use this layout."
            }
            choice.target = self; choice.representedObject = layout.id; choice.indentationLevel = 1
            choice.state = !automatic && layout.id == engine.layout.id ? .on : .off
            return choice
        }
        // Reused items still sit in the previous refresh's menus; AppKit aborts if they're added twice.
        for entry in [toggle, login, updateItem, agentFeedback.menuItem] + layoutTools + controllerSetupItems + routingItems + settingsItems + extraItems {
            entry.menu?.removeItem(entry)
        }
        let tools = NSMenu()
        for entry in layoutTools + [
            Self.action("Import…", "square.and.arrow.down", #selector(importLayout), self),
            Self.action("Show in Finder", "folder", #selector(revealLayouts), self), .separator(),
            Self.action("Show Cheatsheet", "doc.richtext", #selector(openCheatsheet), self)] { tools.addItem(entry) }
        let more = NSMenuItem(title: "Layouts", action: nil, keyEquivalent: ""); more.submenu = tools
        if automatic {
            Self.controlTitle(more, label: "Layout", selection: engine.layout.name, ready: true)
            more.toolTip = "Follows the active app"
        }

        let settings = NSMenu()
        let reset = Self.action("Reset Accessibility Permission…", "arrow.counterclockwise", #selector(resetAccess), self)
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
        let routing = routingItems.isEmpty ? [] : [controllerSettings] + routingItems
        let controllerInSettings = routing.isEmpty ? [controllerSettings] : []
        let controllerMenu = NSMenu()
        for entry in controllerInSettings + [agentFeedback.menuItem] + controllerSetupItems {
            controllerMenu.addItem(entry)
        }
        let controllerOptions = NSMenuItem(title: "Controller", action: nil, keyEquivalent: "")
        controllerOptions.submenu = controllerMenu
        for entry in [login, .separator(), controllerOptions, voiceSettings(), reset] + settingsItems + [.separator(), updateItem] {
            settings.addItem(entry)
        }
        let settingsItem = NSMenuItem(title: "Settings", action: nil, keyEquivalent: ""); settingsItem.submenu = settings
        for entry in [toggle, login] { entry.target = self }
        toggle.image = nil
        toggle.indentationLevel = 0

        let about = NSMenuItem(title: "About DualRex", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        let controller = engine.connected.map {
            let name = steamControllerName() ?? $0
            let status = Self.readyStatus("\(name) Connected")
            status.toolTip = name
            return status
        } ?? (usingSteam ? Self.readyStatus("Steam Link Detected") : Self.action(engine.selectedController == nil ? "Connect Controller…" : "Reconnect Controller…",
                         "", #selector(openBluetooth), self))
        let controls: [NSMenuItem]
        if routingItems.isEmpty {
            controls = [controller, localVoiceItem()] + (engine.layout.localOnly == true ? [] : [rexStatus])
        } else {
            let name = engine.connected.map { _ in steamControllerName() ?? engine.connected ?? "Controller" }
            let selection = name ?? (usingSteam ? steamControllerName() ?? "Steam Link" : "None")
            Self.controlTitle(controllerSettings, label: "Controller", selection: selection, ready: engine.connected != nil || usingSteam)
            picker.insertItem(controller, at: 0)
            picker.insertItem(.separator(), at: 1)
            controls = []
        }
        controls.forEach { $0.indentationLevel = 1 }
        item.menu?.items = [about, toggle, .separator()] + controls + routing
            + [.separator(), more] + (automatic ? [] : layouts)
            + [.separator(), settingsItem] + extraItems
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

    public var accessibilityStatus: NSMenuItem {
        lastAccessAllowed
            ? Self.readyStatus("Accessibility Granted")
            : Self.action("Grant Accessibility…", "", #selector(requestAccess), self)
    }

    public var rexStatus: NSMenuItem {
        RexCLI.installed ? Self.readyStatus("Rex Detected")
            : Self.action("Install Rex…", "", #selector(openRexDownload), self)
    }

    @objc private func openRexDownload() {
        NSWorkspace.shared.open(URL(string: "https://www.superlogical.com/rex/download")!)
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
            probeAccess()
            requestAccess()
        } catch { Self.notice("Cannot reset Accessibility", error.localizedDescription) }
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

    public static func setMenuSymbol(_ symbol: String, on item: NSMenuItem) {
        item.image = symbol.isEmpty ? nil : NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        // SDK 26 builds can use the public macOS 27 setter at runtime.
        if #available(macOS 27, *), item.responds(to: NSSelectorFromString("setPreferredImageVisibility:")) {
            item.setValue(1, forKey: "preferredImageVisibility") // NSMenuItem.ImageVisibility.visible
        }
    }

    public static func action(_ title: String, _ symbol: String, _ selector: Selector, _ target: AnyObject) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: selector, keyEquivalent: "")
        entry.target = target
        setMenuSymbol(symbol, on: entry)
        return entry
    }

    public static func controlTitle(_ item: NSMenuItem, label: String, selection: String, ready: Bool) {
        item.title = label + ": " + selection
        item.image = nil
        let paragraph = NSMutableParagraphStyle()
        paragraph.tabStops = [NSTextTab(textAlignment: .right, location: 200)]
        let title = NSMutableAttributedString(string: label + "\t", attributes: [.font: NSFont.menuFont(ofSize: 0), .foregroundColor: ready ? NSColor.labelColor : NSColor.disabledControlTextColor, .paragraphStyle: paragraph])
        title.append(NSAttributedString(string: selection, attributes: [.font: NSFont.menuFont(ofSize: 0), .foregroundColor: ready ? NSColor.secondaryLabelColor : NSColor.disabledControlTextColor, .paragraphStyle: paragraph]))
        item.attributedTitle = title
    }

    private static func readyStatus(_ title: String) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        entry.isEnabled = false
        entry.attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: NSColor.disabledControlTextColor, .font: NSFont.menuFont(ofSize: 0)])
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

    private var trackingMenu = false
    private var pendingMenuRefresh = false

    public func menuDidClose(_ menu: NSMenu) {
        trackingMenu = false
        guard pendingMenuRefresh else { return }
        pendingMenuRefresh = false
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    public func menuWillOpen(_ menu: NSMenu) {
        reloadLayouts()
        probeAccess()
        trackingMenu = true
    }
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
        if let id = sender.representedObject as? String { store.select(id); onLayoutsChanged?(); refresh() }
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
    @objc private func openCheatsheet() { toggleCheatsheet() }
    @objc private func requestAccess() {
        Self.askForAccess()
        probeAccess()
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

    public static func reportActionFailure(_ title: String, _ detail: String) {
        ActionFeedback.shared.report(title, detail: detail)
    }

    public static func notice(_ title: String, _ detail: String) {
        let alert = NSAlert(); alert.messageText = title; alert.informativeText = detail
        NSApp.activate(ignoringOtherApps: true); alert.runModal()
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }
}
