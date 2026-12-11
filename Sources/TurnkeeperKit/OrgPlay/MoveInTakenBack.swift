import Foundation

// What a move-in takes back (R14.11.5, R14.11.9). It can run on half of a change, such as a report
// without the session that sent it: at a start after a fetch was cut short, or between two fetches. What it then
// made goes once the rest is here, and every device decides alike from the records it holds (#298).

extension OrgPlaySession {
    /// Whether a move-in built it from the report it points to.
    var isMovedIn: Bool { reportID.map(Self.movedInID(reportID:)) == id }
}

extension Library {
    /// When what a move-in made of half a change is deleted: just after it was made, the same on every device, so
    /// all delete alike and any real change to the record, from any device, wins over the deletion.
    static let moveInTakenBackAt = standInsDeletedAt

    /// Deletes the sessions a move-in shouldn't have built, and the people made only for their seats. Returns
    /// true when anything changed.
    mutating func takeBackMoveIns() -> Bool {
        let hasDeletedTwins = deleteMovedInTwins()
        let hasDeletedPeople = deletePeopleOfTakenBackSessions(twins: Set(sessionsStandingForTwins.keys))
        return hasDeletedTwins || hasDeletedPeople
    }

    /// The session that stands for each deleted twin: the live one that points to the twin's report, the first by
    /// ID of several, so every device picks the same. A twin whose report no live session points to has none.
    var sessionsStandingForTwins: [UUID: UUID] {
        let live = orgPlaySessions.filter { !$0.isDeleted }
        let reporting = Dictionary(live.compactMap { session in session.reportID.map { ($0, session.id) } },
                                   uniquingKeysWith: { $0.uuidString < $1.uuidString ? $0 : $1 })
        let twins = orgPlaySessions.filter { $0.isDeleted && $0.isMovedIn }
        return Dictionary(
            twins.compactMap { twin in twin.reportID.flatMap { reporting[$0] }.map { (twin.id, $0) } },
            uniquingKeysWith: { first, _ in first })
    }

    /// Deletes the people a move-in made only for the seats of the `twins` it has deleted (R14.11.9): still as the
    /// move-in made them, not Me, with no seat in any other session, deleted or not, and not a table's member.
    private mutating func deletePeopleOfTakenBackSessions(twins: Set<UUID>) -> Bool {
        let takenBack = orgPlaySessions.filter { twins.contains($0.id) }
        guard !takenBack.isEmpty else { return false }
        let takenBackIDs = Set(takenBack.map(\.id))
        let madeForThem = Set(takenBack.flatMap(\.seats).map(\.playerID))
        let seatedElsewhere = Set(orgPlaySessions.filter { !takenBackIDs.contains($0.id) }.flatMap(\.seats)
            .map(\.playerID))
        let atTables = tablePeopleIDs
        let strays = Set(orgPlayPlayers.filter { person in
            person.isAsMovedIn && madeForThem.contains(person.id) && !seatedElsewhere.contains(person.id)
                && !atTables.contains(person.id)
        }.map(\.id))
        mark(\.orgPlayPlayers, Self.moveInTakenBackAt) { strays.contains($0.id) }
        return !strays.isEmpty
    }

    /// The people a move-in makes of Society tables' members, by the ID it seeds for each, whether the table or
    /// its event is deleted or not. A session's seats that a fault saved as a table are no table (R14.11.6).
    private var tablePeopleIDs: Set<UUID> {
        let society = Set(campaigns.filter(\.isSociety).map(\.id))
        let sessionTables = Set(orgPlaySessions.map(\.tableID))
        let members = parties.filter { society.contains($0.campaignID) && !sessionTables.contains($0.id) }
            .flatMap(\.members)
        return Set(members.filter { $0.isAPlayersCharacter && !$0.isStandIn }.map { member in
            OrgPlayAdoption.playerID(societyID: member.societyID, playerName: member.playerName,
                                     characterName: member.name)
        })
    }
}

private extension OrgPlayPlayer {
    /// Live, not Me, and still as a move-in made them: nothing has changed them since.
    var isAsMovedIn: Bool { !isDeleted && !isGM && modifiedAt == OrgPlayAdoption.movedInAt }
}
