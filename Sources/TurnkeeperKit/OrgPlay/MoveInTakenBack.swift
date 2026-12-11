import Foundation

// What a move-in takes back (R14.11.5, R14.11.9 to R14.11.11). It can run on half of a change, such as a report
// without the session that sent it: at a start after a fetch was cut short, or between two fetches. What it then
// made goes once the rest is here, and every device decides alike from the records it holds (#298).

extension OrgPlaySession {
    /// Whether a move-in built it from the report it points to.
    var isMovedIn: Bool { reportID.map(Self.movedInID(reportID:)) == id }

    /// Live, and still as a move-in made it: nothing has changed it since.
    var isAsMovedIn: Bool { !isDeleted && isMovedIn && modifiedAt == OrgPlayAdoption.movedInAt }
}

extension Library {
    /// When what a move-in made of half a change is deleted: just after it was made, the same on every device, so
    /// all delete alike and any real change to the record, from any device, wins over the deletion.
    static let moveInTakenBackAt = standInsDeletedAt

    /// Deletes the sessions a move-in shouldn't have built, moves the forms kept on them, and deletes the people
    /// made only for their seats. Returns true when anything changed.
    mutating func takeBackMoveIns() -> Bool {
        let hasDeletedSessions = [deleteMovedInTwins(), deleteMovedInGhosts()].contains(true)
        let standingFor = sessionsStandingForTwins
        let hasMovedForms = moveFormsOffTwins(to: standingFor)
        let hasDeletedPeople = deletePeopleOfTakenBackSessions(twins: Set(standingFor.keys))
        return hasDeletedSessions || hasMovedForms || hasDeletedPeople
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

    /// Deletes a session moved in from a report that a session sent and that has since been deleted (R14.11.11):
    /// the session dropped the report, forgotten or reported again, and the move-in ran before the report's
    /// deletion arrived. Only while the moved-in session is as the move-in made it and keeps no form. A report of
    /// a table from before sessions is no session's: what was moved in from it stays when the report goes.
    private mutating func deleteMovedInGhosts() -> Bool {
        let deletedReports = Dictionary(reports.filter(\.isDeleted).map { ($0.id, $0.partyID) },
                                        uniquingKeysWith: { first, _ in first })
        let withForm = orgPlaySessionIDsWithForm
        let candidates = orgPlaySessions.filter { $0.isAsMovedIn && !withForm.contains($0.id) }
            .compactMap { session in
                session.reportID.flatMap { deletedReports[$0] }.map { (id: session.id, reportedTable: $0) }
            }
        guard !candidates.isEmpty else { return false }
        let sessionTables = Set(orgPlaySessions.map(\.tableID))
        let ghosts = Set(candidates.filter { sessionTables.contains($0.reportedTable) }.map(\.id))
        mark(\.orgPlaySessions, Self.moveInTakenBackAt) { ghosts.contains($0.id) }
        return !ghosts.isEmpty
    }

    /// Moves each live form kept on a deleted twin to the session that stands for it (R14.11.10), so the PDF isn't
    /// lost with the twin. The form is dated just after its last change, the same on every device, so a later
    /// change to it wins, and of two forms the session then has, the one changed last is still its form (R14.28.8).
    private mutating func moveFormsOffTwins(to standingFor: [UUID: UUID]) -> Bool {
        var hasMoved = false
        for index in orgPlayForms.indices where !orgPlayForms[index].isDeleted {
            guard let sessionID = standingFor[orgPlayForms[index].sessionID] else { continue }
            orgPlayForms[index].sessionID = sessionID
            orgPlayForms[index].modifiedAt = orgPlayForms[index].modifiedAt.addingTimeInterval(0.001)
            hasMoved = true
        }
        return hasMoved
    }

    /// Deletes the people a move-in made only for the seats of sessions it has taken back (R14.11.9), `twins` and
    /// those deleted as a deleted report's: still as the move-in made them, not Me, with no seat in any other
    /// session, deleted or not, and not a table's member. Only a double goes: the last person standing for a
    /// player stays, as when the GM deleted the other one by hand.
    private mutating func deletePeopleOfTakenBackSessions(twins: Set<UUID>) -> Bool {
        let takenBack = orgPlaySessions.filter { session in
            twins.contains(session.id)
                || (session.isMovedIn && session.deletedAt == Self.moveInTakenBackAt)
        }
        guard !takenBack.isEmpty else { return false }
        let takenBackIDs = Set(takenBack.map(\.id))
        let madeForThem = Set(takenBack.flatMap(\.seats).map(\.playerID))
        let seatedElsewhere = Set(orgPlaySessions.filter { !takenBackIDs.contains($0.id) }.flatMap(\.seats)
            .map(\.playerID))
        let atTables = tablePeopleIDs
        let madeOnlyForThem = orgPlayPlayers.filter { person in
            person.isAsMovedIn && madeForThem.contains(person.id) && !seatedElsewhere.contains(person.id)
                && !atTables.contains(person.id)
        }
        let candidates = Set(madeOnlyForThem.map(\.id))
        let others = orgPlayPlayers.filter { !$0.isDeleted && !candidates.contains($0.id) }
        let strays = Set(madeOnlyForThem.filter { $0.hasDouble(among: others) }.map(\.id))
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

    /// Whether one of `people` stands for the same player: with the same Org Play ID, or, for a person without
    /// one, with one of the same characters (by number, else by name).
    func hasDouble(among people: [OrgPlayPlayer]) -> Bool {
        guard societyID.isEmpty else { return people.contains { $0.societyID == societyID } }
        return people.contains { other in
            other.characters.contains { character in characters.contains { $0.isSameCharacter(as: character) } }
        }
    }
}
