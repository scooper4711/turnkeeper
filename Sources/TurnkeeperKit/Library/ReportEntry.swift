import Foundation

/// What a GM entered in a report sheet: everything in a draft that doesn't come from the event, the scenario or the
/// party. Kept when the sheet closes without a report, and put back when it opens again (R13.14).
public struct ReportEntry: Codable, Sendable, Hashable {
    public var scenarioID: UUID
    public var partyID: UUID
    public var date: Date
    public var gmSocietyID: String
    public var gmCharacterNumber: String
    public var flags: ReportFlags
    public var tableReputation: Int
    public var players: [Marks]

    /// What was special about one player's session, by the party member's ID.
    public struct Marks: Codable, Sendable, Hashable {
        public var id: UUID
        public var isSlowTrack: Bool
        public var usesReplay: Bool
        public var died: Bool
    }
}

public extension ReportDraft {
    /// What the GM entered in this draft.
    var entry: ReportEntry {
        ReportEntry(
            scenarioID: scenarioID, partyID: partyID, date: date, gmSocietyID: gmSocietyID,
            gmCharacterNumber: gmCharacterNumber, flags: flags, tableReputation: tableReputation,
            players: players.map {
                ReportEntry.Marks(id: $0.id, isSlowTrack: $0.isSlowTrack, usesReplay: $0.usesReplay, died: $0.died)
            })
    }

    /// Puts back what the GM entered before. The players are the table's of today: one who has left since is
    /// passed over, and one who joined keeps a fresh row.
    mutating func restore(_ entry: ReportEntry) {
        date = entry.date
        gmSocietyID = entry.gmSocietyID
        gmCharacterNumber = entry.gmCharacterNumber
        flags = entry.flags
        tableReputation = entry.tableReputation
        for index in players.indices {
            guard let marks = entry.players.first(where: { $0.id == players[index].id }) else { continue }
            players[index].isSlowTrack = marks.isSlowTrack
            players[index].usesReplay = marks.usesReplay
            players[index].died = marks.died
        }
    }
}
