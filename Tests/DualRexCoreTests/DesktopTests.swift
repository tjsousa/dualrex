import XCTest
@testable import DualRexCore

@MainActor final class DesktopTests: XCTestCase {
    func testBuiltIns() throws {
        for id in Layout.builtInIDs {
            let layout = try Layout.bundled(id)
            XCTAssertTrue(layout.isBuiltIn)
            XCTAssertEqual(layout.localOnly == true, id != "rex-claude")
            XCTAssertEqual(layout.bindings.first { $0.button == .r2 }?.l2Action, .cheatsheet)
            for profile in ControllerProfile.allCases {
                let sheet = try XCTUnwrap(LayoutCheatSheet.document(for: layout.adapted(hasTouchpad: profile.playStation), profile: profile))
                XCTAssertEqual(sheet.pageCount, 2)
                XCTAssertTrue(sheet.page(at: 1)?.string?.contains("HOLD " + profile.trigger) == true)
            }
        }
    }

    // Set DUALREX_SHEET_DIR to regenerate the printable references from bundled layouts.
    func testPrintableReferences() throws {
        guard let directory = ProcessInfo.processInfo.environment["DUALREX_SHEET_DIR"] else { return }
        let root = URL(fileURLWithPath: directory, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for id in Layout.builtInIDs {
            let layout = try Layout.bundled(id)
            for profile in ControllerProfile.allCases {
                let effective = layout.adapted(hasTouchpad: profile.playStation)
                let pdf = try XCTUnwrap(LayoutCheatSheet.document(for: effective, profile: profile))
                let name = (layout.name + "-" + profile.rawValue).lowercased().replacingOccurrences(of: " ", with: "-")
                XCTAssertTrue(pdf.write(to: root.appendingPathComponent(name + ".pdf")))
            }
        }
    }

    func testDesktopNavigation() throws {
        for claude in [true, false] {
            let layout = try Layout.bundled(claude ? "dualrex-claude" : "dualrex-codex")
            let buttons = Dictionary(uniqueKeysWithValues: layout.bindings.map { ($0.button, $0) })
            XCTAssertEqual(buttons[.create]?.key, Key(code: 11, modifiers: [.command]))
            XCTAssertEqual(buttons[.create]?.l2, Key(code: 3, modifiers: [.command, .control]))
            XCTAssertEqual(buttons[.options]?.l2, claude ? Key(code: 41, modifiers: [.command]) : Key(code: 1, modifiers: [.command,.option]))
            XCTAssertEqual(buttons[.triangle]?.l2, Key(code: 40, modifiers: claude ? [.command,.shift] : [.command]))
            XCTAssertEqual(buttons[.triangle]?.action, claude ? .claudeAttention : nil)
            XCTAssertEqual(buttons[.r3]?.action, .dictationToggle)
            XCTAssertEqual(buttons[.r3]?.l2?.code, 31)
            XCTAssertEqual(buttons[.l1]?.key.code, claude ? 33 : 123)
            XCTAssertEqual(buttons[.r1]?.key.code, claude ? 30 : 124)
        }
    }

    func testPadFallbacks() throws {
        let layout = try Layout.bundled()
        let adapted = layout.adapted(hasTouchpad: false)
        XCTAssertEqual(adapted.bindings.first { $0.button == .create }?.longPress?.action, .quickInput)
        XCTAssertEqual(adapted.bindings.first { $0.button == .options }?.longPress?.action, .rexQuickTerminal)
        XCTAssertEqual(ControllerProfile(name: "Nintendo Switch Pro Controller").label(.cross), "B")
        XCTAssertEqual(ControllerProfile(name: "Xbox Wireless Controller").label(.cross), "A")
        XCTAssertEqual(ControllerProfile(name: "8BitDo").label(.cross), "South")
    }

    func testVoicePresetsAndLegacySelection() throws {
        let suite = UUID().uuidString
        let prefs = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { prefs.removePersistentDomain(forName: suite) }
        let old = VoiceShortcuts(name: "Wispr Flow", hold: Key(code: 53, modifiers: [.shift,.command]),
                                 toggle: Key(code: 49, modifiers: [.shift,.command]))
        prefs.set("Wispr Flow", forKey: "dictationProvider")
        XCTAssertNil(VoiceShortcuts.selected(prefs))
        prefs.removeObject(forKey: "dictationProvider")
        prefs.set(try JSONEncoder().encode(old), forKey: "voice.Wispr Flow")
        XCTAssertEqual(VoiceShortcuts.selected(prefs, pro: true)?.name, "Custom")
        XCTAssertEqual(VoiceShortcuts.options(pro: false), ["Shortcut"])
        XCTAssertEqual(VoiceShortcuts.options(pro: true), ["Wispr Flow", "Superwhisper", "Shortcut"])

        for voice in [VoiceShortcuts.wispr, .superwhisper] {
            prefs.set(voice.name, forKey: "dictationProvider")
            XCTAssertEqual(VoiceShortcuts.selected(prefs)?.hold, old.hold)
            let preset = try XCTUnwrap(VoiceShortcuts.selected(prefs, pro: true))
            XCTAssertEqual(preset.name, voice.name)
            let down = controllerEvents(preset.hold, down: true)
            XCTAssertEqual(down.first?.type, .flagsChanged)
            XCTAssertEqual(down.first?.getIntegerValueField(.keyboardEventKeycode), voice.name == "Wispr Flow" ? 63 : 54)
            XCTAssertTrue(down.first?.flags.contains(voice.name == "Wispr Flow" ? .maskSecondaryFn : .maskCommand) == true)
            XCTAssertEqual(controllerEvents(preset.hold, down: false).last?.flags.rawValue, 0)
            let toggle = controllerEvents(preset.toggle, down: true) + controllerEvents(preset.toggle, down: false)
            XCTAssertEqual(toggle.map { $0.type }, [.flagsChanged, .keyDown, .keyUp, .flagsChanged])
            XCTAssertEqual(toggle[1].getIntegerValueField(.keyboardEventKeycode), 49)
            XCTAssertTrue(toggle[1].flags.contains(voice.name == "Wispr Flow" ? .maskSecondaryFn : .maskAlternate))
            XCTAssertEqual(toggle.last?.flags.rawValue, 0)
        }
        prefs.set("Custom", forKey: "dictationProvider")
        XCTAssertEqual(VoiceShortcuts.selected(prefs)?.hold, old.hold)
        XCTAssertEqual(VoiceShortcuts.selected(prefs)?.toggle, old.toggle)
    }

    func testVoiceOverridesOnlyDictation() {
        let preset = VoiceShortcuts(name: "Custom", hold: Key(code: 1), toggle: Key(code: 2))
        for (action, expected) in [(LayoutAction.dictationHold, 1), (.dictationToggle, 2), (.cheatsheet, 3)] {
            let output = preset.resolve(.action(action, fallback: Key(code: 3), rules: []))
            guard case .action(_, let key, _) = output else { return XCTFail() }
            XCTAssertEqual(Int(key.code), expected)
        }
    }
}
