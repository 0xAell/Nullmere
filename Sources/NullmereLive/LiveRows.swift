import Foundation
import NullmereRealm

/// A hex of the world: east (`q`) and south-east (`r`) of the lake's heart.
public struct LiveHex: Hashable, Sendable {
    public let q: Int
    public let r: Int

    public init(q: Int, r: Int) {
        self.q = q
        self.r = r
    }

    /// A hex from the one number a row keeps it as.
    public init(packed: UInt64) {
        q = Int((packed >> 16) & 0xFFFF) - 32768
        r = Int(packed & 0xFFFF) - 32768
    }

    public var packed: UInt64 { (UInt64(q + 32768) << 16) | UInt64(r + 32768) }

    public func distance(to other: LiveHex) -> Int {
        let (dq, dr) = (q - other.q, r - other.r)
        return (abs(dq) + abs(dr) + abs(dq + dr)) / 2
    }

    /// Where its heart lies on the flat map: x east, y south, a hex's
    /// width across its flats the square root of three.
    public var centre: (x: Double, y: Double) { (3.0.squareRoot() * (Double(q) + Double(r) / 2), 1.5 * Double(r)) }
}

/// The four goods a city keeps.
public struct LiveGoods: Equatable, Sendable {
    public var grain: UInt64
    public var timber: UInt64
    public var stone: UInt64
    public var moonsalt: UInt64

    public init(grain: UInt64 = 0, timber: UInt64 = 0, stone: UInt64 = 0, moonsalt: UInt64 = 0) {
        self.grain = grain
        self.timber = timber
        self.stone = stone
        self.moonsalt = moonsalt
    }

    public var parts: [UInt64] { [grain, timber, stone, moonsalt] }

    /// Whether there is nothing of any of them.
    public var isNone: Bool { parts.allSatisfy { $0 == 0 } }

    /// Whether these goods pay a cost.
    public func covers(_ cost: LiveGoods) -> Bool {
        zip(parts, cost.parts).allSatisfy { $0 >= $1 }
    }
}

/// A row's values, read by their place among its columns.
struct Cells {
    let row: [JSONValue]

    func number(_ index: Int) -> Double? {
        guard row.indices.contains(index), case .number(let value) = row[index] else { return nil }
        return value
    }

    func unsigned(_ index: Int) -> UInt64? {
        number(index).flatMap { $0 >= 0 && $0 < 1.8e19 ? UInt64($0) : nil }
    }

    func whole(_ index: Int) -> Int? {
        number(index).flatMap { abs($0) < 9e18 ? Int($0) : nil }
    }

    func text(_ index: Int) -> String? {
        guard row.indices.contains(index), case .string(let value) = row[index] else { return nil }
        return value
    }

    /// True or false, which a pushed row may carry as 1 or 0.
    func flag(_ index: Int) -> Bool? {
        guard row.indices.contains(index) else { return nil }
        switch row[index] {
        case .bool(let value): return value
        case .number(let value) where value == 0 || value == 1: return value == 1
        default: return nil
        }
    }

    /// Bytes, which the server sends as hexadecimal text, or as a list of
    /// numbers.
    func bytes(_ index: Int) -> [UInt8]? {
        guard row.indices.contains(index) else { return nil }
        switch row[index] {
        case .string(let hex):
            guard hex.count % 2 == 0 else { return nil }
            var bytes: [UInt8] = []
            bytes.reserveCapacity(hex.count / 2)
            var at = hex.startIndex
            while at < hex.endIndex {
                let next = hex.index(at, offsetBy: 2)
                guard let byte = UInt8(hex[at..<next], radix: 16) else { return nil }
                bytes.append(byte)
                at = next
            }
            return bytes
        case .array(let values):
            return values.map { value -> UInt8 in
                if case .number(let number) = value, number >= 0, number < 256 { return UInt8(number) }
                return 0
            }
        default:
            return nil
        }
    }
}

/// The realm itself.
public struct LiveRealm: Equatable, Sendable {
    public let opened: Int
    public let pace: Int
    public let radius: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let opened = cells.whole(2), let pace = cells.whole(3), let radius = cells.whole(6) else { return nil }
        (self.opened, self.pace, self.radius) = (opened, pace, radius)
    }
}

