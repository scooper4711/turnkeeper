import Foundation
import Testing
@testable import FightRules
@testable import TurnkeeperKit

@Suite("Chases: Chase Points, moving on, the other side's pace and the endings")
struct ChaseRulesTests {

    private func turns(_ actions: [TurnAction], in run: SubsystemRun) -> SubsystemAdvance {
        actions.enumerated().reduce(SubsystemAdvance(run: run, notices: [])) { advance, step in
            let next = chaseTurn(step.element, by: step.offset % run.participants.count, in: advance.run)
            return SubsystemAdvance(run: next.run, notices: advance.notices + next.notices)
        }
    }

    private func hints(_ notices: [SubsystemNotice]) -> [SubsystemNotice] {
        notices.filter { $0.kind == .hint }
    }

    private func points(on obstacle: Int, in run: SubsystemRun) -> Int {
        run.points(at: .target(run.plan.targets[obstacle].id))
    }

    @Test("Each degree, a turn without a check and a pass change the current obstacle's points",
          arguments: [(TurnAction.check(.criticalSuccess), 2), (.check(.success), 1), (.check(.failure), 0),
                      (.automatic(points: 2), 2), (.pass, 0)])
    func degrees(action: TurnAction, expected: Int) {
        let after = chaseTurn(action, in: chaseRun(opponent: 3)).run
        #expect(points(on: 0, in: after) == expected)
        #expect(after.turns.count == 1)
    }

