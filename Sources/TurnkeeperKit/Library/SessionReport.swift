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
    /// The GM's name as paizo.com's form filled it in from the ID. Nil when it gave none, and for a report kept
    /// without paizo.com's answer: one marked as reported by hand, or made before names were kept. Optional so
    /// that a report without it is written as it always was.
    public var gmName: String?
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
    /// The character's name as paizo.com's form filled it in from the numbers; nil where `SessionReport.gmName` is.
    public var paizoName: String?

    /// The name to show for who was reported: paizo.com's, else the character's in Turnkeeper when it was sent.
    public var reportedName: String { paizoName ?? name }

    public init(id: UUID, name: String, societyID: String, characterNumber: String) {
        self.id = id
        self.name = name
        self.societyID = societyID
        self.characterNumber = characterNumber
    }
}

/// A table that has reported a scenario: its line under Reported to Paizo, who its newest report named (R13.12.2),
/// and the table to forget it for.
public struct ReportedTable: Identifiable, Hashable, Sendable {
    public let partyID: UUID
    public let line: String
    /// "GM Jane Doe (123456)", or "GM 123456" when paizo.com gave no name.
    public let gm: String
    /// "Valeros, Kyra, Merisiel": the characters reported, by paizo.com's names where it gave them.
    public let players: String
    /// A reminder for each character paizo.com calls something else than Turnkeeper did (R13.12.3).
    public let nameReminders: [String]

    public var id: UUID { partyID }
}

public extension SessionReport {
    /// The longest name kept from paizo.com's page.
    static let nameLimit = 80

    /// Keeps what paizo.com called the GM and each character, by row, in the order the players were sent. The
    /// names are text from a web page: each is kept as one line of at most `nameLimit` characters, and an empty
    /// one isn't kept.
    mutating func keepNames(gm: String, players names: [String]) {
        gmName = Self.cleaned(gm)
        for (index, name) in names.enumerated() where players.indices.contains(index) {
            players[index].paizoName = Self.cleaned(name)
        }
    }

    private static func cleaned(_ name: String) -> String? {
        let words = name.components(separatedBy: .whitespacesAndNewlines.union(.controlCharacters))
        let line = String(words.filter { !$0.isEmpty }.joined(separator: " ").prefix(nameLimit))
        return line.isEmpty ? nil : line
    }

    /// The GM a line shows: by paizo.com's name and Org Play ID, or the ID alone.
    var gmLine: String { gmName.map { "GM \($0) (\(gmSocietyID))" } ?? "GM \(gmSocietyID)" }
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
            return ReportedTable(partyID: report.partyID, line: "\(party?.name ?? "A deleted table"), \(report.day)",
                                 gm: report.gmLine,
                                 players: report.players.map(\.reportedName).joined(separator: ", "),
                                 nameReminders: report.nameReminders)
        }
    }

    /// A scenario's reports, newest first.
    func reports(of scenarioID: UUID) -> [SessionReport] {
        reports.filter { $0.scenarioID == scenarioID && !$0.isDeleted }.sorted { $0.reportedAt > $1.reportedAt }
    }
}
