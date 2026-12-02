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

    @Test("Every obstacle at once, never below 1")
    func setAll() {
        var plan = chasePlan()
        plan.setChasePoints(4)
        #expect(plan.targets.map(\.goal) == [4, 4, 4, 4])
        plan.setChasePoints(0)
        #expect(plan.targets.allSatisfy { $0.goal == 1 })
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
        #expect(plan.chaseStartWarning?.contains("moves on as round 1 starts, past the last") == true)
        plan.targets[3].opponentRounds = 2
        #expect(plan.chaseStartWarning == nil)
        var fleeing = chasePlan(.runAway)
        #expect(fleeing.chaseStartWarning == nil)
        fleeing.chase?.opponentStart = 1
        #expect(fleeing.chaseStartWarning?.contains("catch them at once") == true)
        #expect(chasePlan(.beatTheClock).chaseStartWarning == nil)
        #expect(victoryPointPlan().chaseStartWarning == nil)
    }

    @Test("Chase Points can follow the players at the table: at setup, and when the GM asks")
    func pointsMatchTable() {
        var plan = chasePlan(.beatTheClock)
        plan.chase?.pointsMatchTable = true
        var run = subsystemRun(plan)
        #expect(run.plan.targets.allSatisfy { $0.goal == 4 })
        run.participants[3].isAway = true
        run.add(3, at: .target(run.plan.targets[0].id))
        let matched = SubsystemAdvancer.matchChasePointsToTable(in: run)
        #expect(matched.run.plan.targets.allSatisfy { $0.goal == 3 })
        #expect(matched.run.partyPosition == 1 && matched.notices.map(\.kind) == [.overcome])
    }

    @Test("A plan from before the setting reads it as off")
    func decodingDefault() throws {
        var older = try JSONSerialization.jsonObject(with: JSONEncoder().encode(ChaseSettings())) as? [String: Any]
        older?.removeValue(forKey: "pointsMatchTable")
        let decoded = try JSONDecoder().decode(ChaseSettings.self,
                                               from: JSONSerialization.data(withJSONObject: older ?? [:]))
        #expect(!decoded.pointsMatchTable)
    }

    @Test("Chases can be planned and run")
    func available() {
        #expect(SubsystemKind.available.contains(.chase))
    }
}
