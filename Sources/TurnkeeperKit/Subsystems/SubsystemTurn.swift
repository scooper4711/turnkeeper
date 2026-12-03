import Foundation

/// A player taking part, from the party.
public struct Participant: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var name: String
    public var playerName = ""
    public var memberID: UUID?
    /// Not at the table: left out of the rounds until brought in.
    public var isAway = false

    public init(name: String) {
        self.name = name
    }
}

public extension Participant {
    /// A missing field reads as its default (see `KeyedDecodingContainer.decode(_:or:)`).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: container.decode(String.self, forKey: .name))
        id = try container.decode(UUID.self, forKey: .id)
        playerName = try container.decode(.playerName, or: playerName)
        memberID = try container.decodeIfPresent(UUID.self, forKey: .memberID)
        isAway = try container.decode(.isAway, or: isAway)
    }
}

/// What a player did on their turn.
public enum TurnAction: Codable, Sendable, Hashable {
    case check(DegreeOfSuccess)
    /// Helped without a check, such as with a spell: usually 1 point, 2 when it is extremely helpful.
    case automatic(points: Int)
    /// Passed, or couldn't act: in a chase the group loses 1 Chase Point.
    case pass
    /// Discovered something about an NPC instead of Influencing it.
    case discover(DegreeOfSuccess)
    /// Failed, but spent one of the party's Edge Points to succeed instead (infiltration).
    case edge
}

/// Where points are kept.
public enum PointPlace: Codable, Sendable, Hashable {
    /// A total for the whole encounter.
    case track(UUID)
    /// An obstacle, an NPC or a research check, pooled by the party.
    case target(UUID)
    /// An individual infiltration obstacle, for one player.
    case targetFor(target: UUID, participant: UUID)
}

/// A change in points, as it was applied.
public struct PointDelta: Codable, Sendable, Hashable {
    public var place: PointPlace
    public var amount: Int

    public init(place: PointPlace, amount: Int) {
        self.place = place
        self.amount = amount
    }
}

/// The points in one place.
public struct PointTally: Codable, Sendable, Hashable {
    public var place: PointPlace
    public var amount: Int

    public init(place: PointPlace, amount: Int) {
        self.place = place
        self.amount = amount
    }
}

/// One turn, kept so the board knows who has acted and so a turn can be changed afterward.
public struct TurnRecord: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var round: Int
    public var participantID: UUID
    public var targetID: UUID?
    public var action: TurnAction
    /// What the turn changed, after totals stopped at 0.
    public var changes: [PointDelta]
    /// The Edge Point spent on this turn.
    public var edgeID: UUID?

    public init(round: Int, participantID: UUID, targetID: UUID?, action: TurnAction, changes: [PointDelta]) {
        self.round = round
        self.participantID = participantID
        self.targetID = targetID
        self.action = action
        self.changes = changes
    }
}
