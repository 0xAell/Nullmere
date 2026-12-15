import Foundation
@testable import NullmereLive
import NullmereRealm
import XCTest

/// The realm's rows as the client reads them into a world, and what it
/// reckons from them between the realm's own words.
final class LiveWorldTests: XCTestCase {
    private func n(_ value: Double) -> JSONValue { .number(value) }

    func testMoonspireGiftsCoverOnlyOutstandingCosts() {
        var rows: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "member": [[n(1), n(4), n(5), n(1_000)]],
        ]
        func offers() -> [LiveGoods] { LiveWorld(snapshot: rows).spireGifts.map(\.goods) }
        let supplies = LiveGoods(grain: 10_000, timber: 10_000, stone: 10_000)
        let salt = LiveGoods(moonsalt: 1_000)
        XCTAssertEqual(offers(), [supplies], "An alliance can begin without a spire row.")
        func stage(_ stage: Double, rising: Double = 0, given: [Double] = [0, 0, 0, 0]) {
            rows["spire"] = [[n(4), .string("Keepers"), n(1), n(stage), n(rising), n(0)] + given.map(n)]
        }
        for completed in 0..<LiveSpire.stages {
            stage(Double(completed))
            XCTAssertEqual(offers(), completed < 2 ? [supplies] : [supplies, salt])
        }
        stage(2, given: [910_000, 899_990, 0, 89_999])
        XCTAssertEqual(offers(), [LiveGoods(timber: 10, stone: 10_000), LiveGoods(moonsalt: 1)])
        stage(2, given: [900_000, 900_000, 900_000, 90_000])
        XCTAssertEqual(offers(), [])
        stage(2, rising: 9_000)
        XCTAssertEqual(offers(), [])
        stage(5)
        XCTAssertEqual(offers(), [])
        rows["member"] = nil
        rows["spire"] = nil
        XCTAssertEqual(offers(), [])
    }

    func testAHexIsKeptAsOneNumberAsTheModuleKeepsIt() {
        for (q, r) in [(0, 0), (-128, 127), (300, -7), (-1, -1)] {
            let hex = LiveHex(q: q, r: r)
            XCTAssertEqual(LiveHex(packed: hex.packed), hex)
        }
        // As realm/src/hex.rs packs them: both halves offset by 32768.
        XCTAssertEqual(LiveHex(q: 0, r: 0).packed, 0x8000_8000)
        XCTAssertEqual(LiveHex(q: 1, r: -1).packed, 0x8001_7FFF)
        XCTAssertEqual(LiveHex(q: 3, r: -2).distance(to: LiveHex(q: 0, r: 0)), 3)
        XCTAssertEqual(LiveHex(q: -3, r: 5).distance(to: LiveHex(q: 0, r: 0)), 5)
        XCTAssertEqual(LiveHex(q: 2, r: 2).centre.x, 3.0.squareRoot() * 3, accuracy: 1e-12)
        XCTAssertEqual(LiveHex(q: 2, r: 2).centre.y, 3, accuracy: 1e-12)
    }

    func testIncomingGoodsCountReturningArmiesOnly() {
        let world = LiveWorld(snapshot: [
            "me": [[n(1), n(99), .string("Ada"), n(1_000), .bool(true), n(1_010)]],
            "march": [
                [n(3), n(1), n(7), n(1), n(3), n(0), n(0), n(0), n(1), n(2), n(20), .string("")],
                [n(4), n(1), n(7), n(9), n(1), n(0), n(0), n(0), n(1), n(2), n(0), .string("")],
            ],
            "my_hauls": [
                [n(3), n(1), n(0), n(240), n(0), n(0)],
                [n(4), n(1), n(80), n(0), n(0), n(0)],
            ],
        ])
        XCTAssertEqual(world.incomingArmyGoods, LiveGoods(timber: 240))
    }

    func testGatheringShortcutSkipsOccupiedAndStaleSites() {
        let home = LiveHex(q: 0, r: 0)
        let occupied = LiveHex(q: 1, r: 0)
        let stale = LiveHex(q: 2, r: 0)
        let open = LiveHex(q: 3, r: 0)
        func key(_ hex: LiveHex) -> JSONValue { .number(Double(hex.packed)) }
        let world = LiveWorld(snapshot: [
            "my_city": [[n(7), n(1), key(home), .string("Ada"), n(3), n(0), n(0), n(1)]],
            "place": [[key(occupied), n(2), n(1)], [key(open), n(2), n(3)]],
            "site": [
                [n(1), key(occupied), n(2), n(1), n(400), n(9)],
                [n(2), key(stale), n(2), n(1), n(400), n(0)],
                [n(3), key(open), n(2), n(1), n(400), n(0)],
            ],
        ])
        XCTAssertEqual(world.nearbyGatheringSites()[2]?.hex, open)
        XCTAssertNil(world.nearbyGatheringSites()[1])
    }

    func testRowsAreReadIntoAWorld() throws {
        let hex = LiveHex(q: 12, r: -30)
        let snapshot: [String: [[JSONValue]]] = [
            "realm": [[n(0), n(42), n(1_000), n(60), n(1_000), n(2), n(128)]],
            "player": [[n(1), n(99), .string("Ada"), n(1_000), .bool(true), n(1_010)], [n(2), n(98), .string("Bryn"), n(1_005), .bool(false), n(1_006)]],
            "city": [[n(7), n(1), n(Double(hex.packed)), .string("Ada"), n(3), n(940), n(1_000), n(1)]],
            "place": [[n(Double(hex.packed)), n(1), n(7)], [n(Double(LiveHex(q: 13, r: -30).packed)), n(2), n(5)]],
            "site": [[n(5), n(Double(LiveHex(q: 13, r: -30).packed)), n(2), n(4), n(80_000), n(0)]],
            "blueprint": [[n(Double(1 << 32 | 2)), n(1), n(2), .string("Keep"), n(0), n(620), n(310), n(0), n(8), n(400), n(400), n(300), n(0),
                           n(1), n(0), n(0), n(400)]],
            "soldier": [[n(Double(1 << 8 | 1)), n(1), n(1), .string("Spearmen"), n(90), n(110), n(110), n(60), n(12), n(1), n(50), n(50), n(0),
                         n(0), n(8_000), n(7), n(1)]],
            "land": [[n(Double(LiveHex(q: 0, r: -2).packed)), .string(String(repeating: "07", count: 255) + "08")]],
            "me": [[n(1), n(99), .string("Ada"), n(1_000), .bool(true), n(1_010)]],
            "my_city": [[n(7), n(1), n(Double(hex.packed)), .string("Ada"), n(3), n(940), n(1_000), n(1)]],
            "my_buildings": [[n(22), n(7), n(2), n(1)], [n(21), n(7), n(1), n(3)]],
            "my_jobs": [[n(4), n(7), n(1), n(21), n(4), n(0), n(2_000), n(2_180), n(9)]],
            "my_stock": [[n(7), n(6_000), n(8_000), n(29_990), n(0), n(2_000), n(1_300), n(1_300), n(300), n(0), n(0), n(1_800), n(0), n(0), n(30_000)]],
            "my_troops": [[n(Double(7 << 16 | 2 << 8 | 1)), n(7), n(2), n(1), n(40), n(3)], [n(Double(7 << 16 | 1 << 8 | 1)), n(7), n(1), n(1), n(60), n(0)]],
            "my_squads": [[n(Double(3 << 16 | 1 << 8 | 1)), n(3), n(1), n(1), n(20), n(4)]],
            "my_hauls": [[n(3), n(1), n(0), n(240), n(0), n(0)]],
            "barrow": [[n(9), n(Double(LiveHex(q: 14, r: -30).packed)), n(3), n(0)]],
            "my_hunt": [[n(1), n(940), n(2_000), n(1_000), n(8_000), n(2)]],
            "my_reports": [
                [n(31), n(1), n(1_900), n(1), n(Double(LiveHex(q: 14, r: -31).packed)), .bool(true), n(2), n(3), n(200), n(6), n(0), n(60), n(60),
                 n(1_600), n(1_600), n(0), n(0), .string("Your army cleared a level 2 barrow of the Unquiet."), .bool(true)],
                [n(32), n(1), n(1_950), n(1), n(Double(LiveHex(q: 14, r: -30).packed)), n(0), n(3), n(5), n(40), n(30), n(10), n(105), n(31),
                 n(0), n(0), n(0), n(0), .string("Your army was beaten at a level 3 barrow of the Unquiet."), n(0)],
            ],
        ]
        let world = LiveWorld(snapshot: snapshot)
        XCTAssertEqual(world.realm.map { [$0.opened, $0.pace, $0.radius] }, [1_000, 60, 128])
        XCTAssertEqual(world.players.count, 2)
        XCTAssertEqual(world.players[2]?.name, "Bryn")
        XCTAssertEqual(world.players[2]?.online, false)
        // A pushed row may carry true and false as 1 and 0.
        let pushed = LiveWorld(snapshot: ["player": [[n(3), n(1), .string("Cai"), n(5), n(1), n(6)], [n(4), n(1), .string("Dag"), n(5), n(0), n(6)]]])
        XCTAssertEqual(pushed.players[3]?.online, true)
        XCTAssertEqual(pushed.players[4]?.online, false)
        XCTAssertEqual(world.me?.name, "Ada")
        let city = try XCTUnwrap(world.city)
        XCTAssertEqual(city.hex, hex)
        XCTAssertEqual([city.keep, city.builders, city.founded], [3, 1, 1_000])
        XCTAssertEqual(world.cities[7], city)
        // A city's peace: none where the row tells of none, as before the
        // realm kept it; else until the moment it gives.
        XCTAssertEqual([city.shield, city.peace(at: 5_000)], [0, 0])
        let guarded = try XCTUnwrap(LiveWorld(snapshot: ["city": [[n(7), n(1), n(Double(hex.packed)), .string("Ada"), n(3), n(940), n(1_000), n(1), n(9_000)]]]).cities[7])
        XCTAssertEqual([guarded.shield, guarded.peace(at: 5_000), guarded.peace(at: 5_000.9), guarded.peace(at: 9_000), guarded.peace(at: 99_999)], [9_000, 4_000, 4_000, 0, 0])
        XCTAssertEqual(world.places[hex]?.kind, LivePlace.city)
        XCTAssertEqual(world.places[LiveHex(q: 13, r: -30)]?.id, 5)
        XCTAssertEqual(world.sites[5]?.left, 80_000)
        XCTAssertEqual(world.buildings.map(\.kind), [1, 2], "by kind")
        XCTAssertEqual(world.building(1)?.level, 3)
        XCTAssertNil(world.building(9))
        let keep = try XCTUnwrap(world.blueprint(1, level: 2))
        XCTAssertEqual(keep.name, "Keep")
        XCTAssertEqual(keep.cost, LiveGoods(timber: 620, stone: 310))
        XCTAssertEqual(keep.hourly, LiveGoods(grain: 400, timber: 400, stone: 300))
        XCTAssertEqual([keep.seconds, keep.opensAt, keep.needsBuilding], [8, 1, 0])
        XCTAssertNil(world.blueprint(1, level: 3))
        let spear = try XCTUnwrap(world.soldier(1, tier: 1))
        XCTAssertEqual(spear.cost, LiveGoods(grain: 50, timber: 50))
        XCTAssertEqual([spear.pace, spear.millis, spear.building, spear.needsLevel], [60, 8_000, 7, 1])
        XCTAssertEqual(world.troops.map { [$0.kind, Int($0.ready), Int($0.wounded)] }, [[1, 60, 0], [2, 40, 3]])
        XCTAssertEqual(world.squads.first.map { [$0.count, $0.wounded] }, [20, 4], "twenty fit to fight, four carried wounded")
        XCTAssertEqual(world.hauls.first?.goods, LiveGoods(timber: 240))
        XCTAssertTrue(LiveGoods(grain: 5, timber: 620, stone: 400).covers(keep.cost))
        XCTAssertFalse(LiveGoods(timber: 619, stone: 400).covers(keep.cost))

        // The Unquiet's barrows, where they stand; the player's energy as
        // it grows back; and what their armies did, the latest first.
        XCTAssertEqual(world.places.count, 2)
        var withBarrow = snapshot
        withBarrow["place"]?.append([n(Double(LiveHex(q: 14, r: -30).packed)), n(3), n(9)])
        let found = LiveWorld(snapshot: withBarrow)
        XCTAssertEqual(found.barrow(at: LiveHex(q: 14, r: -30))?.level, 3)
        XCTAssertNil(found.barrow(at: LiveHex(q: 13, r: -30)), "a site stands there, not a barrow")
        XCTAssertNil(found.barrow(at: LiveHex(q: 0, r: 0)))
        XCTAssertEqual(world.barrows[9].map { [$0.level, Int($0.fighter)] }, [3, 0])
        let hunt = try XCTUnwrap(world.hunt)
        XCTAssertEqual([hunt.energy, hunt.most, hunt.cleared, hunt.mayAttack], [940, 1_000, 2, 3])
        XCTAssertEqual(hunt.energy(at: 2_000), 940)
        XCTAssertEqual(hunt.energy(at: 2_007.9), 940, "a point every eight seconds")
        XCTAssertEqual(hunt.energy(at: 2_008), 941)
        XCTAssertEqual(hunt.energy(at: 2_480), 1_000)
        XCTAssertEqual(hunt.energy(at: 99_999), 1_000, "never past the most a player keeps")
        XCTAssertEqual(hunt.energy(at: 0), 940, "time never runs back")
        XCTAssertEqual(world.reports.map(\.id), [32, 31])
        XCTAssertEqual(world.unread, 1)
        let lost = try XCTUnwrap(world.reports.first)
        XCTAssertEqual(lost.kind, LiveReport.hunt)
        XCTAssertFalse(lost.won)
        XCTAssertEqual(lost.hex, LiveHex(q: 14, r: -30))
        XCTAssertEqual([lost.foe, lost.fought, lost.wounded, lost.dead, lost.stood, lost.fell], [3, 40, 30, 10, 105, 31])
        XCTAssertEqual([lost.rounds, lost.at], [5, 1_950])
        XCTAssertTrue(lost.spoils.isNone)
        XCTAssertEqual(lost.words, "Your army was beaten at a level 3 barrow of the Unquiet.")
        let won = world.reports[1]
        XCTAssertTrue(won.won && won.read)
        XCTAssertEqual(won.spoils, LiveGoods(grain: 1_600, timber: 1_600))
        XCTAssertNil(LiveWorld(snapshot: [:]).hunt)

        // Work under way: how far along, and how long left.
        let job = try XCTUnwrap(world.jobs.first)
        XCTAssertEqual([job.kind, Int(job.subject), job.level], [LiveJob.raise, 21, 4])
        XCTAssertEqual(job.progress(at: 2_090), 0.5, accuracy: 1e-9)
        XCTAssertEqual(job.progress(at: 1_000), 0)
        XCTAssertEqual(job.progress(at: 9_999), 1)
        XCTAssertEqual(job.left(at: 2_100), 80)
        XCTAssertEqual(job.left(at: 3_000), 0)

        // Goods grow between the realm's words as the realm reckons them.
        let stock = try XCTUnwrap(world.stock)
        XCTAssertEqual(stock.goods(at: 2_000), LiveGoods(grain: 6_000, timber: 8_000, stone: 29_990))
        XCTAssertEqual(stock.goods(at: 5_600), LiveGoods(grain: 7_300, timber: 9_300, stone: 30_000), "an hour on; stone stops at what the city holds")
        XCTAssertEqual(stock.goods(at: 2_005).timber, 8_002, "timber had half a unit earned already: 1,800 of 3,600, and five seconds more")
        XCTAssertEqual(stock.goods(at: 1_000), stock.goods, "time never runs back")

        // The land: a byte a hex, sixteen by sixteen, chunks keyed by their own place.
        XCTAssertEqual(world.ground(at: LiveHex(q: 0, r: -32)), 7)
        XCTAssertEqual(world.ground(at: LiveHex(q: 15, r: -17)), 8, "the chunk's last hex")
        XCTAssertNil(world.ground(at: LiveHex(q: 16, r: -17)), "a chunk not known")
        XCTAssertNil(world.ground(at: LiveHex(q: -1, r: -32)))

        // Nothing at all is an empty world, and rows that don't read are left out.
        XCTAssertEqual(LiveWorld(snapshot: [:]), LiveWorld())
        XCTAssertTrue(LiveWorld(snapshot: ["city": [[.string("x")]], "my_stock": [[]]]).cities.isEmpty)
    }

    func testThePlayersCommandersAreReadWithWhatTheyLead() throws {
        var snapshot: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "my_city": [[n(7), n(1), n(Double(LiveHex(q: 0, r: 0).packed)), .string("Ada"), n(5), n(940), n(1_000), n(1)]],
            "my_buildings": [[n(21), n(7), n(1), n(5)]],
            "my_stock": [[n(7), n(6_000), n(8_000), n(6_000), n(0), n(2_000), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(30_000)]],
            "my_commanders": [[n(12), n(1), .string("Halen"), n(3), n(4), n(600), n(0)], [n(11), n(1), .string("Corwen"), n(1), n(2), n(100), n(31)],
                              [n(13), n(1), .string("Ulric"), n(6), n(30), n(55), n(0)]],
        ]
        let world = LiveWorld(snapshot: snapshot)
        XCTAssertEqual(world.commanders.map(\.name), ["Corwen", "Halen", "Ulric"], "in the order they came")
        let (corwen, halen, ulric) = (world.commanders[0], world.commanders[1], world.commanders[2])
        XCTAssertEqual([corwen.wayName, halen.wayName, ulric.wayName], ["Vanguard", "Outrider", "Gleaner"])
        XCTAssertEqual(halen.wayWords, "Riders they lead strike harder, and their army marches faster; every fourth round of a fight, it rides its foe down.")
        XCTAssertEqual([corwen.isFree, halen.isFree], [false, true])
        XCTAssertEqual(corwen.march, 31)
        XCTAssertEqual([corwen.needs, halen.needs], [400, 1_600], "a hundred times the level, squared")
        XCTAssertEqual(corwen.progress, 0.25, accuracy: 1e-9)
        XCTAssertEqual(ulric.progress, 1, "at the last level there is no next")
        XCTAssertEqual(world.freeLeader?.name, "Ulric", "the highest of those in the city")
        // Each way named and worded as the module's catalogue has it.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if let catalog = try? String(contentsOf: root.appendingPathComponent("realm/src/catalog.rs"), encoding: .utf8) {
            for (code, way) in LiveCommander.ways {
                XCTAssertTrue(catalog.contains("\(way.name) = \(code),"), "\(way.name) is way \(code)")
                XCTAssertTrue(catalog.contains("\"\(way.words)\""), way.words)
            }
            XCTAssertTrue(catalog.contains("pub const TOP_COMMAND: u32 = \(LiveCommander.topLevel);"))
            XCTAssertTrue(catalog.contains("100 * level.max(1) as u64 * level.max(1) as u64"))
            XCTAssertTrue(catalog.contains("(2 + tavern / 5).min(6)"))
            XCTAssertTrue(catalog.contains("Goods::of(2_000 * n * n, 2_000 * n * n, 1_000 * n * n, if n >= 2 { 50 * n } else { 0 })"))
            XCTAssertTrue(catalog.contains("Tavern = 16,"))
        }
        XCTAssertEqual(LiveCommander.ways.count, 6)
        XCTAssertEqual([0, 1, 4, 5, 10, 19, 20, 25].map { LiveWorld.commandersKept(tavern: $0) }, [1, 2, 2, 3, 4, 5, 6, 6])
        XCTAssertEqual(LiveWorld.hireCost(have: 1), LiveGoods(grain: 2_000, timber: 2_000, stone: 1_000))
        XCTAssertEqual(LiveWorld.hireCost(have: 3), LiveGoods(grain: 18_000, timber: 18_000, stone: 9_000, moonsalt: 150))

        // Taking on another: a Tavern first, then its levels, then the goods.
        XCTAssertEqual(world.hireBlock(at: 2_000), .needsOther("Tavern", 1))
        snapshot["my_buildings"]?.append([n(40), n(7), n(16), n(5)])
        XCTAssertEqual(LiveWorld(snapshot: snapshot).hireBlock(at: 2_000), .needsOther("Tavern", 10), "three kept at the fifth level; the fourth waits on the tenth")
        snapshot["my_buildings"] = [[n(21), n(7), n(1), n(5)], [n(40), n(7), n(16), n(10)]]
        XCTAssertEqual(LiveWorld(snapshot: snapshot).hireBlock(at: 2_000), .short(LiveGoods(grain: 12_000, timber: 10_000, stone: 3_000, moonsalt: 150)))
        snapshot["my_stock"] = [[n(7), n(60_000), n(80_000), n(60_000), n(500), n(2_000), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(90_000)]]
        XCTAssertNil(LiveWorld(snapshot: snapshot).hireBlock(at: 2_000))
        snapshot["my_commanders"] = (1...6).map { [n(Double($0)), n(1), .string("Name \($0)"), n(Double($0)), n(1), n(0), n(0)] }
        XCTAssertEqual(LiveWorld(snapshot: snapshot).hireBlock(at: 2_000), .commandersFull)
        XCTAssertEqual(LiveBlock.commandersFull.words, "Your city keeps as many commanders as it can.")
        XCTAssertNil(LiveWorld(snapshot: [:]).freeLeader)
    }

    func testThePlayersTaskIsReadAndReckonedDone() throws {
        func task(_ step: Int, _ goal: Int, _ amount: Int, _ level: Int, _ words: String, _ items: [Double] = []) -> [JSONValue] {
            let cells: [JSONValue] = [n(Double(step)), n(Double(goal)), n(Double(amount)), n(Double(level)), .string(words), n(1_000), n(1_500), n(0), n(0)]
            return cells + items.map { n($0) }
        }
        var snapshot: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "my_city": [[n(7), n(1), n(Double(LiveHex(q: 0, r: 0).packed)), .string("Ada"), n(2), n(940), n(1_000), n(1)]],
            "my_buildings": [[n(21), n(7), n(1), n(2)], [n(24), n(7), n(7), n(0)]],
            "my_troops": [[n(Double(7 << 16 | 1 << 8 | 1)), n(7), n(1), n(1), n(10), n(3)]],
            "my_squads": [[n(Double(3 << 16 | 1 << 8 | 1)), n(3), n(1), n(1), n(5), n(2)]],
            "my_hunt": [[n(1), n(940), n(2_000), n(1_000), n(8_000), n(1)]],
            "task": [task(1, 1, 2, 0, "Raise your Keep to level 2."), task(2, 2, 7, 1, "Build a Barracks.", [2, 0, 0, 1]), task(3, 3, 20, 0, "Have 20 soldiers."),
                     task(4, 4, 2, 0, "Clear a level 2 barrow of the Unquiet."), task(5, 5, 0, 0, "Join an alliance, or found one."),
                     task(6, 6, 940, 0, "Reach 940 power."), task(7, 9, 0, 0, "Something not yet known here.")],
            "my_progress": [[n(1), n(2)]],
            "ware": [[n(1), .string("Five minutes' haste"), .string("Takes five minutes off a work."), n(300), n(1)],
                     [n(9), .string("Tome of war"), .string("Read by a commander."), n(500), n(4)]],
        ]
        let world = LiveWorld(snapshot: snapshot)
        XCTAssertEqual(world.step, 2)
        let on = try XCTUnwrap(world.task)
        XCTAssertEqual([on.words, on.gives.words], ["Build a Barracks.", "1,000 grain and 1,500 timber"])
        // What it gives besides, by the item's number less one: two five
        // minutes' hastes and a tome of war; none where a row tells none.
        XCTAssertEqual(on.items, [2, 0, 0, 0, 0, 0, 0, 0, 1])
        XCTAssertEqual(world.holdings(on.gives, on.items), "1,000 grain and 1,500 timber, five minutes' haste ×2, tome of war")
        XCTAssertEqual(world.tasks[1]?.items, [UInt64](repeating: 0, count: 9))
        XCTAssertEqual(world.holdings(world.tasks[1]!.gives, world.tasks[1]!.items), "1,000 grain and 1,500 timber")
        XCTAssertEqual([on.goal, Int(on.amount), on.level], [LiveTask.raised, 7, 1])
        // Done or not, as far as the rows tell.
        let done = (1...7).map { world.isDone(world.tasks[$0]!) }
        XCTAssertEqual(done, [true, false, true, false, false, true, false],
                       "the Keep is at 2; the Barracks is still rising; 13 at home and 7 out make 20; a level 1 barrow cleared; no alliance; 940 power; a goal unknown")
        snapshot["my_buildings"] = [[n(24), n(7), n(7), n(1)]]
        snapshot["member"] = [[n(1), n(5), n(1), n(1_600)]]
        snapshot["my_hunt"] = [[n(1), n(940), n(2_000), n(1_000), n(8_000), n(2)]]
        let later = LiveWorld(snapshot: snapshot)
        XCTAssertEqual((1...7).map { later.isDone(later.tasks[$0]!) }, [true, true, true, true, true, true, false])
        // Every task done: none is left; and no city, nothing done.
        snapshot["my_progress"] = [[n(1), n(8)]]
        XCTAssertNil(LiveWorld(snapshot: snapshot).task)
        XCTAssertEqual(LiveWorld(snapshot: snapshot).step, 8)
        XCTAssertFalse(LiveWorld(snapshot: ["task": snapshot["task"]!]).isDone(on))
        XCTAssertNil(LiveWorld(snapshot: [:]).step)
    }

    func testAContestsStandingsAreReadAndTheFirstThreeClaimTheirPlaces() throws {
        func standing(_ player: Double, round: Double, _ points: Double, at: Double, claimed: Bool = false) -> [JSONValue] {
            [n(player * 16_777_216 + round * 256 + 3), n(round * 256 + 3), n(player), n(3), n(round), n(points), n(at), .bool(claimed)]
        }
        let named = ["Ada", "Bryn", "Cato", "Dara"].enumerated().map { index, name -> [JSONValue] in
            [n(Double(index + 1)), n(9), .string(name), n(1_000), .bool(true), n(1_000)]
        }
        var snapshot: [String: [[JSONValue]]] = [
            "me": [named[0]],
            "player": named,
            "trial": [[n(3), .string("The Call to Arms"), .string("Train soldiers."), n(7), n(3), n(4)]],
            "laurel": [[n(3 * 256 + 1), n(3), n(1), n(90_000), n(45_000), n(15_000), n(900), n(0), n(0), n(3), n(0)],
                       [n(3 * 256 + 2), n(3), n(2), n(60_000), n(30_000), n(10_000), n(600), n(0), n(0), n(2), n(0)],
                       [n(3 * 256 + 3), n(3), n(3), n(30_000), n(15_000), n(5_000), n(300), n(0), n(0), n(1), n(0)]],
            // Round 0: Bryn and Cato level, Bryn first; Ada third, Dara fourth. Round 1 begun: Dara alone.
            "standing": [standing(1, round: 0, 50, at: 400), standing(2, round: 0, 80, at: 200), standing(3, round: 0, 80, at: 300),
                         standing(4, round: 0, 20, at: 300), standing(4, round: 1, 10, at: 900)],
        ]
        let world = LiveWorld(snapshot: snapshot)
        let trial = try XCTUnwrap(world.trials[3])
        XCTAssertEqual(world.standings.count, 5)
        XCTAssertEqual(world.standings(of: 3, round: 0).map(\.player), [2, 3, 1, 4], "the most first, and of equals who reached it first")
        XCTAssertEqual(world.contestRanking(of: 3, round: 0, top: 3).map(\.name), ["Bryn", "Cato", "Ada"])
        XCTAssertEqual(world.contestRanking(of: 3, round: 1).map(\.amount), [10])
        XCTAssertTrue(world.standings(of: 1, round: 0).isEmpty, "no other contest scored")
        XCTAssertEqual(world.laurels.map(\.place), [1, 2, 3])
        XCTAssertEqual(world.holdings(world.laurels[2].goods, world.laurels[2].hastes), "30,000 grain, 15,000 timber, 5,000 stone and 300 moonsalt, haste")

        // The rounds: the Call to Arms runs days 4 to 6 of every 7; a round is over once its days are.
        XCTAssertEqual([0, 6, 7, 13, 14].map { world.contestRound(of: trial, day: $0) }, [0, 0, 1, 1, 2])
        XCTAssertEqual([0, 4, 6, 7, 10, 13, 14].map { world.lastRoundOver(of: trial, day: $0) }, [nil, nil, nil, 0, 0, 0, 1])
        let hunt = try XCTUnwrap(LiveTrial([n(1), .string("The Long Hunt"), .string("Clear barrows."), n(7), n(3), n(0)]))
        XCTAssertEqual([2, 3, 6, 9, 10].map { world.lastRoundOver(of: hunt, day: $0) }, [nil, 0, 0, 0, 1], "the hunt's over on its round's fourth day")
        // While round 0 runs, nothing to claim; once it is over, Ada's third place.
        XCTAssertNil(world.laurelToClaim(of: trial, day: 5))
        XCTAssertEqual(world.laurelToClaim(of: trial, day: 8)?.place, 3)
        // Claimed, nothing more; Dara, fourth, has none; and once round 1 is over, round 0's is past.
        snapshot["standing"]![0] = standing(1, round: 0, 50, at: 400, claimed: true)
        XCTAssertNil(LiveWorld(snapshot: snapshot).laurelToClaim(of: trial, day: 8))
        snapshot["me"] = [named[3]]
        XCTAssertNil(LiveWorld(snapshot: snapshot).laurelToClaim(of: trial, day: 8))
        XCTAssertEqual(LiveWorld(snapshot: snapshot).laurelToClaim(of: trial, day: 14)?.place, 1, "first, and alone, in round 1")
        snapshot["me"] = [named[1]]
        XCTAssertNil(LiveWorld(snapshot: snapshot).laurelToClaim(of: trial, day: 14))
        XCTAssertEqual(LiveWorld(snapshot: snapshot).laurelToClaim(of: trial, day: 13)?.place, 1)
        XCTAssertNil(LiveWorld(snapshot: [:]).laurelToClaim(of: trial, day: 13))
    }

    func testTheCodeForAnotherDeviceIsReadAndShownInFives() throws {
        let world = LiveWorld(snapshot: ["my_link": [[n(123), n(1), .string("ABCDE23456"), n(2_600)]]])
        let link = try XCTUnwrap(world.link)
        XCTAssertEqual(link.letters, "ABCDE23456")
        XCTAssertEqual(link.shown, "ABCDE 23456")
        XCTAssertTrue(link.isGood(at: 2_600))
        XCTAssertFalse(link.isGood(at: 2_601))
        XCTAssertNil(LiveWorld(snapshot: [:]).link)
    }

    func testTheRealmsCommandersAreReadAndEachOfAPlayersIsTold() throws {
        let words = (1...5).map { "\(8 + 4 * $0) in a hundred of their army's dead are carried home wounded after all." }.joined(separator: "\n")
        let world = LiveWorld(snapshot: [
            "person": [[n(17), .string("Maren of the Black Glass"), n(5), n(3), n(2), .string("Mercy"), .string(words)],
                       [n(3), .string("Corran Ash"), n(1), n(1), n(2), .string("Mercy"), .string("")]],
            "my_commanders": [[n(11), n(1), .string("Maren of the Black Glass"), n(5), n(4), n(0), n(0), n(17), n(2), n(3)],
                              [n(12), n(1), .string("Halen"), n(3), n(1), n(0), n(0)]],
        ])
        let maren = try XCTUnwrap(world.people[17])
        XCTAssertEqual([maren.name, maren.renownName, maren.giftName], ["Maren of the Black Glass", "Storied", "Mercy"])
        XCTAssertEqual(maren.giftWords.count, 5)
        XCTAssertEqual(maren.giftWords(at: 9), maren.giftWords(at: 5), "past the last, the last")
        XCTAssertEqual(world.people[3]?.giftWords(at: 1), "")
        let theirs = world.commanders.sorted { $0.id < $1.id }
        XCTAssertEqual([theirs[0].person, theirs[0].gift, theirs[0].sigils], [17, 2, 3])
        let told = theirs[0].told(in: world.people)
        XCTAssertEqual(told.title, "Storied Warden")
        XCTAssertEqual(told.gift, "Mercy, level 2: 16 in a hundred of their army's dead are carried home wounded after all.")
        // One of no renown, as commanders were before: their way alone.
        XCTAssertNil(theirs[1].person(in: world.people))
        XCTAssertEqual(theirs[1].told(in: world.people).title, "Outrider")
        XCTAssertNil(theirs[1].told(in: world.people).gift)
    }

    func testThePlayersDevicesAreReadThisOneFirst() {
        let world = LiveWorld(snapshot: ["my_devices": [[n(41), .string("iPhone"), .bool(false), .bool(false)],
                                                        [n(97), .string(""), .bool(true), .bool(true)],
                                                        [n(12), .string(""), .bool(true), .bool(false)],
                                                        [.string("not a number"), .string("Broken"), .bool(true), .bool(false)]]])
        XCTAssertEqual(world.devices.map(\.number), [97, 12, 41], "this one first, then the others in order")
        XCTAssertEqual(world.devices.map(\.shown), ["This device", "Another device", "iPhone"])
        XCTAssertEqual(world.devices.map(\.here), [true, true, false])
        XCTAssertEqual(world.devices.first?.id, 97)
        XCTAssertEqual(LiveWorld(snapshot: [:]).devices, [])
    }

    func testAlliancesAndWhatIsSaidAreRead() throws {
        let world = LiveWorld(snapshot: [
            "player": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)], [n(2), n(8), .string("Bryn"), n(1_000), .bool(true), n(1_000)],
                       [n(3), n(7), .string("Cato"), n(1_000), .bool(false), n(1_000)], [n(4), n(6), .string("Dara"), n(1_000), .bool(false), n(1_000)]],
            "me": [[n(2), n(8), .string("Bryn"), n(1_000), .bool(true), n(1_000)]],
            "alliance": [[n(5), n(77), n(78), .string("Keepers of the Mere"), .string("MERE"), n(1), n(1_500), n(3), .bool(false), .string("We keep the east shore.")],
                         [n(6), n(79), n(80), .string("Wardens"), .string("WRD"), n(4), n(1_600), n(1), n(1), .string("")]],
            "member": [[n(3), n(5), n(1), n(1_700)], [n(1), n(5), n(5), n(1_500)], [n(2), n(5), n(4), n(1_600)], [n(4), n(6), n(5), n(1_600)]],
            "realm_chat": [[n(12), n(4), .string("[WRD] Dara"), n(2_010), .string("Anyone trading stone?")], [n(11), n(1), .string("[MERE] Ada"), n(2_000), .string("Good morning, all.")]],
            "my_alliance_chat": [[n(31), n(5), n(1), .string("Ada"), n(2_020), .string("East shore is quiet")]],
            "my_applicants": [[n(9), n(5), .string("Edda"), n(2_030)], [n(8), n(5), .string("Finn"), n(2_025)]],
        ])
        let mere = try XCTUnwrap(world.alliances[5])
        XCTAssertEqual([mere.name, mere.tag, mere.words], ["Keepers of the Mere", "MERE", "We keep the east shore."])
        XCTAssertEqual([mere.members, mere.founded, Int(mere.leader)], [3, 1_500, 1])
        XCTAssertFalse(mere.open)
        XCTAssertEqual(world.alliances[6]?.open, true, "a pushed row's true as 1")
        XCTAssertEqual(world.myAlliance, mere)
        XCTAssertEqual(world.myMembership?.title, "Officer")
        XCTAssertEqual(world.alliance(of: 4)?.tag, "WRD")
        XCTAssertNil(world.alliance(of: 99))
        XCTAssertEqual(world.roster(of: 5).map(\.player), [1, 2, 3], "its leader, its officer, its member")
        XCTAssertEqual(world.roster(of: 5).map(\.title), ["Leader", "Officer", "Member"])
        XCTAssertTrue(world.isAlly(1) && world.isAlly(3))
        XCTAssertFalse(world.isAlly(4), "of another alliance")
        XCTAssertFalse(world.isAlly(2), "himself is no ally of his")
        XCTAssertEqual([world.shownName(of: 1), world.shownName(of: 4), world.shownName(of: 99)], ["[MERE] Ada", "[WRD] Dara", nil])
        XCTAssertEqual(world.realmChat.map(\.words), ["Good morning, all.", "Anyone trading stone?"], "the oldest first")
        XCTAssertEqual(world.realmChat.first.map { [$0.name, String($0.at), String($0.player)] }, ["[MERE] Ada", "2000", "1"])
        XCTAssertEqual(world.allianceChat.map { [$0.name, $0.words] }, [["Ada", "East shore is quiet"]])
        XCTAssertEqual(world.applicants.map(\.name), ["Finn", "Edda"], "as they asked")
        // No alliance, no allies.
        let alone = LiveWorld(snapshot: ["me": [[n(2), n(8), .string("Bryn"), n(1_000), .bool(true), n(1_000)]]])
        XCTAssertNil(alone.myAlliance)
        XCTAssertFalse(alone.isAlly(1))
        XCTAssertEqual([LiveMember.member, LiveMember.officer, LiveMember.leader], [1, 4, 5])
    }

    /// What a call carries goes in its body as the module reads it: a
    /// hex's place may be below zero, and a march's soldiers are records
    /// by name.
    func testTheRealmsDepthIsReadIntoAWorld() throws {
        let ward = LiveHex(q: 5, r: -2), far = LiveHex(q: 20, r: 0)
        var snapshot: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "member": [[n(1), n(4), n(5), n(1_000)], [n(2), n(4), n(1), n(1_000)]],
            "alliance": [[n(4), n(1), n(2), .string("Keepers of the Mere"), .string("MERE"), n(1), n(1_000), n(2), .bool(true), .string("")]],
            "my_commanders": [[n(11), n(1), .string("Corwen"), n(1), n(6), n(0), n(0)], [n(12), n(1), .string("Halen"), n(5), n(1), n(0), n(0)]],
            "duty": [[n(2), n(5_000), n(20), .string("Gather 5,000 goods.")], [n(1), n(50), n(20), .string("Train 50 soldiers.")]],
            "chest": [[n(1), n(20), n(5_000), n(5_000), n(0), n(0), n(2), n(0), n(0)], [n(2), n(60), n(0), n(0), n(10_000), n(50), n(0), n(1), n(0), n(1)]],
            "grace": [[n(1), n(100), n(2)], [n(0), n(0), n(0)]],
        ]
        let seasons: [String: [[JSONValue]]] = [
            "ware": [[n(1), .string("Five minutes' haste"), .string("Five minutes sooner."), n(300)],
                     [n(4), .string("Eight hours' peace"), .string("Keeps your city at peace for 8 hours."), n(28_800), n(2)]],
            "trial": [[n(1), .string("The Long Hunt"), .string("Clear barrows."), n(7), n(3)]],
            "prize": [[n(258), n(1), n(2), n(400), n(0), n(0), n(0), n(100), n(0), n(2), n(0)], [n(257), n(1), n(1), n(100), n(9_000), n(0), n(0), n(0), n(1), n(0), n(0)]],
            "spire": [[n(4), .string("Keepers of the Mere"), n(1), n(2), n(0), n(0), n(10_000), n(20_000), n(0), n(0)]],
            "season": [[n(1), n(0), n(2_419_200), n(0), .string(""), n(0)], [n(2), n(2_419_200), n(4_838_400), n(0), .string(""), n(0)]],
            "ward": [[n(3), n(4), n(Double(ward.packed)), n(1), n(1_500)], [n(8), n(6), n(Double(LiveHex(q: 7, r: -2).packed)), n(2), n(1_000)],
                     [n(9), n(4), n(Double(far.packed)), n(1), n(9_000)]],
            "learning": [[n(Double(4 << 8 | 7)), n(4), n(7), n(2), n(0), n(0), n(100_000), n(50_000), n(0)]],
        ]
        let own: [String: [[JSONValue]]] = [
            "my_daily": [[n(1), n(12), n(60), n(1_200), n(0), n(1), n(0), n(1)]],
            "my_favour": [[n(1), n(140), n(1)]],
            "my_satchel": [[n(Double(1 << 8 | 1)), n(1), n(1), n(3)], [n(Double(1 << 8 | 2)), n(1), n(2), n(0)], [n(Double(1 << 8 | 4)), n(1), n(4), n(1)]],
            "my_tallies": [[n(5), n(1), n(1), n(0), n(420), n(1)]],
            "my_skills": [[n(Double(11 << 8 | 1)), n(11), n(1), n(1), n(3)], [n(Double(11 << 8 | 6)), n(11), n(1), n(6), n(1)]],
            "my_bonds": [[n(11), n(1), n(12)]],
            "my_keeper": [[n(1), n(12)]],
            "my_rallies": [[n(6), n(4), n(2), .string("[MERE] Bryn"), n(0), n(70), n(Double(far.packed)), n(9), n(2_000), n(1), n(2), n(3_000)]],
            "my_musters": [[n(40), n(6), n(2), .bool(false)], [n(41), n(6), n(1), n(0)]],
            "my_pleas": [[n(77), n(4), n(2), .string("[MERE] Bryn"), n(1), n(3), n(5)]],
            "my_helps": [[n(901), n(77), n(1)]],
            "my_gift": [[n(1), n(1), n(30_000)]],
        ]
        snapshot.merge(seasons) { $1 }
        snapshot.merge(own) { $1 }
        let world = LiveWorld(snapshot: snapshot)

        // The day's work, favour, items and contests.
        XCTAssertEqual(world.duties.map(\.deed), [LiveDuty.train, LiveDuty.gather])
        XCTAssertEqual(world.duties[1].words, "Gather 5,000 goods.")
        XCTAssertEqual(world.chests.map(\.marks), [20, 60])
        XCTAssertEqual(world.chests[1].goods, LiveGoods(stone: 10_000, moonsalt: 50))
        XCTAssertEqual(world.chests[0].hastes, [2, 0, 0, 0], "an older row's peace is none")
        XCTAssertEqual(world.chests[1].hastes, [0, 1, 0, 1])
        XCTAssertEqual(world.holdings(world.chests[1].goods, world.chests[1].hastes), "10,000 stone and 50 moonsalt, haste, eight hours' peace")
        XCTAssertEqual(world.graces.map(\.points), [0, 100])
        XCTAssertEqual(world.daily?.did(LiveDuty.gather), 1_200)
        XCTAssertEqual(world.daily?.did(LiveDuty.begin), 1)
        XCTAssertEqual([world.daily?.hasOpened(1), world.daily?.hasOpened(2)], [true, false])
        XCTAssertEqual(world.favour?.level, 1)
        XCTAssertEqual(world.heldItems.map { $0.ware.name }, ["Five minutes' haste", "Eight hours' peace"], "an item none are left of is not held")
        XCTAssertEqual(world.heldItems.map { $0.ware.isPeace }, [false, true], "a ware's kind is a haste unless the row says peace")
        XCTAssertEqual(world.heldItems.first?.count, 3)
        XCTAssertEqual(world.trials[1]?.name, "The Long Hunt")
        XCTAssertEqual((0..<7).map { world.trials[1]?.runs(on: $0) ?? false }, [true, true, true, false, false, false, false])
        XCTAssertEqual(world.prizes.map(\.place), [1, 2])
        XCTAssertEqual(world.prizes[1].hastes, [0, 2, 0, 0])
        XCTAssertEqual(world.tallies.first?.points, 420)
        XCTAssertEqual([world.tallies.first?.hasClaimed(1), world.tallies.first?.hasClaimed(2)], [true, false])

        // Commanders' talents, pairs and the keeper.
        XCTAssertEqual(world.skills[11], [1: 3, 6: 1])
        XCTAssertEqual(world.talentPointsLeft(of: world.commanders[0]), 1, "five points at the sixth level, four spent")
        XCTAssertEqual(world.talentPointsLeft(of: world.commanders[1]), 0)
        XCTAssertEqual(world.bonds[11], 12)
        XCTAssertEqual(world.keeperCommander?.name, "Halen")
        XCTAssertEqual(LiveTalent.names.count, 9)
        XCTAssertEqual([LiveTalent.points(level: 1), LiveTalent.points(level: 30), LiveTalent.points(level: 40)], [0, 29, 29])

        // The alliance's rally, help, Moonspire, land and learning.
        XCTAssertEqual(world.rallies.first?.isAgainstCity, true)
        XCTAssertEqual(world.rallies.first?.hex, far)
        XCTAssertEqual(world.myRally?.id, 6, "the player has an army in it")
        XCTAssertEqual(world.musters[40]?.arrived, false)
        XCTAssertEqual(world.pleas.first?.most, 5)
        XCTAssertEqual(world.helped, [77])
        XCTAssertEqual(world.mySpire?.stage, 2)
        XCTAssertEqual(world.mySpire?.given, LiveGoods(grain: 10_000, timber: 20_000))
        XCTAssertEqual(world.gift?.given, 30_000)
        XCTAssertEqual(world.season?.number, 2, "the season under way is the latest")
        XCTAssertEqual(world.season?.left(at: 4_000_000), 838_400)
        XCTAssertEqual(LiveSpire.cost(stage: 1), LiveGoods(grain: 100_000, timber: 100_000, stone: 100_000))
        XCTAssertEqual(LiveSpire.cost(stage: 3).moonsalt, 90_000)
        XCTAssertEqual(world.wardstones(of: 4).map(\.id), [3, 9])
        // Land: nothing before a wardstone stands; where two claims meet, the older keeps the ground.
        XCTAssertNil(world.landOf(ward, at: 900))
        XCTAssertEqual(world.landOf(LiveHex(q: 6, r: -2), at: 1_200), 6, "the other alliance's stood first")
        XCTAssertEqual(world.landOf(LiveHex(q: 6, r: -2), at: 2_000), 4, "the older wardstone keeps the ground")
        XCTAssertEqual(world.landOf(LiveHex(q: 9, r: -2), at: 2_000), 6)
        XCTAssertNil(world.landOf(LiveHex(q: 11, r: -2), at: 2_000))
        XCTAssertEqual(world.learnt(7, by: 4), 2)
        XCTAssertEqual(world.learnt(8, by: 4), 0)
        XCTAssertEqual(LiveLearning.cost(level: 2), LiveGoods(grain: 400_000, timber: 400_000, stone: 400_000))

        // The module's catalogue says the same.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if let catalog = try? String(contentsOf: root.appendingPathComponent("realm/src/catalog.rs"), encoding: .utf8) {
            for (code, name) in LiveTalent.names {
                XCTAssertTrue(catalog.contains("    \(name) = \(code),"), "\(name) is talent \(code)")
            }
            XCTAssertTrue(catalog.contains("pub const TALENT_MOST: u32 = \(LiveTalent.most);"))
            XCTAssertTrue(catalog.contains("pub const WARD_REACH: u32 = \(LiveWard.reach);"))
            XCTAssertTrue(catalog.contains("pub const SPIRE_STAGES: u32 = \(LiveSpire.stages);"))
            XCTAssertTrue(catalog.contains("pub const TOP_ALLIANCE_STUDY: u32 = \(LiveLearning.topLevel);"))
            XCTAssertTrue(catalog.contains("let each = 100_000 * level.max(1) as u64 * level.max(1) as u64;"))
        }
    }

    func testPactsEnvoysPrisonersAndPetitionsAreRead() throws {
        let snapshot: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "member": [[n(1), n(4), n(5), n(1_000)]],
            "my_commanders": [[n(11), n(1), .string("Corwen"), n(1), n(6), n(0), n(Double(LiveCommander.held))], [n(12), n(1), .string("Halen"), n(5), n(1), n(0), n(0)]],
            "pact": [[n(1), n(4), n(6), n(1), n(1_000), n(260_200)], [n(2), n(6), n(4), n(2), n(1_000), n(1_500)], [n(3), n(7), n(8), n(1), n(1_000), n(900_000)]],
            "my_envoys": [[n(5), n(9), n(4), .string("[ASH] Ashfall"), n(1), n(3), n(1_900)], [n(6), n(4), n(9), .string("[MERE] Keepers"), n(2), n(1), n(1_900)],
                          [n(7), n(10), n(4), .string("[OLD] Old"), n(2), n(1), n(-90_000)]],
            "my_prisoners": [[n(11), n(1), n(3), .string("Corwen"), n(30_000), n(30_000), n(30_000), n(260_000), n(41)],
                             [n(21), n(3), n(1), .string("Sela"), n(5_000), n(5_000), n(5_000), n(250_000), n(42)]],
            "my_petitions": [[n(2), n(4), .string("[MERE] Bryn"), n(100_000), n(50_000), n(0), n(0), n(60_000), n(0), n(0), n(0), n(1_500)],
                             [n(3), n(4), .string("[MERE] Cole"), n(10), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(-200_000)]],
        ]
        let world = LiveWorld(snapshot: snapshot)
        // Pacts: those of the player's alliance holding at a moment; a truce with the sixth.
        XCTAssertEqual(world.pacts(of: 4, at: 2_000).map(\.id), [1], "the passage ended at 1,500")
        XCTAssertEqual(world.pacts(of: 4, at: 1_200).map(\.id), [1, 2])
        XCTAssertTrue(world.atTruce(with: 6, at: 2_000))
        XCTAssertFalse(world.atTruce(with: 7, at: 2_000), "not the player's alliance's")
        XCTAssertFalse(world.atTruce(with: 6, at: 300_000), "ended")
        XCTAssertEqual(world.pacts[2]?.other(than: 4), 6)
        // Envoys: those come to the player's alliance and still waiting.
        XCTAssertEqual(world.envoysWaiting(at: 2_000).map(\.id), [5])
        XCTAssertEqual(world.envoys[0].words, "a truce of 3 days")
        XCTAssertEqual(world.envoys[1].words, "passage through one another's gates for a day")
        // Prisoners: the player's own commander held, and the one they hold.
        XCTAssertTrue(world.commanders[0].isHeld)
        XCTAssertFalse(world.commanders[0].isFree)
        XCTAssertFalse(world.commanders[1].isHeld)
        XCTAssertEqual(world.held(11)?.ransom, LiveGoods(grain: 30_000, timber: 30_000, stone: 30_000))
        XCTAssertNil(world.held(21), "Sela is not the player's")
        XCTAssertEqual(world.captives.map(\.name), ["Sela"])
        // Petitions: those still standing, and what each still asks.
        XCTAssertEqual(world.petitionsStanding(at: 2_000).map(\.name), ["[MERE] Bryn"])
        XCTAssertEqual(world.petitions[2]?.still, LiveGoods(grain: 40_000, timber: 50_000))
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if let catalog = try? String(contentsOf: root.appendingPathComponent("realm/src/catalog.rs"), encoding: .utf8),
           let rows = try? String(contentsOf: root.appendingPathComponent("realm/src/rows.rs"), encoding: .utf8) {
            XCTAssertTrue(catalog.contains("pub const PETITION_MOST: u64 = 500_000;") && LivePetition.most == 500_000)
            XCTAssertTrue(catalog.contains("pub const PETITION_TOLL: u64 = \(LivePetition.toll);"))
            XCTAssertTrue(catalog.contains("pub const PETITION_STANDS: i64 = DAY;") && LivePetition.stands == 86_400)
            XCTAssertTrue(catalog.contains("pub const ENVOY_WAITS: i64 = DAY;") && LiveEnvoy.waits == 86_400)
            XCTAssertTrue(rows.contains("pub const TRUCE: u8 = \(LivePact.truce);") && rows.contains("pub const PASSAGE: u8 = \(LivePact.passage);"))
            if let prisoners = try? String(contentsOf: root.appendingPathComponent("realm/src/rules/prisoners.rs"), encoding: .utf8) {
                XCTAssertTrue(prisoners.contains("pub const HELD: u64 = 1 << 53;") && LiveCommander.held == 1 << 53)
            }
        }
    }

    /// The Forge: what each piece takes and why it can't be made now, the
    /// materials held, and who wears what.
    func testTheForgeSaysWhatEachPieceTakesAndWhoWearsWhat() throws {
        func pattern(_ piece: Double, _ name: String, slot: Double, grade: Double, takes: [Double], timber: Double, level: Double) -> [JSONValue] {
            var row: [JSONValue] = [n(piece), .string(name), n(slot), n(grade), .string("Everyone its wearer leads strikes harder.")]
            row.append(contentsOf: takes.map { n($0) })
            row.append(contentsOf: [n(0), n(timber), n(timber), n(0), n(level)])
            return row
        }
        var snapshot: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "my_city": [[n(7), n(1), n(Double(LiveHex(q: 0, r: 0).packed)), .string("Ada"), n(8), n(1_000), n(1_000), n(1)]],
            "my_stock": [[n(7), n(60_000), n(60_000), n(60_000), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(0), n(200_000)]],
            "my_satchel": [[n(Double(1 << 8 | 5)), n(1), n(5), n(6)], [n(Double(1 << 8 | 6)), n(1), n(6), n(2)]],
            "my_gear": [[n(1), n(1), n(1), n(11)], [n(2), n(1), n(10), n(0)]],
        ]
        snapshot["pattern"] = [pattern(2, "Steel sword", slot: 1, grade: 2, takes: [10, 6, 4, 0], timber: 20_000, level: 8),
                               pattern(1, "Iron sword", slot: 1, grade: 1, takes: [4, 4, 0, 0], timber: 5_000, level: 1),
                               pattern(10, "Leather boots", slot: 4, grade: 1, takes: [4, 4, 0, 0], timber: 5_000, level: 1)]
        var world = LiveWorld(snapshot: snapshot)
        XCTAssertEqual(world.patterns[1]?.takes, [4, 4, 0, 0])
        XCTAssertEqual(world.patterns[2]?.cost, LiveGoods(timber: 20_000, stone: 20_000))
        XCTAssertEqual(world.materials, [6, 2, 0, 0])
        XCTAssertEqual(LiveWorld.materialWords([3, 0, 1, 0]), "3 iron and 1 bone")
        XCTAssertEqual(LiveWorld.materialWords([1, 2, 3, 4]), "1 iron, 2 leather, 3 bone and 4 silver")
        XCTAssertEqual(LiveWorld.materialWords([0, 0, 0, 0]), "nothing")

        // No Forge yet: each piece says so.
        var lines = world.forgeLines(at: 1_000)
        XCTAssertEqual(lines.map(\.pattern.name), ["Iron sword", "Steel sword", "Leather boots"], "weapons first, each place's grades in order")
        XCTAssertEqual(lines[0].takes, "4 iron, 4 leather, 5,000 timber and 5,000 stone")
        XCTAssertEqual(lines.map(\.block), [.needsOther("Forge", 1), .needsOther("Forge", 8), .needsOther("Forge", 1)])
        // With one: too few materials, said in the realm's words.
        snapshot["my_buildings"] = [[n(30), n(7), n(19), n(1)]]
        world = LiveWorld(snapshot: snapshot)
        lines = world.forgeLines(at: 1_000)
        XCTAssertEqual(lines[0].block, .materials("2 leather"))
        XCTAssertEqual(LiveBlock.materials("2 leather").words, "You need 2 leather more.")
        XCTAssertEqual(lines[1].block, .needsOther("Forge", 8))
        snapshot["my_satchel"]?.append([n(Double(1 << 8 | 6)), n(1), n(6), n(4)])
        XCTAssertNil(LiveWorld(snapshot: snapshot).forgeLines(at: 1_000)[0].block, "four leather now, and goods enough")

        // Who wears what, and what is spare.
        XCTAssertEqual(world.wornGear(of: 11).map(\.piece), [1])
        XCTAssertEqual(world.spareGear.map(\.piece), [10])
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if let rules = try? String(contentsOf: root.appendingPathComponent("realm/src/rules/mod.rs"), encoding: .utf8),
           let catalog = try? String(contentsOf: root.appendingPathComponent("realm/src/catalog.rs"), encoding: .utf8) {
            XCTAssertTrue(rules.contains("\"You need {words} more.\""), "a shortfall worded as the realm words it")
            XCTAssertTrue(catalog.contains("Forge = \(LiveWorld.forge),"))
            XCTAssertTrue(catalog.contains("Iron = 5,") && catalog.contains("Silver = 8,"), "the materials are the items the client names")
        }
    }

    func testTitlesTheLordAndLettersAreRead() throws {
        var snapshot: [String: [[JSONValue]]] = [
            "me": [[n(1), n(9), .string("Ada"), n(1_000), .bool(true), n(1_000)]],
            "alliance": [[n(4), n(1), n(2), .string("Keepers of the Mere"), .string("MERE"), n(1), n(1_000), n(2), .bool(true), .string("")],
                         [n(6), n(3), n(4), .string("Wardens"), .string("WRD"), n(3), n(1_000), n(1), .bool(true), .string("")]],
            "season": [[n(1), n(0), n(2_419_200), n(4), .string("Keepers of the Mere"), n(900_000)], [n(2), n(2_419_200), n(4_838_400), n(0), .string(""), n(0)]],
            "title": [[n(1), n(5), .string("Edda"), n(1_000_000)], [n(3), n(2), .string("Bryn"), n(1_100_000)]],
            "my_letters": [[n(7), n(5), n(1), .string("Edda"), .string("The east road is clear."), n(2_000), .bool(false)],
                           [n(8), n(1), n(5), .string("[MERE] Ada"), .string("We come."), n(2_010), .bool(false)],
                           [n(9), n(2), n(1), .string("[MERE] Bryn"), .string("Muster at dusk."), n(2_020), n(1)]],
        ]
        var world = LiveWorld(snapshot: snapshot)
        // The Lord: the leader of the alliance that won the latest season won.
        XCTAssertEqual(world.lord, 1)
        XCTAssertTrue(world.isLord)
        XCTAssertEqual(world.titles[1]?.name, "Edda")
        XCTAssertEqual(world.titles[3]?.holder, 2)
        XCTAssertEqual(LiveTitle.names[1]?.name, "Forager of the Mere")
        XCTAssertEqual(LiveTitle.names.count, 5)
        // Letters: the latest first; those to the player, and how many unread.
        XCTAssertEqual(world.letters.map(\.id), [9, 8, 7])
        XCTAssertEqual(world.lettersReceived.map(\.id), [9, 7])
        XCTAssertEqual(world.unreadLetters, 1)
        XCTAssertEqual(world.letters[2].words, "The east road is clear.")
        // A later season won by the Wardens: their leader is the Lord.
        snapshot["season"]?.append([n(3), n(4_838_400), n(7_257_600), n(6), .string("Wardens"), n(5_000_000)])
        world = LiveWorld(snapshot: snapshot)
        XCTAssertEqual(world.lord, 3)
        XCTAssertFalse(world.isLord)
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if let catalog = try? String(contentsOf: root.appendingPathComponent("realm/src/catalog.rs"), encoding: .utf8) {
            let kinds = ["", "Forager", "Marshal", "Mason", "Warden", "Herald"]
            for (title, named) in LiveTitle.names {
                let kind = kinds[title]
                XCTAssertTrue(catalog.contains("Title::\(kind) => \"\(named.name)\""), named.name)
            }
            XCTAssertTrue(catalog.contains("pub const LETTER_LONGEST: usize = 1_000;") && LiveLetter.longest == 1_000)
        }
    }

    func testACallsArgumentsGoAsTheModuleReadsThem() throws {
        let arguments: [ReducerArgument] = [.signed(-3), .signed(5), .integer(2), .records([["kind": 1, "tier": 2, "count": 20]])]
        XCTAssertEqual(arguments[0].json as? Int64, -3)
        XCTAssertEqual(arguments[3].json as? [[String: UInt64]], [["kind": 1, "tier": 2, "count": 20]])
        let body = try JSONSerialization.data(withJSONObject: arguments.map(\.json), options: [.sortedKeys])
        XCTAssertEqual(String(decoding: body, as: UTF8.self), #"[-3,5,2,[{"count":20,"kind":1,"tier":2}]]"#)
    }

    func testAMarchIsSomewhereAlongItsWayAtEveryMoment() throws {
        // Three hexes east, as the module keeps a way: q then r, sixteen bits each, low byte first.
        let way = [LiveHex(q: -1, r: 2), LiveHex(q: 0, r: 2), LiveHex(q: 1, r: 2), LiveHex(q: 2, r: 2)]
        let bytes = way.flatMap { hex -> [UInt8] in
            let (q, r) = (UInt16(bitPattern: Int16(hex.q)), UInt16(bitPattern: Int16(hex.r)))
            return [UInt8(q & 0xFF), UInt8(q >> 8), UInt8(r & 0xFF), UInt8(r >> 8)]
        }
        XCTAssertEqual(Array(bytes.prefix(4)), [0xFF, 0xFF, 0x02, 0x00])
        let hexText = bytes.map { String(format: "%02x", $0) }.joined()
        func march(state: Int, route: JSONValue) -> [JSONValue] {
            [n(3), n(1), n(7), n(1), n(Double(state)), n(Double(way[0].packed)), n(Double(way[3].packed)), n(5), n(100), n(118), n(20), route, n(4)]
        }
        let going = try XCTUnwrap(LiveMarch(march(state: LiveMarch.going, route: .string(hexText))))
        XCTAssertEqual(going.route, way)
        XCTAssertEqual([going.from, going.to], [way[0], way[3]])
        XCTAssertEqual(going.soldiers, 20)
        XCTAssertEqual(going.leader, 0, "led by no one, as a row from before leaders tells nothing of one")
        XCTAssertEqual(LiveMarch(march(state: LiveMarch.going, route: .string(hexText)) + [n(12)])?.leader, 12)
        XCTAssertEqual(going.progress(at: 109), 0.5, accuracy: 1e-9)
        let start = going.position(at: 100), middle = going.position(at: 109), end = going.position(at: 118)
        XCTAssertEqual(start.x, way[0].centre.x, accuracy: 1e-9)
        XCTAssertEqual(end.x, way[3].centre.x, accuracy: 1e-9)
        XCTAssertEqual(middle.x, (way[1].centre.x + way[2].centre.x) / 2, accuracy: 1e-9, "half way along, between its second and third hexes")
        XCTAssertEqual(middle.y, way[0].centre.y, accuracy: 1e-9)
        XCTAssertEqual(going.position(at: 50).x, start.x, "not yet gone")
        XCTAssertEqual(going.position(at: 500).x, end.x, "and no further than its end")

        // The same way as a list of numbers reads the same; at work it stands at its site.
        let listed = try XCTUnwrap(LiveMarch(march(state: LiveMarch.working, route: .array(bytes.map { n(Double($0)) }))))
        XCTAssertEqual(listed.route, way)
        XCTAssertEqual(listed.position(at: 109).x, way[3].centre.x, accuracy: 1e-9)
        XCTAssertTrue(listed.stands)
        XCTAssertFalse(going.stands)
        // In a fight it stands at its barrow as long as the fight lasts.
        let fighting = try XCTUnwrap(LiveMarch(march(state: LiveMarch.fighting, route: .string(hexText))))
        XCTAssertTrue(fighting.stands)
        XCTAssertEqual(fighting.position(at: 100).x, way[3].centre.x, accuracy: 1e-9)
        XCTAssertEqual(fighting.position(at: 109).x, way[3].centre.x, accuracy: 1e-9)
        XCTAssertEqual([LiveMarch.gather, LiveMarch.hunt, LiveMarch.attack], [1, 2, 3])
        XCTAssertEqual([LiveReport.hunt, LiveReport.attack, LiveReport.defence, LiveReport.field, LiveReport.fieldDefence, LiveReport.carts, LiveReport.road, LiveReport.lists, LiveReport.shrine], [1, 2, 3, 16, 17, 18, 19, 20, 21])
        XCTAssertNil(LiveMarch(march(state: 1, route: .string("xyz"))), "a way that doesn't read")

        var world = LiveWorld()
        world.marches = [3: going]
        XCTAssertTrue(world.myMarches.isEmpty, "no player, no marches of theirs")
        world.me = LivePlayer([n(1), n(9), .string("Ada"), n(0), .bool(true), n(0)])
        XCTAssertEqual(world.myMarches.map(\.id), [3])
    }

    /// Favour lends levels of studies from its second level, as the
    /// module's catalogue has them, and says so in words with the topics'
    /// own names.
    func testFavourSaysWhatItLends() {
        let lent = { (topic: Int) in (0...10).map { LiveFavour.lends(level: $0, topic: topic) } }
        XCTAssertEqual(lent(7), [0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2])
        XCTAssertEqual(lent(1), [0, 0, 0, 1, 1, 1, 1, 1, 1, 2, 2])
        XCTAssertEqual(lent(14), [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2])
        XCTAssertEqual(lent(6), [0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1])
        XCTAssertEqual(lent(12), [0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 2])
        XCTAssertEqual(lent(15), Array(repeating: 0, count: 11))
        let names = [1: "Tillage", 2: "Forestry", 3: "Masonry", 6: "Storage", 7: "Gathering", 12: "Shields", 14: "Marching"]
        let studies: [[JSONValue]] = names.keys.sorted().map { topic in
            [n(Double(topic << 32 | 1)), n(Double(topic)), n(1), .string(names[topic] ?? ""), .string(""), n(5), n(0), n(0), n(0), n(0), n(60), n(1)]
        }
        func world(points: Double, level: Double) -> LiveWorld {
            LiveWorld(snapshot: ["study": studies, "my_favour": [[n(1), n(points), n(level)]]])
        }
        XCTAssertNil(world(points: 0, level: 0).favourWords)
        XCTAssertEqual(world(points: 50, level: 1).favourWords, "Level 1: every work done a hundredth sooner.")
        XCTAssertEqual(world(points: 350, level: 3).favourWords,
                       "Level 3: every work done 3 hundredths sooner, and it lends a level of Tillage, a level of Forestry, a level of Masonry and a level of Gathering.")
        XCTAssertEqual(world(points: 11_000, level: 10).favourWords,
                       "Level 10: every work done 10 hundredths sooner, and it lends 2 levels of Tillage, 2 levels of Forestry, 2 levels of Masonry, a level of Storage, 2 levels of Gathering, 2 levels of Shields and 2 levels of Marching.")
    }
}
