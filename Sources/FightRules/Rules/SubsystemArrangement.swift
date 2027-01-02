import Foundation

/// How a subsystem's board is laid out: the players beside the obstacles, or on a phone above them.
public enum SubsystemArrangement: Sendable, Equatable {
    case sideBySide
    case stacked

    /// Below this width the players' column and an obstacle's card no longer fit beside each other.
    public static let minimumSideBySideWidth = 600.0

    public init(width: Double) {
        self = width >= Self.minimumSideBySideWidth ? .sideBySide : .stacked
    }

    /// The players' column beside the cards: 30% of the width, between 220 and 320 points.
    public static func participantsWidth(in width: Double) -> Double {
        min(max(width * 0.3, 220), 320)
    }
}