    @Test("A critical failure and a pass take a point away, never below 0")
    func floor() {
        let start = chaseRun(opponent: 3)
        #expect(points(on: 0, in: turns([.check(.success), .check(.success), .check(.criticalFailure)],
                                        in: start).run) == 1)
        #expect(points(on: 0, in: turns([.check(.success), .pass], in: start).run) == 0)
        #expect(points(on: 0, in: chaseTurn(.check(.criticalFailure), in: start).run) == 0)
    }

    @Test("Overcoming moves the party on, reveals the next obstacle and drops the extra point")
    func overcoming() {
        let advance = turns([.check(.criticalSuccess), .check(.criticalSuccess)], in: chaseRun(opponent: 3))
        #expect(advance.run.partyPosition == 1)
        #expect(advance.run.resolved == [advance.run.plan.targets[0].id])
        #expect(advance.run.revealed.contains(advance.run.plan.targets[1].id))
        #expect(points(on: 1, in: advance.run) == 0)
        #expect(advance.notices.map(\.kind) == [.overcome])
        #expect(advance.notices.first?.title == "Crowded Pier overcome")
        #expect(advance.notices.first?.text == "Next: Fish Market.")
    }

    @Test("A player who hasn't acted acts against the next obstacle in the same round")
    func actingOnTheNext() {
        let after = turns([.check(.criticalSuccess), .check(.success), .check(.success)], in: chaseRun(opponent: 3)).run
        #expect(after.partyPosition == 1)
        #expect(points(on: 1, in: after) == 1)
        #expect(after.turns.last?.changes == [PointDelta(place: .target(after.plan.targets[1].id), amount: 1)])
        #expect(after.unacted.count == 1)
    }

    @Test("An obstacle without a goal is overcome with one point")
    func noGoal() {
        var start = chaseRun(opponent: 3)
        start.plan.targets[0].goal = nil
        #expect(chaseTurn(.check(.success), in: start).run.partyPosition == 1)
    }

    @Test("Begin reveals the first obstacle, and a pursued NPC side moves at once")
    func begin() {
        let chased = SubsystemAdvancer.begin(subsystemRun(chasePlan(.chaseDown), begun: false)).run
        #expect(chased.revealed == [chased.plan.targets[0].id])
        #expect(chased.opponentPosition == 2)
        let fleeing = SubsystemAdvancer.begin(subsystemRun(chasePlan(.runAway), begun: false)).run
        #expect(fleeing.opponentPosition == -1)
    }

    @Test("Before Begin, the players see no obstacle")
    func hiddenBeforeBegin() {
        #expect(subsystemRun(chasePlan(), begun: false).revealed.isEmpty)
    }

    @Test("The NPC side moves each round, or every other round where an obstacle takes it two",
          arguments: [(1, [3, 4]), (2, [2, 3])])
    func opponentPace(rounds: Int, positions: [Int]) {
        var start = chaseRun(.chaseDown, opponent: 2, escapeLead: 0)
        start.plan.targets[2].opponentRounds = rounds
        let first = SubsystemAdvancer.nextRound(start).run
        let second = SubsystemAdvancer.nextRound(first).run
        #expect([first.opponentPosition, second.opponentPosition] == positions)
    }

    @Test("A pursuing NPC side moves at the end of the round")
    func pursuersMoveLast() {
        let after = SubsystemAdvancer.nextRound(chaseRun(.runAway, party: 2, opponent: 0)).run
        #expect(after.opponentPosition == 1)
        #expect(SubsystemAdvancer.nextRound(chaseRun(.beatTheClock, party: 2, opponent: 0)).run.opponentPosition == 0)
    }

    @Test("Chase Down: reaching the quarry catches them")
    func caught() {
        let advance = turns([.check(.criticalSuccess), .check(.success)], in: chaseRun(.chaseDown, opponent: 1))
        #expect(endings(advance.notices) == [.caught])
        #expect(advance.run.ending == .caught)
    }

    @Test("Chase Down: the quarry reaching the end gets away")
    func quarryEscapes() {
        let advance = SubsystemAdvancer.nextRound(chaseRun(.chaseDown, party: 2, opponent: 3, escapeLead: 0))
        #expect(advance.run.opponentPosition == 4)
        #expect(endings(advance.notices) == [.escaped])
    }

    @Test("Run Away: the party reaching the end gets away")
    func partyEscapes() {
        let advance = turns([.check(.criticalSuccess), .check(.success)], in: chaseRun(.runAway, party: 3, opponent: 2))
        #expect(endings(advance.notices) == [.escaped])
    }

    @Test("Run Away: the pursuers reaching the party catch them")
    func partyCaught() {
        let advance = SubsystemAdvancer.nextRound(chaseRun(.runAway, party: 1, opponent: 0))
        #expect(endings(advance.notices) == [.caught])
    }

    @Test("Beat the Clock: through the last obstacle is made, the round limit is out of time")
    func beatTheClock() {
        let lastObstacle = chaseRun(.beatTheClock, party: 3, opponent: 0)
        let made = turns([.check(.criticalSuccess), .check(.success)], in: lastObstacle)
        #expect(endings(made.notices) == [.escaped])
        var clock = chaseRun(.beatTheClock, opponent: 0)
        clock.plan.roundLimit = 1
        #expect(endings(SubsystemAdvancer.nextRound(clock).notices) == [.outOfRounds])
    }

    @Test("Three rounds at one obstacle give a hint, once")
    func threeRounds() {
        var current = chaseRun(.beatTheClock, opponent: 0)
        var hinted: [Int] = []
        for round in 1...4 {
            let advance = SubsystemAdvancer.nextRound(current)
            if !hints(advance.notices).isEmpty { hinted.append(round) }
            current = advance.run
        }
        #expect(hinted == [3])
        let hint = hints(SubsystemAdvancer.nextRound(chaseRun(.beatTheClock, opponent: 0)).notices)
        #expect(hint.isEmpty)
    }

    @Test("Overcoming starts the count of rounds again")
    func countRestarts() {
        var start = chaseRun(.beatTheClock, opponent: 0)
        start.roundsAtPosition = 2
        let moved = turns([.check(.criticalSuccess), .check(.success)], in: start).run
        #expect(moved.roundsAtPosition == 0)
        #expect(hints(SubsystemAdvancer.nextRound(moved).notices).isEmpty)
    }

    @Test("The GM moves the party, which reveals where it lands, and stays on the path")
    func moveParty() {
        let start = chaseRun(.beatTheClock, opponent: 0)
        let moved = SubsystemAdvancer.moveParty(to: 2, in: start).run
        #expect(moved.partyPosition == 2 && moved.currentObstacle?.name == "Rope Bridge")
        #expect(moved.revealed.contains(moved.plan.targets[2].id))
        #expect(SubsystemAdvancer.moveParty(to: 9, in: start).run.partyPosition == 4)
        #expect(SubsystemAdvancer.moveParty(to: -2, in: start).run.partyPosition == 0)
        #expect(endings(SubsystemAdvancer.moveParty(to: 4, in: start).notices) == [.escaped])
    }

    @Test("The GM moves the NPC side back and forth, which starts its count of rounds again")
    func moveOpponent() {
        var start = chaseRun(.chaseDown, opponent: 3)
        start.opponentRoundsHere = 1
        let back = SubsystemAdvancer.moveOpponent(by: -1, in: start).run
        #expect(back.opponentPosition == 2 && back.opponentRoundsHere == 0)
        #expect(endings(SubsystemAdvancer.moveOpponent(by: -3, in: start).notices) == [.caught])
    }

    @Test("The NPC side never moves past the last obstacle")
    func opponentStaysOnThePath() {
        let start = chaseRun(.runAway, party: 3, opponent: 2)
        #expect(SubsystemAdvancer.moveOpponent(by: 5, in: start).run.opponentPosition == 4)
        var lastRound = chaseRun(.chaseDown, party: 0, opponent: 4, escapeLead: 0)
        lastRound.hasEscapedByLead = false
        #expect(SubsystemAdvancer.nextRound(SubsystemAdvancer.nextRound(lastRound).run).run.opponentPosition == 4)
    }

    @Test("Points the GM adds by hand overcome the obstacle and move the party on")
    func adjustOvercomes() {
        let start = chaseRun(.beatTheClock, opponent: 0)
        let obstacle = PointPlace.target(start.plan.targets[0].id)
        let two = SubsystemAdvancer.adjust(obstacle, by: 2, in: start)
        #expect(two.run.partyPosition == 0 && two.notices.isEmpty)
        let three = SubsystemAdvancer.adjust(obstacle, by: 1, in: two.run)
        #expect(three.run.partyPosition == 1 && three.notices.map(\.kind) == [.overcome])
    }

    @Test("Past the last obstacle, a turn changes nothing")
    func pastTheEnd() {
        let after = chaseTurn(.check(.criticalSuccess), in: chaseRun(.beatTheClock, party: 4, opponent: 0)).run
        #expect(after.tallies.isEmpty && after.currentObstacle == nil)
    }

    @Test("Buttons preview the change to the current obstacle")
    func preview() {
        let start = chaseRun(opponent: 3)
        let id = start.participants[0].id
        #expect(SubsystemAdvancer.preview(TurnRequest(.check(.criticalSuccess), by: id), in: start) == "+2")
        #expect(SubsystemAdvancer.preview(TurnRequest(.pass, by: id), in: start) == "−1")
        #expect(SubsystemAdvancer.preview(TurnRequest(.check(.failure), by: id), in: start) == "0")
    }

    @Test("The player screen shows the path, the revealed obstacles, the current one and those overcome")
    func playerScreen() {
        let begun = SubsystemAdvancer.begin(subsystemRun(chasePlan(), begun: false)).run
        let after = turns([.check(.criticalSuccess), .check(.success)], in: begun).run
        let screen = after.playerScreen
        #expect(screen.path == PlayerScreenSubsystem.Path(length: 4, party: 1, opponent: 2,
                                                          opponentName: "The smuggler"))
        #expect(screen.items.map(\.name) == ["Crowded Pier", "Fish Market"])
        #expect(screen.items.map(\.isDone) == [true, false])
        #expect(screen.items.map(\.isCurrent) == [false, true])
        let clock = subsystemRun(chasePlan(.beatTheClock)).playerScreen
        #expect(clock.path?.opponent == nil)
        #expect(subsystemRun().playerScreen.path == nil)
    }
}
