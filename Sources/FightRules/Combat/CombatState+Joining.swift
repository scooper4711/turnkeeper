import Bestiary
import Foundation

/// Creatures the plan left out, added while the fight runs.
public extension CombatState {
    /// Adds a bestiary or custom creature at the end of the order, as an enemy or as an ally such as
    /// reinforcements for the party, with no initiative yet: the GM rolls and enters one, as for a creature
    /// brought in from the bench. Returns the new combatant's ID.
    @discardableResult
    mutating func addCreature(_ entry: BestiaryIndexEntry, side: Side = .enemy) -> UUID {
        let kind: CombatantKind = entry.kind == .hazard ? .hazard : .creature
        let name = nextName(for: entry.name)
        let combatant = Combatant(kind: kind, name: name, side: side, creatureKey: entry.key)
        combatants.append(combatant)
        order.append(combatant.id)
        // A fight begun with an empty ladder has nobody acting; the newcomer takes the turn.
        if phase == .active, currentID == nil { currentID = combatant.id }
        return combatant.id
    }

    /// The name alone when nobody in the fight has it; otherwise the number after the highest in the fight,
    /// so a second "Goblin" is "Goblin 2" and nobody already on the board is renamed.
    private func nextName(for name: String) -> String {
        let numbers = combatants.compactMap { $0.number(among: name) }
        return numbers.max().map { "\(name) \($0 + 1)" } ?? name
    }
}

public extension Combatant {
    /// 1 for the bare name, 3 for "Goblin 3", nil for anyone else, "Goblin Warrior 3" included.
    internal func number(among kind: String) -> Int? {
        if name == kind { return 1 }
        guard name.hasPrefix(kind + " ") else { return nil }
        return Int(name.dropFirst(kind.count + 1))
    }

    /// Both names, such as "Grisk · Bandit", of a creature called something else than its stat block; else nil.
    func namedStatBlock(_ statBlock: String) -> String? {
        kind == .playerCharacter || number(among: statBlock) != nil ? nil : "\(name) · \(statBlock)"
    }
}
