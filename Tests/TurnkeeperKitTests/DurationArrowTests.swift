import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Duration arrows added during a turn")
struct DurationArrowTests {
    @Test("An arrow added on its combatant's turn ends at the end of a later turn, not of this one (#446)",
          arguments: [1, 3])
    func durationAddedOnItsTurn(rounds: Int) {
        var (state, ids) = fight()
        state.addDuration(DurationMarker(label: "Bless", rounds: rounds, anchor: ids[0], moment: .endOfTurn))
        #expect(state.durations.map(state.text) == ["Bless \(rounds)"])
        for turn in 0..<(rounds * ids.count) {
            let advance = TurnAdvancer.next(state)
            #expect(advance.reminders.isEmpty, "ended after \(turn + 1) turns")
            state = advance.state
        }
        #expect(state.currentID == ids[0])
        #expect(state.durations.map(state.text) == ["Bless 1"])
        #expect(TurnAdvancer.next(state).reminders.map(\.title) == ["Bless ends"])
    }

    @Test("An arrow added on somebody else's turn, or at the start of a turn, counts the next one")
    func durationAddedOnAnotherTurn() {
        var (state, ids) = fight()
        state.addDuration(DurationMarker(label: "Fear", rounds: 1, anchor: ids[1], moment: .endOfTurn))
        state.addDuration(DurationMarker(label: "Shield", rounds: 1, anchor: ids[0], moment: .startOfTurn))
        var titles: [[String]] = []
        for _ in 0..<3 {
            let advance = TurnAdvancer.next(state)
            titles.append(advance.reminders.map(\.title))
            state = advance.state
        }
        #expect(titles == [[], ["Fear ends"], ["Shield ends"]])
    }

    @Test("A turn finished after a delay has no end, so an arrow added in it needs no extra round")
    func durationAddedAfterDelay() {
        var (state, ids) = fight()
        state[ids[0]]?.delayedMidTurn = true
        state.addDuration(DurationMarker(label: "Bless", rounds: 1, anchor: ids[0], moment: .endOfTurn))
        #expect(state.durations.map(\.roundsRemaining) == [1])
        #expect(TurnAdvancer.next(state).reminders.isEmpty)
    }

    @Test("An arrow added after its combatant delayed or died, on a turn that hasn't passed, doesn't count that turn",
          arguments: [true, false])
    func durationAddedBeforeTheTurnPasses(isDead: Bool) {
        var (state, ids) = fight()
        if isDead { state.markDead(ids[0]) } else { state.startDelay(ids[0]) }
        state.addDuration(DurationMarker(label: "Bless", rounds: 1, anchor: ids[0], moment: .endOfTurn))
        #expect(state.durations.map(\.roundsRemaining) == [2])
        state = TurnAdvancer.next(state).state
        #expect(state.durations.map(\.roundsRemaining) == [1])
        var titles: [String] = []
        while titles.isEmpty, state.round < 4 {
            let advance = TurnAdvancer.next(state)
            titles = advance.reminders.map(\.title)
            state = advance.state
        }
        #expect(titles == ["Bless ends"])
        // The dead goblin is still first, passed over as round 2 starts; the delayed one now ends each round.
        #expect(state.round == (isDead ? 2 : 3))
    }
}
