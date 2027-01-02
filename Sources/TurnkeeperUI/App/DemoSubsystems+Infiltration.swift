import FightRules
import Foundation
import TurnkeeperKit

/// The demo heist's plan: two objectives, their obstacles, a complication and an opportunity.
extension DemoSubsystems {
    static func infiltrationPlan() -> SubsystemPlan {
        var plan = SubsystemPlan.starting(.infiltration)
        plan.roundLength = "10 minutes"
        plan.edgePointsFromPreparation = 2
        let vault = Objective(name: "Into the vault", obstaclesNeeded: 2)
        let out = Objective(name: "Out unseen", obstaclesNeeded: 1)
        plan.objectives = [vault, out]
        plan.targets = [
            infiltrationObstacle("Locked Side Door", needs: (.individual, 1), in: vault,
                                 checks: "DC 18 Thievery to pick the lock, DC 20 Athletics to force it"),
            infiltrationObstacle("Clerks at Work", needs: (.group, 3), in: vault,
                                 checks: "DC 17 Deception to pass as auditors, DC 19 Stealth"),
            infiltrationObstacle("Rune-Locked Vault", needs: (.group, 4), in: vault,
                                 checks: "DC 20 Arcana to unpick the runes"),
            infiltrationObstacle("Roof Hatch", needs: (.individual, 2), in: out,
                                 checks: "DC 16 Athletics to climb, DC 18 Acrobatics"),
            infiltrationEvent("Do I Know You?", role: .complication,
                              trigger: "The PCs reach 5 Awareness Points for the first time.",
                              checks: "DC 18 Deception, Diplomacy, Performance or Stealth"),
            infiltrationEvent("Talkative Porter", role: .opportunity, trigger: "Any time in the counting house.",
                              checks: "DC 16 Diplomacy to learn the guard rotation")
        ]
        return plan
    }

    /// A complication or an opportunity, brought up by the GM when the story calls for it.
    static func infiltrationEvent(_ name: String, role: InfiltrationDetails.Role, trigger: String,
                                  checks: String) -> SubsystemTarget {
        var event = SubsystemPlan.newEvent(role)
        event.name = name
        event.infiltration?.trigger = trigger
        event.checks = CheckOptionParser.options(from: checks)
        return event
    }

    /// An obstacle of an objective: whether each player overcomes it or the party together, and its points.
    static func infiltrationObstacle(_ name: String, needs: (scope: InfiltrationDetails.Scope, points: Int),
                                     in objective: Objective, checks: String) -> SubsystemTarget {
        var target = SubsystemTarget(name: name, goal: needs.points)
        target.checks = CheckOptionParser.options(from: checks)
        var details = InfiltrationDetails()
        details.scope = needs.scope
        details.objectiveID = objective.id
        target.infiltration = details
        return target
    }
}
