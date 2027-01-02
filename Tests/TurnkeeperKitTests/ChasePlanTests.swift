import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Planning a chase: its style, start, Chase Points and warnings")
struct ChasePlanTests {
    @Test("Each style starts the other side where GM Core says; Beat the Clock gets a round per obstacle",
          arguments: [(ChaseSettings.Style.chaseDown, 1), (.runAway, -1), (.beatTheClock, 0)])
    func styles(style: ChaseSettings.Style, start: Int) {
        var plan = chasePlan()
        plan.chase?.opponentStart = 5
        plan.setChaseStyle(style)
        #expect(plan.chase?.style == style && plan.chase?.opponentStart == start)
        #expect(plan.roundLimit == (style == .beatTheClock ? 4 : nil))
    }

    @Test("A plan without settings gets them when its style is set")
    func settingsCreated() {
        var plan = SubsystemPlan.starting(.chase)
        plan.chase = nil
        #expect(plan.chaseSettings == ChaseSettings())
        plan.setChaseStyle(.runAway)
        #expect(plan.chase?.style == .runAway)
    }

    @Test("Every obstacle at once, never below 1, a number or the table")
    func setAll() {
        var plan = chasePlan()
        plan.setChasePoints(.fixed(4))
        #expect(plan.targets.map(\.goal) == [4, 4, 4, 4] && !plan.followsTable)
        plan.setChasePoints(.fixed(0))
        #expect(plan.targets.allSatisfy { $0.goal == 1 })
        plan.setChasePoints(.table(offset: -1))
        #expect(plan.targets.allSatisfy { $0.goalFromTable == -1 } && plan.followsTable)
    }

    @Test("Undo puts back each obstacle's own Chase Points, passing over removed and changed ones")
    func restore() {
        var plan = chasePlan()
        plan.targets[1].chasePoints = .table(offset: -2)
        let saved = plan.chasePointsByObstacle
        plan.setChasePoints(.fixed(6))
        plan.targets.removeLast()
        plan.targets[2].chasePoints = .fixed(5)
        #expect(plan.hasObstacle(with: .fixed(6)))
        plan.restoreChasePoints(saved, replacing: .fixed(6))
        #expect(plan.targets.map(\.chasePoints) == [.fixed(3), .table(offset: -2), .fixed(5)])
        #expect(!plan.hasObstacle(with: .fixed(6)))
    }

    @Test("Chase Points are named from the party's side",
          arguments: [(ChasePoints.fixed(3), "3"), (.table(offset: 0), "Party"), (.table(offset: -1), "Party − 1"),
                      (.table(offset: 2), "Party + 2")])
    func titles(points: ChasePoints, title: String) {
        #expect(points.title == title)
    }

    @Test("Following the table counts the players, at least 1")
    func pointsForPlayers() {
        #expect(ChasePoints.table(offset: -1).points(players: 4) == 3)
        #expect(ChasePoints.table(offset: -2).points(players: 2) == 1)
        #expect(ChasePoints.fixed(0).points(players: 5) == 1)
    }

    @Test("A new obstacle needs the last one's Chase Points, or 3; other kinds' need none")
    func newTarget() {
        var plan = chasePlan()
        plan.targets[3].goal = 5
        #expect(plan.newTarget.goal == 5)
        #expect(SubsystemPlan.starting(.chase).newTarget.goal == 3)
        #expect(victoryPointPlan().newTarget.goal == nil)
    }

    @Test("The start is described from the party's side",
          arguments: [(2, "Starts 2 ahead"), (-1, "Starts 1 behind"), (0, "Starts with the party")])
    func startTitle(start: Int, title: String) {
        var settings = ChaseSettings()
        settings.opponentStart = start
        #expect(settings.startTitle == title)
    }

