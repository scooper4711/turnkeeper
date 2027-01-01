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
    /// and so undo them on every device. 3 came with the Victory Point subsystems, 4 with a scenario's cover from
    /// Warhorn, 5 with reports to Paizo and an event's default GM, and 6 with Society sessions and People, for the
    /// same reason. 7 came with a session's kept form: iCloud needs no format for it, as a build that doesn't know
    /// the kind skips it, but such a build on the same device would write `library.json` back without the forms,
    /// and they would never come back to that device, since its sync state says they are in step. 8 came with
    /// creatures' own names in an encounter, which an older build would save away.
    public static let current: Int64 = creatureNames
    static let beforeSubsystems: Int64 = 2
    static let subsystems: Int64 = 3
    static let scenarioLookup: Int64 = 4
    static let reporting: Int64 = 5
    static let orgPlay: Int64 = 6
    static let orgPlayForms: Int64 = 7
    static let creatureNames: Int64 = 8

    /// The oldest format that holds everything in the record: 8 for an encounter that names a creature, 7 for a
    /// session's kept form, deleted or not, 6 for a Society session and a person, 5 for a report to Paizo and for a
    /// campaign with a default GM, 4 for a scenario with a cover, 3 for an encounter that is a subsystem and a session
    /// that runs one, 2 for the rest.
    public static func required(for record: any LibraryRecord) -> Int64 {
        switch record {
        case is OrgPlayForm: orgPlayForms
        case is OrgPlaySession, is OrgPlayPlayer: orgPlay
        case is SessionReport: reporting
        case let campaign as Campaign: campaign.defaultGMID.isEmpty ? beforeSubsystems : reporting
        case let scenario as Scenario: scenario.coverURL != nil ? scenarioLookup : beforeSubsystems
        case let encounter as Encounter where encounter.namesCreatures: creatureNames
        case let encounter as Encounter: encounter.hasSubsystem ? subsystems : beforeSubsystems
        case let session as CombatSession: session.subsystem != nil ? subsystems : beforeSubsystems
        default: beforeSubsystems
        }
    }

    /// The oldest format that holds every record in the library. The campaigns' order asks for none: an older build on
    /// this device writes the file back without it, and the campaigns are by name until the next move (R3.2c).
    public static func required(for library: Library) -> Int64 {
        let records: [any LibraryRecord] = library.campaigns + library.reports + library.scenarios
            + library.encounters + library.sessions + library.orgPlaySessions + library.orgPlayPlayers
            + library.orgPlayForms
        return records.map(required(for:)).max() ?? beforeSubsystems
    }
}
