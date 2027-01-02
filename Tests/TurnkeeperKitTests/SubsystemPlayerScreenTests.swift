import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("What the players see of a subsystem")
struct SubsystemPlayerScreenTests {
    @Test("The round, and the players at the table with who has acted, without player names")
    func players() {
        var run = subsystemRun()
        run.participants[3].isAway = true
        run = SubsystemAdvancer.record(TurnRequest(.check(.success), by: run.participants[0].id), in: run).run
        let screen = run.playerScreen
        #expect(screen.round == 1 && screen.roundLimit == 3 && screen.kind == .victoryPoints)
        #expect(screen.players.map(\.name) == ["Valeros", "Kyra", "Ezren"])
        #expect(screen.players.map(\.hasActed) == [true, false, false])
        #expect(!String(describing: screen).contains("Sam"))
    }

    @Test("The round's title keeps the count and the length apart, and says when the run has not begun")
    func roundTitle() {
        var plan = victoryPointPlan()
        plan.roundLength = "10 minutes"
        let begun = subsystemRun(plan).playerScreen.roundTitle
        #expect(begun.count == "Round 1 of 3" && begun.length == "10 minutes each")
        let waiting = subsystemRun(plan, begun: false).playerScreen.roundTitle
        #expect(waiting.count == "Not begun" && waiting.length.isEmpty)
    }

    @Test("Totals the GM shows, with their gauges but not their thresholds")
    func totals() throws {
        var run = subsystemRun()
        run.plan.tracks.append(PointTrack(role: .opposition, name: "Rival", endPoint: 5))
        run.plan.tracks[1].isShownToPlayers = false
        run.add(2, at: .track(run.plan.tracks[0].id))
        let total = try #require(run.playerScreen.totals.first)
        #expect(run.playerScreen.totals.count == 1)
        #expect(total.name == "Victory Points" && total.value == 2)
        #expect(total.gauge == PointGauge(points: 2, total: 5))
    }

    @Test("Only revealed obstacles, with their checks; DCs only when the GM shows them")
    func items() throws {
        var run = subsystemRun()
        run.revealed = [run.plan.targets[1].id]
        run.plan.targets[1].gmNotes = "The sergeant takes bribes"
        run.plan.targets[1].level = 2
        let item = try #require(run.playerScreen.items.first)
        #expect(run.playerScreen.items.count == 1)
        #expect(item.name == "Guards" && item.label == "Level 2")
        #expect(item.lines == ["DC 18 Diplomacy", "DC 20 Intimidation"])
        #expect(!String(describing: run.playerScreen).contains("bribes"))
        run.plan.showsDCsToPlayers = false
        #expect(run.playerScreen.items.first?.lines == ["Diplomacy", "Intimidation"])
    }

    @Test("Hidden DCs stay hidden in a line the parser kept whole", arguments: [
        ("Thievery DC 20 or Athletics DC 15", "Thievery or Athletics"),
        ("Athletics (DC 15) to climb; Thievery to pick the lock", "Athletics to climb; Thievery to pick the lock"),
        ("hard or very hard Athletics", "hard or very hard Athletics")
    ])
    func hiddenDCsInAWholeLine(line: String, shown: String) {
        var run = subsystemRun()
        run.plan.targets[0].checks = CheckOptionParser.options(from: line)
        #expect(run.playerScreen.items.first?.lines == [line])
        run.plan.showsDCsToPlayers = false
        #expect(run.playerScreen.items.first?.lines == [shown])
    }

    @Test("An NPC's Influence skills show only once discovered")
    func influenceSkills() {
        var run = subsystemRun(SubsystemPlan.starting(.influence))
        var landlord = SubsystemTarget(name: "Landlord")
        landlord.npc = NPCDetails()
        landlord.checks = [CheckOption(skills: "Diplomacy", dc: 18), CheckOption(skills: "Society", dc: 16)]
        run.plan.targets = [landlord]
        run.revealed = [landlord.id]
        #expect(run.playerScreen.items.first?.lines == [])
        run.revealed.append(landlord.checks[1].id)
        #expect(run.playerScreen.items.first?.lines == ["DC 16 Society"])
    }

    @Test("An obstacle's gauge shows only when the GM shows points, and never its marks")
    func itemGauges() {
        var run = subsystemRun()
        run.plan.targets[0].goal = 3
        run.add(1, at: .target(run.plan.targets[0].id))
        run.resolved = [run.plan.targets[1].id]
        #expect(run.playerScreen.items.map(\.gauge) == [PointGauge(points: 1, total: 3), nil])
        #expect(run.playerScreen.items.map(\.isDone) == [false, true])
        run.plan.showsPointsToPlayers = false
        #expect(run.playerScreen.items.allSatisfy { $0.gauge == nil })
    }
}
