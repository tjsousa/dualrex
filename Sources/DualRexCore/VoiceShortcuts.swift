import AppKit

struct VoiceShortcuts: Codable {
    let name: String
    let hold: Key
    let toggle: Key

    static let wispr = Self(name: "Wispr Flow", hold: Key(code: 63), toggle: Key(code: 49, modifiers: [.fn]))
    static let superwhisper = Self(name: "Superwhisper", hold: Key(code: 54), toggle: Key(code: 49, modifiers: [.option]))

    static func savedCustom(_ defaults: UserDefaults = .standard) -> Self? {
        for key in ["voice.Custom", "localVoice", "voice.Wispr Flow"] {
            if let data = defaults.data(forKey: key),
               let value = try? JSONDecoder().decode(Self.self, from: data) {
                return Self(name: "Custom", hold: value.hold, toggle: value.toggle)
            }
        }
        return nil
    }

    static func options(pro: Bool) -> [String] {
        pro ? [wispr.name, superwhisper.name, "Shortcut"] : ["Shortcut"]
    }

    static func selected(_ defaults: UserDefaults = .standard, pro: Bool = false) -> Self? {
        guard pro else { return savedCustom(defaults) }
        switch defaults.string(forKey: "dictationProvider") {
        case wispr.name: return wispr
        case superwhisper.name: return superwhisper
        case "Custom": return savedCustom(defaults)
        case "Layout": return nil
        default:
            // Previous builds stored the active pair separately from the recorder.
            for key in ["localVoice", "voice.Wispr Flow"] {
                if let data = defaults.data(forKey: key),
                   let value = try? JSONDecoder().decode(Self.self, from: data) {
                    let custom = Self(name: "Custom", hold: value.hold, toggle: value.toggle)
                    defaults.set(try? JSONEncoder().encode(custom), forKey: "voice.Custom")
                    defaults.set("Custom", forKey: "dictationProvider")
                    return custom
                }
            }
            return nil
        }
    }

    func resolve(_ output: BindingOutput) -> BindingOutput {
        guard case let .action(action, _, rules) = output, action == .dictationHold || action == .dictationToggle else { return output }
        return .action(action, fallback: action == .dictationHold ? hold : toggle, rules: rules)
    }
}

extension DualRexApplication {
    var localVoice: VoiceShortcuts? {
        if let selected = VoiceShortcuts.selected(pro: proActive) { return selected }
        guard proActive, engine.layout.isBuiltIn else { return nil }
        let folders = FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
        func installed(_ name: String) -> Bool {
            folders.contains { FileManager.default.fileExists(atPath: $0.appendingPathComponent(name + ".app").path) }
        }
        return proActive && installed("Superwhisper") && !installed("Wispr Flow") ? .superwhisper : .wispr
    }

    var voiceName: String {
        if remoteVoice { return "Wispr Flow" }
        guard proActive else { return "Shortcut" }
        let name = localVoice?.name ?? "Layout"
        return name == "Custom" ? "Shortcut" : name
    }

    public func remoteWisprKey(_ action: LayoutAction) -> Key {
        let voice = VoiceShortcuts.selected(pro: proActive)
        let preset = voice.flatMap { $0.name == "Custom" ? $0 : nil } ?? VoiceShortcuts.wispr
        return action == .dictationHold ? preset.hold : preset.toggle
    }

    public func localVoiceItem() -> NSMenuItem {
        let item = NSMenuItem(title: "Dictation", action: nil, keyEquivalent: "")
        Self.controlTitle(item, label: "Dictation", selection: voiceName, ready: Self.accessAllowed)
        let menu = NSMenu()
        menu.addItem(accessibilityStatus)
        menu.addItem(.separator())
        for name in (engine.layout.isBuiltIn || !proActive ? [] : ["Layout"]) + VoiceShortcuts.options(pro: proActive) {
            let option = NSMenuItem(title: name, action: #selector(selectVoice), keyEquivalent: "")
            option.target = self
            option.representedObject = name
            option.state = voiceName == name ? .on : .off
            menu.addItem(option)
        }
        item.submenu = menu
        return item
    }

    func voiceSettings() -> NSMenuItem {
        Self.action("Dictation Shortcuts…", "keyboard", #selector(configureVoice), self)
    }

    @objc private func selectVoice(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String else { return }
        engine.cancelInput()
        if name == "Shortcut", !proActive || VoiceShortcuts.savedCustom() == nil {
            configureVoice(sender)
            return
        }
        UserDefaults.standard.set(name == "Shortcut" ? "Custom" : name, forKey: "dictationProvider")
        onLayoutsChanged?()
        refresh()
    }

    @objc private func configureVoice(_ sender: NSMenuItem) {
        let name = "Custom"
        let previous = engine.enabled
        engine.enabled = false
        defer { engine.enabled = previous; onLayoutsChanged?(); refresh() }
        let alert = NSAlert()
        alert.messageText = "Custom Dictation Shortcuts"
        alert.informativeText = "Match the shortcuts in your dictation app. Select a row and press a modifier with a regular key." + (proActive ? " Remote control uses Wispr Flow." : "")
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        let saved = VoiceShortcuts.savedCustom()
        var keys = [saved?.hold, saved?.toggle]
        let stack = NSStackView()
        stack.orientation = .vertical
        let rows = ["Push to talk", "Hands-free"].map { NSButton(radioButtonWithTitle: $0, target: nil, action: nil) }
        rows[0].state = .on
        for row in rows {
            row.setButtonType(.radio)
            row.target = self
            row.action = #selector(chooseVoiceRow)
            row.widthAnchor.constraint(equalToConstant: 300).isActive = true
            stack.addArrangedSubview(row)
        }
        stack.frame.size = NSSize(width: 300, height: 58)
        alert.accessoryView = stack
        func update() {
            for i in rows.indices {
                let key = keys[i].map { $0.rexChord?.uppercased() ?? "Key " + String($0.code) } ?? "Record shortcut"
                rows[i].title = (i == 0 ? "Push to talk" : "Hands-free") + "    " + key
            }
            alert.buttons[0].isEnabled = keys.allSatisfy { $0 != nil }
        }
        update()
        NSApp.activate(ignoringOtherApps: true)
        let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let mods = Modifier.allCases.filter { event.modifierFlags.rawValue & UInt($0.flag.rawValue) != 0 }
            guard !mods.isEmpty, event.keyCode < 128, !(54...63).contains(event.keyCode) else { return event }
            keys[rows[1].state == .on ? 1 : 0] = Key(code: event.keyCode, modifiers: mods)
            update()
            return nil
        }
        defer { if let monitor { NSEvent.removeMonitor(monitor) } }
        guard alert.runModal() == .alertFirstButtonReturn, let hold = keys[0], let toggle = keys[1],
              let data = try? JSONEncoder().encode(VoiceShortcuts(name: name, hold: hold, toggle: toggle)) else { return }
        UserDefaults.standard.set(data, forKey: "voice." + name)
        if proActive { UserDefaults.standard.set(name, forKey: "dictationProvider") }
    }

    @objc private func chooseVoiceRow(_ sender: NSButton) { sender.state = .on }
}