public struct LivePlayer: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let name: String
    public let joined: Int
    public let online: Bool
    public let seen: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let name = cells.text(2), let joined = cells.whole(3), let online = cells.flag(4),
              let seen = cells.whole(5) else { return nil }
        (self.id, self.name, self.joined, self.online, self.seen) = (id, name, joined, online, seen)
    }
}

public struct LiveCity: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let owner: UInt64
    public let hex: LiveHex
    public let name: String
    public let keep: Int
    public let power: UInt64
    public let founded: Int
    public let builders: Int
    /// Until when it is at peace: no army may attack it before then.
    public let shield: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let owner = cells.unsigned(1), let hex = cells.unsigned(2), let name = cells.text(3),
              let keep = cells.whole(4), let power = cells.unsigned(5), let founded = cells.whole(6), let builders = cells.whole(7)
        else { return nil }
        (self.id, self.owner, self.hex, self.name) = (id, owner, LiveHex(packed: hex), name)
        (self.keep, self.power, self.founded, self.builders) = (keep, power, founded, builders)
        shield = cells.whole(8) ?? 0
    }

    /// The seconds of peace it has left at a moment; none once it may be attacked.
    public func peace(at seconds: Double) -> Int { max(shield - Int(seconds), 0) }
}

/// What stands on a hex.
public struct LivePlace: Equatable, Sendable {
    public static let city = 1
    public static let site = 2
    public static let barrow = 3
    public static let ward = 4
    public static let gate = 5
    public static let cairn = 6
    public static let shrine = 7

    public let hex: LiveHex
    public let kind: Int
    public let id: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let hex = cells.unsigned(0), let kind = cells.whole(1), let id = cells.unsigned(2) else { return nil }
        (self.hex, self.kind, self.id) = (LiveHex(packed: hex), kind, id)
    }
}

/// Goods lying on the land to be gathered.
public struct LiveSite: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let hex: LiveHex
    /// 1 grain, 2 timber, 3 stone, 4 moonsalt.
    public let kind: Int
    public let level: Int
    public let left: UInt64
    /// The march gathering there now; 0 for none.
    public let gatherer: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let hex = cells.unsigned(1), let kind = cells.whole(2), let level = cells.whole(3),
              let left = cells.unsigned(4), let gatherer = cells.unsigned(5) else { return nil }
        (self.id, self.hex, self.kind, self.level, self.left, self.gatherer) = (id, LiveHex(packed: hex), kind, level, left, gatherer)
    }
}

/// An army out of its city.
public struct LiveMarch: Equatable, Sendable, Identifiable {
    /// What a march set out to do: to gather at a site, or to clear a
    /// barrow of the Unquiet.
    public static let gather = 1
    public static let hunt = 2
    /// To take another player's city by storm.
    public static let attack = 3
    /// To see what another player's city holds; to stand in an ally's
    /// city beside its defenders; and an army of a rally.
    public static let scout = 4
    public static let reinforce = 5
    public static let rally = 6
    /// Scouts to find what a cairn of the old folk holds.
    public static let explore = 7
    /// Against another player's army gathering at a site.
    public static let raid = 8
    /// Carts of goods to an ally's city, with no army; done once unloaded.
    public static let carts = 9

    public static let going = 1
    public static let working = 2
    public static let returning = 3
    /// Fighting where it stands, at `to`, until `arrives`.
    public static let fighting = 4
    /// Rally armies first assemble at home, then wait at the target for
    /// everyone else to arrive.
    public static let mustering = 5
    public static let waiting = 6

