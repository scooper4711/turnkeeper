import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: what the seats come to")
struct SeatsDifficultyTests {
    @Test("Challenge points name the band they pick, which is the one the Encounters mark from points")
    func challengePoints() {
        var fixture = LevelsFixture(.pathfinder)
        fixture.type("1–4")
        fixture.seat([3, 3, 4])
        let line = fixture.library.seatsDifficulty(of: fixture.session)
        #expect(line == SeatsDifficulty(title: "Challenge points", text: "14 CP · 14–15 CP"))
        #expect(fixture.library.preselectedDifficulty(of: fixture.session) == "14–15 CP")
    }

    @Test("A Table Buddy is named with its level, as on a party's page")
    func tableBuddy() {
        var fixture = LevelsFixture(.pathfinder)
        fixture.type("1–4")
        fixture.seat([3, 3])
        fixture.library.seatTableBuddy("ezren", from: FakePregens(), in: &fixture.session)
        #expect(fixture.library.seatsDifficulty(of: fixture.session)?.text == "12 CP (Ezren at level 3) · 12–13 CP")
    }

    @Test("The line follows the seats as people sit down and leave")
    func followsSeats() {
        var fixture = LevelsFixture(.pathfinder)
        fixture.type("1–4")
        fixture.seat([4, 4, 4, 4])
        #expect(fixture.library.seatsDifficulty(of: fixture.session)?.text == "24 CP · 16–18 CP (nearest)")
        fixture.session.seats.removeLast(2)
        fixture.library.save(fixture.session)
        #expect(fixture.library.seatsDifficulty(of: fixture.session)?.text == "12 CP · 12–13 CP")
    }

    @Test("Points below every band point to the lowest, and the line says it is the nearest")
    func belowEveryBand() {
        var fixture = LevelsFixture(.pathfinder)
        fixture.type("1–4")
        fixture.seat([1, 1])
        #expect(fixture.library.seatsDifficulty(of: fixture.session)?.text == "4 CP · 8–9 CP (nearest)")
    }

    @Test("Easier, Base and Harder give the party points and the difficulty, in either game")
    func easierBaseHarder() {
        var starfinder = LevelsFixture(.starfinder, labels: VariantScheme.easierBaseHarder.labels)
        starfinder.type("1–2")
        starfinder.seat([1, 2, 2, 2])
        #expect(starfinder.library.seatsDifficulty(of: starfinder.session)
                == SeatsDifficulty(title: "Party points", text: "11 points · Base"))
        var pathfinder = LevelsFixture(.pathfinder, labels: VariantScheme.easierBaseHarder.labels)
        pathfinder.type("3–6")
        pathfinder.seat([3, 3, 3, 3])
        #expect(pathfinder.library.seatsDifficulty(of: pathfinder.session)?.text == "8 points · Easier")
    }

    @Test("Levels assumed for a scenario without typed ones are named on the line, as the Table Buddy note does")
    func assumedLevels() {
        var pathfinder = LevelsFixture(.pathfinder)
        pathfinder.seat([3, 3, 4])
        #expect(pathfinder.library.seatsDifficulty(of: pathfinder.session)?.text
                == "14 CP · 14–15 CP · assumed levels 1–4")
        var starfinder = LevelsFixture(.starfinder, labels: VariantScheme.easierBaseHarder.labels)
        starfinder.seat([1, 2, 2, 2])
        #expect(starfinder.library.seatsDifficulty(of: starfinder.session)?.text
                == "11 points · Base · assumed levels 1–2")
    }

    @Test("Nothing shows for one version, an empty table or a deleted scenario")
    func nothing() {
        var single = LevelsFixture(.pathfinder, labels: VariantScheme.single.labels)
        single.seat([3, 3])
        #expect(single.library.seatsDifficulty(of: single.session) == nil)
        var empty = LevelsFixture(.pathfinder)
        #expect(empty.library.seatsDifficulty(of: empty.session) == nil)
        empty.seat([3])
        empty.scenario.deletedAt = Date()
        empty.library.save(empty.scenario)
        #expect(empty.library.seatsDifficulty(of: empty.session) == nil)
    }
}