    @Test("Starts that end the chase at once, or can at the end of round 1, are warned of")
    func warnings() {
        var plan = chasePlan(.chaseDown)
        #expect(plan.chaseStartWarning == nil)
        plan.chase?.opponentStart = 2
        #expect(plan.chaseStartWarning?.contains("3 ahead") == true)
        plan.chase?.escapeLead = 0
        #expect(plan.chaseStartWarning == nil)
        plan.chase?.opponentStart = 0
        #expect(plan.chaseStartWarning?.contains("catch it at once") == true)
        plan.chase?.opponentStart = 4
        #expect(plan.chaseStartWarning?.contains("gets away at once") == true)
        plan.chase?.opponentStart = 3
        #expect(plan.chaseStartWarning?.contains("moves at the start of round 1, past the last") == true)
        plan.targets[3].opponentRounds = 2
        #expect(plan.chaseStartWarning == nil)
        var fleeing = chasePlan(.runAway)
        #expect(fleeing.chaseStartWarning == nil)
        fleeing.chase?.opponentStart = 1
        #expect(fleeing.chaseStartWarning?.contains("catch them at once") == true)
        #expect(chasePlan(.beatTheClock).chaseStartWarning == nil)
        #expect(victoryPointPlan().chaseStartWarning == nil)
    }

    @Test("Obstacles that follow the table take the players present: at setup, and when the GM asks")
    func followTable() {
        var plan = chasePlan(.beatTheClock)
        plan.targets[0].chasePoints = .table(offset: -1)
        plan.targets[1].chasePoints = .table(offset: 0)
        var run = subsystemRun(plan)
        #expect(run.plan.targets.map(\.goal) == [3, 4, 3, 3])
        run.participants[3].isAway = true
        run.add(2, at: .target(run.plan.targets[0].id))
        let matched = SubsystemAdvancer.matchChasePointsToTable(in: run)
        #expect(matched.run.plan.targets.map(\.goal) == [2, 3, 3, 3])
        #expect(matched.run.partyPosition == 1 && matched.notices.map(\.kind) == [.overcome])
    }

    @Test("A new obstacle copies the last one's Chase Points, following the table too")
    func newTargetFollowsTable() {
        var plan = chasePlan()
        plan.targets[3].chasePoints = .table(offset: -2)
        #expect(plan.newTarget.chasePoints == .table(offset: -2))
    }

    @Test("An obstacle from before following the table reads as a number")
    func decodingDefault() throws {
        var older = try JSONSerialization.jsonObject(with: JSONEncoder().encode(SubsystemTarget(name: "Gate", goal: 3)))
            as? [String: Any]
        older?.removeValue(forKey: "goalFromTable")
        let decoded = try JSONDecoder().decode(SubsystemTarget.self,
                                               from: JSONSerialization.data(withJSONObject: older ?? [:]))
        #expect(decoded.chasePoints == .fixed(3))
    }

    @Test("Chases can be planned and run")
    func available() {
        #expect(SubsystemKind.available.contains(.chase))
    }

    @Test("Beat the Clock's round limit follows the obstacles while it is the style's, and leaves with the style")
    func clockInStep() {
        var plan = SubsystemPlan.starting(.chase)
        plan.setChaseStyle(.beatTheClock)
        #expect(plan.roundLimit == 1)
        for name in ["Gate", "Roof", "Canal"] { plan.setTarget(SubsystemTarget(name: name, goal: 3)) }
        #expect(plan.roundLimit == 3)
        plan.removeTargets([plan.targets[0].id])
        #expect(plan.roundLimit == 2)
        plan.setChaseStyle(.chaseDown)
        #expect(plan.roundLimit == nil)
    }

    @Test("A round limit set by hand stays, through obstacles and styles")
    func handSetLimit() {
        var plan = chasePlan()
        plan.setChaseStyle(.beatTheClock)
        plan.roundLimit = 6
        plan.setTarget(SubsystemTarget(name: "Extra", goal: 3))
        #expect(plan.roundLimit == 6)
        plan.setChaseStyle(.runAway)
        #expect(plan.roundLimit == 6)
        var points = victoryPointPlan()
        points.setTarget(SubsystemTarget(name: "Extra"))
        #expect(points.roundLimit == 3)
    }

    @Test("A chase without obstacles is warned of in every style")
    func noObstacles() {
        for style in ChaseSettings.Style.allCases {
            var plan = chasePlan(style)
            plan.targets = []
            #expect(plan.chaseStartWarning?.hasPrefix("Add obstacles") == true)
        }
    }

    @Test("A quarry that needs two rounds at its start isn't warned of as moving at once")
    func slowStart() {
        var plan = chasePlan(.chaseDown)
        plan.chase?.opponentStart = 2
        plan.targets[2].opponentRounds = 2
        #expect(plan.chaseStartWarning == nil)
    }
}
