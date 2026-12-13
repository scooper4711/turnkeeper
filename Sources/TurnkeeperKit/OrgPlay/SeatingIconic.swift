import Foundation

/// A person who plays an iconic pregen as their character (R14.27.3): a seat like any other, with a person in People,
/// reported under their own Org Play ID, and linked to the pregen so the GM has its sheet on the board. Not to be
/// confused with a Table Buddy, which has no person and isn't reported.
public extension OrgPlayPlayer {
    /// The person's character for an iconic at a level: the one they played that iconic on before, else a new one.
    /// Either way it carries the pregen's sheet and max HP, and no character number: the number a play of an
    /// iconic is credited to is the seat's alone (R14.27.4), since the same number may be credited on another
    /// iconic next time.
    func iconicCharacter(_ pregen: Pregen, level: Int) -> OrgPlayCharacter {
        var character = characters.first { $0.link?.source == .pregen && $0.link?.characterID == pregen.key }
            ?? OrgPlayCharacter(name: pregen.name, level: level)
        character.characterNumber = ""
        character.level = level
        character.sheet = pregen.sheet
        character.maxHitPoints = pregen.hitPoints
        var link = CharacterLink(source: .pregen, characterID: pregen.key, game: pregen.sheet.game)
        link.linkedNames = pregen.linkedNames
        link.totalNames = pregen.totalNames
        character.link = link
        return character
    }
}

/// A person sitting down on an iconic, at a level the GM chose.
public struct IconicSeating: Sendable, Hashable {
    public var player: OrgPlayPlayer
    /// The pregen's key, such as `ezren`.
    public var pregenKey: String
    public var level: Int

    public init(player: OrgPlayPlayer, pregenKey: String, level: Int) {
        self.player = player
        self.pregenKey = pregenKey
        self.level = level
    }
}

public extension Library {
    /// Seats a person on an iconic at the level the GM chose, with the pregen's sheet at that level or the nearest it
    /// comes at below, and saves both (R14.27.3). Seating goes as for any character (R14.12.1): a person already
    /// seated keeps their seat. Nil when the source has no such pregen.
    @discardableResult
    mutating func seat(_ iconic: IconicSeating, from source: any PregenSource,
                       in session: inout OrgPlaySession) -> Seat? {
        guard let character = iconicCharacter(for: iconic, from: source) else { return nil }
        return seat(Seating(player: iconic.player, character: character, level: iconic.level), in: &session)
    }

    /// Gives a seated person an iconic as their character, at the level the GM chose, in the seat they have
    /// (R14.12.5): the character is the one `seat(_:from:in:)` would seat them on. Nil when the person has no seat
    /// in the session, or the source has no such pregen.
    @discardableResult
    mutating func changeCharacter(to iconic: IconicSeating, from source: any PregenSource,
                                  in session: inout OrgPlaySession) -> Seat? {
        guard let seat = session.seat(of: iconic.player.id),
              let character = iconicCharacter(for: iconic, from: source) else { return nil }
        return changeCharacter(ofSeat: seat.id, to: character, in: &session)
    }

    /// The person's character for the iconic, with the pregen's sheet at the level or the nearest it comes at below.
    private func iconicCharacter(for iconic: IconicSeating, from source: any PregenSource) -> OrgPlayCharacter? {
        let key = iconic.pregenKey
        guard let sheetLevel = PregenLevel.available(iconic.level, among: source.levels(of: key)),
              let pregen = source.pregen(key, level: sheetLevel) else { return nil }
        let stored = orgPlayPlayers.first { $0.id == iconic.player.id } ?? iconic.player
        return stored.iconicCharacter(pregen, level: iconic.level)
    }
}
