import Foundation

/// Whose turn the GM is about to record.
public enum TurnSelection: Sendable, Hashable {
    /// The first player who hasn't acted this round.
    case next
    /// A player the GM tapped, until they have acted.
    case player(UUID)
    /// A player given one more turn, though they have acted.
    case anotherTurn(UUID)
}

/// What the GM's board says about a run.
public extension SubsystemRun {
    /// The player a selection stands for; nil when everyone has acted and nobody was given another turn. A player
    /// who is away, or who was tapped and has acted since, gives way to the next one.
    func actor(for selection: TurnSelection) -> Participant? {
        switch selection {
        case .next: nextToAct
        case let .player(id): unacted.first { $0.id == id } ?? nextToAct
        case let .anotherTurn(id): present.first { $0.id == id } ?? nextToAct
        }
    }

    /// The players at the table in order, then those who are away.
    var participantsInBoardOrder: [Participant] { present + participants.filter(\.isAway) }

    /// "Round 2 of 5 · 15 minutes each", with as much of that as the plan says.
    var roundTitle: String {
        guard hasStarted else { return "Not begun" }
        let count = plan.roundLimit.map { "Round \(round) of \($0)" } ?? "Round \(round)"
        return plan.roundLength.isEmpty ? count : "\(count) · \(plan.roundLength) each"
    }

    /// "Kyra and Ezren haven't acted yet.", for the warning before the round ends; empty when everyone has.
    var unactedWarning: String {
        let names = unacted.map(\.name)
        guard !names.isEmpty else { return "" }
        // The app's text is English, so the list is joined the English way on every device.
        let list = names.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return "\(list) \(names.count == 1 ? "hasn't" : "haven't") acted yet."
    }
}