    public let id: UInt64
    public let owner: UInt64
    public let city: UInt64
    public let kind: Int
    public let state: Int
    public let from: LiveHex
    public let to: LiveHex
    public let target: UInt64
    public let departed: Int
    public let arrives: Int
    public let soldiers: UInt64
    /// The way it is on now, hex by hex.
    public let route: [LiveHex]
    /// The commander who leads it, by their number; 0 for none.
    public let leader: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let owner = cells.unsigned(1), let city = cells.unsigned(2), let kind = cells.whole(3),
              let state = cells.whole(4), let from = cells.unsigned(5), let to = cells.unsigned(6), let target = cells.unsigned(7),
              let departed = cells.whole(8), let arrives = cells.whole(9), let soldiers = cells.unsigned(10), let route = cells.bytes(11)
        else { return nil }
        (self.id, self.owner, self.city, self.kind, self.state) = (id, owner, city, kind, state)
        (self.from, self.to, self.target) = (LiveHex(packed: from), LiveHex(packed: to), target)
        (self.departed, self.arrives, self.soldiers) = (departed, arrives, soldiers)
        self.route = stride(from: 0, to: route.count - 3, by: 4).map { at in
            let q = Int16(bitPattern: UInt16(route[at]) | UInt16(route[at + 1]) << 8)
            let r = Int16(bitPattern: UInt16(route[at + 2]) | UInt16(route[at + 3]) << 8)
            return LiveHex(q: Int(q), r: Int(r))
        }
        leader = cells.unsigned(13) ?? 0
    }

    /// How far through what it is doing it is at a moment, 0 to 1.
    public func progress(at seconds: Double) -> Double {
        let whole = Double(max(arrives - departed, 1))
        return min(max((seconds - Double(departed)) / whole, 0), 1)
    }

    /// Whether it stands still rather than moving along its route.
    public var stands: Bool {
        state == LiveMarch.working || state == LiveMarch.fighting || state == LiveMarch.mustering || state == LiveMarch.waiting
    }

    /// Where it is on the flat map at a moment: along its way at an even
    /// pace while it marches; at its site while it works there, or at its
    /// barrow while it fights.
    public func position(at seconds: Double) -> (x: Double, y: Double) {
        if state == LiveMarch.mustering { return from.centre }
        guard !stands, route.count > 1 else { return (stands ? to : route.first ?? from).centre }
        let along = progress(at: seconds) * Double(route.count - 1)
        let step = min(Int(along), route.count - 2)
        let (a, b, t) = (route[step].centre, route[step + 1].centre, along - Double(step))
        return (a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
    }
}

/// What a building costs and gives at a level, in this realm.
public struct LiveBlueprint: Equatable, Sendable {
    public let building: Int
    public let level: Int
    public let name: String
    public let cost: LiveGoods
    public let seconds: Int
    public let hourly: LiveGoods
    public let opensAt: Int
    public let needsBuilding: Int
    public let needsLevel: Int
    public let power: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let building = cells.whole(1), let level = cells.whole(2), let name = cells.text(3), let seconds = cells.whole(8),
              let opensAt = cells.whole(13), let needsBuilding = cells.whole(14), let needsLevel = cells.whole(15),
              let power = cells.unsigned(16) else { return nil }
        let amounts = (4...12).map { cells.unsigned($0) ?? 0 }
        (self.building, self.level, self.name, self.seconds) = (building, level, name, seconds)
        cost = LiveGoods(grain: amounts[0], timber: amounts[1], stone: amounts[2], moonsalt: amounts[3])
        hourly = LiveGoods(grain: amounts[5], timber: amounts[6], stone: amounts[7], moonsalt: amounts[8])
        (self.opensAt, self.needsBuilding, self.needsLevel, self.power) = (opensAt, needsBuilding, needsLevel, power)
    }
}

