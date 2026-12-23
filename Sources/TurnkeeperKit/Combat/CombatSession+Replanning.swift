import Foundation

// What becomes of a fight in setup when the GM goes back to the planner or the party and changes something.

public extension CombatSession {
    /// Whether to ask the GM which setup to use: nobody in this fight has an initiative yet, and what its plan and
    /// party would now build, `fresh`, isn't what is on its board, for another reason than the GM's own changes there.
    func isFightOutdated(by fresh: CombatState, encounter: Encounter, party: Party?) -> Bool {
        guard subsystem == nil, !isFinished, !isInProgress, !state.hasSameSetup(as: fresh) else { return false }
        return isOlder(than: encounter, party: party)
    }

    /// Whether the encounter or the party was changed after this was, or another party is to run it.
    internal func isOlder(than encounter: Encounter, party: Party?) -> Bool {
        party?.id != partyID || encounter.modifiedAt > modifiedAt
            || party.map { $0.modifiedAt > modifiedAt } == true
    }
}

public extension Library {
    /// The GM keeps a fight's setup as it is: it counts as changed now, so it is newer than its plan and party.
    /// Like any edit it wins over an older change to the same fight that another device hasn't sent yet.
    mutating func keepSetup(of sessionID: UUID) {
        guard let index = sessions.firstIndex(where: { $0.id == sessionID && !$0.isDeleted }) else { return }
        sessions[index].modifiedAt = ChangeClock.now()
    }
}

extension CombatState {
    /// Whether two setups put the same creatures, characters and events on the board, in any order.
    func hasSameSetup(as other: CombatState) -> Bool {
        Self.tally(combatants.map(\.asSetUp)) == Self.tally(other.combatants.map(\.asSetUp))
            && Self.tally(events) == Self.tally(other.events)
    }

    private static func tally<Item: Hashable>(_ items: [Item]) -> [Item: Int] {
        Dictionary(items.map { ($0, 1) }, uniquingKeysWith: +)
    }
}

private extension Combatant {
    private static let anyID = UUID()

    /// The combatant without what the GM wouldn't miss: the IDs it was given, who plays it, and a creature's name,
    /// which follows from its key and its number.
    var asSetUp: Combatant {
        var copy = self
        copy.id = Self.anyID
        copy.slotID = nil
        copy.memberID = nil
        copy.playerName = ""
        if kind != .playerCharacter { copy.name = "" }
        for index in copy.conditions.indices { copy.conditions[index].id = Self.anyID }
        return copy
    }
}
