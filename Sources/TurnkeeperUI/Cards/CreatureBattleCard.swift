import BattleCards
import Bestiary
import SwiftUI

/// A battle card the GM can turn over to see the creature's art privately, the same card back the players see,
/// and show full screen (Tabletop Kit's `InteractiveBattleCard`). Without art, or without a
/// bestiary entry, it doesn't turn over.
struct CreatureBattleCard: View {
    let entry: BestiaryIndexEntry?
    /// What a strip calls the creature; nil for the stat block's name.
    var name: String?
    let front: BattleCard

    var body: some View {
        if let entry {
            InteractiveBattleCard(hasBack: !entry.art.picture.isEmpty) {
                front
            } back: {
                CreatureCardBack(entry: entry, name: name)
            }
        } else {
            InteractiveBattleCard { front }
        }
    }
}
