import Bestiary
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The Society emblems the import copies into `Generated/Emblems`: Field Guide's template PNGs, 80 points high at 1x,
/// 2x and 3x. Loaded through NSImage or UIImage, since `Image(_:bundle:)` looks only in asset catalogs on the Mac.
enum SocietyEmblem {
    /// The game's emblem, or nil when the import hasn't copied it: the campaign then keeps its symbol.
    static func image(for game: Game) -> Image? {
        emblems[game] ?? nil
    }

    private static let emblems: [Game: Image?] = Dictionary(uniqueKeysWithValues: Game.allCases.map { game in
        (game, load(game == .starfinder ? "organized-play-sf2e" : "organized-play-pf2e"))
    })

    private static func load(_ name: String) -> Image? {
        guard let folder = BestiaryStore.locateGeneratedDirectory()?.appendingPathComponent("Emblems") else {
            return nil
        }
        #if os(macOS)
        let file = folder.appendingPathComponent("\(name)@2x.png")
        return NSImage(contentsOf: file).map { image in
            image.size = NSSize(width: image.size.width / 2, height: image.size.height / 2)
            return Image(nsImage: image)
        }
        #else
        let file = folder.appendingPathComponent("\(name)@3x.png")
        return UIImage(contentsOfFile: file.path).map { Image(uiImage: $0) }
        #endif
    }
}
