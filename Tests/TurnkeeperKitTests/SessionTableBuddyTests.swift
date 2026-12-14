import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// An event's game and its scenario's difficulties.
private struct BuddySetting {
    var game = Game.pathfinder
    var scheme = VariantScheme.challengePointsLowTier

    static let challengePoints = BuddySetting()
    static let starfinder = BuddySetting(game: .starfinder, scheme: .easierBaseHarder)
    static let pathfinderEasierBaseHarder = BuddySetting(scheme: .easierBaseHarder)
    static let oneVersion = BuddySetting(scheme: .single)
}

/// A session of a scenario with these levels, in an event of this setting (Pathfinder with Challenge Points unless
/// told), with new players seated at these levels.
private struct BuddyFixture {
    var library = Library()
    var session: OrgPlaySession

    init(levelRange: String, _ setting: BuddySetting = .challengePoints, players levels: [Int]) {
        let campaign = Campaign(name: "Society", game: setting.game)
        library.save(campaign)
        var scenario = Scenario(campaignID: campaign.id, name: "#7-22", variantLabels: setting.scheme.labels)
        scenario.levelRange = levelRange
        library.save(scenario)
        session = OrgPlaySession(campaignID: campaign.id, scenarioID: scenario.id, day: "2026-12-10")
        library.save(session)
        for (index, level) in levels.enumerated() {
            library.seat(NewPlayer(name: "A. Player \(index + 1)", characterName: "PC \(index + 1)", level: level),
                         in: &session)
        }
    }

    var level: Int? { library.tableBuddyLevel(for: session) }

    @discardableResult
    mutating func seatEzren() -> Seat? {
        library.seatTableBuddy("ezren", from: FakePregens(), in: &session)
    }

    func offer(for seat: Seat) -> Int? {
        let seated = session.seats.first { $0.id == seat.id } ?? seat
        return library.tableBuddyLevelOffer(for: seated, in: session, from: FakePregens())
    }

    mutating func removePlayer(at index: Int) {
        session.seats.remove(at: index)
        library.save(session)
    }
}

