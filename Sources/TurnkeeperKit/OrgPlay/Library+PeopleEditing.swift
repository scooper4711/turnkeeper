import Foundation

/// A person the GM adds in People ahead of time (R14.13.4), before they ever sit down.
public struct NewPerson: Sendable, Hashable {
    public var name = ""
    public var societyID = ""
    public var notes = ""
    /// Their first character's name; without one they are added without a character.
    public var characterName = ""
    public var characterNumber = ""
    public var characterLevel = 1

    public init(name: String = "", societyID: String = "", notes: String = "") {
        self.name = name
        self.societyID = societyID
        self.notes = notes
    }

    /// Whether it can be added: it has a name.
    public var isComplete: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The first character, when the GM named one: its name trimmed, and digits only for its number.
    var firstCharacter: OrgPlayCharacter? {
        let name = characterName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        var character = OrgPlayCharacter(name: name, level: characterLevel)
        character.characterNumber = SocietyNumber.digits(characterNumber, limit: SocietyNumber.characterNumberLength)
        return character
    }
}

public extension Library {
    /// Adds a person to People (R14.13.4), with the name and notes trimmed and digits only for the Org Play ID,
    /// and with their first character when one was named. Returns them as stored, or nil without a name.
    @discardableResult
    mutating func addPerson(_ new: NewPerson) -> OrgPlayPlayer? {
        guard new.isComplete else { return nil }
        var player = OrgPlayPlayer(name: new.name.trimmingCharacters(in: .whitespacesAndNewlines),
                                   societyID: SocietyNumber.digits(new.societyID,
                                                                   limit: SocietyNumber.organizedPlayIDLength))
        player.notes = new.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        player.characters = [new.firstCharacter].compactMap(\.self)
        save(player)
        return orgPlayPlayers.first { $0.id == player.id }
    }

    /// Makes two people one (R14.13.2), keeping the one `OrgPlayPlayer.keeps(_:over:)` picks. Nil when either is
    /// missing or they are the same.
    @discardableResult
    mutating func merge(_ firstID: UUID, _ secondID: UUID) -> PeopleMerge? {
        let live = orgPlayPlayers.filter { !$0.isDeleted }
        guard let first = live.first(where: { $0.id == firstID }),
              let second = live.first(where: { $0.id == secondID }) else { return nil }
        let (keep, other) = OrgPlayPlayer.keeps(first, over: second) ? (first, second) : (second, first)
        return merge(keep: keep.id, other: other.id)
    }

    /// Points the seats of a merged-away person at the person kept, with the kept person's matching character, so
    /// the kept person's sessions list them. What a seat copied stays as it was. A session that already seats the
    /// kept person keeps the other seat as it is, since a person has one seat in a session.
    internal mutating func pointSeats(of other: OrgPlayPlayer, at kept: OrgPlayPlayer) {
        let characterIDs = kept.characterIDs(matching: other)
        for var session in orgPlaySessions where session.seats.contains(where: { $0.playerID == other.id }) {
            guard !session.seats.contains(where: { $0.playerID == kept.id }) else { continue }
            for seat in session.seats.indices where session.seats[seat].playerID == other.id {
                session.seats[seat].playerID = kept.id
                session.seats[seat].characterID = characterIDs[session.seats[seat].characterID]
                    ?? session.seats[seat].characterID
            }
            save(session)
        }
    }
}

public extension OrgPlayPlayer {
    /// Which of two people a merge keeps: Me as GM, else the one with an Org Play ID, else the older; the same
    /// choice on every device.
    static func keeps(_ first: OrgPlayPlayer, over second: OrgPlayPlayer) -> Bool {
        if first.isGM != second.isGM { return first.isGM }
        if first.societyID.isEmpty != second.societyID.isEmpty { return !first.societyID.isEmpty }
        let (firstMade, secondMade) = (first.createdAt ?? .distantPast, second.createdAt ?? .distantPast)
        guard firstMade == secondMade else { return firstMade < secondMade }
        return first.id.uuidString < second.id.uuidString
    }
}

extension OrgPlayPlayer {
    /// Adds another person's notes on a new line when both have notes and they differ, so a merge loses neither.
    /// Empty notes are filled by `absorb`.
    mutating func appendNotes(of other: OrgPlayPlayer) {
        let (mine, theirs) = (notes.trimmingCharacters(in: .whitespacesAndNewlines),
                              other.notes.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !mine.isEmpty, !theirs.isEmpty, mine != theirs else { return }
        notes = mine + "\n" + theirs
    }

    /// For each of `other`'s characters, the ID of this person's character it became in a merge, where they differ.
    func characterIDs(matching other: OrgPlayPlayer) -> [UUID: UUID] {
        let numbersShared = societyIDAgrees(with: other)
        var found: [UUID: UUID] = [:]
        for character in other.characters where !characters.contains(where: { $0.id == character.id }) {
            let same = characters.first {
                numbersShared ? $0.isSameCharacter(as: character) : $0.hasSameName(as: character)
            }
            if let same { found[character.id] = same.id }
        }
        return found
    }
}
