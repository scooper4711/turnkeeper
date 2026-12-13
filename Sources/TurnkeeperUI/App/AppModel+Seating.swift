import TurnkeeperKit
import Foundation

/// The seats of an Org Play session while the GM builds the table (R14.12): a seating that can be undone, another
/// character or level for a seat, and the numbers typed on the seats.
extension AppModel {
    /// Does a seating in a session and returns it for Undo (R14.12.6); nil when the session is gone or no one sat
    /// down, as for a person who is already seated.
    func seating(in sessionID: UUID, _ seat: (inout OrgPlaySession) -> Void) -> LastSeating? {
        guard var session = orgPlaySession(sessionID) else { return nil }
        let before = library
        seat(&session)
        return library.lastSeating(in: sessionID, since: before)
    }

    /// Does a seating that takes a moment, as one that fetches an iconic's portrait, and returns it for Undo; nil
    /// when no one sat down.
    func seating(in sessionID: UUID, after seat: () async -> Void) async -> LastSeating? {
        let before = library
        await seat()
        return library.lastSeating(in: sessionID, since: before)
    }

    /// Takes a seating back; any art put on its seat, such as an iconic's portrait, goes with it.
    func undo(_ seating: LastSeating) {
        library.undo(seating)
        removeArtwork(for: PlayerCharacter.key(memberID: seating.seat.id))
    }

    /// Puts another of its person's characters in a seat (R14.12.5). An iconic's portrait on the seat goes: the
    /// character is no longer that iconic.
    func changeCharacter(of seat: Seat, to character: OrgPlayCharacter, in sessionID: UUID) {
        guard var session = orgPlaySession(sessionID),
              library.changeCharacter(ofSeat: seat.id, to: character, in: &session) != nil else { return }
        removeArtwork(for: PlayerCharacter.key(memberID: seat.id))
    }

    /// Sets the level a seat plays at, which goes back to the person's character.
    func changeLevel(of seat: Seat, to level: Int, in sessionID: UUID) {
        guard var session = orgPlaySession(sessionID) else { return }
        library.changeLevel(ofSeat: seat.id, to: level, in: &session)
    }

    /// Saves the numbers typed on a session's seats to their people, when Who's here? closes or the session's page
    /// is left (R14.12.4), and tells the GM which differ from what People already has, which is kept.
    func saveSeatNumbers(of sessionID: UUID, since sitting: NumbersSitting) {
        let conflicts = library.saveSeatNumbers(of: sessionID, since: sitting)
        guard let note = orgPlaySession(sessionID)?.noteOfKeptNumbers(conflicts), !note.isEmpty else { return }
        errorMessage = note
    }
}
