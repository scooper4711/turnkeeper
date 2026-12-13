import Bestiary
import Foundation

/// The factions a Society character can represent (R14.3.3). A character's faction is one of these names, kept in
/// `OrgPlayCharacter.faction`; an empty one is no faction.
public enum SocietyFactions {
    /// The Pathfinder Society factions: the guide's list of currently active factions (Pathfinder Society Guide to
    /// Organized Play, "Factions and Reputation"), in its order.
    public static let pathfinder = [
        "Envoys' Alliance", "Grand Archive", "Horizon Hunters", "Radiant Oath", "Verdant Wheel", "Vigilant Seal"
    ]

    /// The factions offered for a character of a game: Pathfinder Society's for a Pathfinder character and for one
    /// whose game isn't known yet, which may be Pathfinder's. Starfinder Society has no factions.
    public static func offered(for game: Game?) -> [String] {
        game == .starfinder ? [] : pathfinder
    }
}

public extension OrgPlayCharacter {
    /// Whether the character has a faction to show and ask for: every character but a Starfinder Society one.
    var takesFaction: Bool { game != .starfinder }

    /// The factions the character's menu offers: its game's, and after them the one it already has when that
    /// isn't among them, as one typed in an older list's spelling, so opening the menu never loses it.
    var offeredFactions: [String] {
        let factions = SocietyFactions.offered(for: game)
        guard takesFaction, !faction.isEmpty, !factions.contains(faction) else { return factions }
        return factions + [faction]
    }
}