/// What one soldier of a kind and tier is and costs, in this realm.
public struct LiveSoldier: Equatable, Sendable {
    public let kind: Int
    public let tier: Int
    public let name: String
    public let attack: UInt64
    public let defence: UInt64
    public let health: UInt64
    /// Tenths of a second to cross a hex.
    public let pace: Int
    public let load: UInt64
    public let power: UInt64
    public let cost: LiveGoods
    /// Thousandths of a second to train one.
    public let millis: Int
    public let building: Int
    public let needsLevel: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let kind = cells.whole(1), let tier = cells.whole(2), let name = cells.text(3), let attack = cells.unsigned(4),
              let defence = cells.unsigned(5), let health = cells.unsigned(6), let pace = cells.whole(7), let load = cells.unsigned(8),
              let power = cells.unsigned(9), let millis = cells.whole(14), let building = cells.whole(15), let needsLevel = cells.whole(16)
        else { return nil }
        (self.kind, self.tier, self.name, self.attack, self.defence, self.health) = (kind, tier, name, attack, defence, health)
        (self.pace, self.load, self.power, self.millis, self.building, self.needsLevel) = (pace, load, power, millis, building, needsLevel)
        cost = LiveGoods(grain: cells.unsigned(10) ?? 0, timber: cells.unsigned(11) ?? 0, stone: cells.unsigned(12) ?? 0,
                         moonsalt: cells.unsigned(13) ?? 0)
    }
}

/// A building in the player's city: level 0 while it is first raised.
public struct LiveBuilding: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let city: UInt64
    public let kind: Int
    public let level: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let city = cells.unsigned(1), let kind = cells.whole(2), let level = cells.whole(3) else { return nil }
        (self.id, self.city, self.kind, self.level) = (id, city, kind, level)
    }
}

/// Something the player's city has under way.
public struct LiveJob: Equatable, Sendable, Identifiable {
    public static let raise = 1
    public static let train = 2
    /// Wounded being healed: its level their tier, its amount how many.
    public static let heal = 3
    /// A topic being studied in the Academy: its subject the topic, its
    /// level the one being learnt.
    public static let study = 4

    public let id: UInt64
    public let city: UInt64
    public let kind: Int
    /// The building raised, or the building that trains.
    public let subject: UInt64
    /// The level it is raised to, or the tier trained.
    public let level: Int
    /// How many soldiers are in training.
    public let amount: UInt64
    public let started: Int
    public let ends: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let city = cells.unsigned(1), let kind = cells.whole(2), let subject = cells.unsigned(3),
              let level = cells.whole(4), let amount = cells.unsigned(5), let started = cells.whole(6), let ends = cells.whole(7)
        else { return nil }
        (self.id, self.city, self.kind, self.subject, self.level, self.amount, self.started, self.ends) = (id, city, kind, subject, level, amount, started, ends)
    }

    /// How far through it is at a moment, 0 to 1.
    public func progress(at seconds: Double) -> Double {
        min(max((seconds - Double(started)) / Double(max(ends - started, 1)), 0), 1)
    }

    /// The seconds it has left at a moment.
    public func left(at seconds: Double) -> Double { max(Double(ends) - seconds, 0) }
}

/// The player's city's goods, as they stood when the realm last touched
/// them, with what brings them up to any moment since.
public struct LiveStock: Equatable, Sendable {
    public let city: UInt64
    public let goods: LiveGoods
    public let asOf: Int
    public let hourly: LiveGoods
    /// What each good had earned toward its next unit, in 3,600ths.
    let parts: [UInt64]
    public let holds: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let city = cells.unsigned(0), let asOf = cells.whole(5), let holds = cells.unsigned(14) else { return nil }
        let amounts = (1...13).map { cells.unsigned($0) ?? 0 }
        (self.city, self.asOf, self.holds) = (city, asOf, holds)
        goods = LiveGoods(grain: amounts[0], timber: amounts[1], stone: amounts[2], moonsalt: amounts[3])
        hourly = LiveGoods(grain: amounts[5], timber: amounts[6], stone: amounts[7], moonsalt: amounts[8])
        parts = Array(amounts[9...12])
    }

    /// The goods at a moment: each grown by its hourly rate since the
    /// stock was last settled, never past what the city holds, as the
    /// realm itself reckons them (`rules::grown` in the module).
    public func goods(at seconds: Double) -> LiveGoods {
        let elapsed = UInt64(max(seconds - Double(asOf), 0))
        let grown = zip(zip(goods.parts, hourly.parts), parts).map { pair, part -> UInt64 in
            let (amount, rate) = pair
            guard amount < holds else { return amount }
            return min(amount + (rate * elapsed + part) / 3_600, holds)
        }
        return LiveGoods(grain: grown[0], timber: grown[1], stone: grown[2], moonsalt: grown[3])
    }
}

