import Foundation

/// A known person sitting down on one of their characters, or on a new one, at a level.
public struct Seating: Sendable, Hashable {
    public var player: OrgPlayPlayer
    /// One of the person's characters, or a new one, which is added to them.
    public var character: OrgPlayCharacter
    /// The level they play at, shown with a stepper since characters level up between sessions.
    public var level: Int

    public init(player: OrgPlayPlayer, character: OrgPlayCharacter, level: Int) {
        self.player = player
        self.character = character
        self.level = level
    }
}

/// Someone the GM hasn't seated before, typed at *Who's here?* (R14.5).
public struct NewPlayer: Sendable, Hashable {
    public var name: String
    public var characterName: String
    /// Their level; nil for the scenario's lowest.
    public var level: Int?
    /// Their Org Play ID, when the GM has it at hand, as on the paper reporting form; else empty, for later.
    public var societyID = ""
    /// The character's number; empty for later.
    public var characterNumber = ""
    /// The character's faction, as paizo.com gave it for the numbers (R14.30.2); empty for none.
    public var faction = ""

    public init(name: String, characterName: String, level: Int? = nil) {
        self.name = name
        self.characterName = characterName
        self.level = level
    }

    /// Whether they can be seated: they have a player name and a character name.
    public var isComplete: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !characterName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public extension Library {
    /// Seats a person in a session and saves both (R14.4): the seat is a copy at the chosen level, and the level,
    /// the event and the time go back to the person, a new character with them. A person already seated in the
    /// session keeps their one seat, which is returned unchanged. A deleted person is seated as a fresh copy under a
    /// new ID, so the seat always points at someone in People. Returns the seat.
    @discardableResult
    mutating func seat(_ seating: Seating, in session: inout OrgPlaySession) -> Seat {
        var player = livePlayer(for: seating.player)
        if let seated = session.seats.first(where: { $0.playerID == player.id }) { return seated }
        let character = player.sitDown(seating.character, level: seating.level, at: session.campaignID)
        save(player)
        let seat = Seat(player: player, character: character)
        session.seats.append(seat)
        save(session)
        return seat
    }

    /// Makes a person from a name and a character, and seats them. Their Org Play ID and character number, when
    /// typed (R14.12.2), are the person's and the character's from the start, digits only. Returns the seat.
    @discardableResult
    mutating func seat(_ newPlayer: NewPlayer, in session: inout OrgPlaySession) -> Seat {
        let societyID = SocietyNumber.digits(newPlayer.societyID, limit: SocietyNumber.organizedPlayIDLength)
        let player = OrgPlayPlayer(name: newPlayer.name.trimmingCharacters(in: .whitespacesAndNewlines),
                                   societyID: societyID)
        let level = newPlayer.level ?? startingLevel(for: session)
        let name = newPlayer.characterName.trimmingCharacters(in: .whitespacesAndNewlines)
        var character = OrgPlayCharacter(name: name, level: level)
        character.characterNumber = SocietyNumber.digits(newPlayer.characterNumber,
                                                         limit: SocietyNumber.characterNumberLength)
        character.faction = newPlayer.faction
        return seat(Seating(player: player, character: character, level: level), in: &session)
    }

    /// The level a new character starts at: the scenario's lowest, else 1.
    func startingLevel(for session: OrgPlaySession) -> Int {
        let scenario = scenarios.first { $0.id == session.scenarioID }
        return scenario.flatMap { levels(of: $0).lowestLevel } ?? 1
    }

    /// The other character names a seat's Org Play ID and character number were seen with (R14.6). None for a seat
    /// that plays an iconic: its number is the character the play is credited to, whatever that one is called
    /// (R14.27.4).
    func otherCharacterNames(for seat: Seat) -> [String] {
        guard !iconicCharacterIDs.contains(seat.characterID) else { return [] }
        return otherCharacterNames(societyID: seat.societyID, characterNumber: seat.characterNumber,
                                   characterName: seat.characterName)
    }

    /// The other character names an Org Play ID and character number were seen with, in People or in sessions'
    /// seats, for a warning such as "seen as Lem" that never blocks play (R14.6). Empty when either number is.
    /// Iconics don't count, in People or in a seat: a number credited on Ezren one day and on Seoni the next is
    /// one character's (R14.27.4).
    func otherCharacterNames(societyID: String, characterNumber: String, characterName: String) -> [String] {
        let societyID = societyID.trimmingCharacters(in: .whitespaces)
        let number = characterNumber.trimmingCharacters(in: .whitespaces)
        guard !societyID.isEmpty, !number.isEmpty else { return [] }
        let iconics = iconicCharacterIDs
        let fromPeople = orgPlayPlayers.filter { !$0.isDeleted && $0.societyID == societyID }
            .flatMap { $0.characters.filter { $0.characterNumber == number && !$0.isIconic }.map(\.name) }
        let fromSeats = orgPlaySessions.filter { !$0.isDeleted }.flatMap(\.seats)
            .filter { $0.societyID == societyID && $0.characterNumber == number && !iconics.contains($0.characterID) }
            .map(\.characterName)
        var seen: Set = [PeopleText.normalized(characterName)]
        return (fromPeople + fromSeats).filter { seen.insert(PeopleText.normalized($0)).inserted }
    }

    /// The IDs of every iconic anyone played, a deleted person's too, to tell a seat that plays one.
    private var iconicCharacterIDs: Set<UUID> {
        Set(orgPlayPlayers.flatMap { $0.characters.filter(\.isIconic).map(\.id) })
    }

    /// The stored person to seat, else the one given; for a deleted one, a fresh copy under a new ID.
    private func livePlayer(for player: OrgPlayPlayer) -> OrgPlayPlayer {
        let stored = orgPlayPlayers.first { $0.id == player.id } ?? player
        guard stored.isDeleted else { return stored }
        var fresh = OrgPlayPlayer(name: stored.name, societyID: stored.societyID)
        fresh.notes = stored.notes
        fresh.characters = stored.characters
        fresh.campaignIDs = stored.campaignIDs
        fresh.lastSeatedAt = stored.lastSeatedAt
        return fresh
    }
}

extension OrgPlayPlayer {
    /// Takes the character at the level played, adding it when new, and records the event and the time. Returns the
    /// character as seated.
    mutating func sitDown(_ character: OrgPlayCharacter, level: Int, at campaignID: UUID) -> OrgPlayCharacter {
        var character = character
        character.level = level
        if let index = characters.firstIndex(where: { $0.id == character.id }) {
            characters[index] = character
        } else {
            characters.append(character)
        }
        if !campaignIDs.contains(campaignID) { campaignIDs.append(campaignID) }
        lastSeatedAt = ChangeClock.now()
        return character
    }
}
