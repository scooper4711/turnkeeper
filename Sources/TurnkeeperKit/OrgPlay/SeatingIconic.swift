import Foundation

/// A person who plays an iconic pregen as their character (R14.27.3): a seat like any other, with a person in People,
/// reported under their own Org Play ID, and linked to the pregen so the GM has its sheet on the board. Not to be
/// confused with a Table Buddy, which has no person and isn't reported.
public extension OrgPlayPlayer {
    /// The person's character for an iconic at a level: the one they played that iconic on before, keeping its
    /// number, else a new one. Either way it carries the pregen's sheet and max HP.
    func iconicCharacter(_ pregen: Pregen, level: Int) -> OrgPlayCharacter {
        var character = characters.first { $0.link?.source == .pregen && $0.link?.characterID == pregen.key }
            ?? OrgPlayCharacter(name: pregen.name, level: level)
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
        let key = iconic.pregenKey
        guard let sheetLevel = PregenLevel.available(iconic.level, among: source.levels(of: key)),
              let pregen = source.pregen(key, level: sheetLevel) else { return nil }
        let stored = orgPlayPlayers.first { $0.id == iconic.player.id } ?? iconic.player
        let character = stored.iconicCharacter(pregen, level: iconic.level)
        return seat(Seating(player: iconic.player, character: character, level: iconic.level), in: &session)
    }
}
