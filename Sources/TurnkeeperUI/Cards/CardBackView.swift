import BattleCards
import Bestiary
import TurnkeeperKit
import SwiftUI

/// What the players see: the creature's card back on black, filling the screen.
struct CardBackView: View {
    let entry: BestiaryIndexEntry

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CreatureCardBack(entry: entry).padding(24)
        }
    }
}

/// The creature's art from the user's PDFs on a card back (Tabletop Kit's `CardBack`), with its name. The back of
/// a battle card, and what the player screen shows.
struct CreatureCardBack: View {
    let entry: BestiaryIndexEntry
    /// What a strip calls the creature; nil for the stat block's name.
    var name: String?

    var body: some View {
        CardBack(name: name ?? entry.name, game: entry.game, traits: entry.traits.traits) {
            if !entry.art.picture.isEmpty { ArtPicture(path: entry.art.picture) }
        }
    }
}

extension View {
    /// What battle cards take from the app: the glossary for links, the card UI art and the creatures' art.
    func battleCardEnvironment(_ model: AppModel) -> some View {
        environment(\.glossary, GlossaryContext(bestiary: model.bestiary))
            .environment(\.artPictureLoader, ArtPictureLoader { [model] path in
                await model.artPicture(for: path, maxPixels: 0)
            })
    }
}
