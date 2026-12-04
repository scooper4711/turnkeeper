import Bestiary
import Foundation
import TurnkeeperKit

/// The App Store screenshots' art, with `--store-art <folder>`: Community Use pictures named as the demo names their
/// subjects ("Goblin Warrior.jpg", "Vali Cairne.png"), and parties of iconic pregens with their Community Use
/// portraits. Made by `scripts/store-screenshots.sh`; a subject without a picture keeps the plain placeholder.
enum DemoStoreArt {
    /// The folder of pictures; nil without the argument.
    static var folder: URL? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--store-art"), arguments.indices.contains(index + 1) else {
            return nil
        }
        return URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
    }

    static var isWanted: Bool { folder != nil }

    /// The picture for a subject, as a PNG or a JPEG named after it.
    static func image(named name: String) -> Data? {
        guard let folder else { return nil }
        return ["png", "jpg"].lazy
            .compactMap { try? Data(contentsOf: folder.appendingPathComponent("\(name).\($0)")) }
            .first
    }

    /// Gives each planned creature that has a picture its art.
    @MainActor
    static func addCreatureArt(to model: AppModel) {
        guard let store = model.artStore else { return }
        let keys = Set(model.library.encounters.flatMap(\.variants).flatMap(\.slots).map(\.creatureKey))
        for key in keys {
            guard let name = model.bestiary.entry(key)?.name, let image = image(named: name),
                  let art = try? store.add(image, for: key) else { continue }
            model.library.save(art)
        }
    }

    /// A party of iconic pregens at its level, each with the pregen's Community Use portrait as its art, for its card
    /// and the player screen. They come as imported characters rather than Table Buddies, as a real party would.
    @MainActor
    static func party(_ party: Party, pregens keys: [String], model: AppModel) -> Party {
        var party = party
        for key in keys {
            guard let memberID = party.addTableBuddy(key, from: model.pregens),
                  let index = party.members.firstIndex(where: { $0.id == memberID }) else { continue }
            party.members[index].link?.source = .demiplane
            guard let store = model.artStore, let url = model.pregenArtURL(key),
                  let image = try? Data(contentsOf: url),
                  let art = try? store.add(image, for: PlayerCharacter.key(memberID: memberID)) else { continue }
            model.library.save(art)
        }
        return party
    }
}
