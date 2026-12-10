import Foundation

/// Two people who may be one (R14.13), and why the app thinks so.
public struct MergeSuggestion: Sendable, Hashable {
    public var first: OrgPlayPlayer
    public var second: OrgPlayPlayer
    public var reason: Reason

    public enum Reason: Sendable, Hashable {
        /// Both have the same Org Play ID.
        case sameSocietyID
        /// Both have the same player name and a character of the same name.
        case sameNameAndCharacter
    }
}

public extension Library {
    /// People not seated within a year of `now`, or never: People folds them into "Not seen lately" (R14.13).
    func notSeenLately(now: Date = Date()) -> [OrgPlayPlayer] {
        let yearAgo = Self.yearBefore(now)
        return seatablePlayers.filter { ($0.lastSeatedAt ?? .distantPast) < yearAgo }
    }

    /// Pairs of people who may be one person: the same Org Play ID, or the same player name and a character name.
    func mergeSuggestions() -> [MergeSuggestion] {
        let people = activeOrgPlayPlayers
        var suggestions: [MergeSuggestion] = []
        for (index, first) in people.enumerated() {
            for second in people[(index + 1)...] {
                guard let reason = Self.mergeReason(first, second) else { continue }
                suggestions.append(MergeSuggestion(first: first, second: second, reason: reason))
            }
        }
        return suggestions
    }

    /// Makes two people one (R14.13): `keep` gains the other's characters (one per character number, else per
    /// name), events and latest seating, and any ID or notes it lacks; the other is deleted. Me as GM is always the
    /// one kept. Sessions' seats are copies and stay as they were. Returns the person kept, or nil when either is
    /// missing or they are the same.
    @discardableResult
    mutating func merge(keep keepID: UUID, other otherID: UUID) -> OrgPlayPlayer? {
        guard keepID != otherID,
              var kept = orgPlayPlayers.first(where: { $0.id == keepID && !$0.isDeleted }),
              var other = orgPlayPlayers.first(where: { $0.id == otherID && !$0.isDeleted }) else { return nil }
        if other.isGM && !kept.isGM { swap(&kept, &other) }
        kept.absorb(other)
        save(kept)
        mark(\.orgPlayPlayers, ChangeClock.now()) { $0.id == other.id }
        return kept
    }

    /// Takes a character away from a person; the removal carries across a sync. Sessions keep their seats.
    mutating func removeCharacter(_ characterID: UUID, from playerID: UUID) {
        guard var player = orgPlayPlayers.first(where: { $0.id == playerID && !$0.isDeleted }) else { return }
        player.characters.removeAll { $0.id == characterID }
        save(player)
    }

    private static func mergeReason(_ first: OrgPlayPlayer, _ second: OrgPlayPlayer) -> MergeSuggestion.Reason? {
        if !first.societyID.isEmpty && first.societyID == second.societyID { return .sameSocietyID }
        let name = PeopleText.normalized(first.name)
        guard !name.isEmpty, name == PeopleText.normalized(second.name) else { return nil }
        let names = Set(first.characters.map { PeopleText.normalized($0.name) })
        return second.characters.contains { names.contains(PeopleText.normalized($0.name)) }
            ? .sameNameAndCharacter : nil
    }
}

extension OrgPlayPlayer {
    /// Takes in another person's characters, events, latest seating, and the name, ID and notes this one lacks.
    mutating func absorb(_ other: OrgPlayPlayer) {
        for character in other.characters {
            let same = characters.firstIndex { $0.id == character.id || $0.isSameCharacter(as: character) }
            if let index = same {
                characters[index].absorb(character)
            } else {
                characters.append(character)
            }
        }
        campaignIDs += other.campaignIDs.filter { !campaignIDs.contains($0) }
        lastSeatedAt = [lastSeatedAt, other.lastSeatedAt].compactMap(\.self).max()
        if name.isEmpty { name = other.name }
        if societyID.isEmpty { societyID = other.societyID }
        if notes.isEmpty { notes = other.notes }
    }
}

extension OrgPlayCharacter {
    /// The same character: the same number, or, when either has none, the same name.
    func isSameCharacter(as other: OrgPlayCharacter) -> Bool {
        if !characterNumber.isEmpty && !other.characterNumber.isEmpty {
            return characterNumber == other.characterNumber
        }
        return PeopleText.normalized(name) == PeopleText.normalized(other.name)
    }

    /// Takes the higher level and fills what this one lacks from the other.
    mutating func absorb(_ other: OrgPlayCharacter) {
        level = max(level, other.level)
        if characterNumber.isEmpty { characterNumber = other.characterNumber }
        if faction.isEmpty { faction = other.faction }
        if link == nil { link = other.link }
        if sheet == nil { sheet = other.sheet }
        if maxHitPoints == nil { maxHitPoints = other.maxHitPoints }
    }
}