/// The player's troops of one kind and tier in their city.
public struct LiveTroop: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let kind: Int
    public let tier: Int
    public let ready: UInt64
    public let wounded: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let kind = cells.whole(2), let tier = cells.whole(3), let ready = cells.unsigned(4),
              let wounded = cells.unsigned(5) else { return nil }
        (self.id, self.kind, self.tier, self.ready, self.wounded) = (id, kind, tier, ready, wounded)
    }
}

/// The soldiers of one kind and tier in one of the player's marches.
public struct LiveSquad: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let march: UInt64
    public let kind: Int
    public let tier: Int
    /// How many march fit to fight, and how many it carries wounded.
    public let count: UInt64
    public let wounded: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let march = cells.unsigned(1), let kind = cells.whole(2), let tier = cells.whole(3),
              let count = cells.unsigned(4), let wounded = cells.unsigned(5) else { return nil }
        (self.id, self.march, self.kind, self.tier, self.count, self.wounded) = (id, march, kind, tier, count, wounded)
    }
}

/// A barrow of the Unquiet on the land, for players to clear.
public struct LiveBarrow: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let hex: LiveHex
    /// How strong it is, 1 to 25.
    public let level: Int
    /// The march fighting there now; 0 for none.
    public let fighter: UInt64

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let hex = cells.unsigned(1), let level = cells.whole(2), let fighter = cells.unsigned(3)
        else { return nil }
        (self.id, self.hex, self.level, self.fighter) = (id, LiveHex(packed: hex), level, fighter)
    }
}

/// What the player has for hunting the Unquiet: their energy as it stood
/// when the realm last touched it, with what brings it up to any moment
/// since, and the strongest barrow they have cleared.
public struct LiveHunt: Equatable, Sendable {
    public let energy: Int
    public let asOf: Int
    public let most: Int
    /// The thousandths of a second that bring one point back.
    public let pointMillis: Int
    public let cleared: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let energy = cells.whole(1), let asOf = cells.whole(2), let most = cells.whole(3), let pointMillis = cells.whole(4),
              let cleared = cells.whole(5) else { return nil }
        (self.energy, self.asOf, self.most, self.pointMillis, self.cleared) = (energy, asOf, most, pointMillis, cleared)
    }

    /// The energy at a moment: grown by a point every so often since it
    /// was last settled, never past the most a player keeps, as the realm
    /// itself reckons it (`rules::hunt_of` in the module).
    public func energy(at seconds: Double) -> Int {
        guard energy < most, pointMillis > 0 else { return energy }
        let gone = Int(max(seconds - Double(asOf), 0)) * 1_000
        return min(energy + gone / pointMillis, most)
    }

    /// The strongest barrow the player may attack.
    public var mayAttack: Int { cleared + 1 }
}

/// What happened to one of the player's armies, as the realm told it.
public struct LiveReport: Equatable, Sendable, Identifiable {
    /// A fight at a barrow: `foe` is the barrow's level.
    public static let hunt = 1
    /// The player's army at another's city, and another's army at the
    /// player's own: `foe` is the other player's number.
    public static let attack = 2
    public static let defence = 3
    /// Another's army is marching on the player's city: `foe` is that
    /// player's number, and the words say when it arrives.
    public static let warning = 4
    /// The player's army fell on another's gathering at a site, and
    /// another's army fell on the player's: `foe` is the other player.
    public static let field = 16
    public static let fieldDefence = 17
    /// Carts of goods unloaded at an ally's city, or come back.
    public static let carts = 18
    /// A walk of the Barrow Road: `foe` is the stage.
    public static let road = 19
    /// A challenge in the Lists, made or met: `foe` is the other player.
    public static let lists = 20
    /// A rally's fight at a holy site, or a holy site of the alliance's
    /// taken by another: `foe` is the site.
    public static let shrine = 21

