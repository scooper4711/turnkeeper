import Bestiary
import Foundation

/// What puts a table's Table Buddies at a scenario's level (R6.8): the scenario's levels and scheme, as the rules
/// read them (`Library.levels(of:)`), and where the pregens come from.
public struct TableBuddyRules: Sendable {
    public var levels: ScenarioLevels
    public var source: any PregenSource

    public init(levels: ScenarioLevels, source: any PregenSource) {
        self.levels = levels
        self.source = source
    }
}

public extension Library {
    /// Whether a table's Table Buddies play at the level a scenario calls for. A session's table never does: each
    /// seat, a pregen's too, plays at the level the GM gave it (R14.20.2).
    func settlesTableBuddies(of table: Party) -> Bool {
        settlesTableBuddies(of: table, in: orgPlaySessionIndex)
    }

    /// Whether a table's Table Buddies play at the scenario's level, with the sessions looked up in an index built
    /// from this library's sessions, which callers that ask often keep (the challenge points ask on every render).
    func settlesTableBuddies(of table: Party, in sessions: OrgPlaySessionIndex) -> Bool {
        sessions.sessionIDsByTableID[table.id] == nil
    }

    /// The table with its Table Buddies at the scenario's level, as a fight starts it; a session's table as it is.
    func settlingTableBuddies(of table: Party, by rules: TableBuddyRules) -> Party {
        settlingTableBuddies(of: table, by: rules, in: orgPlaySessionIndex)
    }

    /// `settlingTableBuddies(of:by:)` with the sessions looked up in a kept index.
    func settlingTableBuddies(of table: Party, by rules: TableBuddyRules, in sessions: OrgPlaySessionIndex)
        -> Party {
        guard settlesTableBuddies(of: table, in: sessions) else { return table }
        return table.settlingTableBuddies(levels: rules.levels, source: rules.source)
    }

    /// The present Table Buddies a table's challenge points name. On a session's table only its Table Buddy seats,
    /// by the seat, not a person playing an iconic (R14.27.3); on any other table the members linked to a pregen.
    func presentTableBuddies(of table: Party) -> [PartyMember] {
        presentTableBuddies(of: table, in: orgPlaySessionIndex)
    }

    /// `presentTableBuddies(of:)` with the session looked up in a kept index.
    func presentTableBuddies(of table: Party, in sessions: OrgPlaySessionIndex) -> [PartyMember] {
        guard let sessionID = sessions.sessionIDsByTableID[table.id],
              let session = orgPlaySessions.first(where: { $0.id == sessionID }) else {
            return table.presentTableBuddies
        }
        let buddies = Set(session.seats.filter(\.isTableBuddy).map(\.id))
        return table.presentMembers.filter { buddies.contains($0.id) }
    }

    /// " (Ezren at level 3)" after a table's points, naming its present Table Buddies; empty with none.
    func tableBuddiesNote(of table: Party) -> String {
        tableBuddiesNote(of: table, in: orgPlaySessionIndex)
    }

    /// `tableBuddiesNote(of:)` with the session looked up in a kept index.
    func tableBuddiesNote(of table: Party, in sessions: OrgPlaySessionIndex) -> String {
        let buddies = presentTableBuddies(of: table, in: sessions)
        let names = buddies.map { "\($0.name) at level \($0.level ?? table.level)" }
        return names.isEmpty ? "" : " (\(names.joined(separator: ", ")))"
    }

    /// The table whose challenge points pick the scenario's difficulty (see `Party.countingTableBuddies`); a
    /// session's table counts each seat at its own level.
    func countingTableBuddies(of table: Party, by rules: TableBuddyRules) -> Party {
        countingTableBuddies(of: table, by: rules, in: orgPlaySessionIndex)
    }

    /// `countingTableBuddies(of:by:)` with the sessions looked up in a kept index.
    func countingTableBuddies(of table: Party, by rules: TableBuddyRules, in sessions: OrgPlaySessionIndex)
        -> Party {
        guard settlesTableBuddies(of: table, in: sessions) else { return table }
        return table.countingTableBuddies(levels: rules.levels, source: rules.source)
    }
}
