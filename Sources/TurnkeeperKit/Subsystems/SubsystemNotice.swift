import Foundation

/// How a subsystem came to an end.
public enum Ending: String, Codable, Sendable, Hashable, CaseIterable {
    /// The party's total reached its end point.
    case reachedEndPoint
    /// A diminishing total ran out.
    case outOfPoints
    /// The other side's total reached its end point first.
    case oppositionWon
    case outOfRounds
    /// In a chase, the pursuers reached the pursued.
    case caught
    /// In a chase, the pursued got away.
    case escaped
    /// Every player reached the infiltration's last objective.
    case infiltrated
    /// Awareness reached the total at which the infiltration fails.
    case discovered

    public var title: String {
        switch self {
        case .reachedEndPoint: "The end point is reached"
        case .outOfPoints: "No points are left"
        case .oppositionWon: "The other side got there first"
        case .outOfRounds: "Out of rounds"
        case .caught: "Caught"
        case .escaped: "Got away"
        case .infiltrated: "Infiltrated"
        case .discovered: "Discovered"
        }
    }
}

/// Something the GM is told after a change, one at a time: a threshold reached, an event, an obstacle overcome, a
/// hint, or the end.
public struct SubsystemNotice: Sendable, Hashable, Identifiable {
    public enum Kind: Sendable, Hashable {
        case threshold, event, overcome, hint
        case ended(Ending)
    }

    public var id = UUID()
    public var kind: Kind
    public var title: String
    public var text: String

    public init(kind: Kind, title: String, text: String = "") {
        self.kind = kind
        self.title = title
        self.text = text
    }

    static func ended(_ ending: Ending) -> SubsystemNotice {
        SubsystemNotice(kind: .ended(ending), title: ending.title)
    }
}

/// A player's turn as the GM records it.
public struct TurnRequest: Sendable, Hashable {
    public var action: TurnAction
    public var participantID: UUID
    /// The obstacle, NPC or research check it was against; nil when there is none.
    public var targetID: UUID?
    /// The Edge Point spent to turn a failure into this success (infiltration).
    public var edgeID: UUID?

    public init(_ action: TurnAction, by participantID: UUID, on targetID: UUID? = nil) {
        self.action = action
        self.participantID = participantID
        self.targetID = targetID
    }
}

/// The run after a change, and what to tell the GM about it, in order.
public struct SubsystemAdvance: Sendable {
    public var run: SubsystemRun
    public var notices: [SubsystemNotice]
}
