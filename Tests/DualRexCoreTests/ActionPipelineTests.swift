import XCTest
@testable import DualRexCore

final class ActionPipelineTests: XCTestCase {
    func testSemanticBindingRepeatsAndReleasesThroughTheSameGestureEngine() {
        var phases: [Bool] = []
        let binding = Binding(button: .r1, key: Key(code: 40), action: .rexNextTab, repeats: true)
        let mapping = ButtonMapping(binding, output: { value, down, _ in
            if case .action(.rexNextTab, _, _) = value { phases.append(down) }
        })
        mapping.press(layered: false)
        RunLoop.current.run(until: Date().addingTimeInterval(0.43))
        mapping.release()
        XCTAssertGreaterThan(phases.filter { $0 }.count, 1)
        XCTAssertEqual(phases.last, false)
        let count = phases.count
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(phases.count, count)
    }

    func testChangingAdapterReleasesKeysToTheOriginalAdapter() throws {
        let engine = MappingEngine(layout: try Layout.bundled())
        var first: [InputPhase] = []
        var second: [InputPhase] = []
        engine.onOutput = { _, phase in first.append(phase) }
        engine.externalButton(.r2, pressed: true, layered: false)
        engine.onOutput = { _, phase in second.append(phase) }
        XCTAssertEqual(first, [.press, .release])
        XCTAssertTrue(second.isEmpty)
    }

    func testLegacyLayoutsRemainValidAndContextRulesAreValidated() throws {
        let data = Data(#"{"id":"legacy","name":"Legacy","apps":[],"scroll":false,"bindings":[{"button":"cross","key":{"code":36,"modifiers":[]},"repeats":false}]}"#.utf8)
        let legacy = try Layout.decode(data)
        XCTAssertNil(legacy.version)
        XCTAssertNil(legacy.bindings[0].action)
        var layout = try Layout.bundled()
        XCTAssertEqual(layout.version, 2)
        XCTAssertEqual(try Layout.decode(layout.encoded()), layout)
        layout.bindings[0].rules = [ContextRule(process: "claude", key: Key(code: 36), text: "bad", submit: false)]
        XCTAssertThrowsError(try layout.encoded())
        layout = try Layout.bundled(); layout.version = 99
        XCTAssertThrowsError(try layout.encoded())
    }
    func testCustomAdapterIdentifiersRoundTripButMalformedIdentifiersFail() throws {
        var layout = try Layout.bundled()
        layout.bindings[0].action = LayoutAction(rawValue: "custom.nextItem")
        let decoded = try Layout.decode(layout.encoded())
        XCTAssertEqual(decoded.bindings[0].action?.rawValue, "custom.nextItem")
        layout.bindings[0].action = LayoutAction(rawValue: "bad action;code")
        XCTAssertThrowsError(try layout.encoded())
    }

    func testExternalStickEmitsScrollAndStopsOnPause() throws {
        let engine = MappingEngine(layout: try Layout.bundled())
        var scrolls = 0
        engine.onOutput = { output, _ in if case .scroll = output { scrolls += 1 } }
        engine.externalStick(left: true, x: 0, y: 1)
        RunLoop.current.run(until: Date().addingTimeInterval(0.06))
        XCTAssertGreaterThan(scrolls, 0)
        engine.enabled = false
        let count = scrolls
        RunLoop.current.run(until: Date().addingTimeInterval(0.04))
        XCTAssertEqual(scrolls, count)
    }

    func testHoldEmitsNamedActionOnceAndSuppressesTap() {
        var actions: [LayoutAction] = []
        var downs: [Bool] = []
        let binding = Binding(button: .r1, key: Key(code: 40), action: .rexNextTab,
            longPress: LongPress(key: Key(code: 40), after: 0.1, action: .rexMoveTab))
        let mapping = ButtonMapping(binding, output: { value, down, _ in
            downs.append(down)
            if down, case .action(let action, _, _) = value { actions.append(action) }
        })
        mapping.press(layered: false); mapping.release()
        XCTAssertEqual(actions, [.rexNextTab])
        mapping.press(layered: false)
        RunLoop.current.run(until: Date().addingTimeInterval(0.16))
        XCTAssertEqual(downs.last, true)
        mapping.release()
        XCTAssertEqual(downs.last, false)
        XCTAssertEqual(actions, [.rexNextTab, .rexMoveTab])
        mapping.press(layered: false); mapping.cancel()
        RunLoop.current.run(until: Date().addingTimeInterval(0.16))
        XCTAssertEqual(actions.count, 2)
    }

    func testShouldersActImmediatelyAndLayeredSticksMoveOncePerDeflection() throws {
        let layout = try Layout.bundled()
        let engine = MappingEngine(layout: layout)
        var actions: [LayoutAction] = []
        var keys = 0
        var scrolls = 0
        engine.onOutput = { value, phase in
            if case .scroll = value { scrolls += 1 }
            if case .key = value { keys += 1 }
            if phase == .press, case .action(let action, _, _) = value { actions.append(action) }
        }
        engine.externalButton(.l1, pressed: true, layered: false)
        XCTAssertEqual(actions, [.rexPreviousTab])
        engine.externalButton(.l1, pressed: false, layered: false)
        engine.externalButton(.r1, pressed: true, layered: false)
        XCTAssertEqual(actions.last, .rexNextTab)
        engine.externalButton(.r1, pressed: false, layered: false)
        engine.externalStick(left: true, x: 1, y: 0, layered: true)
        engine.externalStick(left: true, x: 0, y: -1, layered: true)
        XCTAssertEqual(actions.filter { $0 == .rexMoveTab }.count, 1)
        engine.externalStick(left: true, x: 0, y: 0, layered: true)
        engine.externalStick(left: true, x: 0, y: 1, layered: true)
        XCTAssertEqual(actions.last, .rexMoveTabBackward)
        engine.externalStick(left: false, x: 0, y: -1, layered: true)
        XCTAssertEqual(actions.last, .rexMovePaneDown)
        RunLoop.current.run(until: Date().addingTimeInterval(0.04))
        XCTAssertEqual(keys, 0); XCTAssertEqual(scrolls, 0)
        engine.externalStick(left: true, x: 0, y: 1)
        engine.stickLayerChanged()
        RunLoop.current.run(until: Date().addingTimeInterval(0.04))
        XCTAssertEqual(scrolls, 0)
        var invalid = layout
        invalid.l2LeftStick?.left = LayoutAction(rawValue: "bad action")
        XCTAssertThrowsError(try invalid.encoded())
    }

}
