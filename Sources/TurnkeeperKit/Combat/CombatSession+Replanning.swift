import Foundation

// What becomes of a fight in setup when the GM goes back to the planner or the party and changes something.

public extension CombatSession {
    /// Whether to ask the GM which setup to use: nobody in this fight has an initiative yet, and what its plan and
    /// party would now build, `fresh`, isn't what is on its board. The creatures and events come from the plan alone,
    /// the characters from the party alone. So a difference in either counts only when that one changed since: else
    /// it is the GM's own, made on the board.
    func isFightOutdated(by fresh: CombatState, encounter: Encounter, party: Party?) -> Bool {
        guard subsystem == nil, !isFinished, !isInProgress else { return false }
        return isOlder(than: encounter) && !state.hasSamePlan(as: fresh)
            || isOlder(than: party) && !state.hasSameCharacters(as: fresh)
    }

    internal func isOlder(than encounter: Encounter) -> Bool { encounter.modifiedAt > modifiedAt }

    /// Whether the party was changed after this was, or another one is to run it.
    internal func isOlder(than party: Party?) -> Bool {
        party?.id != partyID || party.map { $0.modifiedAt > modifiedAt } == true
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
    /// Whether two setups put the same creatures and events on the board, in any order.
    func hasSamePlan(as other: CombatState) -> Bool {
        Self.tally(creaturesAsSetUp) == Self.tally(other.creaturesAsSetUp)
            && Self.tally(events) == Self.tally(other.events)
    }

    /// Whether two setups put the same characters on the board and on the bench, in any order. Nothing else about a
    /// character comes from the party, but for who plays it, which the GM wouldn't miss.
    func hasSameCharacters(as other: CombatState) -> Bool {
        Self.tally(charactersAsSetUp) == Self.tally(other.charactersAsSetUp)
    }

    private var charactersAsSetUp: [[String]] {
        combatants.filter { $0.kind == .playerCharacter }.map { [$0.name, $0.creatureKey, $0.place.rawValue] }
    }

    private var creaturesAsSetUp: [Combatant] {
        combatants.filter { $0.kind != .playerCharacter }.map(\.asSetUp)
    }

    private static func tally<Item: Hashable>(_ items: [Item]) -> [Item: Int] {
        Dictionary(items.map { ($0, 1) }, uniquingKeysWith: +)
    }
}

private extension Combatant {
    private static let anyID = UUID()

    /// A creature without what the GM wouldn't miss: the IDs it was given, and its name, which follows from its key
    /// and its number.
    var asSetUp: Combatant {
        var copy = self
        copy.id = Self.anyID
        copy.slotID = nil
        copy.name = ""
        for index in copy.conditions.indices { copy.conditions[index].id = Self.anyID }
        return copy
    }
}
