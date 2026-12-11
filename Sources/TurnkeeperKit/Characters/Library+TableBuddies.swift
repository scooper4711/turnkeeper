import Bestiary
import Foundation

/// What puts a table's Table Buddies at a scenario's level (R6.8): the campaign's game, the scenario's levels and
/// where the pregens come from.
public struct TableBuddyRules: Sendable {
    public var game: Game
    public var levelRange: String
    public var source: any PregenSource

    public init(game: Game, levelRange: String, source: any PregenSource) {
        self.game = game
        self.levelRange = levelRange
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
        return table.settlingTableBuddies(game: rules.game, levelRange: rules.levelRange, source: rules.source)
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
        return table.countingTableBuddies(game: rules.game, levelRange: rules.levelRange, source: rules.source)
    }
}
