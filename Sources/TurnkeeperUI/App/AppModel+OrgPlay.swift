import TurnkeeperKit
import Foundation

/// Org Play sessions and People: moving older libraries in, starting sessions, and running their fights.
extension AppModel {
    /// Moves Society tables and reports into People and sessions (R14.11), saving only when something was made.
    func adoptOrgPlayRecords() {
        var adopted = library
        if adopted.adoptOrgPlayRecords() { library = adopted }
    }

    func orgPlaySession(_ id: UUID?) -> OrgPlaySession? {
        library.orgPlaySessions.first { $0.id == id && !$0.isDeleted }
    }

    func orgPlayPlayer(_ id: UUID?) -> OrgPlayPlayer? {
        library.orgPlayPlayers.first { $0.id == id && !$0.isDeleted }
    }

    /// The in-memory table of the live session whose table has this ID.
    func orgPlaySessionTable(_ id: UUID?) -> Party? {
        orgPlaySession(table: id).map(sheetedTable(for:))
    }

    /// The live session whose table has this ID.
    func orgPlaySession(table id: UUID?) -> OrgPlaySession? {
        guard let id else { return nil }
        return orgPlaySession(orgPlaySessionIndex.sessionIDsByTableID[id])
    }

    /// A seat of a live session, as the member its table shows on the board.
    func orgPlaySessionMember(_ id: UUID) -> PartyMember? {
        let session = orgPlaySession(orgPlaySessionIndex.sessionIDsBySeatID[id])
        return session?.seats.first { $0.id == id }.map(sheetedMember(for:))
    }

    /// Saves a table: a session's goes back to its session and is never saved as a party (R14.20). Every save of a
    /// table goes through here, since `party(_:)` also gives sessions' tables.
    func saveTable(_ table: Party) {
        library.saveTable(table)
    }

    /// Where the sessions' tables and seats are, built again only when the sessions changed: looking up a table or
    /// a member otherwise seeds a table ID for every session each time.
    var orgPlaySessionIndex: OrgPlaySessionIndex {
        if cachedOrgPlayIndex.sessions != library.orgPlaySessions {
            cachedOrgPlayIndex = (library.orgPlaySessions, library.orgPlaySessionIndex)
        } else {
            // Equal, but maybe in new storage (after a sync's merge): keeping the library's array makes the next
            // compare a quick check of the storage instead of a full one.
            cachedOrgPlayIndex.sessions = library.orgPlaySessions
        }
        return cachedOrgPlayIndex.index
    }

    /// Which scenario each trial table is of, built again only when the scenarios changed: looking up a table
    /// otherwise seeds a trial table ID for every scenario each time.
    var trialTableIndex: TrialTableIndex {
        if cachedTrialTableIndex.scenarios != library.scenarios {
            cachedTrialTableIndex = (library.scenarios, library.trialTableIndex)
        } else {
            // As for the session index: share the library's storage so the next compare is quick.
            cachedTrialTableIndex.scenarios = library.scenarios
        }
        return cachedTrialTableIndex.index
    }

    /// Whether a table is a trial run's.
    func isTrialTable(_ id: UUID) -> Bool {
        trialTableIndex.isTrialTable(id)
    }

    /// Starts a session of a scenario today, and shows it.
    func startOrgPlaySession(scenarioID: UUID) {
        guard let scenario = scenario(scenarioID) else { return }
        let session = OrgPlaySession.starting(campaignID: scenario.campaignID, scenarioID: scenario.id)
        library.save(session)
        selection = .orgPlaySession(session.id)
    }

    /// Opens a fight of an encounter for a session at a difficulty, with the session's seats as the table, and
    /// records it on the session.
    /// The session's own unfinished fight of that encounter and difficulty is resumed instead.
    func startFight(encounter: Encounter, variantLabel: String, for session: OrgPlaySession) {
        if let own = library.unfinishedFight(encounterID: encounter.id, variantLabel: variantLabel, of: session) {
            resumeCombat(own.id)
            return
        }
        let before = activeSessionID
        startSeparateCombat(encounter: encounter, variantLabel: variantLabel, party: sheetedTable(for: session))
        guard let fightID = activeSessionID, fightID != before else { return }
        library.addFight(fightID, toOrgPlaySession: session.id)
    }

