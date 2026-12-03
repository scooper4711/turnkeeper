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

    var roundTitle: RoundTitle {
        RoundTitle(round: round, limit: plan.roundLimit, length: plan.roundLength)
    }

    /// "Kyra and Ezren haven't acted yet.", for the warning before the round ends; empty when everyone has.
    var unactedWarning: String {
        let names = unacted.map(\.name)
        guard !names.isEmpty else { return "" }
        // The app's text is English, so the list is joined the English way on every device.
        let list = names.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return "\(list) \(names.count == 1 ? "hasn't" : "haven't") acted yet."
    }

    /// What the board says under the encounter's name: research's Research Points, else the round.
    var boardSubtitle: String {
        guard plan.kind == .research else { return roundTitle.full }
        let total = value(of: .party)
        let points = "\(total) Research Point\(total == 1 ? "" : "s")"
        return plan.roundLength.isEmpty ? points : "\(points) · \(plan.roundLength) a check"
    }

    /// Whether the board has rounds to begin and end: research doesn't.
    var hasRounds: Bool { plan.kind != .research }
}