    public let id: UInt64
    public let at: Int
    public let kind: Int
    public let hex: LiveHex
    public let won: Bool
    /// The other side: a barrow's level, or a player's number.
    public let foe: UInt64
    public let rounds: Int
    /// The player's soldiers: how many fought, and of them how many came
    /// away wounded and how many died.
    public let fought: UInt64
    public let wounded: UInt64
    public let dead: UInt64
    /// The other side's: how many stood, and how many fell.
    public let stood: UInt64
    public let fell: UInt64
    public let spoils: LiveGoods
    /// The whole of it in the realm's own words.
    public let words: String
    public let read: Bool

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let at = cells.whole(2), let kind = cells.whole(3), let hex = cells.unsigned(4),
              let won = cells.flag(5), let foe = cells.unsigned(6), let rounds = cells.whole(7), let words = cells.text(17),
              let read = cells.flag(18) else { return nil }
        let counts = (8...16).map { cells.unsigned($0) ?? 0 }
        (self.id, self.at, self.kind, self.hex, self.won, self.foe, self.rounds) = (id, at, kind, LiveHex(packed: hex), won, foe, rounds)
        (fought, wounded, dead, stood, fell) = (counts[0], counts[1], counts[2], counts[3], counts[4])
        spoils = LiveGoods(grain: counts[5], timber: counts[6], stone: counts[7], moonsalt: counts[8])
        (self.words, self.read) = (words, read)
    }
}

/// What one of the player's marches carries home.
public struct LiveHaul: Equatable, Sendable {
    public let march: UInt64
    public let goods: LiveGoods

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let march = cells.unsigned(0) else { return nil }
        self.march = march
        goods = LiveGoods(grain: cells.unsigned(2) ?? 0, timber: cells.unsigned(3) ?? 0, stone: cells.unsigned(4) ?? 0,
                          moonsalt: cells.unsigned(5) ?? 0)
    }
}

/// An alliance of players.
public struct LiveAlliance: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let name: String
    /// Its short name, shown before its members' names.
    public let tag: String
    public let leader: UInt64
    public let founded: Int
    public let members: Int
    /// Whether anyone may join without being let in.
    public let open: Bool
    /// What it says of itself.
    public let words: String

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let name = cells.text(3), let tag = cells.text(4), let leader = cells.unsigned(5),
              let founded = cells.whole(6), let members = cells.whole(7), let open = cells.flag(8), let words = cells.text(9) else { return nil }
        (self.id, self.name, self.tag, self.leader) = (id, name, tag, leader)
        (self.founded, self.members, self.open, self.words) = (founded, members, open, words)
    }
}

/// A player's place in an alliance.
public struct LiveMember: Equatable, Sendable, Identifiable {
    public static let member = 1
    public static let officer = 4
    public static let leader = 5

    public let player: UInt64
    public var id: UInt64 { player }
    public let alliance: UInt64
    public let rank: Int
    public let joined: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let player = cells.unsigned(0), let alliance = cells.unsigned(1), let rank = cells.whole(2), let joined = cells.whole(3)
        else { return nil }
        (self.player, self.alliance, self.rank, self.joined) = (player, alliance, rank, joined)
    }

    /// The rank in a word.
    public var title: String {
        switch rank {
        case LiveMember.leader: return "Leader"
        case LiveMember.officer: return "Officer"
        default: return "Member"
        }
    }
}

/// Something said: in the realm for all to read, or within the player's
/// alliance.
public struct LiveSaying: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let player: UInt64
    /// The speaker's name as it was when they spoke.
    public let name: String
    public let at: Int
    public let words: String

    /// From a row of the realm's chat: id, player, name, at, words.
    init?(realm row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let player = cells.unsigned(1), let name = cells.text(2), let at = cells.whole(3),
              let words = cells.text(4) else { return nil }
        (self.id, self.player, self.name, self.at, self.words) = (id, player, name, at, words)
    }

    /// From a row of an alliance's: id, alliance, player, name, at, words.
    init?(alliance row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let player = cells.unsigned(2), let name = cells.text(3), let at = cells.whole(4),
              let words = cells.text(5) else { return nil }
        (self.id, self.player, self.name, self.at, self.words) = (id, player, name, at, words)
    }
}

