import XCTest
@testable import DualRexCore

final class LayoutTests: XCTestCase {
    func testEveryREADMEButtonMatchesOriginalSetup() throws {
        let layout = try Layout.bundled()
        let hyper: [Modifier] = [.control, .option, .command]
        let rows: [(Button, UInt16, [Modifier], UInt16?)] = [
            (.cross, 36, [], 17), (.circle, 53, [], 13), (.square, 51, [], 7),
            (.triangle, 9, hyper, 5), (.left, 123, [], 4), (.right, 124, [], 37),
            (.up, 126, [], 0), (.down, 125, [], 1), (.l1, 38, hyper, 2),
            (.r1, 40, hyper, 15), (.options, 46, hyper, 3), (.create, 8, hyper, 6),
            (.l3, 8, hyper, 31), (.r3, 49, [.shift, .command], 14),
            (.r2, 53, [.shift, .command], 2), (.touchpad, 53, [.option], 12)
        ]
        XCTAssertEqual(layout.bindings.count, rows.count)
        for (button, code, modifiers, l2) in rows {
            let binding = try XCTUnwrap(layout.bindings.first { $0.button == button })
            XCTAssertEqual(binding.key, Key(code: code, modifiers: modifiers, local: button == .touchpad ? true : nil), button.rawValue)
            XCTAssertEqual(binding.l2, l2.map { Key(code: $0, modifiers: button == .l3 ? [.option, .command] : hyper) }, button.rawValue)
            XCTAssertEqual(binding.repeats, [.square, .left, .right, .up, .down].contains(button), button.rawValue)
            let expectedHold: LongPress?
            switch button {
            case .cross: expectedHold = LongPress(key: Key(code: 36, modifiers: [.control]))
            case .l1: expectedHold = nil
            case .r1: expectedHold = nil
            default: expectedHold = nil
            }
            XCTAssertEqual(binding.longPress, expectedHold)
        }
        XCTAssertEqual(layout.bindings.first { $0.button == .create }?.action, .cycleTarget)
        XCTAssertEqual(layout.bindings.first { $0.button == .touchpad }?.l2Action, .rexQuickTerminal)
        XCTAssertEqual(layout.bindings.first { $0.button == .l1 }?.l2Action, .rexSplitDown)
        XCTAssertEqual(layout.bindings.first { $0.button == .r2 }?.l2Action, .cheatsheet)
        XCTAssertTrue(layout.scroll)
        XCTAssertEqual(layout.flick?.right, Key(code: 30, modifiers: [.control, .option], local: true))
        XCTAssertEqual(layout.flick?.left, Key(code: 33, modifiers: [.control, .option], local: true))
        XCTAssertEqual(layout.flick?.down, Key(code: 50, modifiers: [.control, .option], local: true))
        XCTAssertEqual(layout.flick?.up, Key(code: 50, modifiers: [.control, .option, .shift], local: true))
        XCTAssertEqual(try Layout.decode(layout.encoded()), layout)
    }

    func testInvalidLayoutsAreRejected() throws {
        var layout = try Layout.bundled()
        layout.bindings.append(layout.bindings[0])
        XCTAssertThrowsError(try layout.encoded())
        layout = try Layout.bundled(); layout.id = "../escape"
        XCTAssertThrowsError(try layout.encoded())
        XCTAssertThrowsError(try Layout.decode(Data("{}".utf8)))
        layout = try Layout.bundled(); layout.bindings[0].longPress?.after = -1
        XCTAssertThrowsError(try layout.encoded())
    }

    func testHeldKeyReleaseAndCancellation() {
        var events: [String] = []
        let mapping = ButtonMapping(Binding(button: .circle, key: Key(code: 53), l2: Key(code: 13))) {
            value, down, _ in if case .key(let key) = value { events.append("\(key.code):\(down)") }
        }
        mapping.press(layered: true); mapping.release()
        mapping.press(layered: false); mapping.cancel()
        XCTAssertEqual(events, ["13:true", "13:false", "53:true", "53:false"])
    }

    func testLongPressAndLayerTiming() {
        var events: [UInt16] = []
        let mapping = ButtonMapping(Binding(button: .cross, key: Key(code: 36), l2: Key(code: 17),
                                            longPress: LongPress(key: Key(code: 40), after: 0.1))) {
            value, down, _ in if down, case .key(let key) = value { events.append(key.code) }
        }
        mapping.press(layered: false); mapping.release()
        mapping.press(layered: false)
        RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        mapping.release()
        mapping.press(layered: true); mapping.release()
        mapping.press(layered: false); mapping.cancel()
        RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        XCTAssertEqual(events, [36, 40, 17])
    }

    func testRepeatStopsOnReleaseAndDoesNotRepeatLayer() {
        var repeats = 0
        let mapping = ButtonMapping(Binding(button: .square, key: Key(code: 51), l2: Key(code: 7), repeats: true)) {
            _, _, repeated in if repeated { repeats += 1 }
        }
        mapping.press(layered: false)
        RunLoop.current.run(until: Date().addingTimeInterval(0.48))
        XCTAssertGreaterThan(repeats, 0)
        mapping.release()
        let count = repeats
        mapping.press(layered: true)
        RunLoop.current.run(until: Date().addingTimeInterval(0.48))
        mapping.release()
        XCTAssertEqual(repeats, count)
    }
}
