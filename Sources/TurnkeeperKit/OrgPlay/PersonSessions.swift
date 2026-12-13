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
                let isGM = session.isGMed(by: player)
                guard seat != nil || isGM else { return nil }
                return PersonSession(session: session, characterName: seat?.characterName, isGM: isGM)
            }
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

    /// Whether a person was the session's GM. Me as GM is the GM of every session that reports for no one else,
    /// or for Me's own Org Play ID (R14.24); anyone else of the sessions that report for their Org Play ID (R14.8).
    func isGMed(by player: OrgPlayPlayer) -> Bool {
        let societyID = player.societyID.trimmingCharacters(in: .whitespaces)
        guard let other = gmOverride?.societyID.trimmingCharacters(in: .whitespaces), !other.isEmpty else {
            return player.isGM
        }
        return !societyID.isEmpty && other == societyID
    }
}
