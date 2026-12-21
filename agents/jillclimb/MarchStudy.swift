import Foundation
import NullmereLive
import NullmereLand
import NullmereLiveStage
import NullmereRealm
import NullmereWorld

/// The same subscription and staging code used by the Mac. The line
/// accepts no network input and the clock never advances on its own.
@main struct MarchStudy {
    struct Sample: Encodable {
        let crowded: Bool
        let scale, heading: Int
        let direction: String
        let delta: [Int]
        let stamps: [String]
        let ids, counts: [Int]
        let rects: [[Int]]
        let raw: [[Int]]
        let viewport: [Int]
        let road: [[Int]]
        let cities: [[Int]]
        let gate: [Int]
        let picked: Int
    }

    @MainActor static func main() async throws {
        var results = [Sample]()
        let profiling = CommandLine.arguments.contains("--profile")
        var costs = [String: [UInt64]]()
        for crowded in [false, true] {
            var rows = LiveSample.rows()
            let gate = LiveHex(q: 10, r: -3)
            let own = LiveHex(q: 11, r: -3)
            func n(_ x: Int) -> JSONValue { .number(Double(x)) }
            rows["member"] = [[n(1), n(5), n(5), n(1000)], [n(2), n(6), n(5), n(1000)]]
            rows["alliance"] = [[n(5), n(77), n(78), .string("Keepers"), .string("MERE"), n(1), n(1500), n(1), .bool(true), .string("")],
                                [n(6), n(79), n(80), .string("Wardens"), .string("WRD"), n(2), n(1600), n(1), .bool(true), .string("")]]
            rows["gate"] = [[n(1), .number(Double(gate.packed)), n(0), .string(""), n(0), n(0)]]
            rows["place"]!.append([.number(Double(gate.packed)), n(LivePlace.gate), n(1)])
            if crowded {
                var row = rows["march"]![0]
                row[1] = .number(2)
                row[3] = .number(3)
                // Pile up hostile and friendly traffic on the middle hex.
                row[6] = row[5]
                row[5] = .number(Double(LiveHex(q: 12, r: -2).packed))
                row[11] = .string("0c00feff0b00feff0b00fdff0a00fdff0a00fcff")
                for i in 20..<60 {
                    row[0] = .number(Double(i))
                    rows["march"]!.append(row)
                }
            }
            let line = StandInLine(rows: rows)
            let s = LiveSession(line: line) { 2012 }
            await s.open()
            let orders = line.asked
            let size = CGSize(width: 1280, height: 800)
            for scale in [22, 64, 140] {
                for turn in 0..<8 {
                    s.moved(Camera(scale: Double(scale), heading: Double(turn) * .pi / 4))
                    let pins = s.armyPins(in: size)
                    if profiling {
                        let tag = crowded ? "rush" : "quiet"
                        for _ in 0..<12 {
                            let start = DispatchTime.now().uptimeNanoseconds
                            let baseline = s.armyLabels(in: size)
                            let middle = DispatchTime.now().uptimeNanoseconds
                            let staged = s.armyPins(in: size)
                            let end = DispatchTime.now().uptimeNanoseconds
                            precondition(!baseline.isEmpty && staged == pins)
                            costs[tag + " raw", default: []].append(middle - start)
                            costs[tag + " grouped", default: []].append(end - middle)
                        }
                    }
                    let labels = s.armyLabels(in: size)
                    precondition(pins == s.armyPins(in: size))
                    precondition(pins.reduce(0) { $0 + $1.count } == labels.count)
                    let mine = pins.first(where: { $0.id == 3 })!
                    let now = s.viewPoint(of: LiveHex(q: 11, r: -3), in: size)!
                    let next = s.viewPoint(of: LiveHex(q: 11, r: -2), in: size)!
                    func pixel(_ value: CGFloat) -> Int { Int((value * 100).rounded()) }
                    func xy(_ hex: LiveHex) -> [Int] {
                        let p = s.viewPoint(of: hex, in: size)!
                        return [pixel(p.x), pixel(p.y)]
                    }
                    let relief = s.land()!.relief
                    var picked = 0
                    for hex in [gate, own] {
                        let point = s.viewPoint(of: hex, in: size)!
                        if !CGRect(origin: .zero, size: size).contains(point) { continue }
                        let hit = s.camera.hex(at: point, in: size, relief: relief)
                        s.choose(local: hit)
                        switch s.selection {
                        case .gate(let g) where g.id == 1 && hex == gate: picked += 1
                        case .army(let a, true) where a.id == 3 && hex == own: picked += 1
                        default: preconditionFailure("Selection drift after rotation")
                        }
                    }
                    s.choose(local: nil)
                    results.append(Sample(crowded: crowded, scale: scale, heading: turn * 45,
                        direction: mine.arrow, delta: [pixel(next.x - now.x), pixel(next.y - now.y)],
                        stamps: pins.map(\.caption), ids: pins.map { Int($0.id) }, counts: pins.map(\.count),
                        rects: pins.map { [pixel($0.box.minX), pixel($0.box.minY), pixel($0.box.width), pixel($0.box.height)] },
                        raw: labels.map { [Int($0.id), pixel($0.point.x), pixel($0.point.y)] },
                        viewport: [128000, 80000], road: s.world.marches[3]!.route.map(xy),
                        cities: s.world.cities.values.sorted { $0.id < $1.id }.map { xy($0.hex) }, gate: xy(gate), picked: picked))
                }
            }
            precondition(orders == line.asked)
            s.close()
        }
        for key in costs.keys.sorted() {
            let sorted = costs[key]!.sorted()
            let p50 = sorted[sorted.count / 2] / 1000, p95 = sorted[sorted.count * 95 / 100] / 1000
            let message = "\(key)   n=\(sorted.count)   p50=\(p50) µs   p95=\(p95) µs\n"
            FileHandle.standardError.write(Data(message.utf8))
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        print(String(decoding: try encoder.encode(results), as: UTF8.self))
    }
}