@Suite("Org Play sessions: Table Buddy seats")
struct SessionTableBuddyTests {
    @Test("Three players at levels 1–2 in a 1–4 scenario get a level 1 Table Buddy, seated with no person")
    func threeLowPlayers() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [1, 2, 2])
        #expect(fixture.level == 1)
        let added = fixture.seatEzren()
        let seat = try #require(added)
        #expect(seat.isTableBuddy && seat.pregenKey == "ezren" && seat.characterName == "Ezren" && seat.level == 1)
        #expect(seat.playerID == seat.id && seat.characterID == seat.id && seat.guideLevel == 1)
        #expect(fixture.library.orgPlayPlayers.count == 3)
        #expect(fixture.library.orgPlaySessions.first?.seats.last == seat)
        #expect(fixture.library.seatedCharacter(seat) == nil)
    }

    @Test("Two players at 12 CP in a 1–4 scenario get level 3; a Table Buddy doesn't count as a player")
    func twoStrongPlayers() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [4, 4])
        #expect(fixture.level == 3)
        let added = fixture.seatEzren()
        try #require(added != nil)
        #expect(fixture.level == 3)
    }

    @Test("Four players still get the Guide's level, from its nearest row")
    func fourPlayers() {
        #expect(BuddyFixture(levelRange: "1–4", players: [1, 1, 1, 1]).level == 1)
        #expect(BuddyFixture(levelRange: "1–4", players: [4, 4, 4, 4]).level == 3)
    }

    @Test("With Challenge Points the chart allows none from level 7 up, so none is seated")
    func highLevel() {
        var fixture = BuddyFixture(levelRange: "7–10", players: [7, 8])
        #expect(fixture.level == nil)
        #expect(fixture.library.tableBuddyRuling(for: fixture.session) == .noneForChallengePoints)
        let added = fixture.seatEzren()
        #expect(added == nil && fixture.session.seats.count == 2)
    }

    @Test("Easier, Base and Harder, in either game, take the pregen level at or just below the minimum level",
          arguments: [(2, 1), (3, 3), (4, 3), (5, 5), (6, 5), (7, 7), (8, nil), (11, nil)] as [(Int, Int?)])
    func easierBaseHarder(minimum: Int, expected: Int?) {
        let range = "\(minimum)–\(minimum + 3)"
        let players = [minimum + 1, minimum + 1]
        for setting in [BuddySetting.starfinder, .pathfinderEasierBaseHarder] {
            #expect(BuddyFixture(levelRange: range, setting, players: players).level == expected)
        }
    }

    @Test("One version follows Table Size Scaling too: the pregen level at or below the minimum, none from 8 up")
    func oneVersion() {
        #expect(BuddyFixture(levelRange: "3–6", .oneVersion, players: [6, 6]).level == 3)
        #expect(BuddyFixture(levelRange: "8–11", .oneVersion, players: [8]).level == nil)
        let ruling = BuddyFixture(levelRange: "8–11", .oneVersion, players: [8])
        #expect(ruling.library.tableBuddyRuling(for: ruling.session) == .noneFromLevel8)
    }

    @Test("Without typed levels a Society scenario is read at 1–4 in Pathfinder and 1–2 in Starfinder")
    func assumedLevels() {
        // Two PCs at 12 CP from level 1: the chart's level 3.
        #expect(BuddyFixture(levelRange: "", players: [4, 4]).level == 3)
        #expect(BuddyFixture(levelRange: "", .starfinder, players: [2, 2]).level == 1)
        let fixture = BuddyFixture(levelRange: "", players: [])
        #expect(fixture.level == 1 && fixture.library.scenarios[0].levelRange.isEmpty)
    }

    @Test("Outside Society play a scenario without levels gets the level most players play at, else 1")
    func noLevelsOutsideSociety() throws {
        var fixture = BuddyFixture(levelRange: "", players: [4, 4, 5])
        var campaign = try #require(fixture.library.campaigns.first)
        campaign.isSociety = false
        fixture.library.save(campaign)
        #expect(fixture.library.tableBuddyRuling(for: fixture.session) == .tableLevel(4))
        fixture.session.seats.removeAll()
        #expect(fixture.level == 1)
    }

    @Test("A pregen without the wanted level plays at the nearest it comes at below; an unknown one isn't seated")
    func availableLevel() throws {
        var fixture = BuddyFixture(levelRange: "7–10", .pathfinderEasierBaseHarder, players: [8, 8])
        #expect(fixture.level == 7)
        let added = fixture.seatEzren()
        #expect(added?.level == 5)
        let valeros = fixture.library.seatTableBuddy("valeros", from: FakePregens(), in: &fixture.session)
        #expect(valeros?.level == 7)
        let nobody = fixture.library.seatTableBuddy("nobody", from: FakePregens(), in: &fixture.session)
        #expect(nobody == nil)
    }

    @Test("A change in players offers the Guide's new level, which changes nothing until the GM takes it")
    func offerAndTake() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [4, 4])
        let added = fixture.seatEzren()
        let seat = try #require(added)
        #expect(fixture.offer(for: seat) == nil)
        fixture.removePlayer(at: 0)
        #expect(fixture.offer(for: seat) == 1)
        #expect(fixture.session.seats.last?.level == 3)
        fixture.session.takeTableBuddyLevel(1, seatID: seat.id)
        #expect(fixture.session.seats.last?.level == 1 && fixture.offer(for: seat) == nil)
        fixture.library.seat(NewPlayer(name: "A. Player", characterName: "Kyra", level: 4), in: &fixture.session)
        #expect(fixture.offer(for: seat) == 3)
    }

    @Test("Keeping a Table Buddy's level stops that offer until the Guide's level changes again")
    func offerAndKeep() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [4, 4])
        let added = fixture.seatEzren()
        let seat = try #require(added)
        fixture.removePlayer(at: 0)
        fixture.session.keepTableBuddyLevel(against: 1, seatID: seat.id)
        #expect(fixture.offer(for: seat) == nil && fixture.session.seats.last?.level == 3)
        fixture.session.takeTableBuddyLevel(5, seatID: fixture.session.seats[0].id)
        #expect(fixture.session.seats[0].level == 4)
        let player = fixture.session.seats[0]
        #expect(fixture.library.tableBuddyLevelOffer(for: player, in: fixture.session, from: FakePregens()) == nil)
    }

    @Test("On the table a Table Buddy is its pregen, with the sheet at its own level, and counts for points")
    func onTheTable() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [4, 4])
        let added = fixture.seatEzren()
        let seat = try #require(added)
        fixture.session.seats[2].level = 4
        fixture.library.save(fixture.session)
        let table = fixture.library.table(for: fixture.session)
        let member = try #require(table.members.last)
        #expect(member.isTableBuddy && member.link?.characterID == "ezren" && member.sheet == nil)
        #expect(member.link?.game == .pathfinder && member.id == seat.id)
        let dressed = try #require(table.dressingTableBuddySeats(from: FakePregens()).members.last)
        #expect(dressed.level == 4 && dressed.sheet?.defenses.armorClass == 3 && dressed.maxHitPoints == 30)
        #expect(table.dressingTableBuddySeats(from: FakePregens()).members.prefix(2) == table.members.prefix(2))
        #expect(table.challengePoints(levelRange: "1–4") == ChallengePoints.total(levels: [4, 4, 4], lowestAllowed: 1))
    }

    @Test("Report to Paizo leaves a Table Buddy out")
    func notReported() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [1, 2])
        let added = fixture.seatEzren()
        try #require(added != nil)
        let draft = try #require(fixture.library.reportDraft(for: fixture.session))
        #expect(draft.players.map(\.name) == ["PC 1", "PC 2"])
    }

    @Test("A seat saved before Table Buddy seats decodes as a player's, and a Table Buddy's round-trips")
    func decoding() throws {
        var fixture = BuddyFixture(levelRange: "1–4", players: [1])
        let added = fixture.seatEzren()
        let buddy = try #require(added)
        let data = try JSONEncoder().encode(buddy)
        #expect(try JSONDecoder().decode(Seat.self, from: data) == buddy)
        var old = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["isTableBuddy", "pregenKey", "guideLevel", "experience"] { old[key] = nil }
        let seat = try JSONDecoder().decode(Seat.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(!seat.isTableBuddy && seat.pregenKey.isEmpty && seat.guideLevel == nil && seat.characterName == "Ezren")
    }
}
