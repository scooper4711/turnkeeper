import Foundation

/// What People calls a person (R14.13.5). A person moved in from a table without player names has none: they are
/// never shown under their character's name, which reads as if the character were a player (#287).
public extension OrgPlayPlayer {
    /// What a person without a player name is called.
    static let unnamedTitle = "Unnamed player"
    /// What the device's owner is called (R14.3.1).
    static let gmTitle = "Me as GM"

    /// Whether the GM knows the player's name.
    var isNamed: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The name People shows: the player's own, marked for Me as GM. Without one, "Unnamed player", with the Org
    /// Play ID when there is one ("Unnamed player · 123456"); Me as GM without a name is just that.
    var displayName: String {
        if isNamed { return isGM ? "\(name) (\(Self.gmTitle))" : name }
        if isGM { return Self.gmTitle }
        return societyID.isEmpty ? Self.unnamedTitle : "\(Self.unnamedTitle) · \(societyID)"
    }

    /// The person's own characters, in their order. The iconics they played are left out: each was for one
    /// session (R14.3.2).
    var ownCharacters: [OrgPlayCharacter] { characters.filter { !$0.isIconic } }

    /// The character shown beside a person without a name, so the GM can tell who it is and fill the name in:
    /// their own character added last. Nil for a person with a name, for Me as GM, and without a character.
    var characterBesideName: OrgPlayCharacter? { isNamed || isGM ? nil : ownCharacters.last }

    /// The name that tells the person from everyone else, for a title, a button or a sentence: a person without
    /// a name is followed by their character ("Unnamed player · 123456 · Kyra").
    var distinctName: String {
        [displayName, characterBesideName?.name].compactMap(\.self).joined(separator: " · ")
    }

    /// One line for a list or a menu of people: the name and the Org Play ID ("Anna · 123456"), and for a
    /// person without a name their character ("Unnamed player · 123456 · Kyra").
    var listingText: String {
        isNamed || isGM ? [displayName, societyID].filter { !$0.isEmpty }.joined(separator: " · ") : distinctName
    }

    /// Whether a person is listed before another: by name, and the people without a name after everyone who has
    /// one, by their character and then their Org Play ID.
    static func isListed(_ first: OrgPlayPlayer, before second: OrgPlayPlayer) -> Bool {
        guard first.isNamed == second.isNamed else { return first.isNamed }
        guard !first.isNamed else { return first.name.localizedStandardCompare(second.name) == .orderedAscending }
        let (firstCharacter, secondCharacter) = (first.characterBesideName?.name ?? "",
                                                 second.characterBesideName?.name ?? "")
        let order = firstCharacter.localizedStandardCompare(secondCharacter)
        return order == .orderedSame ? first.societyID < second.societyID : order == .orderedAscending
    }
}
