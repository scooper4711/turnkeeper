import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Chases on the board: where the other side stands, and how it ended")
struct ChaseBoardTests {
    private func run(_ style: ChaseSettings.Style, party: Int, opponent: Int, name: String = "") -> SubsystemRun {
        var plan = chasePlan(style)
        plan.chase?.opponentName = name
        var run = subsystemRun(plan)
        run.partyPosition = party
        run.opponentPosition = opponent
        return run
    }

    /// A chase's positions and the NPC side's name, and the standing it should show.
    struct StandingCase: Sendable {
        var style: ChaseSettings.Style
        var party: Int
        var opponent: Int
        var name = ""
        var expected: String
    }

    @Test("The NPC side's standing, by its name or what it is", arguments: [
        StandingCase(style: .chaseDown, party: 0, opponent: 2, name: "The smuggler", expected: "The smuggler: 2 ahead"),
        StandingCase(style: .chaseDown, party: 1, opponent: 2, expected: "Quarry: 1 ahead"),
        StandingCase(style: .chaseDown, party: 2, opponent: 2, expected: "Quarry: level"),
        StandingCase(style: .runAway, party: 2, opponent: 0, expected: "Pursuers: 2 behind"),
        StandingCase(style: .runAway, party: 0, opponent: 1, name: "Guards", expected: "Guards: 1 ahead")
    ])
    func standing(_ test: StandingCase) {
        #expect(run(test.style, party: test.party, opponent: test.opponent, name: test.name).chaseStanding
            == test.expected)
    }

    @Test("Beat the Clock and other kinds have no standing")
    func noStanding() {
        #expect(run(.beatTheClock, party: 0, opponent: 0).chaseStanding == nil)
        #expect(subsystemRun().chaseStanding == nil)
    }

    @Test("Each chase ending is told in the party's words, and won or lost by style",
          arguments: [(ChaseSettings.Style.chaseDown, Ending.caught, "Caught them!", true),
                      (.chaseDown, .escaped, "They got away.", false),
                      (.runAway, .escaped, "You got away!", true),
                      (.runAway, .caught, "Caught.", false),
                      (.beatTheClock, .escaped, "Made it!", true),
                      (.beatTheClock, .outOfRounds, "Out of time.", false)])
    func endings(style: ChaseSettings.Style, ending: Ending, title: String, isWon: Bool) {
        let chase = run(style, party: 0, opponent: 0)
        #expect(chase.title(of: ending) == title)
        #expect(chase.isWon(ending) == isWon)
    }

    @Test("Other kinds keep the ending's own title")
    func otherKinds() {
        let points = subsystemRun()
        #expect(points.title(of: .reachedEndPoint) == Ending.reachedEndPoint.title)
        #expect(points.isWon(.reachedEndPoint) && !points.isWon(.oppositionWon))
        #expect(run(.chaseDown, party: 0, opponent: 0).title(of: .outOfRounds) == Ending.outOfRounds.title)
    }

    @Test("Every style has a name for the NPC side")
    func opponentTitles() {
        #expect(ChaseSettings.Style.allCases.map(\.opponentTitle) == ["Quarry", "Pursuers", "Clock"])
    }
}
