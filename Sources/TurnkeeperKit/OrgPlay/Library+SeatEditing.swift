import Foundation

/// Changes to a seat once its person has sat down (R14.12.5): another of their characters, and the level.
public extension Library {
    /// Puts another character of the seat's person in the seat and saves both: the seat takes the character's ID,
    /// name, number and level, and keeps its own ID, its place at the table, the player's name and Org Play ID, and
    /// its Slow track, Replay, Died, Infamy and XP. The person sits down on the character as at a seating
    /// (R14.12.1), so a new one is added to them. A number typed for the character being left fills that
    /// character's empty one first. Returns the seat as changed; nil when the session has no such seat, it is a
    /// Table Buddy's, which has no person, or its person is gone from People.
    @discardableResult
    mutating func changeCharacter(ofSeat seatID: UUID, to character: OrgPlayCharacter,
                                  in session: inout OrgPlaySession) -> Seat? {
        guard let index = session.seats.firstIndex(where: { $0.id == seatID && !$0.isTableBuddy }) else { return nil }
        // The numbers typed for the character being left would go with it: they fill its empty ones first.
        saveNumbers(from: session.seats[index])
        guard var player = livePerson(of: session.seats[index]) else { return nil }
        let seated = player.sitDown(character, level: character.level, at: session.campaignID)
        save(player)
        session.seats[index].play(seated)
        save(session)
        return session.seats[index]
    }

    /// Sets the level a seat plays at and saves it; the level goes back to the person's character, as at a seating
    /// (R14.12.1). A Table Buddy's seat, or one whose person or character is gone, changes alone.
    mutating func changeLevel(ofSeat seatID: UUID, to level: Int, in session: inout OrgPlaySession) {
        guard let index = session.seats.firstIndex(where: { $0.id == seatID }) else { return }
        session.seats[index].level = level
        save(session)
        let seat = session.seats[index]
        guard var player = livePerson(of: seat),
              let character = player.characters.firstIndex(where: { $0.id == seat.characterID }) else { return }
        player.characters[character].level = level
        save(player)
    }

    /// Gives the character a seat plays the faction paizo.com has for its numbers, where the character has none
    /// (R14.30.2), and saves its person. A faction already picked stays, as does an iconic's, a Table Buddy's and
    /// a seat's whose person or character is gone.
    mutating func fillFaction(from found: PaizoCharacter, forSeat seat: Seat) {
        guard var player = livePerson(of: seat),
              let index = player.characters.firstIndex(where: { $0.id == seat.characterID }),
              !player.characters[index].isIconic,
              let faction = found.factionToFill(over: player.characters[index].faction) else { return }
        player.characters[index].faction = faction
        save(player)
    }

    /// The person a seat points at, while People has them. A Table Buddy's seat has none.
    internal func livePerson(of seat: Seat) -> OrgPlayPlayer? {
        guard !seat.isTableBuddy else { return nil }
        return orgPlayPlayers.first { $0.id == seat.playerID && !$0.isDeleted }
    }
}

extension Seat {
    /// Takes another character of the same person: its ID, name, number and level. All else stays. An iconic has
    /// no number of its own, so the seat keeps the one it had: the play is credited to that character (R14.27.4).
    mutating func play(_ character: OrgPlayCharacter) {
        characterID = character.id
        characterName = character.name
        if !character.isIconic { characterNumber = character.characterNumber }
        level = character.level
    }
}
