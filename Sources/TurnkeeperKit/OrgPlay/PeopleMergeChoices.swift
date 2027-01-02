import FightRules
import Foundation

/// What two people about to be merged disagree on, and whose value the GM keeps for each (R14.13.2). Only a real
/// conflict is asked about: two names that differ only in case or spacing, an Org Play ID or notes only one of them
/// has, and a character only one of them has are never conflicts. Each choice starts on the first person's, or the
/// name and Org Play ID on Me as GM's when Me is one of them, and notes on both's, so just merging never costs My
/// Card its own number.
public struct PeopleMergeChoices: Sendable, Hashable {
    /// One of the two people.
    public enum Side: Sendable, Hashable { case first, second }

    /// Whose notes are kept.
    public enum Notes: Sendable, Hashable { case both, first, second }

    /// A character number both people have under different names, whatever their Org Play IDs: the merged person
    /// has one ID, so the number would otherwise name two characters.
    public struct CharacterConflict: Sendable, Hashable, Identifiable {
        public let number: String
        public let firstName: String
        public let secondName: String
        public var id: String { number }
    }

    public let first: OrgPlayPlayer
    public let second: OrgPlayPlayer
    public let characterConflicts: [CharacterConflict]
    public var name = Side.first
    public var societyID = Side.first
    public var notes = Notes.both
    /// The side whose name each conflicting character number keeps; the first's when not set.
    public var characterNames: [String: Side] = [:]

    public init(_ first: OrgPlayPlayer, _ second: OrgPlayPlayer) {
        self.first = first
        self.second = second
        characterConflicts = Self.conflicts(first, second)
        if second.isGM && !first.isGM { (name, societyID) = (.second, .second) }
    }

    public var namesConflict: Bool {
        !first.name.isEmpty && !second.name.isEmpty
            && PeopleText.normalized(first.name) != PeopleText.normalized(second.name)
    }

    public var societyIDsConflict: Bool { !first.societyIDAgrees(with: second) }

    public var notesConflict: Bool {
        let (mine, theirs) = (first.trimmedNotes, second.trimmedNotes)
        return !mine.isEmpty && !theirs.isEmpty && mine != theirs
    }

    public var hasConflicts: Bool {
        namesConflict || societyIDsConflict || notesConflict || !characterConflicts.isEmpty
    }

    /// The merged person's name and Org Play ID, as chosen; the one only one of them has where they don't conflict.
    public var mergedName: String { pick(name, \.name) }
    public var mergedSocietyID: String { pick(societyID, \.societyID) }

    /// The Org Play ID the merge drops: the one not chosen, when they conflict.
    public var droppedSocietyID: String? {
        guard societyIDsConflict else { return nil }
        return societyID == .first ? second.societyID : first.societyID
    }

    /// The two people as the merge should combine them: the name, notes and character names that weren't chosen
    /// are replaced by the chosen ones, so combining them keeps only those. The Org Play ID is set after combining
    /// (`mergedSocietyID`), since the original IDs decide which characters are one.
    func applied(to people: (first: OrgPlayPlayer, second: OrgPlayPlayer)) -> (OrgPlayPlayer, OrgPlayPlayer) {
        var (one, two) = people
        if namesConflict { (one.name, two.name) = (mergedName, mergedName) }
        switch notes {
        case .both: break
        case .first: two.notes = ""
        case .second: one.notes = ""
        }
        for conflict in characterConflicts {
            let keeper = characterNames[conflict.number] == .second ? two : one
            guard let chosen = keeper.ownCharacter(numbered: conflict.number) else { continue }
            one.rename(characterNumbered: conflict.number, like: chosen)
            two.rename(characterNumbered: conflict.number, like: chosen)
        }
        return (one, two)
    }

    private func pick(_ side: Side, _ value: KeyPath<OrgPlayPlayer, String>) -> String {
        let (chosen, other) = side == .first ? (first, second) : (second, first)
        return chosen[keyPath: value].isEmpty ? other[keyPath: value] : chosen[keyPath: value]
    }

    private static func conflicts(_ first: OrgPlayPlayer, _ second: OrgPlayPlayer) -> [CharacterConflict] {
        second.characters.compactMap { theirs in
            guard !theirs.isIconic, !theirs.characterNumber.isEmpty,
                  let mine = first.ownCharacter(numbered: theirs.characterNumber),
                  !mine.name.isEmpty, !theirs.name.isEmpty, !mine.hasSameName(as: theirs) else { return nil }
            return CharacterConflict(number: theirs.characterNumber, firstName: mine.name, secondName: theirs.name)
        }
    }
}

extension OrgPlayPlayer {
    var trimmedNotes: String { notes.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The person's own character (not an iconic) with this character number.
    func ownCharacter(numbered number: String) -> OrgPlayCharacter? {
        characters.first { !$0.isIconic && $0.characterNumber == number }
    }

    /// Gives the own character with this number the chosen one's name, and its faction when it has one.
    mutating func rename(characterNumbered number: String, like chosen: OrgPlayCharacter) {
        guard let index = characters.firstIndex(where: { !$0.isIconic && $0.characterNumber == number }) else {
            return
        }
        characters[index].name = chosen.name
        if !chosen.faction.isEmpty { characters[index].faction = chosen.faction }
    }
}

public extension Library {
    /// Merges two people with the GM's choices (R14.13.2): the conflicting name, notes and character names are the
    /// chosen ones, and the merged person has the chosen Org Play ID. Me as GM is always the record kept. Returns
    /// the merge, or nil when either person is missing or they are the same.
    @discardableResult
    mutating func merge(_ choices: PeopleMergeChoices) -> PeopleMerge? {
        guard let first = livePlayer(choices.first.id), let second = livePlayer(choices.second.id),
              first.id != second.id else { return nil }
        let (one, two) = choices.applied(to: (first, second))
        let societyID = choices.mergedSocietyID
        guard var merge = combine(keep: one, other: two) else { return nil }
        if merge.player.societyID != societyID {
            merge.player.societyID = societyID
            save(merge.player)
        }
        merge.droppedSocietyID = choices.droppedSocietyID
        return merge
    }
}
