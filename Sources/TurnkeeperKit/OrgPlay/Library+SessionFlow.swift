import Foundation

/// A session's fights, split as its page shows them.
public struct SessionFights: Sendable, Hashable {
    /// Fights that can still be resumed, in the order they started.
    public var inProgress: [CombatSession]
    /// Fights that are over, in the order they started.
    public var finished: [CombatSession]

    public var isEmpty: Bool { inProgress.isEmpty && finished.isEmpty }
}

public extension OrgPlaySession {
    /// The ID of the session moved in from a report, the same on every device.
    static func movedInID(reportID: UUID) -> UUID { UUID(seed: "org-play-session report \(reportID.uuidString)") }
}

public extension Library {
    // MARK: Fights (R14.22)

    /// Records that a fight was run for a session, once; nothing happens when the session is gone.
    mutating func addFight(_ fightID: UUID, toOrgPlaySession sessionID: UUID) {
        changeOrgPlaySession(sessionID) { session in
            if !session.fightIDs.contains(fightID) { session.fightIDs.append(fightID) }
        }
    }

    /// Deletes a session and its fights, in progress or finished, as the GM does from the event's list. A session
    /// deleted on its own, as a moved-in twin is, leaves its fights to Other fights.
    mutating func deleteOrgPlaySessionAndFights(_ sessionID: UUID) {
        guard let session = liveOrgPlaySession(sessionID) else { return }
        for fightID in session.fightIDs { deleteSession(fightID) }
        deleteOrgPlaySession(sessionID)
    }

    /// The session's fights that aren't deleted, unfinished ones apart from finished ones.
    func fights(of session: OrgPlaySession) -> SessionFights {
        let fights = session.fightIDs.compactMap { id in sessions.first { $0.id == id && !$0.isDeleted } }
        return SessionFights(inProgress: fights.filter { !$0.isFinished }, finished: fights.filter(\.isFinished))
    }

    /// An event's fights that belong to none of its live sessions, newest first: trial runs during prep, and
    /// fights from before sessions.
    func otherFights(in campaignID: UUID) -> [CombatSession] {
        let owned = Set(orgPlaySessions(in: campaignID).flatMap(\.fightIDs))
        return sessions(in: campaignID).filter { !owned.contains($0.id) }
    }

    /// Moves a session to another scenario of its event, for the wrong one picked (R14.1.1). Its fights stay with
    /// it, and its difficulty goes back to the one the new scenario's points pick. Refused, returning false, once
    /// the session is reported, or when it or the scenario is gone or the scenario is another event's.
    @discardableResult
    mutating func changeScenario(of sessionID: UUID, to scenarioID: UUID) -> Bool {
        guard let session = liveOrgPlaySession(sessionID), session.reportID == nil,
              scenarios.contains(where: { $0.id == scenarioID && !$0.isDeleted && $0.campaignID == session.campaignID })
        else { return false }
        guard session.scenarioID != scenarioID else { return true }
        changeOrgPlaySession(sessionID) { session in
            session.scenarioID = scenarioID
            session.difficulty = ""
        }
        return true
    }

    // MARK: Steps (R14.2, R14.9)

    /// The session to offer Done Playing for once a fight has ended (R14.7.1): the live session the fight belongs to,
    /// when the fight was of its scenario's last encounter in the planner's order, the session is still being
    /// played, and none of its other fights is unfinished. Nil for any other fight: the GM may skip encounters, so
    /// how many fights were run says nothing.
    func sessionToWrapUp(afterFinishing fightID: UUID) -> OrgPlaySession? {
        guard let fight = sessions.first(where: { $0.id == fightID && !$0.isDeleted }),
              let session = orgPlaySessions.first(where: { !$0.isDeleted && $0.fightIDs.contains(fightID) }),
              session.step == .playing,
              encounters(in: session.scenarioID).last?.id == fight.encounterID else { return nil }
        return fights(of: session).inProgress.isEmpty ? session : nil
    }

