import Foundation

/// Whose points a total counts.
public enum TrackRole: String, Codable, Sendable, Hashable {
    /// The party's Victory Points, or Research Points.
    case party
    /// The other side's, in a race against the party.
    case opposition
    /// An infiltration's Awareness Points.
    case awareness
    /// An infiltration's Edge Points: advantages from preparation, each turning a failure into a success.
    case edge
}

/// A running total of points for the whole encounter, with its end point and thresholds.
public struct PointTrack: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var role: TrackRole
    /// What the points are called, such as "Victory Points" or "Marathon Points".
    public var name: String
    public var start = 0
    /// Where it ends: the total that wins, or for Awareness the total at which the infiltration fails. Nil when it
    /// has no end, as with Research Points.
    public var endPoint: Int?
    /// Diminishing: the total starts at `start` and the encounter is lost at 0. Thresholds are reached going down.
    public var countsDown = false
    public var thresholds: [Threshold] = []
    public var isShownToPlayers = true

    public init(role: TrackRole, name: String, endPoint: Int? = nil) {
        self.role = role
        self.name = name
        self.endPoint = endPoint
    }
}

public extension PointTrack {
    /// A missing field reads as its default (see `KeyedDecodingContainer.decode(_:or:)`).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(role: container.decode(TrackRole.self, forKey: .role),
                      name: container.decode(String.self, forKey: .name),
                      endPoint: container.decodeIfPresent(Int.self, forKey: .endPoint))
        id = try container.decode(UUID.self, forKey: .id)
        start = try container.decode(.start, or: start)
        countsDown = try container.decode(.countsDown, or: countsDown)
        thresholds = try container.decode(.thresholds, or: thresholds)
        isShownToPlayers = try container.decode(.isShownToPlayers, or: isShownToPlayers)
    }
}

/// What one check's result does to the party's total and the opposition's.
public struct PointChange: Codable, Sendable, Hashable {
    public var party: Int
    public var opposition: Int

    public init(party: Int, opposition: Int = 0) {
        self.party = party
        self.opposition = opposition
    }
}

/// What each degree of success does, for Victory Points. GM Core gives two defaults; the GM can set any.
public struct OutcomeTable: Codable, Sendable, Hashable {
    public var criticalSuccess: PointChange
    public var success: PointChange
    public var failure: PointChange
    public var criticalFailure: PointChange

    public init(criticalSuccess: PointChange, success: PointChange, failure: PointChange,
                criticalFailure: PointChange) {
        self.criticalSuccess = criticalSuccess
        self.success = success
        self.failure = failure
        self.criticalFailure = criticalFailure
    }

    /// GM Core's accumulating rolls: +2, +1, nothing, −1.
    public static let accumulating = OutcomeTable(
        criticalSuccess: PointChange(party: 2), success: PointChange(party: 1),
        failure: PointChange(party: 0), criticalFailure: PointChange(party: -1))

    /// GM Core's diminishing rolls: +1 where regaining ground is possible, nothing, −1, −2.
    public static let diminishing = OutcomeTable(
        criticalSuccess: PointChange(party: 1), success: PointChange(party: 0),
        failure: PointChange(party: -1), criticalFailure: PointChange(party: -2))

    public subscript(degree: DegreeOfSuccess) -> PointChange {
        get {
            switch degree {
            case .criticalSuccess: criticalSuccess
            case .success: success
            case .failure: failure
            case .criticalFailure: criticalFailure
            }
        }
        set {
            switch degree {
            case .criticalSuccess: criticalSuccess = newValue
            case .success: success = newValue
            case .failure: failure = newValue
            case .criticalFailure: criticalFailure = newValue
            }
        }
    }
}