    /// The board's title for a fight: its name, after the session it belongs to
    /// ("#7-22 · Sat 2:00 PM · A: Ambush · Base").
    func boardTitle(of fight: CombatSession) -> String {
        guard let session = library.orgPlaySessions.first(where: { !$0.isDeleted && $0.fightIDs.contains(fight.id) })
        else { return fight.name }
        return [OrgPlayDay.sessionLabel(session, scenario: scenario(session.scenarioID)), fight.name]
            .joined(separator: " · ")
    }

    /// After End Combat: offers the session's Wrap Up when that was its last unfinished fight (R14.7.1).
    func offerWrapUp(afterFinishing fightID: UUID) {
        wrapUpOffer = library.sessionToWrapUp(afterFinishing: fightID)
    }

    /// Takes up the offer: shows the session and opens its Wrap Up sheet.
    func acceptWrapUpOffer() {
        guard let session = wrapUpOffer.flatMap({ orgPlaySession($0.id) }) else { return }
        wrapUpOffer = nil
        selection = .orgPlaySession(session.id)
        wrappingUp = session
    }

    /// Opens Report to Paizo for a session (R14.24), with room for its kept form beside the fields (R14.28.4).
    func report(_ session: OrgPlaySession) {
        reportTarget = ReportTarget(orgPlaySessionID: session.id, hasFormBeside: orgPlayForm(of: session.id) != nil)
    }

    /// Records a session as reported, sent or marked by hand (R14.9). The report deletes the session's fights, so
    /// when the board shows one of them it is closed first, as End Combat does.
    func markReported(orgPlaySession id: UUID, with report: SessionReport) {
        if let fightID = activeSessionID, orgPlaySession(id)?.fightIDs.contains(fightID) == true {
            closeBoard()
        }
        library.markReported(orgPlaySession: id, with: report)
    }

    /// Deletes a session and its fights. When the board shows one of them it is closed first, as End Combat does.
    func deleteOrgPlaySession(_ id: UUID) {
        if let fightID = activeSessionID, orgPlaySession(id)?.fightIDs.contains(fightID) == true {
            closeBoard()
        }
        library.deleteOrgPlaySessionAndFights(id)
    }

    /// Changes a live session and saves it.
    func changeOrgPlaySession(_ id: UUID, _ change: (inout OrgPlaySession) -> Void) {
        guard var session = orgPlaySession(id) else { return }
        change(&session)
        library.save(session)
    }

    /// The live sessions a person sat in, newest first: matched by person, else by Org Play ID.
    func orgPlaySessions(of player: OrgPlayPlayer) -> [OrgPlaySession] {
        let societyID = player.societyID.trimmingCharacters(in: .whitespaces)
        return library.orgPlaySessions.filter { session in
            !session.isDeleted && session.seats.contains { seat in
                seat.playerID == player.id || (!societyID.isEmpty && seat.societyID == societyID)
            }
        }
        .sorted(by: { OrgPlaySession.isLater($0, than: $1) })
    }

    /// The people seated at an event's sessions, by name.
    func orgPlayPeople(in campaignID: UUID) -> [OrgPlayPlayer] {
        let ids = Set(library.orgPlaySessions(in: campaignID).flatMap(\.seats).map(\.playerID))
        return library.activeOrgPlayPlayers.filter { ids.contains($0.id) }
    }
}

extension OrgPlaySession.Step {
    /// The step as a session row and page name it.
    var title: String {
        switch self {
        case .playing: "Playing"
        case .toReport: "To report"
        case .handedIn: "Handed to HQ"
        case .reported: "Reported"
        }
    }
}
