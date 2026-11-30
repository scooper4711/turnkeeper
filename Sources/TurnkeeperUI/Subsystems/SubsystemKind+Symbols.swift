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
