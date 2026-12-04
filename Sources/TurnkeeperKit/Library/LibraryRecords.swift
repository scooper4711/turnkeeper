import Bestiary
import Foundation

/// A record that can be shared between devices: it has a stable ID, the time it last changed, and a
/// tombstone instead of being removed, so a deletion on one device reaches the other.
public protocol LibraryRecord: Codable, Sendable, Identifiable, Equatable where ID == UUID {
    var id: UUID { get }
    var modifiedAt: Date { get set }
    var deletedAt: Date? { get set }
    /// The `modifiedAt` of the version last received from another device. Kept for libraries and devices
    /// from before `sharedVersions`.
    var sharedVersion: Date? { get set }
    /// The `modifiedAt` of each recent version this record has sent to or received from another device, so a
    /// merge can tell an older version of the same record from an edit made on the other side. Nil in
    /// libraries saved before it was kept.
    var sharedVersions: [Date]? { get set }
}

public extension LibraryRecord {
    var isDeleted: Bool { deletedAt != nil }
}

/// A campaign or organized play season. Its game sets the board's look and the bestiary's default.
public struct Campaign: LibraryRecord, Hashable {
    public var id = UUID()
    public var name: String
    public var game: Game
    /// Organized play (PFS or SFS): several parties, difficulty variants and Society numbers. Off for a home
    /// campaign or adventure path, which has one party and one version of each adventure.
    public var isSociety: Bool
    /// The Organized Play event's ID. Information only for now.
    public var eventID = ""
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
        case id, name, game, isSociety, eventID, modifiedAt, deletedAt, sharedVersion, sharedVersions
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
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
        sharedVersion = try container.decodeIfPresent(Date.self, forKey: .sharedVersion)
        sharedVersions = try container.decodeIfPresent([Date].self, forKey: .sharedVersions)
    }

    /// What the app calls it: an Event in organized play, else a Campaign.
    public var kindTitle: String { isSociety ? "Event" : "Campaign" }
    /// What its sessions are called.
    public var scenarioTitle: String { isSociety ? "Scenario" : "Adventure" }
    public var allowsMultipleParties: Bool { isSociety }
    public var allowsDifficultyVariants: Bool { isSociety }
}

/// The player characters. Players track their own HP, so a member is a name and level, with a character
/// sheet when linked to one.
public struct Party: LibraryRecord, Hashable {
    public var id = UUID()
    public var campaignID: UUID
    public var name: String
    public var level: Int
    public var members: [PartyMember]
    /// Members taken out, so the removal carries across a sync.
    public var removedMembers: [RemovedMember] = []
    /// Member IDs in the order the players sit around the table, for the voice initiative screen. Members not in
    /// it come after the seated ones.
    public var seating: [UUID] = []
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(campaignID: UUID, name: String, level: Int, members: [PartyMember] = []) {
        self.campaignID = campaignID
        self.name = name
        self.level = level
        self.members = members
    }

    private enum CodingKeys: String, CodingKey {
        case id, campaignID, name, level, members, removedMembers, seating, modifiedAt, deletedAt, sharedVersion
        case sharedVersions
    }

    /// Libraries saved before removals were recorded have none, and ones saved before seating have no one seated.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        campaignID = try container.decode(UUID.self, forKey: .campaignID)
        name = try container.decode(String.self, forKey: .name)
        level = try container.decode(Int.self, forKey: .level)
        members = try container.decode([PartyMember].self, forKey: .members)
        removedMembers = try container.decodeIfPresent([RemovedMember].self, forKey: .removedMembers) ?? []
        seating = try container.decodeIfPresent([UUID].self, forKey: .seating) ?? []
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
        sharedVersion = try container.decodeIfPresent(Date.self, forKey: .sharedVersion)
        sharedVersions = try container.decodeIfPresent([Date].self, forKey: .sharedVersions)
    }

    /// The players at the table this session, which is what encounter budgets are worked out for.
    public var presentMembers: [PartyMember] { members.filter { !$0.isAway } }

    /// An encounter budget for this party's level and the players present.
    public var budget: EncounterBudget { EncounterBudget(partyLevel: level, partySize: presentMembers.count) }
}

