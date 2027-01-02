import FightRules
import TurnkeeperKit

/// The symbol of each kind of subsystem.
extension SubsystemKind {
    var symbolName: String {
        switch self {
        case .victoryPoints: "star.circle"
        case .chase: "figure.run"
        case .influence: "bubble.left.and.bubble.right"
        case .infiltration: "eye.slash"
        case .research: "books.vertical"
        }
    }
}

extension Encounter {
    static let fightSymbolName = "flame"

    /// The symbol of its subsystem, or of a fight.
    var symbolName: String { subsystemKind?.symbolName ?? Self.fightSymbolName }
}
