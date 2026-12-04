import Bestiary
import Foundation

/// A campaign or organized play season. Its game sets the board's look and the bestiary's default.
public struct Campaign: LibraryRecord, Hashable {
    public var id = UUID()
    public var name: String
    public var game: Game
    /// Organized play (PFS or SFS): several parties, difficulty variants and Society numbers. Off for a home
    /// campaign or adventure path, which has one party and one version of each adventure.
    public var isSociety: Bool
    /// The Organized Play event's ID, as paizo.com numbers it. Reporting a session checks that the Paizo account may
    /// report it.
    public var eventID = ""
    /// The Org Play ID of the GM who usually runs the event's tables, which a report starts from.
    public var defaultGMID = ""
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(name: String, game: Game, isSociety: Bool = true) {
        self.name = name
        self.game = game
        self.isSociety = isSociety
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, game, isSociety, eventID, defaultGMID, modifiedAt, deletedAt, sharedVersion, sharedVersions
    }

    /// Libraries saved before the Society setting were all organized play, so they read as society with no
    /// Event ID.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        game = try container.decode(Game.self, forKey: .game)
        isSociety = try container.decodeIfPresent(Bool.self, forKey: .isSociety) ?? true
        eventID = try container.decodeIfPresent(String.self, forKey: .eventID) ?? ""
        defaultGMID = try container.decodeIfPresent(String.self, forKey: .defaultGMID) ?? ""
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
        sharedVersion = try container.decodeIfPresent(Date.self, forKey: .sharedVersion)
        sharedVersions = try container.decodeIfPresent([Date].self, forKey: .sharedVersions)
    }

    /// A campaign without a default GM is written exactly as before there was one, so its sync digest doesn't change
    /// and an upgrade doesn't make every campaign look edited.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(game, forKey: .game)
        try container.encode(isSociety, forKey: .isSociety)
        try container.encode(eventID, forKey: .eventID)
        if !defaultGMID.isEmpty { try container.encode(defaultGMID, forKey: .defaultGMID) }
        try container.encode(modifiedAt, forKey: .modifiedAt)
        try container.encodeIfPresent(deletedAt, forKey: .deletedAt)
        try container.encodeIfPresent(sharedVersion, forKey: .sharedVersion)
        try container.encodeIfPresent(sharedVersions, forKey: .sharedVersions)
    }

    /// What the app calls it: an Event in organized play, else a Campaign.
    public var kindTitle: String { isSociety ? "Event" : "Campaign" }
    /// What its sessions are called.
    public var scenarioTitle: String { isSociety ? "Scenario" : "Adventure" }
    public var allowsMultipleParties: Bool { isSociety }
    public var allowsDifficultyVariants: Bool { isSociety }
}
