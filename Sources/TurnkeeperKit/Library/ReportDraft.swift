import Bestiary
import Foundation

/// A report to Paizo while the GM fills it in: one table's session of a scenario. It starts from the table's
/// players who aren't away (Table Buddies left out) and the event's default GM, and turns into what the form is
/// filled from (`submission`) and the record kept afterward (`report(unknownPlayers:)`).
public struct ReportDraft: Sendable, Hashable {
    /// The reputation a Pathfinder Society table can earn.
    public static let reputationChoices = [4, 2, 1, 0]

    public let scenarioID: UUID
    public let scenarioName: String
    /// The scenario's code as paizo.com writes it, read from its name; empty when the name has none.
    public let scenarioCode: String
    public let game: Game
    public let eventID: String
    public var partyID: UUID
    public var date: Date
    public var gmSocietyID: String
    public var gmCharacterNumber = ""
    public var flags = ReportFlags()
    public var tableReputation = ReportDraft.reputationChoices[0]
    public var players: [ReportedPlayer]

    public init(campaign: Campaign, scenario: Scenario, party: Party, date: Date = Date()) {
        scenarioID = scenario.id
        scenarioName = scenario.name
        scenarioCode = scenario.code
        game = campaign.game
        eventID = campaign.eventID
        partyID = party.id
        self.date = date
        gmSocietyID = campaign.defaultGMID
        players = Self.players(of: party)
    }

    /// Switches to another table, keeping the date, the GM and the checkboxes.
    public mutating func choose(_ party: Party) {
        partyID = party.id
        players = Self.players(of: party)
    }

    /// The players at the table: every member who isn't away. A Table Buddy, a pregen the GM added to fill out
    /// the table, is no one's character and isn't reported.
    static func players(of party: Party) -> [ReportedPlayer] {
        party.presentMembers.filter { !$0.isTableBuddy }.map {
            ReportedPlayer(id: $0.id, name: $0.name, societyID: $0.societyID, characterNumber: $0.characterNumber)
        }
    }

    /// Whether the report carries reputation: Pathfinder Society does, Starfinder Society doesn't.
    public var reportsReputation: Bool { game == .pathfinder }

    // MARK: What Submit needs

    /// What is still missing, a sentence each; empty when the report can be sent.
    public var problems: [String] {
        var problems: [String] = []
        if SocietyNumber.digits(eventID, limit: .max).isEmpty { problems.append("The event has no Event ID.") }
        if gmSocietyID.isEmpty { problems.append("The GM's Org Play ID is missing.") }
        if players.isEmpty { problems.append("No player at this table is present.") }
        let unnumbered = players.filter { $0.societyID.isEmpty || $0.characterNumber.isEmpty }.map(\.name)
        if !unnumbered.isEmpty {
            problems.append("Missing an Org Play ID or character number: \(unnumbered.joined(separator: ", ")).")
        }
        return problems
    }

    public var canSubmit: Bool { problems.isEmpty }

    // MARK: What is sent

    /// The reputation a player is reported with: the table's, or half of it, rounded up, on the slow track.
    public static func reputation(table: Int, slowTrack: Bool) -> Int {
        slowTrack ? (table + 1) / 2 : table
    }

    /// The date as paizo.com's form takes it, MM/DD/YYYY.
    public static func formDate(_ date: Date, timeZone: TimeZone = .current) -> String {
        let parts = dayParts(of: date, timeZone: timeZone)
        return String(format: "%02d/%02d/%04d", parts.month ?? 1, parts.day ?? 1, parts.year ?? 1)
    }

    /// The date as the record keeps it, "2026-12-04".
    public static func day(_ date: Date, timeZone: TimeZone = .current) -> String {
        let parts = dayParts(of: date, timeZone: timeZone)
        return String(format: "%04d-%02d-%02d", parts.year ?? 1, parts.month ?? 1, parts.day ?? 1)
    }