/// A player asking to be let into an alliance.
public struct LiveApplicant: Equatable, Sendable, Identifiable {
    public let player: UInt64
    public var id: UInt64 { player }
    public let alliance: UInt64
    public let name: String
    public let at: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let player = cells.unsigned(0), let alliance = cells.unsigned(1), let name = cells.text(2), let at = cells.whole(3)
        else { return nil }
        (self.player, self.alliance, self.name, self.at) = (player, alliance, name, at)
    }
}

/// One of a player's first tasks: what it asks, in words and in numbers
/// a client can check against its own rows, and what it gives.
public struct LiveTask: Equatable, Sendable, Identifiable {
    /// What a task asks, as the module's catalogue numbers its goals.
    public static let keep = 1
    public static let raised = 2
    public static let soldiers = 3
    public static let cleared = 4
    public static let allied = 5
    public static let power = 6
    /// Cairns whose hoards the player's scouts have found.
    public static let found = 7

    public let step: Int
    public var id: Int { step }
    public let goal: Int
    /// The goal's amounts: a level, a count or a power; or a building's
    /// kind, with the level it is to stand at.
    public let amount: UInt64
    public let level: Int
    public let words: String
    public let gives: LiveGoods
    /// What it gives besides, by the item's number less one: hastes of
    /// five minutes, an hour and eight hours, and tomes of war.
    public let items: LiveHastes

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let step = cells.whole(0), let goal = cells.whole(1), let amount = cells.unsigned(2), let level = cells.whole(3),
              let words = cells.text(4) else { return nil }
        (self.step, self.goal, self.amount, self.level, self.words) = (step, goal, amount, level, words)
        gives = LiveGoods(grain: cells.unsigned(5) ?? 0, timber: cells.unsigned(6) ?? 0, stone: cells.unsigned(7) ?? 0, moonsalt: cells.unsigned(8) ?? 0)
        items = [cells.unsigned(9) ?? 0, cells.unsigned(10) ?? 0, cells.unsigned(11) ?? 0, 0, 0, 0, 0, 0, cells.unsigned(12) ?? 0]
    }
}

/// What learning a level of one of the Academy's topics costs and gives.
public struct LiveStudy: Equatable, Sendable {
    public let topic: Int
    public let level: Int
    public let name: String
    /// What the topic does, in a player's words, and how many hundredths
    /// each level adds.
    public let words: String
    public let each: Int
    public let cost: LiveGoods
    public let seconds: Int
    /// The level the Academy must have reached.
    public let needsLevel: Int
    /// The topic that opens this one, and the level it must be learnt to;
    /// 0 for the first of each tree.
    public let afterTopic: Int
    public let afterLevel: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let topic = cells.whole(1), let level = cells.whole(2), let name = cells.text(3), let words = cells.text(4),
              let each = cells.whole(5), let seconds = cells.whole(10), let needsLevel = cells.whole(11) else { return nil }
        (self.topic, self.level, self.name, self.words, self.each, self.seconds, self.needsLevel) = (topic, level, name, words, each, seconds, needsLevel)
        cost = LiveGoods(grain: cells.unsigned(6) ?? 0, timber: cells.unsigned(7) ?? 0, stone: cells.unsigned(8) ?? 0, moonsalt: cells.unsigned(9) ?? 0)
        (afterTopic, afterLevel) = (cells.whole(12) ?? 0, cells.whole(13) ?? 0)
    }
}

/// Someone who leads the player's armies.
/// One of the realm's commanders as the realm writes them out: their name,
/// way of war, renown and gift, and what the gift does at each level.
public struct LivePerson: Equatable, Sendable, Identifiable {
    /// The renowns, as the module's catalogue numbers and names them.
    public static let renowns: [Int: String] = [1: "Steady", 2: "Famed", 3: "Storied"]