public struct PartyMember: Codable, Sendable, Hashable, Identifiable {
    public var id = UUID()
    public var name: String
    /// Not at the table this session: left out of budgets, and waiting on the bench in fights.
    public var isAway = false
    /// The character's own level, for challenge points. Nil means the party's level.
    public var level: Int?
    /// The imported character sheet, for the PC's battle card. Nil for a quick PC.
    public var sheet: Creature?
    /// Where the sheet came from, so it can be refreshed.
    public var link: CharacterLink?
    /// Max HP typed by the GM, shown on the card only; imports never change it.
    public var maxHitPoints: Int?
    /// The real person playing the character, shown after its name in the GM's view when turned on.
    public var playerName = ""
    /// The GM's notes about the player, such as their Discord handle.
    public var notes = ""
    /// The player's Organized Play Society ID, shown in society events only.
    public var societyID = ""
    /// The character's number under that Society ID.
    public var characterNumber = ""
    /// When this member last changed, so a sync keeps each member's latest edit. Stamped by `Library.save`.
    public var modifiedAt = Date.distantPast

    public init(name: String) {
        self.name = name
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, isAway, level, sheet, link, maxHitPoints, playerName, notes, societyID, characterNumber
        case modifiedAt
    }

    /// Libraries saved before players could be away have no `isAway`, and read as present; ones saved before
    /// player names and notes have neither, and read as blank; ones saved before members were stamped read as
    /// never changed; ones saved before Society numbers have none.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        isAway = try container.decodeIfPresent(Bool.self, forKey: .isAway) ?? false
        level = try container.decodeIfPresent(Int.self, forKey: .level)
        sheet = try container.decodeIfPresent(Creature.self, forKey: .sheet)
        link = try container.decodeIfPresent(CharacterLink.self, forKey: .link)
        maxHitPoints = try container.decodeIfPresent(Int.self, forKey: .maxHitPoints)
        playerName = try container.decodeIfPresent(String.self, forKey: .playerName) ?? ""
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        societyID = try container.decodeIfPresent(String.self, forKey: .societyID) ?? ""
        characterNumber = try container.decodeIfPresent(String.self, forKey: .characterNumber) ?? ""
        modifiedAt = try container.decodeIfPresent(Date.self, forKey: .modifiedAt) ?? .distantPast
    }
}

/// A scenario or adventure chapter: ordered encounters, each planned at every difficulty in the scheme.
public struct Scenario: LibraryRecord, Hashable {
    public var id = UUID()
    public var campaignID: UUID
    public var name: String
    public var notes = ""
    public var levelRange = ""
    /// Difficulty labels, such as "10–12 CP" and "16–18 CP", or "Easier", "Base" and "Harder".
    public var variantLabels: [String]
    /// The variant last run, as saved by older versions. The last fight's session says it now, so starting a
    /// fight doesn't edit the scenario (see `Library.lastRunVariantLabel(in:)`).
    public var lastVariantLabel = ""
    public var sortIndex = 0
    /// The scenario's code as paizo.com writes it ("#6-04", "Bounty #10"), from the Warhorn lookup; empty when not
    /// looked up. Reporting a session to Paizo finds the scenario by it.
    public var code = ""
    /// The address of the scenario's cover, from the Warhorn lookup. Only the address syncs.
    public var coverURL: URL?
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(campaignID: UUID, name: String, variantLabels: [String] = VariantScheme.single.labels) {
        self.campaignID = campaignID
        self.name = name
        self.variantLabels = variantLabels.isEmpty ? VariantScheme.single.labels : variantLabels
    }

    private enum CodingKeys: String, CodingKey {
        case id, campaignID, name, notes, levelRange, variantLabels, lastVariantLabel, sortIndex, code, coverURL
        case modifiedAt, deletedAt, sharedVersion, sharedVersions
    }