    /// The GM is done playing the session, which is To report (R14.7): Save in its report sheet. Saving again keeps
    /// the first time, so editing the outcome later doesn't move it (R14.22).
    mutating func wrapUp(orgPlaySession sessionID: UUID, at time: Date = Date()) {
        changeOrgPlaySession(sessionID) { session in
            if session.wrappedUpAt == nil { session.wrappedUpAt = time }
        }
    }

    /// Marks the paper form handed to the event's organizer. The fights stay. A session handed in while it was
    /// being played is done playing too, so Not Handed to HQ takes it back to To report (R14.2).
    mutating func handIn(orgPlaySession sessionID: UUID, at time: Date = Date()) {
        changeOrgPlaySession(sessionID) { session in
            if session.handedInAt == nil { session.handedInAt = time }
            if session.wrappedUpAt == nil { session.wrappedUpAt = time }
        }
    }

    /// Takes back Handed to HQ, for a form marked handed in by mistake: the session is To report again (R14.2).
    mutating func undoHandIn(orgPlaySession sessionID: UUID) {
        changeOrgPlaySession(sessionID) { $0.handedInAt = nil }
    }

    /// Records the session as reported, sent or marked by hand: saves the report, points the session to it, and
    /// deletes the session's fights, in progress or finished. Other sessions' fights are left alone (R14.9). A
    /// report the session had already is deleted, so no report is left without its session for a move-in to build
    /// a twin from (R14.11.1).
    mutating func markReported(orgPlaySession sessionID: UUID, with report: SessionReport) {
        // The report went to paizo.com: it is kept even when the session was deleted on another device meanwhile,
        // and the move-in gives it a session again.
        save(report)
        guard let session = liveOrgPlaySession(sessionID) else { return }
        if let earlier = session.reportID, earlier != report.id {
            mark(\.reports, ChangeClock.now()) { $0.id == earlier }
        }
        changeOrgPlaySession(sessionID) { session in
            session.reportID = report.id
            if session.wrappedUpAt == nil { session.wrappedUpAt = report.reportedAt }
        }
        for fightID in session.fightIDs { deleteSession(fightID) }
    }

    /// Forgets that a table reported a scenario (R13.12.1), as `deleteReports(scenarioID:partyID:)` does, and
    /// also takes those reports off the sessions that pointed to them, so each can be reported again (R14.23).
    mutating func forgetReports(scenarioID: UUID, partyID: UUID) {
        let forgotten = Set(reports.filter { $0.scenarioID == scenarioID && $0.partyID == partyID }.map(\.id))
        deleteReports(scenarioID: scenarioID, partyID: partyID)
        for session in orgPlaySessions where !session.isDeleted && session.reportID.map(forgotten.contains) == true {
            changeOrgPlaySession(session.id) { $0.reportID = nil }
        }
    }

    // MARK: Moving in, twins (R14.11.5)

    /// Deletes a session moved in from a report when another live session points to the same report: two devices
    /// can each move in a report before the session that sent it arrives. Every device decides from the same
    /// records, so all delete the same twin. A form kept on the twin isn't deleted with it: the next move-in gives
    /// it to the other session (R14.11.10). Returns true when one was deleted.
    @discardableResult
    mutating func deleteMovedInTwins() -> Bool {
        let twins = Set(orgPlaySessions.filter { isMovedInTwin($0) }.map(\.id))
        mark(\.orgPlaySessions, ChangeClock.now()) { twins.contains($0.id) }
        return !twins.isEmpty
    }
}

extension Library {
    private func isMovedInTwin(_ session: OrgPlaySession) -> Bool {
        guard !session.isDeleted, session.isMovedIn else { return false }
        return orgPlaySessions.contains { $0.id != session.id && $0.reportID == session.reportID && !$0.isDeleted }
    }

    /// A session by ID, unless it is deleted.
    func liveOrgPlaySession(_ id: UUID) -> OrgPlaySession? {
        orgPlaySessions.first { $0.id == id && !$0.isDeleted }
    }

    /// Changes a live session and saves it; nothing happens when it is gone.
    private mutating func changeOrgPlaySession(_ id: UUID, _ change: (inout OrgPlaySession) -> Void) {
        guard var session = liveOrgPlaySession(id) else { return }
        change(&session)
        save(session)
    }
}
