import Foundation

public extension ReportDraft {
    /// Whose ID a session's report goes in under (R14.24): "Me as GM.", or the ID it was changed from for another
    /// GM. Where the event names another GM than Me as its default (R13.4), or Me has no Org Play ID, it is
    /// `gmNote`, against the event's default GM. Nil when no ID is entered.
    func sessionGMNote(meID: String?) -> String? {
        guard let meID, !meID.isEmpty else { return gmNote }
        guard !gmSocietyID.isEmpty else { return nil }
        if gmSocietyID == meID { return "Me as GM." }
        return defaultGMID == meID || defaultGMID.isEmpty ? "Changed from Me as GM, \(meID)." : gmNote
    }
}

public extension Library {
    /// The live session a scenario's reported table stands for (R13.12): the one its newest report is on, else the
    /// one whose table it is. A session's table is never saved, so its line names the session instead. Nil for a
    /// saved table that no session reported.
    func orgPlaySession(reportedAs partyID: UUID, scenarioID: UUID) -> OrgPlaySession? {
        let live = orgPlaySessions.filter { !$0.isDeleted }
        if let reportID = lastReport(scenarioID: scenarioID, partyID: partyID)?.id,
           let session = live.first(where: { $0.reportID == reportID }) {
            return session
        }
        return live.first { $0.tableID == partyID }
    }
}
