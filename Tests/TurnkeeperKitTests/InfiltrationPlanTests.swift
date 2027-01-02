import FightRules
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Planning an infiltration: objectives, the points it needs, and warnings")
struct InfiltrationPlanTests {
    @Test("The points needed take each objective's cheapest obstacles, an individual one once per player")
    func pointsNeeded() {
        let plan = infiltrationPlan()
        // Into the vault needs 2 of: Locked Door 1 × 4 players, Guard Post 2, Ward 3, so 2 + 3;
        // Out again: Back Wall 2 × 4.
        #expect(plan.infiltrationPointsNeeded(players: 4) == 13)
        #expect(plan.suggestedAwarenessEnd(players: 4) == 26)
        #expect(plan.infiltrationPointsNeeded(players: 1) == 5)
    }

    @Test("An objective needing more obstacles than it has is warned of")
    func warnings() {
        var plan = infiltrationPlan()
        #expect(plan.objectiveWarnings.isEmpty)
        plan.objectives[1].obstaclesNeeded = 2
        #expect(plan.objectiveWarnings == ["Out again needs 2 obstacles but has 1."])
        plan.targets[0].infiltration?.objectiveID = nil
        plan.objectives[1].obstaclesNeeded = 1
        #expect(plan.objectiveWarnings == ["1 obstacle belongs to no objective, so overcoming it moves no one on."])
        plan.objectives = []
        #expect(plan.objectiveWarnings.first?.hasPrefix("Add an objective") == true)
    }

    @Test("A new infiltration starts with one objective, and its first obstacle belongs to it")
    func newInfiltration() {
        let plan = SubsystemPlan.starting(.infiltration)
        #expect(plan.objectives.map(\.name) == ["Objective 1"])
        #expect(plan.newTarget.infiltration?.objectiveID == plan.objectives[0].id)
        var one = plan
        one.objectives[0].obstaclesNeeded = 1
        #expect(one.objectiveWarnings == ["Objective 1 needs 1 obstacle but has 0."])
    }

    @Test("Objectives are added by their place and removed, leaving their obstacles to none")
    func objectives() {
        var plan = infiltrationPlan()
        plan.addObjective()
        #expect(plan.objectives.last?.name == "Objective 3")
        plan.removeObjectives([plan.objectives[0].id])
        #expect(plan.objectives.count == 2)
        #expect(plan.targets.filter { $0.infiltration?.objectiveID == nil }.map(\.name)
            == ["Locked Door", "Guard Post", "Ward"])
    }

    @Test("A new obstacle is a group obstacle of 1 point on the first objective")
    func newObstacle() {
        let plan = infiltrationPlan()
        let obstacle = plan.newTarget
        #expect(obstacle.goal == 1 && !obstacle.isIndividual)
        #expect(obstacle.infiltration?.objectiveID == plan.objectives.first?.id)
    }

    @Test("Edge Points from preparation are the plan's Edge Points, added by number or dropped from the end")
    func edgeFromPreparation() {
        var plan = infiltrationPlan()
        #expect(plan.edgePointsFromPreparation == 0)
        plan.edgePointsFromPreparation = 3
        #expect(plan.edges.map(\.label) == ["Edge Point 1", "Edge Point 2", "Edge Point 3"])
        #expect(subsystemRun(plan).edgesLeft.count == 3)
        plan.edgePointsFromPreparation = 1
        #expect(plan.edges.map(\.label) == ["Edge Point 1"])
        plan.edgePointsFromPreparation = -2
        #expect(plan.edges.isEmpty)
    }
}
