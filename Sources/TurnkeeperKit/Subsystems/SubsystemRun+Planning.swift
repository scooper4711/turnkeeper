import Foundation

// What becomes of a run when the GM goes back to the planner and changes what was planned.

public extension SubsystemPlan {
    /// Takes over what the players see of another plan.
    mutating func takePlayerSettings(from other: SubsystemPlan) {
        showsDCsToPlayers = other.showsDCsToPlayers
        showsPointsToPlayers = other.showsPointsToPlayers
    }

    /// Whether nothing but what the players see tells the two plans apart, so a run needn't end to take it over.
    func differsOnlyInPlayerSettings(from other: SubsystemPlan) -> Bool {
        var matched = self
        matched.takePlayerSettings(from: other)
        return self != other && matched == other
    }
}

public extension CombatSession {
    /// Whether this is a subsystem the GM hasn't begun or changed on its board, and whose encounter or party has
    /// changed since, or which another party is to run. Nothing is lost by building it again from the plan.
    func isOutdated(by encounter: Encounter, party: Party?) -> Bool {
        guard let subsystem, !subsystem.isInProgress, !isFinished else { return false }
        return party?.id != partyID || encounter.modifiedAt > modifiedAt
            || party.map { $0.modifiedAt > modifiedAt } == true
    }
}