    public let number: Int
    public let name: String
    public let way: Int
    public let renown: Int
    public let gift: Int
    public let giftName: String
    /// What the gift does at each level, the first first.
    public let giftWords: [String]
    public var id: Int { number }

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let number = cells.whole(0), let name = cells.text(1), let way = cells.whole(2), let renown = cells.whole(3),
              let gift = cells.whole(4), let giftName = cells.text(5) else { return nil }
        (self.number, self.name, self.way, self.renown, self.gift, self.giftName) = (number, name, way, renown, gift, giftName)
        giftWords = (cells.text(6) ?? "").split(separator: "\n").map(String.init)
    }

    /// Their renown in a word.
    public var renownName: String { LivePerson.renowns[renown] ?? "Steady" }

    /// What their gift does at a level, from the first; at the last for one
    /// past it.
    public func giftWords(at level: Int) -> String {
        guard !giftWords.isEmpty else { return "" }
        return giftWords[min(max(level, 1), giftWords.count) - 1]
    }
}

public struct LiveCommander: Equatable, Sendable, Identifiable {
    /// The ways of war, as the module's catalogue numbers and names them,
    /// with what each is best at.
    public static let ways: [Int: (name: String, words: String)] = [
        1: ("Vanguard", "Spearmen they lead strike harder; every fourth round of a fight, their army charges."),
        2: ("Fletcher", "Archers they lead strike harder; every fourth round of a fight, their army looses a volley."),
        3: ("Outrider", "Riders they lead strike harder, and their army marches faster; every fourth round of a fight, it rides its foe down."),
        4: ("Wallbreaker", "Mangonels they lead strike harder, and a Wall shelters its city less from them; every fourth round of a fight, they bombard."),
        5: ("Warden", "Everyone they lead is harder to bring down, and every fourth round of a fight harder still."),
        6: ("Gleaner", "Their army gathers faster and carries more."),
    ]
    /// The highest level a commander reaches.
    public static let topLevel = 30

    public let id: UInt64
    public let name: String
    public let way: Int
    public let level: Int
    /// What they have seen toward their next level.
    public let seen: UInt64
    /// The march they lead now; 0 while they are in the city.
    public let march: UInt64
    /// Who they are among the realm's commanders, by number from 1 (0 for
    /// one of no renown), their gift's level, and the sigils they hold
    /// toward its next.
    public let person: Int
    public let gift: Int
    public let sigils: Int

    init?(_ row: [JSONValue]) {
        let cells = Cells(row: row)
        guard let id = cells.unsigned(0), let name = cells.text(2), let way = cells.whole(3), let level = cells.whole(4),
              let seen = cells.unsigned(5), let march = cells.unsigned(6) else { return nil }
        (self.id, self.name, self.way, self.level, self.seen, self.march) = (id, name, way, level, seen, march)
        (self.person, self.gift, self.sigils) = (cells.whole(7) ?? 0, cells.whole(8) ?? 0, cells.whole(9) ?? 0)
    }

    /// Who they are among the realm's commanders, of those it has written
    /// out; none for one of no renown.
    public func person(in people: [Int: LivePerson]) -> LivePerson? { person == 0 ? nil : people[person] }

    /// Their renown, way and gift as a player reads them: "Storied
    /// Vanguard. Quick, level 1: …"; their way alone for one of no renown.
    public func told(in people: [Int: LivePerson]) -> (title: String, gift: String?) {
        guard let known = person(in: people) else { return (wayName, nil) }
        return ("\(known.renownName) \(wayName)", "\(known.giftName), level \(max(gift, 1)): \(known.giftWords(at: gift))")
    }

    /// Their way of war in a word, and what it is best at.
    public var wayName: String { LiveCommander.ways[way]?.name ?? "Commander" }
    public var wayWords: String { LiveCommander.ways[way]?.words ?? "" }

    /// What they must have seen to rise from their level to the next.
    public var needs: UInt64 { 100 * UInt64(max(level, 1)) * UInt64(max(level, 1)) }

    /// How far they are toward their next level, 0 to 1; 1 at the last.
    public var progress: Double { level >= LiveCommander.topLevel ? 1 : min(Double(seen) / Double(needs), 1) }

    /// Whether they are in the city, free to lead an army.
    public var isFree: Bool { march == 0 }

    /// Whether they are held prisoner: neither in the city nor out with an
    /// army, as the module marks them (two to the fifty-third).
    public static let held: UInt64 = 1 << 53
    public var isHeld: Bool { march == LiveCommander.held }
}
