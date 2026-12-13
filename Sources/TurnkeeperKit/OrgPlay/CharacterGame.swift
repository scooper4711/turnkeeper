import Bestiary
import Foundation

/// Which game a person's character is for (R14.3). Nothing is stored for it: Organized Play numbers a player's
/// Pathfinder Society characters from 2001 and their Starfinder Society characters from 2701, so the number says it.
public extension OrgPlayCharacter {
    /// The first character number of Starfinder Society; every number below it is Pathfinder Society's.
    static let firstStarfinderNumber = 2701
    /// The last character number of Starfinder Society; no game is known for a number above it.
    static let lastStarfinderNumber = 2799

    /// The character's game: an iconic's is its pregen's, whatever its number; else Pathfinder below 2701 and
    /// Starfinder from 2701 to 2799. Nil without a number, or with one that is neither, so the character is offered
    /// in both games.
    var game: Game? {
        if let link, link.source == .pregen { return link.game }
        guard let number = UInt(characterNumber.trimmingCharacters(in: .whitespaces)) else { return nil }
        if number < Self.firstStarfinderNumber { return .pathfinder }
        return number <= Self.lastStarfinderNumber ? .starfinder : nil
    }

    /// Whether the character can be played in a game: it is that game's, or its game isn't known.
    func isOffered(in game: Game) -> Bool {
        self.game.map { $0 == game } ?? true
    }
}

public extension OrgPlayPlayer {
    /// The person's characters for a game, in their order: that game's and the ones whose game isn't known yet.
    func characters(in game: Game) -> [OrgPlayCharacter] {
        characters.filter { $0.isOffered(in: game) }
    }
}
