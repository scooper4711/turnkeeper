import Foundation

public extension Library {
    /// Saves a person, stamping the characters that changed and recording the ones removed.
    mutating func save(_ player: OrgPlayPlayer) {
        let stored = orgPlayPlayers.first { $0.id == player.id }
        upsert(player.stampingCharacters(against: stored, at: ChangeClock.now()), into: \.orgPlayPlayers)
    }

    mutating func save(_ session: OrgPlaySession) { upsert(session, into: \.orgPlaySessions) }

    mutating func deleteOrgPlaySession(_ id: UUID) { mark(\.orgPlaySessions, ChangeClock.now()) { $0.id == id } }

    /// Deletes a person. Sessions keep their seats, which are copies. Me as GM is never deleted: their seeded ID
    /// couldn't be made again, which would leave no way back to a Me.
    mutating func deleteOrgPlayPlayer(_ id: UUID) {
        mark(\.orgPlayPlayers, ChangeClock.now()) { $0.id == id && !$0.isGM }
    }

    /// An event's sessions, the newest day first, and on one day the one started last.
    func orgPlaySessions(in campaignID: UUID) -> [OrgPlaySession] {
        orgPlaySessions.filter { $0.campaignID == campaignID && !$0.isDeleted }
            .sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
    }

    /// A scenario's live sessions, the newest first.
    func orgPlaySessions(of scenario: Scenario) -> [OrgPlaySession] {
        orgPlaySessions(in: scenario.campaignID).filter { $0.scenarioID == scenario.id }
    }

    /// The session a Society scenario's page runs for and reports from (R14.25): of the sessions not yet reported,
    /// the newest being played, else the newest to report or handed in; nil when there is none, and the page is a
    /// trial run, which reports nothing.
    func currentOrgPlaySession(of scenario: Scenario) -> OrgPlaySession? {
        let unreported = orgPlaySessions(of: scenario).filter { $0.reportID == nil }
        return unreported.first { $0.step == .playing } ?? unreported.first
    }

    /// Everyone in People, by name.
    var activeOrgPlayPlayers: [OrgPlayPlayer] {
        orgPlayPlayers.filter { !$0.isDeleted }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Me as GM, once there is one.
    var me: OrgPlayPlayer? { orgPlayPlayers.first { $0.isMe && !$0.isDeleted } }
}
