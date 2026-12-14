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

/// What merging two people made (R14.13).
public struct PeopleMerge: Sendable, Hashable {
    /// The person kept, with the other's characters, events and latest seating.
    public var player: OrgPlayPlayer
    /// The other person's Org Play ID when the one kept had a different one, which stays: the GM is told, never
    /// left to find out.
    public var droppedSocietyID: String?
}

public extension Library {
    /// People not seated within a year of `now`: People folds them into "Not seen lately" (R14.13.1). A person
    /// never seated counts from when the GM added them, so one added for next week's game isn't folded away at
    /// once. One moved in and never seated has no time at all (the move-in stamps every device's copy alike,
    /// with no clock), and stays listed: a library that has just moved in doesn't open with everyone folded away.
    func notSeenLately(now: Date = Date()) -> [OrgPlayPlayer] {
        let yearAgo = Self.yearBefore(now)
        return seatablePlayers.filter { player in
            (player.lastSeatedAt ?? player.createdAt).map { $0 < yearAgo } ?? false
        }
    }

    /// Pairs of people who may be one person: the same Org Play ID, or the same player name and a character name.
    /// Two people with different Org Play IDs are never suggested.
    func mergeSuggestions() -> [MergeSuggestion] {
        var found = MergeSuggestions(people: activeOrgPlayPlayers)
        found.add(.sameSocietyID) { $0.societyID.isEmpty ? [] : [$0.societyID] }
        found.add(.sameNameAndCharacter, keys: Self.nameAndCharacterKeys)
        return found.suggestions
    }

    /// Makes two people one (R14.13): `keep` gains the other's characters, events, latest seating and notes (both's
    /// when they differ), and any name or ID it lacks; the other is deleted. Characters are one per character
    /// number, else per name; for two different Org Play IDs per name only, since each ID counts its characters
    /// from 2001. Me as GM is always the one kept. The other's seats point at the one kept; what they copied stays.
    /// Returns the merge, with the other's Org Play ID when it differed, or nil when either person is missing or
    /// they are the same.
    @discardableResult
    mutating func merge(keep keepID: UUID, other otherID: UUID) -> PeopleMerge? {
        guard keepID != otherID, let kept = livePlayer(keepID), let other = livePlayer(otherID) else { return nil }
        return combine(keep: kept, other: other)
    }

    /// The person with this ID, unless deleted.
    internal func livePlayer(_ id: UUID) -> OrgPlayPlayer? {
        orgPlayPlayers.first { $0.id == id && !$0.isDeleted }
    }

    /// Makes `other` part of `keep`, as given (a merge's choices may have changed them), and deletes `other`. Me
    /// as GM is always the one kept.
    internal mutating func combine(keep: OrgPlayPlayer, other: OrgPlayPlayer) -> PeopleMerge? {
        var (kept, other) = (keep, other)
        if other.isGM && !kept.isGM { swap(&kept, &other) }
        let dropped = kept.societyIDAgrees(with: other) ? nil : other.societyID
        kept.appendNotes(of: other)
        kept.absorb(other)
        save(kept)
        pointSeats(of: other, at: kept)
        mark(\.orgPlayPlayers, ChangeClock.now()) { $0.id == other.id }
        return PeopleMerge(player: kept, droppedSocietyID: dropped)
    }

    /// Takes a character away from a person; the removal carries across a sync. Sessions keep their seats.
    mutating func removeCharacter(_ characterID: UUID, from playerID: UUID) {
        guard var player = orgPlayPlayers.first(where: { $0.id == playerID && !$0.isDeleted }) else { return }
        player.characters.removeAll { $0.id == characterID }
        save(player)
    }

    /// A person's folded player name with each folded character name, once each; none without a player name.
    private static func nameAndCharacterKeys(_ person: OrgPlayPlayer) -> [String] {
        let name = PeopleText.normalized(person.name)
        guard !name.isEmpty else { return [] }
        var seen: Set<String> = []
        return person.characters.map { name + "\u{1F}" + PeopleText.normalized($0.name) }
            .filter { seen.insert($0).inserted }
    }
}

/// Merge suggestions gathered by grouping people under shared keys, so finding them takes one pass over People.
private struct MergeSuggestions {
    let people: [OrgPlayPlayer]
    private(set) var suggestions: [MergeSuggestion] = []
    private var paired: Set<[Int]> = []

    init(people: [OrgPlayPlayer]) { self.people = people }

    /// Suggests every pair of people who share a key, unless already suggested or their Org Play IDs differ.
    mutating func add(_ reason: MergeSuggestion.Reason, keys: (OrgPlayPlayer) -> [String]) {
        for group in groups(by: keys) {
            for (offset, first) in group.enumerated() {
                for second in group[(offset + 1)...] { suggest(first, second, reason) }
            }
        }
    }

    private mutating func suggest(_ first: Int, _ second: Int, _ reason: MergeSuggestion.Reason) {
        guard people[first].societyIDAgrees(with: people[second]),
              paired.insert([first, second]).inserted else { return }
        suggestions.append(MergeSuggestion(first: people[first], second: people[second], reason: reason))
    }

    /// The indexes of the people under each key held by two or more, in the order the keys first appear.
    private func groups(by keys: (OrgPlayPlayer) -> [String]) -> [[Int]] {
        var order: [String] = []
        var members: [String: [Int]] = [:]
        for (index, person) in people.enumerated() {
            for key in keys(person) {
                if members[key] == nil { order.append(key) }
                members[key, default: []].append(index)
            }
        }
        return order.compactMap { members[$0] }.filter { $0.count > 1 }
    }
}

extension OrgPlayPlayer {
    /// Takes in another person's characters, events, latest seating, and the name, ID and notes this one lacks.
    /// Characters match by number only when both people's numbers count under one Org Play ID; else by name.
    mutating func absorb(_ other: OrgPlayPlayer) {
        let numbersShared = societyIDAgrees(with: other)
        for character in other.characters {
            let same = characters.firstIndex {
                $0.id == character.id || $0.merges(with: character, numbersShared: numbersShared)
            }
            if let index = same {
                characters[index].absorb(character)
            } else {
                characters.append(character)
            }
        }
        campaignIDs += other.campaignIDs.filter { !campaignIDs.contains($0) }
        lastSeatedAt = [lastSeatedAt, other.lastSeatedAt].compactMap(\.self).max()
        fillEmptyDetails(from: other)
    }
}

extension OrgPlayCharacter {
    /// Whether a merge takes this and another person's character for one (R14.13.2). A person's own characters
    /// are one by number when both people's numbers count under one Org Play ID (`numbersShared`), else by name.
    /// An iconic a person played is one only with the same iconic, by its pregen: builds before the number
    /// stayed on the seat (R14.27.4) could leave a character number on an iconic, and an own character folded
    /// into that iconic would never be offered again (R14.3.2).
    func merges(with other: OrgPlayCharacter, numbersShared: Bool) -> Bool {
        guard !isIconic, !other.isIconic else {
            return isIconic && other.isIconic && link?.characterID == other.link?.characterID
        }
        return numbersShared ? isSameCharacter(as: other) : hasSameName(as: other)
    }

    /// The same character: the same number, or, when either has none, the same name.
    func isSameCharacter(as other: OrgPlayCharacter) -> Bool {
        if !characterNumber.isEmpty && !other.characterNumber.isEmpty {
            return characterNumber == other.characterNumber
        }
        return hasSameName(as: other)
    }

    /// The same name, without case, accents or extra spaces.
    func hasSameName(as other: OrgPlayCharacter) -> Bool {
        PeopleText.normalized(name) == PeopleText.normalized(other.name)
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
