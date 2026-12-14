import Foundation

public extension Library {
    /// Saves a person, stamping the characters that changed and recording the ones removed. A person saved for
    /// the first time is stamped with when they were made; a stored stamp is kept when the copy saved has none. A
    /// stored person without one, as one moved in, stays without, so they stay the oldest.
    mutating func save(_ player: OrgPlayPlayer) {
        let stored = orgPlayPlayers.first { $0.id == player.id }
        let now = ChangeClock.now()
        var player = player.stampingCharacters(against: stored, at: now)
        player.createdAt = player.createdAt ?? stored?.createdAt
        if stored == nil && player.createdAt == nil { player.createdAt = now }
        upsert(player, into: \.orgPlayPlayers)
    }

    mutating func save(_ session: OrgPlaySession) { upsert(session, into: \.orgPlaySessions) }

    /// Deletes a session, and its kept form with it (R14.28.6).
    mutating func deleteOrgPlaySession(_ id: UUID) { markOrgPlaySessions(ChangeClock.now()) { $0.id == id } }

    /// Deletes a person. Sessions keep their seats, which are copies. Me as GM is never deleted: their seeded ID
    /// couldn't be made again, which would leave no way back to a Me.
    mutating func deleteOrgPlayPlayer(_ id: UUID) {
        mark(\.orgPlayPlayers, ChangeClock.now()) { $0.id == id && !$0.isGM }
    }

    /// An event's sessions, the newest day first, and on one day the one started last.
    func orgPlaySessions(in campaignID: UUID) -> [OrgPlaySession] {
        orgPlaySessions.filter { $0.campaignID == campaignID && !$0.isDeleted }
            .sorted(by: { OrgPlaySession.isLater($0, than: $1) })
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

    /// Everyone in People, by name; the people without a name come last (R14.13.5).
    var activeOrgPlayPlayers: [OrgPlayPlayer] {
        orgPlayPlayers.filter { !$0.isDeleted }.sorted(by: { OrgPlayPlayer.isListed($0, before: $1) })
    }

    /// Me as GM, once there is one: the one every device makes alike (`OrgPlayPlayer.meID`), else whoever is
    /// marked. My Card and every reader of Me's Org Play ID go by this one, also while a twin from before a merge
    /// is marked too.
    var me: OrgPlayPlayer? {
        let live = orgPlayPlayers.filter { !$0.isDeleted }
        return live.first { $0.id == OrgPlayPlayer.meID } ?? live.first(where: \.isGM)
    }
}