    /// Scenarios saved before the lookup have no code or cover.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        campaignID = try container.decode(UUID.self, forKey: .campaignID)
        name = try container.decode(String.self, forKey: .name)
        notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
        levelRange = try container.decodeIfPresent(String.self, forKey: .levelRange) ?? ""
        variantLabels = try container.decode([String].self, forKey: .variantLabels)
        lastVariantLabel = try container.decodeIfPresent(String.self, forKey: .lastVariantLabel) ?? ""
        sortIndex = try container.decodeIfPresent(Int.self, forKey: .sortIndex) ?? 0
        code = try container.decodeIfPresent(String.self, forKey: .code) ?? ""
        // A cover address that doesn't read as one is dropped rather than losing the scenario: a cover is decoration.
        coverURL = (try? container.decodeIfPresent(URL.self, forKey: .coverURL)) ?? nil
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
        sharedVersion = try container.decodeIfPresent(Date.self, forKey: .sharedVersion)
        sharedVersions = try container.decodeIfPresent([Date].self, forKey: .sharedVersions)
    }

    /// A scenario that was never looked up is written exactly as before the lookup, so its sync digest doesn't
    /// change and an upgrade doesn't make conflict copies.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(campaignID, forKey: .campaignID)
        try container.encode(name, forKey: .name)
        try container.encode(notes, forKey: .notes)
        try container.encode(levelRange, forKey: .levelRange)
        try container.encode(variantLabels, forKey: .variantLabels)
        try container.encode(lastVariantLabel, forKey: .lastVariantLabel)
        try container.encode(sortIndex, forKey: .sortIndex)
        if !code.isEmpty { try container.encode(code, forKey: .code) }
        try container.encodeIfPresent(coverURL, forKey: .coverURL)
        try container.encode(modifiedAt, forKey: .modifiedAt)
        try container.encodeIfPresent(deletedAt, forKey: .deletedAt)
        try container.encodeIfPresent(sharedVersion, forKey: .sharedVersion)
        try container.encodeIfPresent(sharedVersions, forKey: .sharedVersions)
    }

    /// The difficulty an encounter opens at, when the party's challenge points pick none: Base for a new
    /// encounter (nothing planned yet), else `lastRun`, else Base, else the first.
    public func startingVariantLabel(for encounter: Encounter, lastRun: String) -> String {
        guard encounter.variants.contains(where: \.isPlanned), variantLabels.contains(lastRun) else {
            return baseVariantLabel
        }
        return lastRun
    }

    /// The one difficulty a campaign outside Society play plans and runs: Base, else the first.
    public var baseVariantLabel: String {
        variantLabels.contains(VariantScheme.baseLabel) ? VariantScheme.baseLabel : variantLabels[0]
    }
}

/// Preset difficulty schemes. The labels stay editable; these just fill them in.
public enum VariantScheme: String, CaseIterable, Sendable {
    case challengePointsLowTier
    case challengePointsHighTier
    case easierBaseHarder
    case single

    /// The middle difficulty of Easier, Base and Harder.
    public static let baseLabel = "Base"

    public var title: String {
        switch self {
        case .challengePointsLowTier: return "Challenge Points, low tier"
        case .challengePointsHighTier: return "Challenge Points, high tier"
        case .easierBaseHarder: return "Easier, Base, Harder"
        case .single: return "One version"
        }
    }

    /// The schemes a Society scenario is offered: it always has difficulties, so there is no "One version".
    public static var societyChoices: [VariantScheme] { allCases.filter { $0 != .single } }

    public var labels: [String] {
        switch self {
        case .challengePointsLowTier: return ["8–9 CP", "10–11 CP", "12–13 CP", "14–15 CP", "16–18 CP"]
        case .challengePointsHighTier: return ["16–18 CP", "19–22 CP", "23–27 CP", "28–32 CP", "33–42 CP"]
        case .easierBaseHarder: return ["Easier", "Base", "Harder"]
        case .single: return ["Standard"]
        }
    }
}
