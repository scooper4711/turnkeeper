import Bestiary
import Foundation

/// Which game a person's character is for (R14.3). Nothing is stored for it: Organized Play numbers a player's
/// Pathfinder Society characters from 2001 and their Starfinder Society characters from 2701, so the number says it.
public extension OrgPlayCharacter {
    /// The first character number of Starfinder Society; every number below it is Pathfinder Society's.
    static let firstStarfinderNumber = 2701
    /// The last character number of Starfinder Society; no game is known for a number above it.
    static let lastStarfinderNumber = 2799

    /// The character's game: Pathfinder below 2701 and Starfinder from 2701 to 2799. Nil without a number, or with
    /// one that is neither, so the character is offered in both games.
    var game: Game? { Self.game(ofNumber: characterNumber) }

    /// The game a character number is of; nil for an empty one and for one that is neither game's.
    static func game(ofNumber characterNumber: String) -> Game? {
        guard let number = UInt(characterNumber.trimmingCharacters(in: .whitespaces)) else { return nil }
        if number < firstStarfinderNumber { return .pathfinder }
        return number <= lastStarfinderNumber ? .starfinder : nil
    }

    /// Whether the character is an iconic the person played (R14.27.3). An iconic is for the session it was
    /// picked for: next time there may be no need for one, or another, so it is never offered as the person's
    /// character again. Play an Iconic… gives the same one back when they do play it again.
    var isIconic: Bool { link?.source == .pregen }

    /// Whether the character can be played in a game: it is that game's, or its game isn't known.
    func isOffered(in game: Game) -> Bool {
        self.game.map { $0 == game } ?? true
    }
}

public extension OrgPlayPlayer {
    /// The person's own characters for a game, in their order: that game's and the ones whose game isn't known
    /// yet. The iconics they played are left out, as each was for one session.
    func characters(in game: Game) -> [OrgPlayCharacter] {
        characters.filter { $0.isOffered(in: game) && !$0.isIconic }
    }
}
