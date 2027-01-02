import FightRules
import Foundation

/// Planning changes to an encounter and its difficulties.
public extension Encounter {
    /// A new fight, or a subsystem of a kind, for a scenario: named by its place among the scenario's encounters,
    /// such as "Encounter A" or "Chase B", and sorted after them.
    static func new(in scenarioID: UUID, after existing: [Encounter], kind: SubsystemKind? = nil) -> Encounter {
        let count = existing.count
        let letter = count < 26 ? String(UnicodeScalar(UInt8(65 + count))) : "\(count + 1)"
        var encounter = Encounter(scenarioID: scenarioID, name: "\(kind?.title ?? "Encounter") \(letter)")
        encounter.subsystemKind = kind
        encounter.sortIndex = (existing.map(\.sortIndex).max() ?? 0) + 1
        return encounter
    }

    /// Why the encounter can't run without a party that has players (see `canRun(with:)`).
    var needsPlayersMessage: String {
        "Pick a party with players to run \(name). Its turns are theirs."
    }
}

public extension EncounterVariant {
    /// Replaces the event with the same ID, or adds it.
    mutating func setEvent(_ event: EncounterEvent) {
        if let index = events.firstIndex(where: { $0.id == event.id }) {
            events[index] = event
        } else {
            events.append(event)
        }
    }

    /// Changes the plan of a kind, starting a new one where there is none of that kind yet.
    mutating func editPlan(of kind: SubsystemKind, _ edit: (inout SubsystemPlan) -> Void) {
        var edited = plan(of: kind)
        edit(&edited)
        subsystem = edited
    }
}
