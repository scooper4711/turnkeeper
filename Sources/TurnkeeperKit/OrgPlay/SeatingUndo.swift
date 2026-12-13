import Foundation

/// The last seating at Who's here?, kept so Undo can take it back (R14.12.6): the seat, and its person as they were
/// before they sat down.
public struct LastSeating: Sendable, Hashable {
    public let sessionID: UUID
    public let seat: Seat
    /// The seat's person before the seating; nil when the seating made them, and for a Table Buddy, which has none.
    let personBefore: OrgPlayPlayer?

    /// Who sat down, for "Ben seated": the player, else the character, as for a Table Buddy.
    public var name: String { seat.playerName.isEmpty ? seat.characterName : seat.playerName }
}

public extension Library {
    /// The seating made since `before`, the library as it was: the seat the session has now and didn't have then,
    /// the last one of them, with its person as they were. Nil when the session got no seat.
    func lastSeating(in sessionID: UUID, since before: Library) -> LastSeating? {
        let known = Set(before.liveOrgPlaySession(sessionID)?.seats.map(\.id) ?? [])
        guard let seat = liveOrgPlaySession(sessionID)?.seats.last(where: { !known.contains($0.id) }) else {
            return nil
        }
        return LastSeating(sessionID: sessionID, seat: seat, personBefore: before.livePerson(of: seat))
    }

    /// Whether a seating can still be taken back: its seat is still in its session.
    func canUndo(_ seating: LastSeating) -> Bool {
        liveOrgPlaySession(seating.sessionID)?.seats.contains { $0.id == seating.seat.id } ?? false
    }

    /// Takes a seating back (R14.12.6): the seat leaves the session, a person the seating made is deleted, and a
    /// person who was in People before gets back what sitting down changed. Nothing happens once the seat is gone.
    mutating func undo(_ seating: LastSeating) {
        guard var session = liveOrgPlaySession(seating.sessionID),
              let index = session.seats.firstIndex(where: { $0.id == seating.seat.id }) else { return }
        let seat = session.seats.remove(at: index)
        save(session)
        guard var person = livePerson(of: seat) else { return }
        guard let before = seating.personBefore else { return deleteOrgPlayPlayer(person.id) }
        person.standUp(to: before)
        save(person)
    }
}

extension OrgPlayPlayer {
    /// Takes back what sitting down changed (R14.12.1): the characters are as `before` had them, at their level
    /// then and without the ones added since, and so are the events and the last seating. The name, the notes, the
    /// Org Play ID and a character number filled in since stay as they are.
    mutating func standUp(to before: OrgPlayPlayer) {
        let old = Dictionary(before.characters.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        characters = characters.compactMap { character in
            guard var restored = old[character.id] else { return nil }
            if restored.characterNumber.isEmpty { restored.characterNumber = character.characterNumber }
            return restored
        }
        campaignIDs = before.campaignIDs
        lastSeatedAt = before.lastSeatedAt
    }
}
