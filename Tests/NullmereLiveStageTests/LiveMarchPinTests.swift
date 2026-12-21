import Foundation
import NullmereLive
@testable import NullmereLiveStage
import NullmereRealm
import NullmereTestSupport
import NullmereWorld
import XCTest

@MainActor
final class LiveMarchPinTests: XCTestCase {
    private let size = CGSize(width: 1280, height: 800)

    func testTurningTheMapRotatesTravelButLeavesCompassAndOrdersAlone() async throws {
        let line = StandInLine(rows: LiveSample.rows())
        let s = LiveSession(line: line) { 2012 }
        XCTAssertTrue(s.armyPins(in: size).isEmpty)
        await s.open()
        defer { s.close() }
        let before = line.asked
        let hex = LiveHex(q: 11, r: -3)
        let selection = s.selection(at: hex)
        let item = try XCTUnwrap(s.mapItems().first { $0.kind == .ownArmy })
        XCTAssertTrue(item.label.hasSuffix("March 0:12, heading southeast"))
        XCTAssertTrue(s.armyPins(in: .zero).isEmpty)
        // The final view foreshortens the slope almost flat. The road
        // points right on screen even as it still runs southeast on land.
        for (turn, direction) in ["↘", "↙", "↖", "→"].enumerated() {
            s.moved(Camera(scale: 64, heading: Double(turn) * .pi / 2))
            let pins = s.armyPins(in: size)
            XCTAssertEqual(pins, s.armyPins(in: size))
            XCTAssertEqual(pins.first?.arrow, direction)
            XCTAssertEqual(pins.first?.badge, "You")
            XCTAssertEqual(pins.first?.caption, "You \(direction) 0:12 · 40 troops")
            XCTAssertEqual(pins.map(\.activity), ["March 0:12", "Working", "Fighting"])
            XCTAssertFalse(pins.dropFirst().contains { $0.caption.contains(":") || !$0.arrow.isEmpty })
            XCTAssertEqual(s.selection(at: hex), selection)
            XCTAssertEqual(s.mapItems().first(where: { $0.hex == hex }), item)
        }
        line.setReconnecting(true)
        s.refresh()
        XCTAssertTrue(s.armyPins(in: size).allSatisfy { $0.arrow.isEmpty && $0.activity == "Last seen" })
        line.setReconnecting(false)
        s.refresh()
        XCTAssertEqual(s.armyPins(in: size).first?.activity, "March 0:12")
        XCTAssertEqual(line.asked, before)
    }

    func testManyMarchesRemainCountedAndThreatsKeepTheirOwnCaption() async throws {
        var rows = LiveSample.rows()
        var other = rows["march"]![0]
        other[1] = .number(2)
        other[3] = .number(3)
        other[6] = other[5]
        for id in 20..<60 {
            other[0] = .number(Double(id))
            rows["march"]!.append(other)
        }
        let line = StandInLine(rows: rows)
        let s = LiveSession(line: line) { 2012 }
        await s.open()
        defer { s.close() }
        for scale in [22.0, 64, 140] {
            for turn in 0..<8 {
                s.moved(Camera(scale: scale, heading: Double(turn) * .pi / 4))
                let pins = s.armyPins(in: size)
                let first = try XCTUnwrap(pins.first)
                XCTAssertEqual(first.id, 20)
                XCTAssertEqual(first.badge, "!")
                XCTAssertTrue(first.caption.hasSuffix("Bryn +39"))
                XCTAssertTrue(pins.contains { $0.id == 3 })
                XCTAssertEqual(pins.reduce(0) { $0 + $1.count }, s.armyLabels(in: size).count)
                for (i, pin) in pins.enumerated() {
                    XCTAssertTrue(CGRect(origin: .zero, size: size).contains(pin.box))
                    XCTAssertFalse(pins.prefix(i).contains { $0.box.intersects(pin.box) })
                }
            }
        }
        // Just a return now. No red label, route or other player's timer.
        other[4] = .number(3)
        other[11] = .string("")
        let returning = other
        line.change { $0["march"] = [returning] }
        s.refresh()
        s.moved(Camera(scale: 22))
        let back = try XCTUnwrap(s.armyPins(in: size).first)
        XCTAssertEqual(back.caption, "Home Bryn")
        XCTAssertFalse(back.label.foe)
    }

    func testHeadingsAndStopsNeverInventMovement() async throws {
        XCTAssertNil(LiveMarchPin.direction(dx: 0, dy: 0))
        XCTAssertNil(LiveMarchPin.direction(dx: .infinity, dy: 0))
        let s = LiveSession(line: StandInLine(rows: LiveSample.rows())) { 2012 }
        await s.open()
        defer { s.close() }
        let mine = try XCTUnwrap(s.world.marches[3])
        XCTAssertEqual(s.spokenMarch(mine, own: true, at: 1999), "Ready")
        XCTAssertEqual(s.spokenMarch(mine, own: true, at: 2024), "Arriving")
        XCTAssertEqual(s.spokenMarch(mine, own: true, at: 2018), "March 0:06, heading east")
        for (state, word) in [(5, "Forming"), (6, "Waiting"), (3, "Home 0:12")] {
            var rows = LiveSample.rows()
            rows["march"]![0][4] = .number(Double(state))
            let waiting = LiveSession(line: StandInLine(rows: rows)) { 2012 }
            await waiting.open()
            let first = try XCTUnwrap(waiting.armyPins(in: size).first)
            XCTAssertEqual(first.activity, word)
            XCTAssertEqual(first.arrow.isEmpty, state != 3)
            waiting.close()
        }
    }
}
