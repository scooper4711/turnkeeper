import Foundation

/// One run of a Society scenario (R14.1): the day, who sat down on which character, the GM, the difficulty, the
/// fights it ran and the outcome, and its report to Paizo once there is one. Not to be confused with a fight,
/// which the code calls a `CombatSession`.
///
/// Every field a later phase fills in is here from the start: a field added later would be a new field on an
/// existing record, which an older build drops when it saves (R14.10).
public struct OrgPlaySession: LibraryRecord, Hashable {
    public var id = UUID()
    public var campaignID: UUID
    public var scenarioID: UUID
    /// The day it was played, as "2026-12-04": a calendar day, the same in every time zone.
    public var day: String
    /// When it starts, the quarter hour nearest its start until the GM changes it: at a con a GM may run the same
    /// scenario twice in a day. Nil for a session moved in from a report.
    public var startsAt: Date?
    /// Who reports it, when not Me as GM: a host reporting for a GM without reporting rights (R14.8).
    public var gmOverride: SessionGM?
    /// The GM's character that gets the credit, picked per session.
    public var creditCharacterNumber = ""
    public var seats: [Seat] = []
    /// The difficulty the GM chose for the session, a variant label; empty for the one the CP point to.
    public var difficulty = ""
    /// The fights run for this session, in the order they started.
    public var fightIDs: [UUID] = []
    public var outcome = SessionOutcome()
    /// When Wrap Up Session was done; nil while it is being played.
    public var wrappedUpAt: Date?
    /// When the paper form was handed to the event's organizer to report.
    public var handedInAt: Date?
    /// The report to Paizo, once it is reported.
    public var reportID: UUID?
    /// The pictures of its reporting form.
    public var formScans: [FormScan] = []
    /// What the GM notes for the organizer with the form, or for themselves.
    public var notes = ""
    /// When it was started, which tells two runs of a scenario on one day apart, as two con slots.
    public var createdAt = Date()
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(campaignID: UUID, scenarioID: UUID, day: String) {
        self.campaignID = campaignID
        self.scenarioID = scenarioID
        self.day = day
    }

    /// Where the session stands (R14.2).
    public var step: Step {
        if reportID != nil { return .reported }
        if handedInAt != nil { return .handedIn }
        return wrappedUpAt != nil ? .toReport : .playing
    }

    public enum Step: Sendable, Hashable {
        case playing, toReport, handedIn, reported
    }
}

public extension OrgPlaySession {
    /// The session with what Wrap Up shows where nothing was entered (R14.7): each seat's usual XP and no treasure
    /// bundles. Done records this, so the record holds what was on screen.
    func fillingShownOutcome() -> OrgPlaySession {
        var session = self
        session.outcome.treasureBundles = outcome.shownTreasureBundles
        for index in session.seats.indices {
            session.seats[index].experience = session.seats[index].shownExperience
        }
        return session
    }

    /// Reports for the GM with this Org Play ID (R14.8); an empty one is Me as GM. The ID it already reports for
    /// keeps the name paizo.com gave for it.
    mutating func reportFor(gmSocietyID societyID: String) {
        let societyID = societyID.trimmingCharacters(in: .whitespaces)
        guard societyID != gmOverride?.societyID ?? "" else { return }
        gmOverride = societyID.isEmpty ? nil : SessionGM(societyID: societyID)
    }

    /// The people seated in the session, for marking them in Who's here? (R14.12). A Table Buddy is no one.
    var seatedPlayerIDs: Set<UUID> {
        Set(seats.filter { !$0.isTableBuddy }.map(\.playerID))
    }

    /// A person's seat in the session; a person has one at most (R14.12.1).
    func seat(of playerID: UUID) -> Seat? {
        seats.first { $0.playerID == playerID && !$0.isTableBuddy }
    }
}

/// The GM a session reports for, by Org Play ID, with the name paizo.com gave for it once it has.
public struct SessionGM: Codable, Sendable, Hashable {
    public var societyID: String
    public var name: String?

