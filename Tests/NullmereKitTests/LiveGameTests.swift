import AppKit
import FoundationModels
import LauncherCore
import LauncherKit
import SwiftUI
import XCTest
@testable import NullmereKit
@testable import NullmereLive
import NullmereLiveStage
import NullmereRealm
import NullmereTestSupport
import NullmereWorld

/// The rebuilt realm's screens over a session on a stand-in line: what
/// lies over the world drawn for each state, the map in a real window
/// answering the pointer, and the way in that a debug run is given.
@MainActor
final class LiveGameTests: XCTestCase {
    private func n(_ value: Int) -> JSONValue { .number(Double(value)) }

    private func spin(_ seconds: Double) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
        if let found = view as? T { return found }
        for child in view.subviews {
            if let found = find(type, in: child) { return found }
        }
        return nil
    }

    /// Ada's realm with something of everything a screen lists: troops
    /// ready and wounded, a Barracks training, a building rising, energy,
    /// and two reports, one unread.
    private func rows() -> [String: [[JSONValue]]] {
        var rows = LiveSample.rows()
        func blueprint(_ kind: Int, _ level: Int, _ name: String, opensAt: Int = 1) -> [JSONValue] {
            [n(kind << 32 | level), n(kind), n(level), .string(name), n(0), n(100 * level), n(40 * level), n(0), n(30 * level), n(0), n(0), n(0), n(0),
             n(opensAt), n(0), n(0), n(20 * level)]
        }
        rows["blueprint"] = (1...12).flatMap { level in
            [blueprint(1, level, "Keep"), blueprint(2, level, "Farm"), blueprint(7, level, "Barracks", opensAt: 2), blueprint(12, level, "Wall", opensAt: 3),
             blueprint(11, level, "Hospital", opensAt: 3)]
        }
        rows["soldier"] = [[n(1 << 8 | 1), n(1), n(1), .string("Spearmen"), n(90), n(110), n(110), n(60), n(12), n(1), n(50), n(50), n(0), n(0), n(8_000), n(7), n(1)],
                           [n(1 << 8 | 2), n(1), n(2), .string("Spearmen"), n(120), n(150), n(150), n(60), n(12), n(2), n(100), n(100), n(0), n(0), n(16_000), n(7), n(5)]]
        rows["my_buildings"]?.append([n(24), n(7), n(7), n(1)])
        rows["my_jobs"] = [[n(4), n(7), n(1), n(22), n(3), n(0), n(2_000), n(2_100), n(9)], [n(5), n(7), n(3), n(7 << 16 | 1 << 8 | 1), n(1), n(4), n(2_010), n(2_030), n(10)]]
        rows["my_stock"] = [[n(7), n(6_000), n(8_000), n(30_000), n(12), n(2_000), n(1_300), n(1_300), n(300), n(0), n(0), n(0), n(0), n(0), n(30_000)]]
        rows["my_troops"] = [[n(7 << 16 | 1 << 8 | 1), n(7), n(1), n(1), n(40), n(6)]]
        rows["my_hunt"] = [[n(1), n(940), n(2_000), n(1_000), n(8_000), n(1)]]
        rows["study"] = (1...3).flatMap { level -> [[JSONValue]] in
            [[n(1 << 32 | level), n(1), n(level), .string("Tillage"), .string("Your Farm brings in 5% more grain."), n(5), n(500 * level), n(300 * level), n(0), n(0),
              n(120 * level * level), n(2 * level - 1)],
             [n(8 << 32 | level), n(8), n(level), .string("Spearcraft"), .string("Your Spearmen strike 3% harder."), n(3), n(0), n(500 * level), n(300 * level), n(0),
              n(120 * level * level), n(2 * level - 1)]]
        }
        rows["my_lore"] = [[n(7 << 8 | 1), n(7), n(1), n(2)]]
        rows["my_buildings"]?.append([n(30), n(7), n(14), n(3)])
        // A Tavern, its free summons not yet taken today.
        rows["my_buildings"]?.append([n(31), n(7), n(16), n(1)])
        // Corwen, one of the realm's own, a famed vanguard with the gift of
        // Bulwark at its second level and the sigils to raise it to the
        // third; Halen, one of no renown.
        rows["my_commanders"] = [[n(11), n(1), .string("Corwen"), n(1), n(2), n(100), n(0), n(2), n(2), n(24)], [n(12), n(1), .string("Halen"), n(3), n(4), n(0), n(3)]]
        rows["person"] = [[n(2), .string("Corwen"), n(1), n(2), n(6), .string("Bulwark"),
                           .string((1...5).map { "Their army is \(4 + 2 * $0) hundredths harder to bring down." }.joined(separator: "\n"))]]
        rows["task"] = [[n(1), n(1), n(2), n(0), .string("Raise your Keep to level 2."), n(1_000), n(1_000), n(0), n(0)],
                        [n(2), n(2), n(7), n(1), .string("Build a Barracks."), n(1_000), n(1_000), n(0), n(0)]]
        rows["my_progress"] = [[n(1), n(1)]]
        rows["alliance"] = [[n(5), n(77), n(78), .string("Keepers of the Mere"), .string("MERE"), n(1), n(1_500), n(2), .bool(false), .string("We keep the east shore.")],
                            [n(6), n(79), n(80), .string("Wardens"), .string("WRD"), n(4), n(1_600), n(60), .bool(true), .string("")]]
        rows["member"] = [[n(1), n(5), n(5), n(1_500)], [n(2), n(5), n(1), n(1_600)]]
        rows["realm_chat"] = [[n(11), n(2), .string("[MERE] Bryn"), n(2_000), .string("Good morning, all.")], [n(12), n(1), .string("[MERE] Ada"), n(2_010), .string("Morning.")]]
        rows["my_alliance_chat"] = [[n(31), n(5), n(2), .string("Bryn"), n(2_012), .string("East shore is quiet")]]
        rows["my_applicants"] = [[n(9), n(5), .string("Edda"), n(2_013)]]
        rows["my_reports"] = [
            [n(31), n(1), n(1_900), n(1), n(Int(LiveHex(q: 8, r: -2).packed)), .bool(true), n(1), n(3), n(200), n(6), n(0), n(25), n(25), n(800), n(800), n(0), n(0),
             .string("Your army cleared a level 1 barrow of the Unquiet. Of your 200 soldiers, 6 were wounded. It is bringing home 800 grain and 800 timber."), .bool(true)],
            [n(32), n(1), n(1_950), n(1), n(Int(LiveHex(q: 8, r: -2).packed)), .bool(false), n(2), n(5), n(40), n(30), n(10), n(60), n(31), n(0), n(0), n(0), n(0),
             .string("Your army was beaten at a level 2 barrow of the Unquiet. 29 of the Unquiet still stood. Of your 40 soldiers, 30 were wounded and 10 died."), .bool(false)],
        ]
        // The realm's depth: the day's work and chests, items, favour and
        // the contest; talents, a pair and a keeper; the alliance's
        // Moonspire, learning, a rally, help, a wardstone and a gate.
        rows["duty"] = [[n(1), n(50), n(20), .string("Train 50 soldiers.")], [n(2), n(5_000), n(20), .string("Gather 5,000 goods.")]]
        rows["chest"] = [[n(1), n(20), n(5_000), n(5_000), n(0), n(0), n(2), n(0), n(0)], [n(2), n(60), n(0), n(0), n(10_000), n(50), n(0), n(1), n(0)]]
        rows["ware"] = [[n(1), .string("Five minutes' haste"), .string("Five minutes sooner."), n(300)], [n(2), .string("An hour's haste"), .string("An hour sooner."), n(3_600)],
                        [n(4), .string("Eight hours' peace"), .string("Keeps your city at peace for 8 hours."), n(28_800), n(2)],
                        [n(5), .string("Iron"), .string("Worked at the Forge into gear."), n(0), n(3)],
                        [n(9), .string("A tome of war"), .string("Adds 500 to what a commander has seen."), n(0), n(4)],
                        [n(12), .string("Crate of grain"), .string("Holds 10,000 grain. Kept in your satchel no army can carry it off; opened, it goes into your city."), n(0), n(6)],
                        [n(16), .string("Gatherer's draught"), .string("Drunk, your armies gather 50% faster for 8 hours."), n(28_800), n(7)],
                        [n(18), .string("Draught of war"), .string("Drunk, your soldiers strike 12% harder for 2 hours."), n(7_200), n(7)]]
        // A gatherer's draught held, and a draught of war drunk, lasting another hour.
        rows["my_draughts"] = [[n(1 << 8 | 18), n(1), n(18), n(5_615)]]
        // Two tomes held, to read to a commander; the alliance's stores, a
        // haste she has the honour for and a tome she has not.
        rows["price"] = [[n(1), n(100)], [n(9), n(250)]]
        rows["my_honour"] = [[n(1), n(180), n(0), n(0)]]
        rows["my_daily"] = [[n(1), n(0), n(60), n(1_200), n(0), n(1), n(0), n(0)]]
        rows["my_satchel"] = [[n(1 << 8 | 1), n(1), n(1), n(3)], [n(1 << 8 | 4), n(1), n(4), n(1)], [n(1 << 8 | 5), n(1), n(5), n(6)],
                              [n(1 << 8 | 9), n(1), n(9), n(2)], [n(1 << 8 | 12), n(1), n(12), n(2)], [n(1 << 8 | 16), n(1), n(16), n(1)]]
        // The Forge: two pieces it makes, a piece worn and one spare.
        rows["pattern"] = [[n(1), .string("Iron sword"), n(1), n(1), .string("Everyone its wearer leads strikes 3% harder."), n(4), n(4), n(0), n(0), n(0), n(5_000), n(5_000),
                            n(0), n(1)],
                           [n(10), .string("Leather boots"), n(4), n(1), .string("Its wearer's army marches 4% faster."), n(4), n(4), n(0), n(0), n(0), n(5_000), n(5_000),
                            n(0), n(1)]]
        rows["my_gear"] = [[n(1), n(1), n(1), n(11)], [n(2), n(1), n(10), n(0)]]
        rows["my_favour"] = [[n(1), n(140), n(1)]]
        rows["fame"] = [[n(1), n(120), n(80), n(30)], [n(2), n(340), n(200), n(12)]]
        rows["my_boons"] = [[n(51), n(1), n(2), n(4), n(800), n(800), n(800), n(90_000), n(3)]]
        rows["trial"] = [[n(1), .string("The Long Hunt"), .string("Points for every barrow cleared."), n(7), n(3)]]
        rows["prize"] = [[n(257), n(1), n(1), n(100), n(9_000), n(0), n(0), n(0), n(1), n(0), n(0)], [n(258), n(1), n(2), n(400), n(0), n(0), n(0), n(100), n(0), n(2), n(0)]]
        rows["my_tallies"] = [[n(5), n(1), n(1), n(0), n(120), n(0)]]
        // The hunt's first round: Ada first, Bryn second; and what the first
        // three places give once it is over.
        rows["standing"] = [[n(1 << 24 | 1), n(1), n(1), n(1), n(0), n(120), n(1_500), .bool(false)],
                            [n(2 << 24 | 1), n(1), n(2), n(1), n(0), n(90), n(1_800), .bool(false)]]
        rows["laurel"] = [[n(257), n(1), n(1), n(60_000), n(60_000), n(30_000), n(900), n(0), n(0), n(3), n(0)],
                          [n(258), n(1), n(2), n(40_000), n(40_000), n(20_000), n(600), n(0), n(0), n(2), n(0)]]
        // The realm's milestones: fifty cities founded, reached; a hundred barrows cleared, 37 of them.
        rows["milestone"] = [[n(1), n(1), n(50), n(50), n(2_000), .string("Fifty cities founded in the realm."), n(20_000), n(20_000), n(20_000), n(2), n(1)],
                             [n(3), n(2), n(100), n(37), n(0), .string("A hundred barrows of the Unquiet cleared."), n(30_000), n(30_000), n(30_000), n(9), n(1)]]
        // The Lists: Bryn first, Ada second under Halen; their bands; two purses.
        rows["entrant"] = [[n(2), n(1), n(0), n(1_000)], [n(1), n(2), n(12), n(1_000)]]
        rows["guard"] = [[n(2 << 16 | 1 << 8 | 1), n(2), n(1), n(1), n(300)], [n(1 << 16 | 1 << 8 | 1), n(1), n(1), n(1), n(40)]]
        rows["purse"] = [[n(1), n(1), n(1), n(30_000), n(30_000), n(30_000), n(300)], [n(2), n(2), n(3), n(20_000), n(20_000), n(20_000), n(200)]]
        // Two tiers of the trainer's merit, the first reached; and every tier of the builder's claimed.
        rows["merit"] = [[n(1 << 8 | 1), n(1), n(1), .string("Drillmaster"), .string("soldiers set to train"), n(500), n(5_000), n(5_000), n(2_500), n(0), n(0)],
                         [n(1 << 8 | 2), n(1), n(2), .string("Drillmaster"), .string("soldiers set to train"), n(5_000), n(20_000), n(20_000), n(10_000), n(2), n(1)],
                         [n(4 << 8 | 1), n(4), n(1), .string("Builder"), .string("works begun"), n(20), n(5_000), n(5_000), n(2_500), n(0), n(0)]]
        rows["my_records"] = [[n(1 << 8 | 1), n(1), n(1), n(700), n(0)], [n(1 << 8 | 4), n(1), n(4), n(31), n(1)]]
        // The pedlar's two deals of today, the second taken already.
        rows["deal"] = [[n(1), n(1), n(6), n(4_000), n(4_000), n(0), n(0), n(0)], [n(3), n(5), n(3), n(0), n(8_000), n(8_000), n(0), n(0)]]
        rows["my_bought"] = [[n(1 << 8 | 3), n(1), n(3), n(0)]]
        // The Barrow Road's first two stages, never walked.
        rows["stage"] = [[n(1), n(1), n(15), n(0), n(21), n(36), n(1_200), n(1_200), n(500), n(0), n(0), n(0)],
                         [n(2), n(1), n(50), n(34), n(0), n(84), n(2_400), n(2_400), n(1_000), n(0), n(2), n(2)]]
        // A code asked for to link her phone, good until 2,600.
        rows["my_link"] = [[n(77), n(1), .string("ABCDE23456"), n(2_600)]]
        // Her devices: this Mac, and the phone she linked, away.
        rows["my_devices"] = [[n(97), .string("Mac"), .bool(true), .bool(true)], [n(41), .string("iPhone"), .bool(false), .bool(false)]]
        rows["my_skills"] = [[n(12 << 8 | 6), n(12), n(1), n(6), n(2)]]
        rows["my_bonds"] = [[n(12), n(1), n(11)]]
        rows["my_keeper"] = [[n(1), n(11)]]
        rows["spire"] = [[n(5), .string("Keepers of the Mere"), n(1), n(1), n(0), n(0), n(40_000), n(30_000), n(20_000), n(0)]]
        rows["season"] = [[n(1), n(1_000), n(2_420_200), n(5), .string("Keepers of the Mere"), n(1_800)]]
        rows["learning"] = [[n(5 << 8 | 1), n(5), n(1), n(1), n(0), n(0), n(60_000), n(0), n(0)]]
        rows["my_rallies"] = [[n(6), n(5), n(2), .string("[MERE] Bryn"), n(9), n(0), n(Int(LiveHex(q: 8, r: -2).packed)), n(2), n(2_300), n(1), n(1), n(500)]]
        rows["my_pleas"] = [[n(77), n(5), n(2), .string("[MERE] Bryn"), n(1), n(1), n(5)]]
        rows["ward"] = [[n(3), n(5), n(Int(LiveHex(q: 12, r: -6).packed)), n(1), n(1_500)]]
        rows["gate"] = [[n(1), n(Int(LiveHex(q: 22, r: 0).packed)), n(5), .string("[MERE] Keepers of the Mere"), n(1_900), n(0)]]
        // Two holy sites: the Salt Altar her alliance holds, and the Moonwell the Unquiet keep.
        rows["shrine"] = [[n(2), n(Int(LiveHex(q: 18, r: -9).packed)), n(3), n(5), .string("[MERE] Keepers of the Mere"), n(1_200), n(0)],
                          [n(1), n(Int(LiveHex(q: 4, r: 9).packed)), n(1), n(0), .string(""), n(0), n(0)]]
        // A truce with the Wardens, their envoy waiting, a prisoner each way, and two petitions.
        rows["pact"] = [[n(1), n(5), n(6), n(1), n(1_500), n(600_000)]]
        rows["my_envoys"] = [[n(5), n(6), n(5), .string("[WRD] Wardens"), n(2), n(7), n(2_000)]]
        rows["my_prisoners"] = [[n(11), n(1), n(2), .string("Corwen"), n(10_000), n(10_000), n(10_000), n(200_000), n(0)],
                                [n(31), n(2), n(1), .string("Sela"), n(5_000), n(5_000), n(5_000), n(200_000), n(0)]]
        rows["my_petitions"] = [[n(2), n(5), .string("[MERE] Bryn"), n(100_000), n(0), n(0), n(0), n(20_000), n(0), n(0), n(0), n(2_000)],
                                [n(1), n(5), .string("[MERE] Ada"), n(0), n(50_000), n(0), n(0), n(0), n(0), n(0), n(0), n(2_000)]]
        // Ada's alliance won the season: she is the Lord, a title bestowed; and letters, one unread.
        rows["title"] = [[n(1), n(2), .string("Bryn"), n(1_900)]]
        rows["my_letters"] = [[n(41), n(2), n(1), .string("[MERE] Bryn"), .string("The east road is clear. Come at dawn."), n(1_950), .bool(false)],
                              [n(42), n(2), n(1), .string("[MERE] Bryn"), .string("Muster at dusk."), n(1_960), .bool(true)]]
        return rows
    }

    private func playing(_ rows: [String: [[JSONValue]]]? = nil) async -> (LiveSession, StandInLine) {
        let line = StandInLine(rows: rows ?? self.rows())
        let session = LiveSession(line: line) { 2_015 }
        await session.open()
        return (session, line)
    }

    /// How much of a view shows when it is drawn in a window, as AppKit
    /// draws it; kept under a name where CI asks for the tests' renders.
    private func drawn(_ view: some View, width: CGFloat, height: CGFloat, as name: String? = nil) throws -> Int {
        let size = CGSize(width: width, height: height)
        let framed = view.frame(width: width, height: height)
        if let name { try CardShot.keep(framed, as: name, size: size) }
        return litPixels(try CardShot.draw(framed, size: size))
    }

    /// The world's share of a laptop's window as the rebuilt realm's play
    /// view lays it out, with a destination open or none, and the pieces
    /// that took the rest.
    private func worldShare(_ session: LiveSession, opening panel: LiveGameView.Panel?) -> (share: Double, pieces: [String]) {
        let size = CGSize(width: 1512, height: 982)
        ChromeLedger.isListening = true
        defer { ChromeLedger.isListening = false }
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: LiveGameView(session: session, opening: panel).frame(width: size.width, height: size.height))
        window.orderFrontRegardless()
        defer { window.close() }
        spin(1.0)
        return (1 - ChromeLedger.covered(of: size), ChromeLedger.frames.keys.sorted())
    }

    /// What a side panel holds, unscrolled, as `LiveSidePanel` lays it
    /// in its scrolling list.
    @ViewBuilder
    private func whole(_ panel: LiveGameView.Panel, of session: LiveSession, at seconds: Double = 2_015) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            switch panel {
            case .city: LiveBuildings(session: session, seconds: seconds)
            case .troops:
                LiveCommanders(session: session, seconds: seconds)
                LiveTroops(session: session, seconds: seconds)
            case .studies: LiveStudies(session: session, seconds: seconds)
            case .alliance:
                LiveAlliancePanel(session: session)
                LiveAllianceDepth(session: session, seconds: seconds)
            case .chat: LiveChatPanel(session: session)
            case .reports:
                LiveLetters(session: session, seconds: seconds)
                LiveReports(session: session, seconds: seconds)
            case .day: LiveDayPanel(session: session, seconds: seconds)
            case .feats: LiveFeatsPanel(session: session, seconds: seconds)
            case .realm: LiveRealmPanel(session: session, seconds: seconds)
            case .forge: LiveForgePanel(session: session, seconds: seconds)
            case .rankings:
                LiveListsPanel(session: session, seconds: seconds)
                LiveRankingsPanel(session: session)
            }
        }
        .padding(14)
        .background(NullmereKit.Palette.panel)
    }

    func testAllianceOffersOnlyTheMoonsaltStillNeededForStageThree() async {
        var allied = rows()
        allied["season"] = [[n(1), n(1_000), n(2_420_200), n(0), .string(""), n(0)]]
        allied["spire"] = [[n(5), .string("Keepers of the Mere"), n(1), n(2), n(0), n(0), n(900_000), n(900_000), n(900_000), n(89_500)]]
        for index in 1...4 { allied["my_stock"]?[0][index] = n(20_000) }
        let (session, line) = await playing(allied)
        line.clear()
        await held(whole(.alliance, of: session).frame(width: LiveSidePanel.width - 28)) {
            let offer = "Give 500 moonsalt to the Moonspire"
            XCTAssertEqual(PressableButtons.actions.keys.filter { $0.hasSuffix("to the Moonspire") }, [offer])
            XCTAssertTrue(PressableButtons.press(offer))
        }
        XCTAssertEqual(line.asked, ["give [0, 0, 0, 500] to the Moonspire"])
    }

    /// The Lists in the Rankings part: her purse claimed, Bryn above her
    /// challenged and her band set anew; and, not yet entered, entered.
    func testTheListsAreEnteredChallengedAndPaidFromTheRankings() async throws {
        let (listing, line) = await playing()
        await held(whole(.rankings, of: listing).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Claim the Lists' purse"), "Among \(PressableButtons.actions.keys.sorted())")
            let challenge = PressableButtons.actions.keys.first { $0.hasPrefix("Challenge ") } ?? "Challenge"
            XCTAssertTrue(PressableButtons.press(challenge), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.press("Set your band in the Lists anew"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        // Each press asks in a task of its own, so in whichever order the three run.
        XCTAssertEqual(Set(line.asked.suffix(3)), ["claim the purse", "challenge 2", "enter the lists with 40 of 1.1 led by 12"])
        // Her challenges spent today: none to press.
        var spent = rows()
        spent["my_tilt"] = [[n(1), n(0), n(5), n(1)]]
        let (tired, tiredLine) = await playing(spent)
        await held(whole(.rankings, of: tired).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertFalse(PressableButtons.actions.keys.contains { $0.hasPrefix("Challenge ") || $0 == "Claim the Lists' purse" })
        }
        XCTAssertFalse(tiredLine.asked.contains("challenge 2"))
        // Not yet entered: entered with her best.
        var outside = rows()
        outside["entrant"] = [[n(2), n(1), n(0), n(1_000)]]
        let (newcomer, newcomerLine) = await playing(outside)
        await held(whole(.rankings, of: newcomer).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Enter the Lists"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        XCTAssertEqual(newcomerLine.asked.last, "enter the lists with 40 of 1.1 led by 12")
    }

    /// A card's buttons, in its ring or at the foot: Buildings and Troops
    /// open the House at those parts; any other asks the realm.
    func testACardsButtonsOpenTheHouseOrAskTheRealm() async throws {
        let (session, line) = await playing()
        var panel: LiveGameView.Panel?
        let binding = Binding(get: { panel }, set: { panel = $0 })
        let home = session.card(for: session.selection(at: LiveHex(q: 10, r: -4)))
        let city = try XCTUnwrap(home.buttons.first { $0.act == .city })
        let troops = try XCTUnwrap(home.buttons.first { $0.act == .troops })
        LiveGameView.press(city, session: session, panel: binding)
        XCTAssertEqual(panel, .city)
        LiveGameView.press(troops, session: session, panel: binding)
        XCTAssertEqual(panel, .troops)
        let hasten = try XCTUnwrap(home.buttons.first { if case .hasten = $0.act { return true } else { return false } }, "\(home.buttons.map(\.title))")
        line.clear()
        LiveGameView.press(hasten, session: session, panel: binding)
        for _ in 0..<100 where line.asked.isEmpty { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(line.asked.contains { $0.hasPrefix("speed up") }, "\(line.asked)")
        XCTAssertEqual(panel, .troops, "asking the realm opens nothing")
    }

    /// Who the player is in Today: their name and city, their devices, the
    /// phone away to let go, and the realm left only on their own name.
    func testTheAccountSaysWhoThePlayerIsAndLeavesOnlyOnTheirName() async throws {
        XCTAssertTrue(LiveAccount.matches("  ada ", "Ada"))
        XCTAssertTrue(LiveAccount.matches("ada  of the LAKE", "Ada of the Lake"))
        XCTAssertFalse(LiveAccount.matches("Ad", "Ada"))
        XCTAssertFalse(LiveAccount.matches("", ""))
        let (session, line) = await playing()
        let me = try XCTUnwrap(session.world.me)
        let city = try XCTUnwrap(session.world.city)
        XCTAssertEqual(LiveAccount.who(me, city: nil), "\(me.name), with no city yet.")
        XCTAssertEqual(LiveAccount.who(me, city: city),
                       "\(me.name), of the city at \(city.hex.q), \(city.hex.r), of \(LiveWords.grouped(city.power)) power.")
        XCTAssertEqual(session.world.devices.map(\.shown), ["Mac", "iPhone"])
        XCTAssertEqual(session.world.devices.map { LiveAccount.state(of: $0) }, ["This one", "Away"])
        XCTAssertGreaterThan(try drawn(VStack(alignment: .leading, spacing: 6) { LiveAccount(session: session, seconds: 2_015) }
            .frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 900, as: "live-account.png"), 300)
        // The phone let go from here; the Mac, named already, not named again.
        let phone = try XCTUnwrap(session.world.devices.last)
        line.clear()
        await session.letGo(phone)
        await session.nameDevice("Mac")
        XCTAssertEqual(line.asked, ["let go device 41"])
    }

    /// The world is the screen in the rebuilt realm too: whatever is open,
    /// the interface keeps to the edges and leaves the world its share.
    func testTheWorldKeepsMostOfTheScreenWhateverIsOpen() async throws {
        let (session, _) = await playing()
        let plain = worldShare(session, opening: nil)
        XCTAssertTrue(plain.pieces.contains("live-bar") && plain.pieces.contains("live-dock"), "The interface notes where it lies: \(plain.pieces)")
        session.selected = session.world.city?.hex
        let chosen = worldShare(session, opening: nil)
        XCTAssertTrue(chosen.pieces.contains("live-card"))
        session.selected = nil
        var opened: [String] = []
        for place in LiveGameView.Destination.allCases {
            for part in place.panels {
                let open = worldShare(session, opening: part)
                XCTAssertTrue(open.pieces.contains("live-panel"), "\(part) is open")
                XCTAssertGreaterThan(open.share, ChromeBudget.worldShare, "With \(part.title) open, the world keeps its share")
                opened.append("\(part.title) \(Int((open.share * 100).rounded()))%")
            }
        }
        func share(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
        print("LAYOUT the rebuilt realm's world in a 1512x982 window: \(share(plain.share)) plain, \(share(chosen.share)) with her city chosen; "
              + "open: \(opened.joined(separator: ", ")) (pieces: \(chosen.pieces.joined(separator: ", ")))")
        XCTAssertGreaterThan(plain.share, ChromeBudget.worldShare, "Nothing chosen, the world is the screen")
        XCTAssertGreaterThan(chosen.share, ChromeBudget.worldShare, "A card for what is chosen keeps to the foot")
    }

    func testWhatLiesOverTheWorldIsDrawnForEachState() async throws {
        let (session, line) = await playing()
        XCTAssertEqual(session.phase, .playing)

        // Nothing chosen, no panel: the top bar and the army out, and the
        // world left clear between them.
        var panel: LiveGameView.Panel?
        let binding = Binding(get: { panel }, set: { panel = $0 })
        let bare = try drawn(LiveHUD(session: session, panel: binding, palette: .constant(false)), width: 1280, height: 800)
        XCTAssertGreaterThan(bare, 400, "The city's name, its goods, the army out")
        XCTAssertLessThan(bare, 1280 * 800 / 4, "and most of the window left to the world")

        // Something chosen: its card at the foot. And what the realm said.
        session.selected = LiveHex(q: 12, r: -2)
        session.said = "Another army is gathering there."
        let chosen = try drawn(LiveHUD(session: session, panel: binding, palette: .constant(false)), width: 1280, height: 800, as: "live-hud.png")
        XCTAssertGreaterThan(chosen, bare + 200, "The grove's card and the realm's words")
        // The palette open over it, as Command-K opens it.
        let finding = try drawn(LiveHUD(session: session, panel: binding, palette: .constant(true)), width: 1280, height: 800, as: "live-hud-palette.png")
        XCTAssertGreaterThan(finding, chosen, "The palette over the world")
        for hex in [LiveHex(q: 10, r: -4), LiveHex(q: 14, r: -4), LiveHex(q: 8, r: -2), LiveHex(q: 5, r: 5)] {
            let card = session.card(for: session.selection(at: hex))
            XCTAssertGreaterThan(try drawn(LiveCardView(session: session, card: card, panel: binding), width: 640, height: 120), 40, card.title)
        }
        // What is chosen, shown about it: a ring of its symbols and a callout beside it.
        let home = session.card(for: session.selection(at: LiveHex(q: 10, r: -4)))
        XCTAssertGreaterThan(try drawn(LiveRing(session: session, card: home, at: CGPoint(x: 160, y: 160), panel: binding), width: 640, height: 320,
                                       as: "live-ring.png"), 300)
        // Her city chosen: its plots, a hammer where each building her Keep
        // has opened but she has not built would stand; one chosen, its
        // card asks it built.
        session.selected = LiveHex(q: 10, r: -4)
        let plots = session.plots()
        XCTAssertTrue(plots.contains { $0.kind == 11 }, "the Hospital, opened by her Keep and not built: \(plots.map(\.kind))")
        XCTAssertGreaterThan(try drawn(LivePlots(session: session, size: CGSize(width: 1280, height: 800)), width: 1280, height: 800), 20, "a hammer drawn")
        XCTAssertGreaterThan(try drawn(LiveHUD(session: session, panel: binding, palette: .constant(false)), width: 1280, height: 800,
                                       as: "live-plots.png"), bare)
        session.choose(try XCTUnwrap(plots.first { $0.kind == 11 }))
        let plot = session.card(for: try XCTUnwrap(session.selection))
        XCTAssertEqual(plot.title, "Hospital")
        XCTAssertEqual(plot.buttons.first?.title, "Build")
        XCTAssertGreaterThan(try drawn(LiveRing(session: session, card: plot, at: CGPoint(x: 160, y: 160), panel: binding), width: 640, height: 320,
                                       as: "live-plot-ring.png"), 300)
        session.selected = LiveHex(q: 12, r: -2)
        // The callout keeps clear of an open destination: to the ring's left where, to its right, the destination would cover it.
        let window = CGSize(width: 1024, height: 700)
        XCTAssertFalse(LiveRing.leftward(at: CGPoint(x: 500, y: 200), in: window, beside: nil), "Nothing open: to the right")
        XCTAssertTrue(LiveRing.leftward(at: CGPoint(x: 500, y: 200), in: window, beside: 294))
        XCTAssertFalse(LiveRing.leftward(at: CGPoint(x: 500, y: 600), in: window, beside: 294), "Beneath the destination, room to the right")
        XCTAssertFalse(LiveRing.leftward(at: CGPoint(x: 100, y: 200), in: window, beside: 294), "Far enough left to clear it")
        // A name the ring would cover is left out while it is shown: an army's at the site chosen, say.
        XCTAssertFalse(LiveRing.covers(CGPoint(x: 560, y: 210), ringAt: nil), "No ring shown: every name")
        XCTAssertTrue(LiveRing.covers(CGPoint(x: 560, y: 210), ringAt: CGPoint(x: 500, y: 200)), "Beside one of its symbols")
        XCTAssertTrue(LiveRing.covers(CGPoint(x: 500, y: 170), ringAt: CGPoint(x: 500, y: 200)), "What is chosen's own name, under its top symbol")
        XCTAssertFalse(LiveRing.covers(CGPoint(x: 700, y: 200), ringAt: CGPoint(x: 500, y: 200)), "Well clear across")
        XCTAssertFalse(LiveRing.covers(CGPoint(x: 500, y: 320), ringAt: CGPoint(x: 500, y: 200)), "Well clear beneath")
        XCTAssertGreaterThan(try drawn(LiveRing(session: session, card: home, at: CGPoint(x: 480, y: 160), panel: binding, leftward: true), width: 640, height: 320), 300)
        XCTAssertGreaterThan(try drawn(LiveSaid(words: "Clear a level 3 barrow first.") {}, width: 600, height: 60), 60)
        XCTAssertGreaterThan(try drawn(LiveArmies(session: session, seconds: 2_015), width: 400, height: 80), 60)

        XCTAssertGreaterThan(try drawn(LiveTaskChip(session: session), width: 420, height: 70), 60)
        // The whole realm small: its grounds three pixels to a hex, the cities on it, where the view looks.
        let small = try XCTUnwrap(session.minimap)
        let image = try XCTUnwrap(LiveMiniMap.image(of: small))
        XCTAssertEqual([image.width, image.height], [small.width, small.height])
        XCTAssertGreaterThan(try drawn(LiveMiniMap(session: session), width: 190, height: 170, as: "live-minimap.png"), 5_000)
        // What just happened, told a few seconds at the top: a report come.
        let (toldOf, toldLine) = await playing()
        let report: [JSONValue] = [n(999), n(1), n(2_014), n(LiveReport.hunt), n(Int(LiveHex(q: 8, r: -2).packed)), .bool(true), n(0), n(3),
                                   n(20), n(2), n(0), n(12), n(12), n(0), n(0), n(0), n(0), .string("Your army cleared a level 2 barrow."), .bool(false)]
        toldLine.change { $0["my_reports"] = ($0["my_reports"] ?? []) + [report] }
        toldOf.refresh()
        XCTAssertEqual(toldOf.news.last?.words, "A report: Your army cleared a level 2 barrow.")
        // And allies' help with her own works, as it comes: two allies have helped raise her building.
        toldLine.change { $0["my_pleas"] = ($0["my_pleas"] ?? []) + [[n(4), n(5), n(1), .string("[MERE] Ada"), n(LiveJob.raise), n(2), n(5)]] }
        toldOf.refresh()
        XCTAssertEqual(toldOf.news.last?.words, "2 allies helped with your building.")
        XCTAssertGreaterThan(try drawn(LiveToasts(session: toldOf, seconds: 2_015), width: 600, height: 160, as: "live-toasts.png"), 100)
        XCTAssertEqual(try drawn(LiveToasts(session: toldOf, seconds: 2_015 + LiveToasts.shown), width: 600, height: 120), 0, "and then gone")
        // What stands idle is reminded of, each kind by a symbol of its own.
        let kinds: [LiveIdle.Kind] = [.builders, .academy, .training, .chest]
        XCTAssertEqual(Set(kinds.map(LiveIdleChips.symbol)).count, kinds.count)
        // An army marching on her city: told in red, with a way to look at it.
        var threatened = LiveSample.rows()
        threatened["march"]?.append([n(21), n(2), n(8), n(LiveMarch.attack), n(LiveMarch.going), n(Int(LiveHex(q: 14, r: -4).packed)),
                                     n(Int(LiveHex(q: 10, r: -4).packed)), n(7), n(2_000), n(2_100), n(300), .string(""), n(4)])
        let (under, _) = await playing(threatened)
        XCTAssertEqual(under.world.threats(at: 2_015).map(\.words), ["Bryn's army of 300 reaches your city in 1:25."])
        XCTAssertGreaterThan(try drawn(LiveThreats(session: under, seconds: 2_015), width: 600, height: 80, as: "live-threats.png"), 100)
        // Look at it: the map goes to where that army is now.
        PressableButtons.isListening = true
        _ = try drawn(LiveThreats(session: under, seconds: 2_015), width: 600, height: 80)
        XCTAssertTrue(PressableButtons.press("Look at it: Bryn's army of 300 reaches your city in 1:25."), "Among \(PressableButtons.actions.keys.sorted())")
        PressableButtons.isListening = false
        XCTAssertGreaterThan(try drawn(LiveDock(session: session, panel: binding), width: 640, height: 50), 100)
        // Four destinations: the House of four parts, the alliance, the realm of two, the mail.
        XCTAssertEqual(LiveDock.destinations.map(\.title), ["House", "Alliance", "Realm", "Mail"])
        XCTAssertEqual(LiveGameView.Destination.house.panels, [.city, .troops, .studies, .forge, .day, .feats])
        XCTAssertEqual(LiveGameView.Destination.realm.panels, [.realm, .rankings, .chat])
        XCTAssertEqual([LiveGameView.Panel.day, LiveGameView.Panel.chat, LiveGameView.Panel.reports].map(\.destination), [.house, .realm, .mail])
        // Pressed, a destination opens at its first part, and closes again from any of its parts.
        XCTAssertEqual(LiveDock.pressed(.house, while: nil), .city)
        XCTAssertNil(LiveDock.pressed(.house, while: .studies))
        XCTAssertEqual(LiveDock.pressed(.realm, while: .studies), .realm)
        // The palette lists what can be done, and every part it names is a part of a destination.
        XCTAssertGreaterThan(try drawn(LivePaletteView(session: session, seconds: 2_015, open: { _ in }) {}, width: 420, height: 320, as: "live-palette.png"), 200)
        XCTAssertEqual(LiveSession.parts.compactMap { LiveGameView.Panel(part: $0.name) },
                       LiveGameView.Destination.allCases.flatMap(\.panels), "the palette's parts are the destinations', in order")
        XCTAssertNil(LiveGameView.Panel(part: "nowhere"))
        // Each side panel, with something of everything in it.
        for side in [LiveGameView.Panel.city, .troops, .studies, .forge, .alliance, .day, .feats, .realm, .rankings, .chat, .reports] {
            let lit = try drawn(LiveSidePanel(session: session, seconds: 2_015, panel: side) {}, width: 340, height: 700, as: "live-\(side).png")
            XCTAssertGreaterThan(lit, 800, "\(side)")
        }
        // Today's part whole, down to the satchel: two crates to open, and what her favour does.
        XCTAssertEqual(session.world.favourWords, "Level 1: every work done a hundredth sooner.")
        XCTAssertGreaterThan(try drawn(whole(.day, of: session).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 1_800, as: "live-satchel.png"), 800)
        // The realm's milestones there too, how near each stands: the one reached claimed from it.
        let (claiming, claimingLine) = await playing()
        await held(whole(.day, of: claiming).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Claim the day's welcome"), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.press("Buy from the pedlar: 6 × five minutes' haste"), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertFalse(PressableButtons.actions.keys.contains { $0.hasPrefix("Buy from the pedlar: 3 ×") }, "taken today")
            XCTAssertFalse(PressableButtons.actions.keys.contains { $0.hasPrefix("Walk the Barrow Road") || $0.hasPrefix("Claim the merit") }, "those are feats")
        }
        // Each press asks in a task of its own, so in whichever order the two run.
        XCTAssertEqual(Set(claimingLine.asked.suffix(2)), ["claim the welcome", "buy deal 1"])
        // The realm's milestones, the Barrow Road and the merits in the Feats part.
        // Hers to claim: she had been a day in the realm when it was reached, her Keep at the fifth level.
        var claimable = rows()
        claimable["milestone"]?[0][4] = n(90_000)
        claimable["my_city"] = claimable["my_city"]?.map { row in var row = row; row[4] = .number(5); return row }
        let (feating, featingLine) = await playing(claimable)
        await held(whole(.feats, of: feating).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Claim what the realm's milestone gave: Fifty cities founded in the realm."),
                          "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.press("Walk the Barrow Road"), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.press("Claim the merit Drillmaster, tier 1"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        XCTAssertEqual(Set(featingLine.asked.suffix(3)), ["claim milestone 1", "walk the road with 36 of 1.1 led by 11", "claim merit of deed 1"])
        // The road walked a minute ago, its soldiers resting; and walked whole.
        var rested = rows()
        rested["my_road"] = [[n(1), n(1), n(2_000)]]
        let (resting, restingLine) = await playing(rested)
        XCTAssertEqual(resting.world.roadRests(at: 2_015), 45)
        await held(whole(.feats, of: resting).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertFalse(PressableButtons.press("Walk the Barrow Road"), "resting")
        }
        XCTAssertFalse(restingLine.asked.contains { $0.hasPrefix("walk the road") })
        rested["my_road"] = [[n(1), n(2), n(2_000)]]
        let (walked, _) = await playing(rested)
        XCTAssertNil(walked.world.nextStage)
        XCTAssertGreaterThan(try drawn(whole(.feats, of: walked).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 1_800), 800)
        // And with no feats told at all: said so.
        let (untold, _) = await playing(LiveSample.rows())
        XCTAssertGreaterThan(try drawn(whole(.feats, of: untold).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 400), 100)
        // And with nothing in them: no soldiers yet, no reports yet.
        let (empty, _) = await playing(LiveSample.rows())
        for side in [LiveGameView.Panel.troops, .studies, .forge, .alliance, .day, .feats, .realm, .rankings, .chat, .reports] {
            XCTAssertGreaterThan(try drawn(LiveSidePanel(session: empty, seconds: 2_015, panel: side) {}, width: 340, height: 700), 150, "\(side)")
        }
        // In an alliance with nothing yet in it, each panel's whole content:
        // no rallies called, no help asked, no pacts, no petition of her own.
        var unrallied = LiveSample.rows()
        unrallied["alliance"] = rows()["alliance"]
        unrallied["member"] = rows()["member"]
        let (allied, _) = await playing(unrallied)
        XCTAssertNotNil(allied.world.myMembership)
        for side in [LiveGameView.Panel.city, .troops, .studies, .forge, .alliance, .day, .feats, .realm, .rankings, .chat, .reports] {
            _ = try drawn(whole(side, of: allied).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600)
        }
        // A Barracks of the fifth level, its first tier's spearmen to be
        // raised to the second: the Troops panel offers the raising.
        var raising = rows()
        raising["my_buildings"]?.removeAll { $0.first == n(24) }
        raising["my_buildings"]?.append([n(24), n(7), n(7), n(5)])
        let (promoting, _) = await playing(raising)
        let barracks = try XCTUnwrap(promoting.world.trainLines(at: 2_015).first { $0.building.id == 24 })
        XCTAssertNotNil(promoting.world.promotion(barracks, at: 2_015), "tier 1 to be raised to tier 2")
        XCTAssertGreaterThan(try drawn(whole(.troops, of: promoting).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800)
        // And each panel's whole content, as long as it runs, with no
        // scrolling to leave what lies below a panel's fold unbuilt.
        for side in [LiveGameView.Panel.city, .troops, .studies, .forge, .alliance, .day, .feats, .realm, .rankings, .chat, .reports] {
            XCTAssertGreaterThan(try drawn(whole(side, of: session).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800,
                                 "\(side), whole")
        }
        // The realm's contests once the hunt's first round is over: Ada's
        // first place, its laurel to claim.
        let over = 1_000 + 4 * 86_400.0
        XCTAssertNotNil(session.world.trials[1].flatMap { session.world.laurelToClaim(of: $0, day: session.world.today(at: over)) })
        XCTAssertGreaterThan(try drawn(whole(.realm, of: session, at: over).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800,
                             "the realm, a laurel to claim")
        XCTAssertEqual(try drawn(LiveTaskChip(session: empty), width: 420, height: 70), 0, "No task set, nothing shown")
        XCTAssertEqual(LiveTroops.counts(LiveTroopLine(kind: 1, tier: 1, name: "Spearmen", ready: 1_040, wounded: 6, out: 20)), "1,040 ready, 6 wounded, 20 out")
        XCTAssertEqual(LiveTroops.counts(LiveTroopLine(kind: 1, tier: 1, name: "Spearmen", ready: 0, wounded: 0, out: 0)), "0 ready")

        // The whole screen while the realm is being reached, when it can't
        // be, and while a name is wanted.
        let unopened = LiveSession(line: StandInLine())
        XCTAssertGreaterThan(try drawn(LiveGameView(session: unopened), width: 900, height: 600), 80, "Reaching the realm")
        let lost = LiveSession(line: StandInLine(reachable: false))
        await lost.open()
        XCTAssertEqual(lost.phase, .lost)
        let tryAgain = try drawn(LiveGameView(session: lost), width: 900, height: 600)
        XCTAssertGreaterThan(tryAgain, 120, "The realm can't be reached, and a way to try again")
        var left = 0
        XCTAssertGreaterThan(try drawn(LiveGameView(session: lost) { left += 1 }, width: 900, height: 600, as: "live-lost.png"), tryAgain,
                             "and, entered from the launcher, a way back to it")
        XCTAssertEqual(left, 0, "Drawing leaves nothing")
        // The palette offers leaving for the launcher, last, where there is one to leave for.
        XCTAssertEqual(LivePaletteView.found("leave", in: session, at: 2_015, leaving: true).last, LivePaletteView.leaving)
        XCTAssertFalse(LivePaletteView.found("leave", in: session, at: 2_015, leaving: false).contains(LivePaletteView.leaving))
        XCTAssertFalse(LivePaletteView.found("barrow", in: session, at: 2_015, leaving: true).contains(LivePaletteView.leaving), "Only where its words are searched for")
        XCTAssertLessThanOrEqual(LivePaletteView.found("", in: session, at: 2_015, leaving: true).count, LivePaletteView.most)
        XCTAssertGreaterThan(try drawn(LiveNotice(title: "The world can't be drawn", words: "This Mac's graphics could not draw it.", button: nil) {}, width: 600, height: 200), 80)
        // The name card with what the realm said of a name refused, as a player
        // asking one sees it (not what was said of the grove above).
        session.said = "Another player has that name."
        XCTAssertGreaterThan(try drawn(LiveNameCard(session: session), width: 400, height: 260, as: "live-name.png"), 80)
        session.said = nil
        XCTAssertNil(LiveNameCard.problem("Ada"))
        XCTAssertNil(LiveNameCard.problem("  Ada   of the Lake "), "tidied as the realm tidies it")
        XCTAssertNotNil(LiveNameCard.problem("Al"))
        XCTAssertNotNil(LiveNameCard.problem(String(repeating: "a", count: 17)))
        XCTAssertNil(LiveNameCard.problem("Надя 2"))
        XCTAssertNil(LiveNameCard.problem("O'Neil-9"))
        XCTAssertNil(LiveNameCard.problem("Ada\t\n of the Mere"))
        XCTAssertNotNil(LiveNameCard.problem("-Ada"))
        XCTAssertNotNil(LiveNameCard.problem("Ada'"))
        XCTAssertNotNil(LiveNameCard.problem("A🌙a"))
        XCTAssertNotNil(LiveNameCard.problem("A.d.a"))
        line.setReconnecting(true)
        session.refresh()
        XCTAssertTrue(session.reconnecting)
        XCTAssertGreaterThan(try drawn(LiveGameView(session: session), width: 900, height: 600), 80)
        line.setReconnecting(false)
        session.refresh()
        XCTAssertFalse(session.reconnecting)
        XCTAssertTrue(line.asked.isEmpty, "Drawing asks the realm nothing")
    }

    /// What the other tests' realms never come to, drawn and kept: a
    /// newcomer in no alliance with an Embassy built, offered the realm's
    /// alliances and the founding of her own; a Barracks training and a
    /// study under way, each with how far it has come; a commander, free,
    /// keeping the city; in an alliance, its Moonspire's next stage and a
    /// topic it learns rising, and a rally her own army is in; and more
    /// armies marching on her city than the warning lists.
    func testWhatTheOtherRealmsNeverComeToIsDrawn() async throws {
        var newcomer = rows()
        newcomer["member"]?.removeAll { $0.first == n(1) }
        newcomer["my_buildings"]?.append([n(32), n(7), n(15), n(1)])
        newcomer["my_jobs"]?.append(contentsOf: [[n(6), n(7), n(LiveJob.train), n(24), n(1), n(120), n(2_000), n(2_100), n(11)],
                                                 [n(7), n(7), n(LiveJob.study), n(1), n(3), n(0), n(2_000), n(2_200), n(12)]])
        newcomer["my_lore"]?.append([n(7 << 8 | 8), n(7), n(8), n(3)])
        newcomer["my_prisoners"] = []
        let (fresh, line) = await playing(newcomer)
        let world = fresh.world
        XCTAssertNil(world.myMembership)
        XCTAssertNil(world.foundingBlock, "An Embassy built and in no alliance: she may found her own")
        XCTAssertEqual(world.allianceLines().map(\.alliance.tag), ["WRD", "MERE"], "the larger first")
        XCTAssertEqual(world.allianceLines().map(\.offer), ["Join", "Ask to join"], "the Wardens open to anyone, the Keepers by asking")
        XCTAssertEqual(world.allianceLines().map(\.why), [nil, nil])
        XCTAssertGreaterThan(try drawn(LiveSidePanel(session: fresh, seconds: 2_015, panel: .alliance) {}, width: 340, height: 700,
                                       as: "live-alliance-newcomer.png"), 800)
        _ = try drawn(whole(.alliance, of: fresh).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600)

        let barracks = try XCTUnwrap(world.trainLines(at: 2_015).first { $0.building.id == 24 })
        XCTAssertEqual(barracks.job?.amount, 120, "its batch under way")
        let studies = world.studyLines(at: 2_015)
        XCTAssertEqual(studies.first { $0.topic == 1 }?.job?.level, 3, "Tillage being studied to its third level")
        let spearcraft = try XCTUnwrap(studies.first { $0.topic == 8 })
        XCTAssertEqual(spearcraft.level, 3)
        XCTAssertNil(spearcraft.next, "Spearcraft learnt as far as it goes")
        XCTAssertEqual(world.keeper, 11)
        XCTAssertNil(world.held(11), "Corwen free, and keeping the city")
        let underWay = VStack(alignment: .leading, spacing: 12) {
            LiveTroops(session: fresh, seconds: 2_015)
            LiveStudies(session: fresh, seconds: 2_015)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(NullmereKit.Palette.panel)
        XCTAssertGreaterThan(try drawn(underWay, width: LiveSidePanel.width, height: 900, as: "live-under-way.png"), 800)
        XCTAssertGreaterThan(try drawn(whole(.troops, of: fresh).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800)

        // A city with no soldiers at all, none out either.
        var soldierless = LiveSample.rows()
        soldierless["my_squads"] = []
        let (bare, _) = await playing(soldierless)
        XCTAssertTrue(bare.world.troopLines().isEmpty)
        XCTAssertGreaterThan(try drawn(LiveTroops(session: bare, seconds: 2_015).frame(maxWidth: .infinity, alignment: .topLeading),
                                       width: LiveSidePanel.width, height: 200), 80)

        // In her alliance: the Moonspire's next stage and a topic rising, her army mustered for Bryn's rally.
        var allied = rows()
        allied["spire"] = [[n(5), .string("Keepers of the Mere"), n(1), n(1), n(3_000), n(0), n(40_000), n(30_000), n(20_000), n(0)]]
        allied["learning"] = [[n(5 << 8 | 1), n(5), n(1), n(1), n(9_000), n(0), n(60_000), n(0), n(0)]]
        allied["my_musters"] = [[n(3), n(6), n(1), .bool(false)]]
        let (rallied, _) = await playing(allied)
        XCTAssertEqual(rallied.world.myRally?.id, 6, "her army mustered for Bryn's rally")
        XCTAssertGreaterThan(try drawn(whole(.alliance, of: rallied).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800)

        // Four armies marching on her city: three told, and how many more.
        var besieged = LiveSample.rows()
        for (index, arrives) in [2_100, 2_160, 2_220, 2_280].enumerated() {
            besieged["march"]?.append([n(21 + index), n(2), n(8), n(LiveMarch.attack), n(LiveMarch.going), n(Int(LiveHex(q: 14, r: -4).packed)),
                                       n(Int(LiveHex(q: 10, r: -4).packed)), n(7), n(2_000), n(arrives), n(300), .string(""), n(4)])
        }
        let (under, _) = await playing(besieged)
        XCTAssertEqual(under.world.threats(at: 2_015).count, 4)
        let three = try drawn(LiveThreats(session: under, seconds: 2_015), width: 600, height: 240)
        XCTAssertGreaterThan(three, 300, "three told, and one more")
        var panel: LiveGameView.Panel?
        let binding = Binding(get: { panel }, set: { panel = $0 })
        XCTAssertGreaterThan(try drawn(LiveHUD(session: under, panel: binding, palette: .constant(false)), width: 1280, height: 800), three,
                             "the warning over the world with the rest")
        XCTAssertTrue(line.asked.isEmpty, "Drawing asks the realm nothing")

        // A task not yet done offers Go, which opens the House at its buildings.
        var tasked = LiveSample.rows()
        tasked["task"] = [[n(1), n(LiveTask.keep), n(5), n(0), .string("Raise your Keep to level 5."), n(1_000), n(1_000), n(0), n(0)]]
        tasked["my_progress"] = [[n(1), n(1)]]
        let (going, goingLine) = await playing(tasked)
        XCTAssertEqual(going.taskWay?.act, .open("city"))
        var opened: LiveGameView.Panel?
        let opens = Binding(get: { opened }, set: { opened = $0 })
        defer { PressableButtons.isListening = false }
        PressableButtons.isListening = true
        XCTAssertGreaterThan(try drawn(LiveTaskChip(session: going, panel: opens), width: 420, height: 70, as: "live-task-go.png"), 60)
        // Noted by its full name: where it goes.
        XCTAssertTrue(PressableButtons.press("Go to your buildings"), "Go drawn, and pressable: \(PressableButtons.actions.keys.sorted())")
        XCTAssertFalse(PressableButtons.press("Claim what the task gives"), "and no Claim beside it")
        for _ in 0..<20 { await Task.yield() }
        spin(0.05)
        XCTAssertEqual(opened, .city)
        XCTAssertTrue(goingLine.asked.isEmpty, "Going asks the realm nothing")
    }

    func testTheRealmsMapLivesInAWindowAndAnswersThePointer() async throws {
        guard WorldMetalView.systemDevice != nil else { throw XCTSkip("No Metal device available") }
        let (session, _) = await playing()
        let size = NSSize(width: 1000, height: 700)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: LiveGameView(session: session).frame(width: size.width, height: size.height))
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        spin(1.5)

        let map = try XCTUnwrap(find(WorldMetalView.self, in: host), "The Metal view is in the window")
        // Its renderer made as the world's shader compiles, and a frame drawn by
        // it. Waited for by suspending, not by spinning the run loop: the
        // compile hands its renderer back on the main queue, which a test
        // running on the main actor holds while it spins.
        for _ in 0..<200 where map.renderer == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertNotNil(map.renderer, "the world's renderer is made")
        map.draw(map.bounds)
        XCTAssertEqual(map.radius, LiveSession.reach)
        XCTAssertNotNil(map.relief)
        // The whole palette, every player's sigil and every alliance's, its colours round again.
        XCTAssertEqual(map.houseColours.count, LiveSession.palette.count)
        XCTAssertEqual(map.houseColours.prefix(LiveSession.colours.count).map { $0 }, LiveSession.colours)
        XCTAssertEqual(map.camera, session.camera)
        map.draw(map.bounds)

        // A click at the window's middle chooses what the camera is over:
        // her own city, at the window's heart.
        let centre = NSPoint(x: map.bounds.midX, y: map.bounds.midY)
        func event(_ type: NSEvent.EventType, at point: NSPoint) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: map.convert(point, to: nil), modifierFlags: [], timestamp: 0,
                               windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        }
        map.mouseDown(with: event(.leftMouseDown, at: centre))
        map.mouseUp(with: event(.leftMouseUp, at: centre))
        XCTAssertEqual(session.selected, LiveHex(q: 10, r: -4))
        spin(0.3)
        XCTAssertEqual(map.selected, session.selectedLocal)

        // A drag pans: the session's camera follows the view's, and the look with it.
        let before = session.camera
        map.mouseDown(with: event(.leftMouseDown, at: centre))
        map.mouseDragged(with: event(.leftMouseDragged, at: NSPoint(x: centre.x + 120, y: centre.y + 40)))
        map.mouseUp(with: event(.leftMouseUp, at: NSPoint(x: centre.x + 120, y: centre.y + 40)))
        spin(0.3)
        XCTAssertNotEqual(session.camera, before, "The camera moved")
        XCTAssertEqual(map.camera, session.camera)

        // Turned to a place far off: another window's land is given to the view.
        session.go(to: LiveHex(q: 30, r: -4))
        spin(0.5)
        XCTAssertEqual(session.windowVersion, 2)
        XCTAssertEqual(map.camera, session.camera)
        map.draw(map.bounds)
    }

    /// Every button drawn in every part of every destination, and on the
    /// card of each kind of place chosen, pressed as a player presses it:
    /// each runs its own action, which reaches the session, and those that
    /// ask the realm something ask it.
    func testEveryButtonOfEveryPartIsPressed() async throws {
        let (session, line) = await playing()
        let askedBefore = line.asked.count
        defer { PressableButtons.isListening = false }
        var pressed: [String] = []
        func pressAll<V: View>(_ view: V, as what: String) async throws {
            PressableButtons.isListening = true
            _ = try drawn(view, width: 1512, height: 982)
            for title in PressableButtons.actions.keys.sorted() where PressableButtons.press(title) {
                pressed.append("\(what): \(title)")
            }
            PressableButtons.isListening = false
            // What each press set going, let run.
            for _ in 0..<20 { await Task.yield() }
            spin(0.05)
        }
        for place in LiveGameView.Destination.allCases {
            for part in place.panels {
                try await pressAll(LiveGameView(session: session, opening: part), as: part.title)
            }
        }
        // The palette: every command it lists, chosen.
        try await pressAll(LivePaletteView(session: session, seconds: 2_015, open: { _ in }) {}, as: "palette")
        // Her city, the grove, the barrow and Bryn's city, each chosen.
        for hex in [LiveHex(q: 10, r: -4), LiveHex(q: 12, r: -2), LiveHex(q: 8, r: -2), LiveHex(q: 14, r: -4)] {
            session.selected = hex
            try await pressAll(LiveGameView(session: session), as: "\(hex.q),\(hex.r)")
        }
        session.selected = nil
        for _ in 0..<20 { await Task.yield() }
        spin(0.2)
        print("PRESSED \(pressed.count) buttons; the realm asked \(line.asked.count - askedBefore) things: \(line.asked.dropFirst(askedBefore).joined(separator: "; "))")
        XCTAssertGreaterThan(pressed.count, 30, "\(pressed)")
        XCTAssertGreaterThan(line.asked.count - askedBefore, 5, "The presses reached the realm: \(pressed)")
    }

    /// The map moves, and is drawn, as the launcher's display settings say:
    /// its Motion, its frame rate and its resolution.
    func testTheRealmsMapKeepsTheLaunchersDisplaySettings() async throws {
        guard WorldMetalView.systemDevice != nil else { throw XCTSkip("No Metal device available") }
        let (session, _) = await playing()
        let suite = "live-display-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var display = LauncherSettings(defaults: defaults)
        display.motion = .still
        display.frameRate = .sixty
        display.quality = .balanced
        let size = NSSize(width: 800, height: 500)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: LiveGameView(session: session, display: display).frame(width: size.width, height: size.height))
        window.contentView = host
        PressableButtons.isListening = true
        defer { PressableButtons.isListening = false }
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        spin(1)

        let map = try XCTUnwrap(find(WorldMetalView.self, in: host), "The Metal view is in the window")
        XCTAssertEqual(map.motion, .still, "Still, as the launcher's Motion says")
        XCTAssertEqual(map.frameRateCap, .sixty)
        XCTAssertEqual(map.quality, .balanced)

        for _ in 0..<WorldMetalView.faultsToStepDown { map.gpuFaulted() }
        spin(0.3)
        XCTAssertEqual(map.frameRateCap, .thirty)
        XCTAssertEqual(map.quality, .efficient)

        for _ in 0..<WorldMetalView.faultsToStepDown { map.gpuFaulted() }
        spin(0.3)
        XCTAssertNil(find(WorldMetalView.self, in: host))
        XCTAssertTrue(PressableButtons.press("Retry map"))
        spin(0.3)
        let retried = try XCTUnwrap(find(WorldMetalView.self, in: host))
        XCTAssertFalse(retried === map, "Retry creates a fresh map")
        XCTAssertEqual(retried.quality, .efficient)
        XCTAssertEqual(session.phase, .playing)

        try XCTUnwrap(retried.onFailure)()
        spin(0.3)
        XCTAssertNil(find(WorldMetalView.self, in: host))
    }

    func testIncomingGoodsAndBuildingGatheringShortcut() async throws {
        var supplied = rows()
        supplied["my_stock"]?[0][2] = n(0)
        supplied["my_stock"]?[0][7] = n(0)
        supplied["march"]?[0][4] = n(LiveMarch.returning)
        supplied["march"]?.removeAll { $0.first == n(4) }
        supplied["my_hauls"] = [[n(3), n(1), n(0), n(240), n(0), n(0)]]
        supplied["site"]?[0][5] = n(0)
        let (session, line) = await playing(supplied)
        XCTAssertEqual(session.world.incomingArmyGoods, LiveGoods(timber: 240))
        XCTAssertGreaterThan(try drawn(LiveTopBar(session: session, seconds: 2_015), width: 700, height: 100), 100)

        var closed = false
        let before = line.asked
        await held(LiveBuildings(session: session, seconds: 2_015, close: { closed = true })) {
            XCTAssertTrue(PressableButtons.press("Find timber"))
        }
        XCTAssertTrue(closed)
        XCTAssertEqual(session.selected, LiveHex(q: 12, r: -2))
        guard case .site = session.selection else { return XCTFail("The gathering site should be selected") }
        XCTAssertEqual(line.asked, before, "Selecting a gathering site does not issue an order")
    }

    /// Counsel with a commander: a stand-in speaking for the model, the
    /// model missing on this Mac said plainly, and the bench's looks and
    /// deeds put forward only where they can be done.
    func testACommanderIsTakenCounselOf() async throws {
        var counselled = rows()
        counselled["my_commanders"] = [[n(11), n(1), .string("Corwen"), n(3), n(4), n(200), n(0)]]
        let (advised, _) = await playing(counselled)
        let grounded = try XCTUnwrap(advised.counsel(of: 11))
        let talk = LiveCounselSession(counsel: grounded, speaker: { asked, _ in "Look to the barrows, my lord. You asked: \(asked)" })
        talk.ask("What now?")
        for _ in 0..<100 where talk.answering {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(talk.lines.map(\.kind), [.lord, .commander])
        XCTAssertEqual(talk.lines.last?.text, "Look to the barrows, my lord. You asked: What now?")
        XCTAssertGreaterThan(try drawn(LiveCounselView(counsel: talk, session: advised), width: 320, height: 200, as: "live-counsel.png"), 100)

        // A number nothing told them is asked after once, and the answer
        // taken again; one that still stands is shown as not told; one the
        // player said is theirs to hear again.
        let corrected = LiveCounselSession(counsel: grounded, speaker: { asked, _ in
            asked.hasPrefix("You named 7319,") ? "Raise the Farm, my lord." : "Raise the Farm for 7,319 timber, my lord."
        })
        let stubborn = LiveCounselSession(counsel: grounded, speaker: { _, _ in "Raise the Farm for 7,319 timber, my lord." })
        let echoing = LiveCounselSession(counsel: grounded, speaker: { _, _ in "Then 7,319 timber it is, my lord." })
        corrected.ask("What now?")
        stubborn.ask("What now?")
        echoing.ask("I have 7319 timber.")
        for _ in 0..<100 where corrected.answering || stubborn.answering || echoing.answering {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(corrected.lines.map(\.kind), [.lord, .commander])
        XCTAssertEqual(corrected.lines.last?.text, "Raise the Farm, my lord.")
        XCTAssertEqual(stubborn.lines.map(\.kind), [.lord, .commander, .trouble])
        XCTAssertEqual(stubborn.lines.last?.text, "Corwen was not told 7319 and did not see it. Weigh it before acting on it.")
        XCTAssertEqual(echoing.lines.map(\.kind), [.lord, .commander])
        XCTAssertEqual(LiveCounselSession.recall(["7319", "40"]), "You named 7319, 40, which you were not told and did not see. Say it again, naming only numbers you were told or saw, or none.")

        let silent = LiveCounselSession(counsel: grounded, availability: { .unavailable(.deviceNotEligible) })
        silent.ask("Anything?")
        XCTAssertEqual(silent.lines.map(\.kind), [.trouble], "no model here: said so, and nothing asked")
        XCTAssertFalse(silent.answering)

        let bench = LiveCounselBench(grounded)
        let city = await bench.look(at: "the city")
        XCTAssertEqual(city, grounded.cityLook)
        let yourself = await bench.look(at: "yourself")
        XCTAssertEqual(yourself, grounded.yourselfLook)
        let none = await bench.propose("Burn the lake dry")
        XCTAssertEqual(none, "That cannot be done now. Put forward only a deed you were told can be done.")
        let taken = await bench.taken()
        XCTAssertEqual(taken.looks, ["the city", "themself"])
        XCTAssertTrue(taken.deeds.isEmpty)
    }

    /// A view held in a window while a test types into its fields and
    /// presses what it draws, as a player would; what the presses set
    /// going is let run after.
    private func held(_ view: some View, width: CGFloat? = nil, height: CGFloat = 3_600, act: () -> Void) async {
        // The side panel's width where none is given: read here, on the main
        // actor, rather than in a default argument, which is not.
        let width = width ?? LiveSidePanel.width
        PressableButtons.isListening = true
        defer { PressableButtons.isListening = false }
        let size = NSSize(width: width, height: height)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view.frame(width: width, height: height).background(Color.black))
        window.orderFrontRegardless()
        defer { window.close() }
        spin(0.3)
        act()
        for _ in 0..<20 { await Task.yield() }
        spin(0.1)
    }

    /// What can be pressed only in a state the other tests' realms are not
    /// in, pressed there: a building raised with the builder free, soldiers
    /// raised a tier, another commander taken on, an open alliance joined,
    /// a phone's code asked for; the palette's way back to the launcher;
    /// the card at the foot's buttons and Close.
    func testWhatIsPressedOnlyInSomeStatesIsPressed() async throws {
        // No work under way, a Barracks of the fifth level, Corwen alone, no phone's code.
        var free = rows()
        free["my_jobs"] = []
        free["my_buildings"] = free["my_buildings"]?.map { $0[0] == n(24) ? [n(24), n(7), n(7), n(5)] : $0 }
        free["my_commanders"] = free["my_commanders"].map { Array($0.prefix(1)) }
        free["my_link"] = []
        let (session, line) = await playing(free)
        XCTAssertNil(session.world.hireBlock(at: 2_015), "a commander may be taken on")
        await held(whole(.city, of: session).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Upgrade Keep"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        await held(whole(.troops, of: session).frame(width: LiveSidePanel.width - 28)) {
            let raise = PressableButtons.actions.keys.sorted().first { $0.hasPrefix("Raise ") && $0.hasSuffix("to tier 2") }
            XCTAssertNotNil(raise, "Among \(PressableButtons.actions.keys.sorted())")
            if let raise { XCTAssertTrue(PressableButtons.press(raise)) }
            XCTAssertTrue(PressableButtons.press("Take on another commander"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        await held(whole(.day, of: session).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Ask for a code to link a phone"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        XCTAssertTrue(line.asked.contains { $0.hasPrefix("upgrade ") }, "\(line.asked)")
        XCTAssertTrue(line.asked.contains { $0.hasPrefix("promote ") }, "\(line.asked)")
        XCTAssertTrue(line.asked.contains("hire"), "\(line.asked)")
        XCTAssertTrue(line.asked.contains("offer a link"), "\(line.asked)")

        // In no alliance: an open one joined from the list.
        var newcomer = rows()
        newcomer["member"]?.removeAll { $0.first == n(1) }
        let (joining, joiningLine) = await playing(newcomer)
        await held(whole(.alliance, of: joining).frame(width: LiveSidePanel.width - 28)) {
            let join = PressableButtons.actions.keys.sorted().first { $0.hasSuffix(": Wardens") }
            XCTAssertNotNil(join, "Among \(PressableButtons.actions.keys.sorted())")
            if let join { XCTAssertTrue(PressableButtons.press(join)) }
        }
        XCTAssertEqual(joiningLine.asked.last, "join alliance 6")

        // The palette, given the way back, offers it when asked for, and takes it.
        var left = false
        await held(LivePaletteView(session: session, seconds: 2_015, open: { _ in }, leave: { left = true }) {}, width: 420, height: 320) {
            XCTAssertTrue(PressableButtons.type("launcher", into: "What would you do?"), "Among \(PressableButtons.fields.keys.sorted())")
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Do: \(LivePaletteView.leaving.title)"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        XCTAssertTrue(left, "the launcher, gone back to")

        // The card at the foot: its own city's Buildings opens them, and Close lets it go.
        var panel: LiveGameView.Panel?
        let binding = Binding(get: { panel }, set: { panel = $0 })
        session.selected = LiveHex(q: 10, r: -4)
        let home = session.card(for: try XCTUnwrap(session.selection))
        await held(LiveCardView(session: session, card: home, panel: binding), width: 640, height: 120) {
            XCTAssertTrue(PressableButtons.press("Buildings"), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.press("Close"))
        }
        XCTAssertEqual(panel, .city)
        XCTAssertNil(session.selected)

        // The map view as made with nothing but its session: full motion, sixty frames, native resolution.
        let plain = LiveMapView(session: session, onFailure: {})
        XCTAssertEqual(plain.motion, .full)
        XCTAssertEqual(plain.frameRate, .sixty)
        XCTAssertEqual(plain.quality, .native)
    }

    /// What a player types and sends, typed and sent as they would in a
    /// window: an alliance founded, words said to the realm, a letter
    /// written to one chosen and to the alliance, a question put to a
    /// commander, and the realm left by their own name.
    func testWhatIsTypedIsSentAsAPlayerSendsIt() async throws {
        // In no alliance, with an Embassy: one founded by its name and tag.
        var newcomer = rows()
        newcomer["member"]?.removeAll { $0.first == n(1) }
        newcomer["my_buildings"]?.append([n(32), n(7), n(15), n(1)])
        let (fresh, freshLine) = await playing(newcomer)
        await held(whole(.alliance, of: fresh).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.type("Keepers of the Lake", into: "Its name"), "Among \(PressableButtons.fields.keys.sorted())")
            XCTAssertTrue(PressableButtons.type("LAKE", into: "Tag"))
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Send: Tag"))
        }
        XCTAssertEqual(freshLine.asked.last, "found Keepers of the Lake [LAKE]")

        // Words to the realm; a letter to Bryn, chosen, and one to the alliance.
        let (session, line) = await playing()
        await held(whole(.chat, of: session).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.type("Well met", into: "Say to the realm"), "Among \(PressableButtons.fields.keys.sorted())")
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Send: Say to the realm"))
        }
        XCTAssertEqual(line.asked.last, "say to all: Well met")
        await held(whole(.reports, of: session).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Write to: Bryn"), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.type("Well met, Bryn", into: "A letter"))
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Send: A letter"))
            XCTAssertTrue(PressableButtons.type("To the gates at dusk", into: "A letter"))
            spin(0.3)
            _ = PressableButtons.press("Send the letter to the whole alliance")
        }
        XCTAssertTrue(line.asked.contains("letter to 2: Well met, Bryn"), "\(line.asked.suffix(3))")

        // A question put to a commander, as asked in the counsel's field.
        var counselled = rows()
        counselled["my_commanders"] = [[n(11), n(1), .string("Corwen"), n(3), n(4), n(200), n(0)]]
        let (advised, _) = await playing(counselled)
        let talk = LiveCounselSession(counsel: try XCTUnwrap(advised.counsel(of: 11)), speaker: { asked, _ in "As you say: \(asked)" })
        await held(LiveCounselView(counsel: talk, session: advised), height: 400) {
            XCTAssertTrue(PressableButtons.type("What now?", into: "Ask Corwen"), "Among \(PressableButtons.fields.keys.sorted())")
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Send: Ask Corwen"))
        }
        for _ in 0..<100 where talk.answering {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(talk.lines.map(\.text), ["What now?", "As you say: What now?"])
        // Counsel opened with a commander in their part, shown there, and closed again.
        await held(whole(.troops, of: advised).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Take counsel of Corwen"), "Among \(PressableButtons.actions.keys.sorted())")
            spin(0.3)
            XCTAssertNotNil(PressableButtons.fields["Ask Corwen"], "the counsel is shown")
            XCTAssertTrue(PressableButtons.press("Close counsel with Corwen"))
            spin(0.2)
        }

        // Words in the palette that nothing answers to: said so.
        await held(LivePaletteView(session: session, seconds: 2_015, open: { _ in }) {}, width: 420, height: 320) {
            XCTAssertTrue(PressableButtons.type("no such deed at all", into: "What would you do?"), "Among \(PressableButtons.fields.keys.sorted())")
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Send: What would you do?"))
        }

        // The realm left, the player's own name typed to be sure.
        await held(whole(.day, of: session).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.type("Ada", into: "Your name, to leave"), "Among \(PressableButtons.fields.keys.sorted())")
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Send: Your name, to leave"))
        }
        XCTAssertEqual(line.asked.last, "leave the realm as Ada")
    }

    /// The panels' later states, which the sample's first day holds none
    /// of: a chest opened, a prize claimed, a summons kept, another's words
    /// reported, and a realm with no one else in it to write to.
    func testThePanelsLaterStatesAreDrawn() async throws {
        var later = rows()
        later["my_daily"] = [[n(1), n(0), n(60), n(1_200), n(0), n(1), n(0), n(1)]]
        later["my_tallies"] = [[n(5), n(1), n(1), n(0), n(120), n(1)]]
        later["ware"]?.append([n(11), .string("Summons to the Tavern"), .string("Taken to your Tavern."), n(0), n(5)])
        later["my_satchel"]?.append([n(1 << 8 | 11), n(1), n(11), n(1)])
        later["my_claims"] = [[n(1 << 32 | 1), n(1), n(1), n(2_010)]]
        // Today's welcome claimed already, the third day in a row.
        later["my_welcome"] = [[n(1), n(0), n(3)]]
        let (session, _) = await playing(later)
        XCTAssertEqual(session.world.daily?.hasOpened(1), true)
        XCTAssertTrue(session.world.milestonesToClaim.isEmpty, "the milestone reached, claimed")
        XCTAssertFalse(session.world.welcomeWaits(at: 2_015), "today's welcome, claimed")
        XCTAssertEqual(session.world.summonses, 1)
        for part in [LiveGameView.Panel.day, .realm] {
            XCTAssertGreaterThan(try drawn(whole(part, of: session).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800, "\(part)")
        }
        // Bryn's words reported, then shown as reported.
        await held(whole(.chat, of: session).frame(width: LiveSidePanel.width - 28)) {
            let report = PressableButtons.actions.keys.sorted().first { $0.hasPrefix("Report ") }
            XCTAssertNotNil(report, "Among \(PressableButtons.actions.keys.sorted())")
            if let report { PressableButtons.press(report) }
        }
        XCTAssertTrue(session.hasReported(line: 11, withinAlliance: false))
        XCTAssertGreaterThan(try drawn(whole(.chat, of: session).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 800)
        // Bryn's city chosen, her ally's: carts of goods offered beside the
        // reinforcement, drawn as the play view draws a card.
        let bryns = LiveHex(q: 14, r: -4)
        XCTAssertTrue(session.card(for: session.selection(at: bryns)).buttons.contains { $0.act == .sendGoods }, "\(session.card(for: session.selection(at: bryns)))")
        session.selected = bryns
        XCTAssertGreaterThan(try drawn(LiveGameView(session: session), width: 1512, height: 982, as: "live-ally-card.png"), 800)
        session.selected = nil
        // The grove marked by her alliance: the mark flagged over it on the
        // map, beside Bryn's city, and said on the grove's card.
        var marked = later
        marked["my_marks"] = [[n(3), n(5), n(Int(LiveHex(q: 12, r: -2).packed)), .string("Take the grove"), n(2), n(2_000)]]
        let (marking, markingLine) = await playing(marked)
        marking.go(to: LiveHex(q: 12, r: -3))
        let window = CGSize(width: 1512, height: 982)
        XCTAssertEqual(marking.markLabels(in: window).map(\.words), ["Take the grove"])
        XCTAssertGreaterThan(try drawn(LiveGameView(session: marking), width: window.width, height: window.height, as: "live-marks.png"), 800)
        marking.selected = LiveHex(q: 12, r: -2)
        XCTAssertEqual(marking.card(for: try XCTUnwrap(marking.selection)).lines.last, "Your alliance's mark: Take the grove")
        // Listed in the Alliance part: gone to, and cleared, from there.
        marking.selected = nil
        await held(whole(.alliance, of: marking).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Go to the mark: Take the grove"), "Among \(PressableButtons.actions.keys.sorted())")
            XCTAssertTrue(PressableButtons.press("Clear the mark: Take the grove"))
        }
        XCTAssertEqual(marking.selected, LiveHex(q: 12, r: -2))
        XCTAssertEqual(markingLine.asked.last, "clear mark 3")
        // Ada leads her alliance: she may clear it from the palette.
        let clear = try XCTUnwrap(marking.commands(at: 2_015).first { $0.act == .clearMark(3) })
        _ = await marking.perform(clear)
        XCTAssertEqual(markingLine.asked.last, "clear mark 3")
        // No one else in the realm: no one to write to, and that said.
        var alone = rows()
        alone["player"] = alone["player"]?.filter { $0.first == n(1) }
        let (lonely, _) = await playing(alone)
        XCTAssertTrue(lonely.world.players.values.allSatisfy { $0.id == lonely.world.me?.id })
        XCTAssertGreaterThan(try drawn(whole(.reports, of: lonely).frame(width: LiveSidePanel.width - 28), width: LiveSidePanel.width, height: 3_600), 300)
    }

    /// The commander's looks and deeds as the model takes them, through
    /// its tools: each look shown, a deed put forward as one to do; the
    /// realm renewed for the next question; and what goes wrong with the
    /// model or its stand-in said in words, never answered for it.
    func testACommandersLooksAndDeedsAreShownAndTroubleIsSaid() async throws {
        var counselled = rows()
        counselled["my_commanders"] = [[n(11), n(1), .string("Corwen"), n(3), n(4), n(200), n(0)]]
        let (advised, _) = await playing(counselled)
        let grounded = try XCTUnwrap(advised.counsel(of: 11))
        let deed = try XCTUnwrap(grounded.deeds.first, "something can be done now")
        // A stand-in for the model that looks at the armies and puts the deed forward, as the model would through its tools.
        let talk = LiveCounselSession(counsel: grounded, speaker: { _, bench in
            let look = LiveCounselLook(bench: bench)
            _ = try await look.call(arguments: try LiveCounselLook.Arguments(GeneratedContent(properties: ["at": "armies"])))
            let proposal = LiveCounselProposal(bench: bench)
            let put = try await proposal.call(arguments: try LiveCounselProposal.Arguments(GeneratedContent(properties: ["deed": deed.title])))
            return put.hasPrefix("Put to your lord") ? "Do it, my lord." : put
        })
        XCTAssertEqual(LiveCounselLook(bench: talk.bench).name, "look")
        XCTAssertEqual(LiveCounselProposal(bench: talk.bench).name, "proposeADeed")
        talk.ask("What should I do?", in: grounded)
        for _ in 0..<100 where talk.answering {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(talk.lines.map(\.kind), [.lord, .look, .commander, .deed])
        XCTAssertEqual(talk.lines[1].text, "Looked at the armies out")
        XCTAssertEqual(talk.lines[2].text, "Do it, my lord.")
        XCTAssertEqual(talk.lines[3].command, deed)
        XCTAssertEqual(talk.lines[3].text, deed.title)
        // Shown as the counsel shows them: the look, the answer, and the deed with Do it, pressed.
        await held(LiveCounselView(counsel: talk, session: advised).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Do it: \(deed.title)"), "Among \(PressableButtons.actions.keys.sorted())")
        }

        XCTAssertNil(LiveCounselSession(counsel: grounded, availability: { .available }).unavailable)

        // What each failure of the model is called.
        typealias Failure = LanguageModelSession.GenerationError
        let context = Failure.Context(debugDescription: "a test")
        XCTAssertEqual(LiveCounselSession.trouble(Failure.exceededContextWindowSize(context)), "The counsel has run too long to hold. Start it afresh.")
        XCTAssertEqual(LiveCounselSession.trouble(Failure.guardrailViolation(context)), "The commander will not speak of that. Ask another way.")
        XCTAssertEqual(LiveCounselSession.trouble(Failure.rateLimited(context)), "The commander is answering another. Ask again in a moment.")
        XCTAssertEqual(LiveCounselSession.trouble(Failure.concurrentRequests(context)), "The commander is answering another. Ask again in a moment.")
        XCTAssertEqual(LiveCounselSession.trouble(Failure.unsupportedLanguageOrLocale(context)), "The commander can't make out that language here.")
        XCTAssertEqual(LiveCounselSession.trouble(Failure.assetsUnavailable(context)), "The commander gave no counsel. Ask again in a while.")
        // And why it can't be asked, for each reason the system gives.
        XCTAssertEqual(LiveCounselSession(counsel: grounded, availability: { .unavailable(.appleIntelligenceNotEnabled) }).unavailable,
                       "Apple Intelligence is turned off in System Settings, so your commanders can't take counsel until it is turned on.")
        XCTAssertEqual(LiveCounselSession(counsel: grounded, availability: { .unavailable(.modelNotReady) }).unavailable,
                       "Apple's on-device model is still downloading or preparing. Your commanders can take counsel once it is ready.")
    }

    func testCounselDiscardsFailedProposalsAndRefreshesBeforeLooking() async throws {
        let (session, line) = await playing()
        let initial = try XCTUnwrap(session.counsel(of: 11))
        let deed = try XCTUnwrap(initial.deeds.first)
        let talk = LiveCounselSession(counsel: initial, speaker: { words, bench in
            if words == "Anything?" {
                // Tools can finish before the model fails to give an answer.
                _ = await bench.look(at: "armies")
                _ = await bench.propose(deed.title)
                throw URLError(.timedOut)
            }
            return await bench.look(at: "alliance")
        })
        talk.ask("Anything?")
        for _ in 0..<100 where talk.answering {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(talk.lines.map(\.kind), [.lord, .trouble])
        XCTAssertEqual(talk.lines.last?.text, "The commander gave no counsel. Ask again in a while.")

        // Only a question the commander accepts may change their view.
        XCTAssertTrue(initial.look(.alliance).contains("Keepers of the Mere"))
        line.change { $0["member"] = [] }
        session.refresh()
        let current = try XCTUnwrap(session.counsel(of: 11))
        talk.ask("Who stands with us?", in: current)
        talk.ask("Interrupt", in: initial)
        for _ in 0..<100 where talk.answering {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(talk.lines.map(\.kind), [.lord, .trouble, .lord, .look, .commander])
        XCTAssertEqual(talk.lines.last?.text, "Your lord is in no alliance.")
        XCTAssertTrue(line.asked.isEmpty)
    }

    /// Only scripts/check-counsel.sh (or an explicit opt-in) asks the
    /// Mac's own model. It must find a fact absent from the briefing.
    func testOnDeviceCommanderCounsel() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["NULLMERE_CHECK_COUNSEL"] == "1",
                          "Run scripts/check-counsel.sh to ask Apple's on-device model.")
        let (session, line) = await playing()
        let grounded = try XCTUnwrap(session.counsel(of: 11))
        let alliance = "Keepers of the Mere"
        let question = "Look at my alliance. What is its full name? Answer with the name alone."
        XCTAssertFalse((grounded.instructions + grounded.briefing + question).contains(alliance))
        XCTAssertTrue(grounded.look(.alliance).contains(alliance))

        let talk = LiveCounselSession(counsel: grounded)
        if let reason = talk.unavailable { return XCTFail(reason) }
        talk.ask(question, in: grounded)
        let deadline = ContinuousClock.now + .seconds(90)
        while talk.answering {
            guard ContinuousClock.now < deadline else { return XCTFail("No answer from the on-device model within 90 seconds.") }
            try await Task.sleep(for: .milliseconds(100))
        }
        for entry in talk.lines {
            print("Counsel \(entry.kind): \(String(reflecting: entry.text))")
        }
        if let trouble = talk.lines.first(where: { $0.kind == .trouble }) { return XCTFail(trouble.text) }
        XCTAssertEqual(talk.lines.first?.kind, .lord)
        XCTAssertTrue(talk.lines.contains { $0.kind == .look && $0.text == "Looked at the alliance" }, "The model must consult the alliance tool.")
        let reply = try XCTUnwrap(talk.lines.first { $0.kind == .commander })
        XCTAssertTrue(reply.text.localizedCaseInsensitiveContains(alliance), "Expected the alliance's full name in the answer.")
        XCTAssertFalse(talk.lines.contains { $0.kind == .deed }, "The question asks for a name only.")
        XCTAssertTrue(line.asked.isEmpty, "Counsel must never act on the realm.")
    }

    func testRallyMemberCanWithdrawFromAllianceWhenTheTargetIsGone() async {
        var rallied = rows()
        rallied["barrow"] = []
        rallied["march"]?[0][3] = n(LiveMarch.rally)
        rallied["march"]?[0][4] = n(LiveMarch.mustering)
        rallied["march"]?[0][6] = n(Int(LiveHex(q: 8, r: -2).packed))
        rallied["my_musters"] = [[n(3), n(6), n(1), .bool(false)]]
        let (session, line) = await playing(rallied)
        XCTAssertEqual(session.world.formingRallyArmy?.id, 3)
        await held(whole(.alliance, of: session).frame(width: LiveSidePanel.width - 28)) {
            XCTAssertTrue(PressableButtons.press("Leave rally"))
        }
        XCTAssertEqual(line.asked, ["recall 3"])
    }

    func testADebugRunIsShownIntoTheRebuiltRealm() async throws {
        // Named by the environment, or not at all.
        XCTAssertNil(OnlineShell.session(in: [:]))
        XCTAssertNil(OnlineShell.session(in: ["NULLMERE_REBUILT_REALM": "nowhere at all"]))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("nullmere-rebuilt-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: file) }
        // A realm no one answers at: the session is made, and says it can't be reached.
        let named = try XCTUnwrap(OnlineShell.session(in: ["NULLMERE_REBUILT_REALM": "http://127.0.0.1:9/nullmere-rebuilt", "NULLMERE_IDENTITY_FILE": file.path]))
        XCTAssertEqual(named.phase, .opening)
        await named.open()
        XCTAssertEqual(named.phase, .lost)
        // Lost, the play view says so, and Try again opens the realm afresh.
        PressableButtons.isListening = true
        _ = try drawn(LiveGameView(session: named), width: 800, height: 500)
        XCTAssertTrue(PressableButtons.press("Try again"), "Among \(PressableButtons.actions.keys.sorted())")
        PressableButtons.isListening = false
        for _ in 0..<20 { await Task.yield() }
        XCTAssertNotNil(OnlineShell.session(in: ["NULLMERE_REBUILT_REALM": "http://127.0.0.1:9/nullmere-rebuilt"]), "Kept in the keychain where no file is named")

        // The smoke test's rehearsal: a name given where one is wanted,
        // then what it asks to be shown.
        var unnamed = LiveSample.rows()
        unnamed["me"] = nil
        unnamed["my_city"] = nil
        let line = StandInLine(rows: unnamed)
        let joining = LiveSession(line: line) { 2_015 }
        await joining.open()
        XCTAssertEqual(joining.phase, .naming)
        // A name typed on the card and the city founded under it, as a player founds it.
        await held(LiveGameView(session: joining), width: 900, height: 600) {
            XCTAssertTrue(PressableButtons.type("Ilsen", into: "Your name in the realm"), "Among \(PressableButtons.fields.keys.sorted())")
            spin(0.3)
            XCTAssertTrue(PressableButtons.press("Found your city"), "Among \(PressableButtons.actions.keys.sorted())")
        }
        XCTAssertEqual(line.asked, ["join Ilsen"])
        line.clear()
        var shown: [LiveGameView.Panel] = []
        await LiveGameView.rehearse(joining, ["NULLMERE_REBUILT_NAME": "Ilsen", "NULLMERE_REBUILT_SHOW": "city"], patience: 1) { shown.append($0) }
        XCTAssertEqual(line.asked, ["join Ilsen"])
        XCTAssertTrue(shown.isEmpty, "Nothing to show of a city not yet founded")

        let (session, played) = await playing()
        await LiveGameView.rehearse(session, [:]) { shown.append($0) }
        XCTAssertNil(session.selected)
        for what in ["city", "troops", "reports", "rankings", "nothing at all"] {
            await LiveGameView.rehearse(session, ["NULLMERE_REBUILT_NAME": "Ilsen", "NULLMERE_REBUILT_SHOW": what]) { shown.append($0) }
        }
        XCTAssertEqual(shown, [.city, .troops, .reports, .rankings])
        XCTAssertEqual(session.selected, LiveHex(q: 10, r: -4))
        await LiveGameView.rehearse(session, ["NULLMERE_REBUILT_SHOW": "barrow"]) { shown.append($0) }
        XCTAssertEqual(session.selected, LiveHex(q: 8, r: -2), "The nearest barrow, chosen")
        await LiveGameView.rehearse(session, ["NULLMERE_REBUILT_SHOW": "site"]) { shown.append($0) }
        XCTAssertEqual(session.selected, LiveHex(q: 12, r: -2), "The nearest site")
        XCTAssertTrue(played.asked.isEmpty, "A player already in the realm is not asked to join")
    }
}
