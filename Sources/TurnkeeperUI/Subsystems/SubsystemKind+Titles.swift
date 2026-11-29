import TurnkeeperKit

/// What each kind of subsystem is called on screen.
extension SubsystemKind {
    var title: String {
        switch self {
        case .victoryPoints: "Victory Points"
        case .chase: "Chase"
        case .influence: "Influence"
        case .infiltration: "Infiltration"
        case .research: "Research"
        }
    }

    /// What one of its cards is.
    var targetTitle: String {
        switch self {
        case .victoryPoints, .chase, .infiltration: "Obstacle"
        case .influence: "NPC"
        case .research: "Research Check"
        }
    }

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
