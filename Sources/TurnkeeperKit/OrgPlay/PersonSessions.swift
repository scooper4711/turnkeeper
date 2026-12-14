import Foundation

/// A session on a person's page (R14.13.7): one they played in, were the GM of, or both.
public struct PersonSession: Sendable, Hashable, Identifiable {
    public var session: OrgPlaySession
    /// The character in their seat, as the seat names it; nil when they didn't play. An iconic a person played
    /// shows here and nowhere else on their page (R14.3.2).
    public var characterName: String?
    /// Whether they were its GM.
    public var isGM: Bool

    public var id: UUID { session.id }

    /// What the person did there: "Kyra", "GM", or "GM · Kyra" for a GM who is also seated.
    public var roleText: String {
        [isGM ? "GM" : nil, characterName].compactMap(\.self).joined(separator: " · ")
    }
}

public extension Library {
    /// The live sessions a person played in or was the GM of, the newest first.
    func sessions(of player: OrgPlayPlayer) -> [PersonSession] {
        orgPlaySessions.filter { !$0.isDeleted }
            .sorted(by: { OrgPlaySession.isLater($0, than: $1) })
            .compactMap { session in
                let seat = session.seat(matching: player)
                let isGM = session.isGMed(by: player, eventGMID: eventGMID(of: session))
                guard seat != nil || isGM else { return nil }
                return PersonSession(session: session, characterName: seat?.characterName, isGM: isGM)
            }
    }

    /// The Default GM Org Play ID of a session's event, its own (R13.4); empty when it has none or is gone.
    private func eventGMID(of session: OrgPlaySession) -> String {
        campaigns.first { $0.id == session.campaignID && !$0.isDeleted }?.defaultGMID ?? ""
    }
}

public extension OrgPlaySession {
    /// A person's seat in the session: the one that points at them, else one with their Org Play ID, as a seat
    /// moved in from a report before the person was known. Never a Table Buddy's, which is no one's.
    func seat(matching player: OrgPlayPlayer) -> Seat? {
        let societyID = player.societyID.trimmingCharacters(in: .whitespaces)
        return seat(of: player.id) ?? seats.first { seat in
            !seat.isTableBuddy && !societyID.isEmpty
                && seat.societyID.trimmingCharacters(in: .whitespaces) == societyID
        }
    }

    /// Whether a person was the session's GM: the one whose Org Play ID it reports for (R14.8), else the one its
    /// event names as Default GM (R13.4, `eventGMID`), else Me as GM. Me is also the GM where the event names
    /// someone and Me has no Org Play ID yet, since the event's is then taken to be Me's.
    func isGMed(by player: OrgPlayPlayer, eventGMID: String) -> Bool {
        let societyID = player.societyID.trimmingCharacters(in: .whitespaces)
        let other = gmOverride?.societyID.trimmingCharacters(in: .whitespaces) ?? ""
        let gmID = other.isEmpty ? eventGMID.trimmingCharacters(in: .whitespaces) : other
        if gmID.isEmpty || (other.isEmpty && societyID.isEmpty) { return player.isGM }
        return gmID == societyID
    }
}
