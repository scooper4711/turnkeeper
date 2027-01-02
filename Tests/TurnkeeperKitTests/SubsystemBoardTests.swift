import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Victory Point subsystems: what the board says")
struct SubsystemBoardTests {
    /// The run after a player's turn.
    private func acting(_ player: Int, in run: SubsystemRun) -> SubsystemRun {
        SubsystemAdvancer.record(TurnRequest(.check(.success), by: run.participants[player].id), in: run).run
    }

    private func away(_ players: Int..., in run: SubsystemRun) -> SubsystemRun {
        var run = run
        for player in players { run.participants[player].isAway = true }
        return run
    }

    @Test("Left alone, the board follows the first player who hasn't acted")
    func followsNext() {
        let run = subsystemRun()
        #expect(run.actor(for: .next)?.name == "Valeros")
        #expect(acting(0, in: run).actor(for: .next)?.name == "Kyra")
        #expect(away(0, in: run).actor(for: .next)?.name == "Kyra")
    }

    @Test("A tapped player acts, until they have acted or are away")
    func tappedPlayer() {
        let run = subsystemRun()
        let ezren = run.participants[2].id
        #expect(run.actor(for: .player(ezren))?.name == "Ezren")
        #expect(acting(2, in: run).actor(for: .player(ezren))?.name == "Valeros")
        #expect(away(2, in: run).actor(for: .player(ezren))?.name == "Valeros")
    }

    @Test("Another turn goes to a player who has acted, but not to one who is away")
    func anotherTurn() {
        let run = acting(2, in: subsystemRun())
        let ezren = run.participants[2].id
        #expect(run.actor(for: .anotherTurn(ezren))?.name == "Ezren")
        #expect(away(2, in: run).actor(for: .anotherTurn(ezren))?.name == "Valeros")
    }

    @Test("Once everyone has acted, nobody is selected")
    func everyoneActed() {
        let run = (0..<4).reduce(subsystemRun()) { acting($1, in: $0) }
        #expect(run.actor(for: .next) == nil)
        #expect(run.actor(for: .player(run.participants[0].id)) == nil)
    }

    @Test("The board lists those who are away last")
    func boardOrder() {
        let run = away(1, in: subsystemRun())
        #expect(run.participantsInBoardOrder.map(\.name) == ["Valeros", "Ezren", "Merisiel", "Kyra"])
    }

    @Test("The round's title gives the limit and the length when the plan has them")
    func roundTitle() {
        var plan = victoryPointPlan()
        #expect(subsystemRun(plan, begun: false).roundTitle.full == "Not begun")
        #expect(subsystemRun(plan).roundTitle.full == "Round 1 of 3")
        plan.roundLength = "15 minutes"
        #expect(subsystemRun(plan).roundTitle.full == "Round 1 of 3 · 15 minutes each")
        plan.roundLimit = nil
        plan.roundLength = ""
        #expect(subsystemRun(plan).roundTitle.full == "Round 1")
    }

    @Test("The warning names those who haven't acted")
    func unactedWarning() {
        var run = subsystemRun()
        #expect(run.unactedWarning == "Valeros, Kyra, Ezren, and Merisiel haven't acted yet.")
        run = acting(1, in: acting(0, in: run))
        #expect(run.unactedWarning == "Ezren and Merisiel haven't acted yet.")
        run = acting(2, in: run)
        #expect(run.unactedWarning == "Merisiel hasn't acted yet.")
        #expect(acting(3, in: run).unactedWarning.isEmpty)
    }
}
