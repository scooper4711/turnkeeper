import Bestiary
import Foundation

/// A field of a person's page that is typed into (R14.13.6). What is typed is saved when the field is left, never
/// with every key: a value half typed or emptied in passing would sync, and could beat another device's.
public enum PersonField: Hashable, Sendable {
    case name, societyID, notes
    case characterName(UUID), characterNumber(UUID)
}

/// One of a person's own characters as their page edits it.
public struct CharacterDraft: Sendable, Hashable, Identifiable {
    public var id: UUID
    public var name: String
    public var characterNumber: String
    public var level: Int
    public var faction: String

    init(_ character: OrgPlayCharacter) {
        id = character.id
        name = character.name
        characterNumber = character.characterNumber
        level = character.level
        faction = character.faction
    }

    /// A new character, which becomes the person's once it has a name.
    init(level: Int) {
        id = UUID()
        name = ""
        characterNumber = ""
        self.level = level
        faction = ""
    }
}

/// What a person's page shows and edits: their name, Org Play ID and notes, and their own characters. The iconics
/// they played are left out, as each was for one session (R14.3.2).
public struct PersonDetails: Sendable, Hashable {
    public var name: String
    public var societyID: String
    public var notes: String
    public var characters: [CharacterDraft]

    init(_ player: OrgPlayPlayer) {
        name = player.name
        societyID = player.societyID
        notes = player.notes
        characters = player.ownCharacters.map(CharacterDraft.init)
    }

    /// The text of a typed field; nil for a character that isn't here.
    public subscript(field: PersonField) -> String? {
        get {
            switch field {
            case .name: name
            case .societyID: societyID
            case .notes: notes
            case let .characterName(id): characters.first { $0.id == id }?.name
            case let .characterNumber(id): characters.first { $0.id == id }?.characterNumber
            }
        }
        set {
            guard let newValue else { return }
            switch field {
            case .name: name = newValue
            case .societyID: societyID = newValue
            case .notes: notes = newValue
            case let .characterName(id): changeCharacter(id) { $0.name = newValue }
            case let .characterNumber(id): changeCharacter(id) { $0.characterNumber = newValue }
            }
        }
    }

    private mutating func changeCharacter(_ id: UUID, _ change: (inout CharacterDraft) -> Void) {
        guard let index = characters.firstIndex(where: { $0.id == id }) else { return }
        change(&characters[index])
    }
}

/// A person's page while the GM edits it (R14.13.6): what the fields show, and what the person held when the
/// page last read them. Only what differs between the two was edited, and only that is saved, onto the person as
/// they are stored then: a change another device made to a field the GM didn't touch is never written over.
public struct PersonDraft: Sendable, Hashable {
    /// Whose draft it is. It is only ever saved to that person, whoever the page shows by then.
    public let playerID: UUID
    /// What the page shows and the GM types into.
    public var details: PersonDetails
    /// What the person held when the page last read them.
    public private(set) var saved: PersonDetails

    public init(_ player: OrgPlayPlayer) {
        playerID = player.id
        details = PersonDetails(player)
        saved = details
    }

    /// Adds a character for the GM to fill in, and returns its ID. It is the person's once it has a name.
    @discardableResult
    public mutating func addCharacter(level: Int = 1) -> UUID {
        let character = CharacterDraft(level: level)
        details.characters.append(character)
        return character.id
    }

    /// Takes away a character that was added here and never saved.
    public mutating func dropNewCharacter(_ id: UUID) {
        guard isNew(id) else { return }
        details.characters.removeAll { $0.id == id }
    }

    /// Whether a character was added here and isn't the person's yet.
    public func isNew(_ id: UUID) -> Bool {
        !saved.characters.contains { $0.id == id }
    }

    /// Reads the person again, as after a save or a change from another device. Every field takes what the person
    /// holds, except the one being typed in when the GM has changed it; characters added here and not yet saved
    /// stay, after the person's. Another person is never read into it.
    public mutating func rebase(on player: OrgPlayPlayer, keeping typing: PersonField? = nil) {
        guard player.id == playerID else { return }
        let typed = self
        details = PersonDetails(player)
        saved = details
        let stillNew = typed.details.characters.filter { typed.isNew($0.id) && isNew($0.id) }
        details.characters += stillNew
        guard let typing, typed.isEdited(typing) else { return }
        details[typing] = typed.details[typing]
    }

    /// The person with what the GM edited: only the fields that differ from what the page last read. The field
    /// being typed in is left out, as it may be half typed. A name and notes are trimmed, numbers keep their
    /// digits, a character's emptied name is not taken, and a new character is added once it has a name.
    func applied(to stored: OrgPlayPlayer, except typing: PersonField? = nil) -> OrgPlayPlayer {
        var committed = details
        if let typing, committed[typing] != nil { committed[typing] = saved[typing] ?? "" }
        var player = stored
        if committed.name != saved.name { player.name = committed.name.trimmed }
        if committed.societyID != saved.societyID {
            player.societyID = SocietyNumber.digits(committed.societyID, limit: SocietyNumber.organizedPlayIDLength)
        }
        if committed.notes != saved.notes { player.notes = committed.notes.trimmed }
        for character in committed.characters {
            character.apply(to: &player, since: saved.characters.first { $0.id == character.id })
        }
        return player
    }

    private func isEdited(_ field: PersonField) -> Bool {
        details[field] != saved[field]
    }
}

extension CharacterDraft {
    /// Writes what changed since `saved` to the person's character; without `saved` the character is new, and is
    /// added once it has a name. A character the person no longer has is left alone.
    func apply(to player: inout OrgPlayPlayer, since saved: CharacterDraft?) {
        let number = SocietyNumber.digits(characterNumber, limit: SocietyNumber.characterNumberLength)
        guard let saved else {
            guard !name.trimmed.isEmpty, !player.characters.contains(where: { $0.id == id }) else { return }
            var character = OrgPlayCharacter(name: name.trimmed, level: level)
            character.id = id
            character.characterNumber = number
            character.faction = faction
            player.characters.append(character)
            return
        }
        guard let index = player.characters.firstIndex(where: { $0.id == id }) else { return }
        if name != saved.name, !name.trimmed.isEmpty { player.characters[index].name = name.trimmed }
        if characterNumber != saved.characterNumber { player.characters[index].characterNumber = number }
        if level != saved.level { player.characters[index].level = level }
        if faction != saved.faction { player.characters[index].faction = faction }
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
