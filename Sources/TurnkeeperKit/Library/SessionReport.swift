import Foundation

/// A session reported to Paizo: which table played a scenario, when, and what was sent. It marks the table as
/// reported, and remembers the report so the next one, or a second try, can start from it.
public struct SessionReport: LibraryRecord, Hashable {
    public var id = UUID()
    public var scenarioID: UUID
    public var partyID: UUID
    /// The day the session was played, as "2026-12-04": a calendar day, the same in every time zone.
    public var day: String
    /// The scenario's name when it was reported.
    public var scenarioName: String
    public var gmSocietyID: String
    /// The GM's character that got the credit.
    public var gmCharacterNumber: String
    /// The reputation the table earned, in Pathfinder Society. Starfinder Society reports none.
    public var tableReputation: Int
    public var flags: ReportFlags
    public var players: [ReportedPlayer]
    /// When paizo.com took the report.
    public var reportedAt: Date
    public var modifiedAt = Date()
    public var deletedAt: Date?
    public var sharedVersion: Date?
    public var sharedVersions: [Date]?

    public init(scenarioID: UUID, partyID: UUID, day: String, scenarioName: String, reportedAt: Date = Date()) {
        self.scenarioID = scenarioID
        self.partyID = partyID
        self.day = day
        self.scenarioName = scenarioName
        self.reportedAt = reportedAt
        gmSocietyID = ""
        gmCharacterNumber = ""
        tableReputation = 0
        flags = ReportFlags()
        players = []
    }
}

/// The reporting checkboxes A to D, whose meaning each scenario gives.
public struct ReportFlags: Codable, Sendable, Hashable {
    public static let all = ["A", "B", "C", "D"]

    /// The boxes checked, as letters in order: "AC".
    public private(set) var letters = ""

    public init() {}

    /// Whether a box is checked, by its letter.
    public subscript(letter: String) -> Bool {
        get { letters.contains(letter) }
        set {
            let checked = Self.all.filter { $0 == letter ? newValue : letters.contains($0) }
            letters = checked.joined()
        }
    }
}

/// One player in a report, as sent.
public struct ReportedPlayer: Codable, Sendable, Hashable, Identifiable {
    /// The party member's ID.
    public var id: UUID
    /// The character's name in Turnkeeper.
    public var name: String
    public var societyID: String
    public var characterNumber: String
    /// Slow advancement: half the reputation, rounded up.
    public var isSlowTrack = false
    /// Played the scenario before and spends a replay for credit.
    public var usesReplay = false
    /// The character died, and earns no reputation.
    public var died = false
    /// Whether paizo.com knew the character. It doesn't know a new player's card that isn't claimed yet.
    public var isKnownToPaizo = true

    public init(id: UUID, name: String, societyID: String, characterNumber: String) {
        self.id = id
        self.name = name
        self.societyID = societyID
        self.characterNumber = characterNumber
    }
}

/// A table that has reported a scenario: its line under Reported to Paizo, and the table to forget it for.
public struct ReportedTable: Identifiable, Hashable, Sendable {
    public let partyID: UUID
    public let line: String

    public var id: UUID { partyID }
}

public extension Library {
    /// The newest report of this table for this scenario; nil when it hasn't been reported.
    func lastReport(scenarioID: UUID, partyID: UUID) -> SessionReport? {
        reports(of: scenarioID).first { $0.partyID == partyID }
    }

    /// Each table that has reported the scenario, with the day of its newest report: "Friday table, 2026-12-04".
    /// A table since deleted keeps its line, as "A deleted table".
    func reportedTables(of scenarioID: UUID) -> [ReportedTable] {
        var seen = Set<UUID>()
        return reports(of: scenarioID).filter { seen.insert($0.partyID).inserted }.map { report in
            let party = parties.first { $0.id == report.partyID && !$0.isDeleted }
            return ReportedTable(partyID: report.partyID, line: "\(party?.name ?? "A deleted table"), \(report.day)")
        }
    }

    /// A scenario's reports, newest first.
    func reports(of scenarioID: UUID) -> [SessionReport] {
        reports.filter { $0.scenarioID == scenarioID && !$0.isDeleted }.sorted { $0.reportedAt > $1.reportedAt }
    }
}
