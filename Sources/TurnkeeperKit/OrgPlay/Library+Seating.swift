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

    public init(name: String, characterName: String, level: Int? = nil) {
        self.name = name
        self.characterName = characterName
        self.level = level
    }
}

/// What saving a seat's numbers to its person (R14.5) couldn't do: a number the person already has otherwise is kept
/// and named here for the GM, never overwritten.
public struct NumbersConflict: Sendable, Hashable {
    /// The person's own Org Play ID, when the seat's differs.
    public var societyID: String?
    /// The character's own number, when the seat's differs.
    public var characterNumber: String?

    public var isEmpty: Bool { societyID == nil && characterNumber == nil }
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

    /// Makes a person from a name and a character, and seats them. Returns the seat.
    @discardableResult
    mutating func seat(_ newPlayer: NewPlayer, in session: inout OrgPlaySession) -> Seat {
        let player = OrgPlayPlayer(name: newPlayer.name.trimmingCharacters(in: .whitespacesAndNewlines))
        let level = newPlayer.level ?? startingLevel(for: session)
        let name = newPlayer.characterName.trimmingCharacters(in: .whitespacesAndNewlines)
        let character = OrgPlayCharacter(name: name, level: level)
        return seat(Seating(player: player, character: character, level: level), in: &session)
    }

    /// The level a new character starts at: the scenario's lowest, else 1.
    func startingLevel(for session: OrgPlaySession) -> Int {
        let scenario = scenarios.first { $0.id == session.scenarioID }
        return scenario.flatMap { ChallengePoints.lowestLevel(in: $0.levelRange) } ?? 1
    }

    /// Saves the Org Play ID and character number typed on a seat to its person and character, filling only empty
    /// ones (R14.5). A number they already have otherwise is kept and returned as a conflict.
    @discardableResult
    mutating func saveNumbers(from seat: Seat) -> NumbersConflict {
        guard var player = orgPlayPlayers.first(where: { $0.id == seat.playerID && !$0.isDeleted }) else {
            return NumbersConflict()
        }
        var conflict = NumbersConflict()
        conflict.societyID = Self.fill(&player.societyID, with: seat.societyID)
        if let index = player.characters.firstIndex(where: { $0.id == seat.characterID }) {
            conflict.characterNumber = Self.fill(&player.characters[index].characterNumber, with: seat.characterNumber)
        }
        save(player)
        return conflict
    }

    /// The other character names a seat's Org Play ID and character number were seen with (R14.6).
    func otherCharacterNames(for seat: Seat) -> [String] {
        otherCharacterNames(societyID: seat.societyID, characterNumber: seat.characterNumber,
                            characterName: seat.characterName)
    }

    /// The other character names an Org Play ID and character number were seen with, in People or in sessions'
    /// seats, for a warning such as "seen as Lem" that never blocks play (R14.6). Empty when either number is.
    func otherCharacterNames(societyID: String, characterNumber: String, characterName: String) -> [String] {
        let societyID = societyID.trimmingCharacters(in: .whitespaces)
        let number = characterNumber.trimmingCharacters(in: .whitespaces)
        guard !societyID.isEmpty, !number.isEmpty else { return [] }
        let fromPeople = orgPlayPlayers.filter { !$0.isDeleted && $0.societyID == societyID }
            .flatMap { $0.characters.filter { $0.characterNumber == number }.map(\.name) }
        let fromSeats = orgPlaySessions.filter { !$0.isDeleted }.flatMap(\.seats)
            .filter { $0.societyID == societyID && $0.characterNumber == number }.map(\.characterName)
        var seen: Set = [PeopleText.normalized(characterName)]
        return (fromPeople + fromSeats).filter { seen.insert(PeopleText.normalized($0)).inserted }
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

    /// Fills an empty value; returns the kept value when it differs from a typed one.
    private static func fill(_ value: inout String, with typed: String) -> String? {
        let typed = typed.trimmingCharacters(in: .whitespaces)
        guard !typed.isEmpty else { return nil }
        if value.isEmpty {
            value = typed
            return nil
        }
        return value == typed ? nil : value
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
