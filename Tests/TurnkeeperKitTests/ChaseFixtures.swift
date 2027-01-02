import FightRules
import Foundation
@testable import TurnkeeperKit

/// A chase over four obstacles of 3 Chase Points each, in a style.
func chasePlan(_ style: ChaseSettings.Style = .chaseDown, escapeLead: Int = 3) -> SubsystemPlan {
    var plan = SubsystemPlan.starting(.chase)
    plan.chase?.style = style
    plan.chase?.opponentName = "The smuggler"
    plan.chase?.opponentStart = style == .runAway ? -1 : style == .chaseDown ? 1 : 0
    plan.chase?.escapeLead = escapeLead
    plan.targets = ["Crowded Pier", "Fish Market", "Rope Bridge", "Warehouse"].map {
        SubsystemTarget(name: $0, goal: 3)
    }
    return plan
}

/// A run of `chasePlan` in round 1, as if the chase had got to these positions.
func chaseRun(_ style: ChaseSettings.Style = .chaseDown, party: Int = 0, opponent: Int,
              escapeLead: Int = 3) -> SubsystemRun {
    var run = subsystemRun(chasePlan(style, escapeLead: escapeLead))
    run.partyPosition = party
    run.opponentPosition = opponent
    return run
}

/// The endings among what the GM was told.
func endings(_ notices: [SubsystemNotice]) -> [Ending] {
    notices.compactMap { notice in
        if case let .ended(ending) = notice.kind { return ending }
        return nil
    }
}

/// A turn by a player against the party's current obstacle.
func chaseTurn(_ action: TurnAction, by player: Int = 0, in run: SubsystemRun) -> SubsystemAdvance {
    let request = TurnRequest(action, by: run.participants[player].id, on: run.currentObstacle?.id)
    return SubsystemAdvancer.record(request, in: run)
}