    public init(societyID: String, name: String? = nil) {
        self.societyID = societyID
        self.name = name
    }
}

/// One person at the table, copied as they sat down (R14.4), so later edits to the person don't rewrite it.
public struct Seat: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    /// The person, in `Library.orgPlayPlayers`.
    public var playerID: UUID
    public var characterID: UUID
    public var playerName: String
    public var societyID: String
    public var characterName: String
    public var characterNumber: String
    public var level: Int
    public var isSlowTrack = false
    public var usesReplay = false
    public var died = false
    public var gainedInfamy = false
    /// The XP on the character's chronicle, usually 4, or 2 on slow track; nil until the GM enters it.
    public var experience: Int?
    /// An iconic pregen the GM seated to fill out the table (R14.27): it plays for no one, so it has no person in
    /// People (its `playerID` and `characterID` are its own ID, which no person has) and isn't reported.
    public var isTableBuddy = false
    /// A Table Buddy's pregen, such as `ezren`; empty for every other seat.
    public var pregenKey = ""
    /// The Guide's level for a Table Buddy when the GM last took or kept it, so a level isn't offered again until
    /// the seated players change what the Guide gives (R14.27); nil for every other seat.
    public var guideLevel: Int?

    /// The XP shown until the GM enters it: 4, or 2 on slow track.
    public var shownExperience: Int { experience ?? (isSlowTrack ? 2 : 4) }

    public init(player: OrgPlayPlayer, character: OrgPlayCharacter) {
        playerID = player.id
        characterID = character.id
        playerName = player.name
        societyID = player.societyID
        characterName = character.name
        characterNumber = character.characterNumber
        level = character.level
    }
}

extension Seat {
    /// Decodes a seat; one saved before Table Buddy seats (R14.27) is a player's.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        playerID = try container.decode(UUID.self, forKey: .playerID)
        characterID = try container.decode(UUID.self, forKey: .characterID)
        playerName = try container.decode(String.self, forKey: .playerName)
        societyID = try container.decode(String.self, forKey: .societyID)
        characterName = try container.decode(String.self, forKey: .characterName)
        characterNumber = try container.decode(String.self, forKey: .characterNumber)
        level = try container.decode(Int.self, forKey: .level)
        isSlowTrack = try container.decode(Bool.self, forKey: .isSlowTrack)
        usesReplay = try container.decode(Bool.self, forKey: .usesReplay)
        died = try container.decode(Bool.self, forKey: .died)
        gainedInfamy = try container.decode(Bool.self, forKey: .gainedInfamy)
        experience = try container.decodeIfPresent(Int.self, forKey: .experience)
        isTableBuddy = try container.decodeIfPresent(Bool.self, forKey: .isTableBuddy) ?? false
        pregenKey = try container.decodeIfPresent(String.self, forKey: .pregenKey) ?? ""
        guideLevel = try container.decodeIfPresent(Int.self, forKey: .guideLevel)
    }
}

/// What the wrap-up records (R14.7).
public struct SessionOutcome: Codable, Sendable, Hashable {
    public var flags = ReportFlags()
    /// The table's reputation in Pathfinder Society; Starfinder Society has none.
    public var tableReputation = ReportDraft.reputationChoices[0]
    /// The bonus faction goal was met, in Pathfinder Society.
    public var metBonusFactionGoal = false
    /// How many of the scenario's treasure bundles the table earned, for the chronicles; nil until the GM enters it.
    public var treasureBundles: Int?

    /// The treasure bundles shown until the GM enters them: none.
    public var shownTreasureBundles: Int { treasureBundles ?? 0 }

    public init() {}
}

/// A picture of the session's reporting form, kept as a file the way a handout's image is.
public struct FormScan: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var fileName: String
    public var scannedAt: Date

    public init(fileName: String, scannedAt: Date = Date()) {
        self.fileName = fileName
        self.scannedAt = scannedAt
    }
}
