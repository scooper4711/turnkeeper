import Foundation

/// The layout of stored records, for `library.json` and iCloud alike. A build reads every format up to `current`, and
/// holds back or refuses anything later rather than drop what it can't read. Each format has a name, so raising
/// `current` moves no record that doesn't need it.
///
/// Raise `current` with any stored value an older build can't read, such as a new case of a stored enum, and require
/// it in `required(for:)` only of the records that use the value, so older builds keep reading the rest.
/// `StoredFormatTests` fails to compile when a stored enum gains a case, as a reminder.
public enum StoredFormat {
    /// 2 came with the Society setting and Society numbers: a build from before them would save a record without them,
    /// and so undo them on every device. 3 came with the Victory Point subsystems, and 4 with a scenario's code and
    /// cover from Warhorn, for the same reason.
    public static let current: Int64 = scenarioLookup
    static let beforeSubsystems: Int64 = 2
    static let subsystems: Int64 = 3
    static let scenarioLookup: Int64 = 4

    /// The oldest format that holds everything in the record: 4 for a scenario with a code or a cover, 3 for an
    /// encounter that is a subsystem and a session that runs one, 2 for the rest.
    public static func required(for record: any LibraryRecord) -> Int64 {
        switch record {
        case let scenario as Scenario: scenario.isLookedUp ? scenarioLookup : beforeSubsystems
        case let encounter as Encounter: encounter.hasSubsystem ? subsystems : beforeSubsystems
        case let session as CombatSession: session.subsystem != nil ? subsystems : beforeSubsystems
        default: beforeSubsystems
        }
    }

    /// The oldest format that holds every record in the library.
    public static func required(for library: Library) -> Int64 {
        let records: [any LibraryRecord] = library.scenarios + library.encounters + library.sessions
        return records.map(required(for:)).max() ?? beforeSubsystems
    }
}