    /// The day a moment falls on where the GM is, always in the Gregorian calendar: paizo.com takes no other, and a
    /// device set to the Buddhist or the Japanese calendar would otherwise send the year 2569 or 8.
    private static func dayParts(of date: Date, timeZone: TimeZone) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    /// What the form is filled from.
    public func submission(timeZone: TimeZone = .current) -> ReportSubmission {
        ReportSubmission(
            eventID: SocietyNumber.digits(eventID, limit: .max),
            sessionType: game == .pathfinder ? "4" : "5",
            scenarioNeedle: scenarioCode.isEmpty ? scenarioName : scenarioCode + ":",
            date: Self.formDate(date, timeZone: timeZone),
            gmNumber: gmSocietyID, gmCharacterNumber: gmCharacterNumber,
            gmReputation: reportsReputation ? String(tableReputation) : "",
            flags: ReportFlags.all.map { flags[$0] },
            players: players.map(submitted))
    }

    private func submitted(_ player: ReportedPlayer) -> ReportSubmission.Player {
        let earns = reportsReputation && !player.died
        let reputation = Self.reputation(table: tableReputation, slowTrack: player.isSlowTrack)
        return ReportSubmission.Player(
            number: player.societyID, characterNumber: player.characterNumber, name: player.name,
            reputation: earns ? String(reputation) : "", usesReplay: player.usesReplay, died: player.died)
    }

    // MARK: What is kept

    /// The record of the report, once paizo.com has taken it. `unknownPlayers` are the members paizo.com didn't
    /// know and the GM sent anyway.
    public func report(unknownPlayers: Set<UUID> = [], at time: Date = Date(),
                       timeZone: TimeZone = .current) -> SessionReport {
        var report = SessionReport(scenarioID: scenarioID, partyID: partyID, day: Self.day(date, timeZone: timeZone),
                                   scenarioName: scenarioName, reportedAt: time)
        report.gmSocietyID = gmSocietyID
        report.gmCharacterNumber = gmCharacterNumber
        report.tableReputation = reportsReputation ? tableReputation : 0
        report.flags = flags
        report.players = players.map { player in
            var sent = player
            sent.isKnownToPaizo = !unknownPlayers.contains(player.id)
            return sent
        }
        return report
    }

    /// Takes the GM, and each player's slow track, from the table's last report, so a second try starts where the
    /// first one stopped. Replay and Died belong to one session and aren't carried over.
    public mutating func prefill(from last: SessionReport) {
        if gmSocietyID.isEmpty { gmSocietyID = last.gmSocietyID }
        gmCharacterNumber = last.gmCharacterNumber
        for index in players.indices {
            guard let before = last.players.first(where: { $0.id == players[index].id }) else { continue }
            players[index].isSlowTrack = before.isSlowTrack
        }
    }
}

/// A report as paizo.com's form takes it: every value a string or a checkbox, ready to hand to the page's script.
public struct ReportSubmission: Codable, Sendable, Hashable {
    /// The Event ID's digits, to find the event among the account's.
    public var eventID: String
    /// The value of the form's session type: "4" Pathfinder Society (second edition), "5" Starfinder Society
    /// (second edition).
    public var sessionType: String
    /// What the scenario's entry in the form's list contains: its code and a colon ("#6-04:"), or its whole name.
    public var scenarioNeedle: String
    public var date: String
    public var gmNumber: String
    public var gmCharacterNumber: String
    public var gmReputation: String
    /// The checkboxes A to D.
    public var flags: [Bool]
    public var players: [Player]

    public struct Player: Codable, Sendable, Hashable {
        public var number: String
        public var characterNumber: String
        /// Turnkeeper's name for the character, sent only when paizo.com doesn't know it.
        public var name: String
        /// Empty for a death, and for Starfinder Society.
        public var reputation: String
        public var usesReplay: Bool
        public var died: Bool
    }
}
