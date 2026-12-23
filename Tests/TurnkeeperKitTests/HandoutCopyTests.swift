import CloudKit
import Foundation
import TablesideSync
import Testing
@testable import TurnkeeperKit

@Suite("Copying a handout to another scenario (R3.5f)")
struct HandoutCopyTests {
    private let home = Campaign(name: "Home", game: .pathfinder)
    private let event = Campaign(name: "Event", game: .pathfinder)

    /// A home campaign with two scenarios, the first with a handout "Map", and an event with one.
    private struct Shelf {
        var library: Library
        let map: Handout
        let scenarios: [Scenario]
    }

    private func shelf() -> Shelf {
        var library = Library()
        library.save(home)
        library.save(event)
        let scenarios = [Scenario(campaignID: home.id, name: "Docks"), Scenario(campaignID: home.id, name: "Vault"),
                         Scenario(campaignID: event.id, name: "Station")]
        scenarios.forEach { library.save($0) }
        var map = Handout(scenarioID: scenarios[0].id, name: "Map")
        map.fileName = "map.png"
        map.byteCount = 7
        map.sharedVersion = Date(timeIntervalSince1970: 5)
        library.save(map)
        return Shelf(library: library, map: map, scenarios: scenarios)
    }

    @Test("The copy has the name and the image, and nothing of the original's identity")
    func copies() throws {
        let shelf = shelf()
        var library = shelf.library
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        let made = library.copyHandout(map.id, to: scenarios[2].id)
        let id = try #require(made)
        let copy = try #require(library.handouts(in: scenarios[2].id).first)
        #expect(copy.id == id && id != map.id)
        #expect(copy.name == "Map" && copy.fileName == "map.png" && copy.byteCount == 7)
        #expect(copy.sharedVersion == nil && copy.sharedVersions == nil && copy.deletedAt == nil)
        #expect(library.handouts(in: scenarios[0].id).map(\.id) == [map.id], "the original stays")
    }

    @Test("Deleting or changing one leaves the other, and its image stays wanted")
    func independent() throws {
        let shelf = shelf()
        var library = shelf.library
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        library.copyHandout(map.id, to: scenarios[1].id)
        library.deleteHandout(map.id)
        #expect(library.liveHandoutFileNames == ["map.png"])
        var copy = try #require(library.handouts(in: scenarios[1].id).first)
        copy.fileName = "new.png"
        library.save(copy)
        #expect(library.handouts.first { $0.id == map.id }?.fileName == "map.png")
    }

    @Test("A name that is taken gets a number; a deleted handout's name is free")
    func names() {
        let shelf = shelf()
        var library = shelf.library
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        for _ in 1...3 { library.copyHandout(map.id, to: scenarios[1].id) }
        #expect(library.handouts(in: scenarios[1].id).map(\.name) == ["Map", "Map 2", "Map 3"])
        library.handouts(in: scenarios[1].id).filter { $0.name == "Map 2" }.forEach { library.deleteHandout($0.id) }
        library.copyHandout(map.id, to: scenarios[1].id)
        #expect(library.handouts(in: scenarios[1].id).map(\.name) == ["Map", "Map 2", "Map 3"])
    }

    @Test("Nothing is copied from a deleted handout or to a deleted scenario")
    func gone() {
        let shelf = shelf()
        var library = shelf.library
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        library.deleteScenario(scenarios[1].id)
        let toDeleted = library.copyHandout(map.id, to: scenarios[1].id)
        #expect(toDeleted == nil)
        library.deleteHandout(map.id)
        #expect(library.handouts.count == 1)
        let fromDeleted = library.copyHandout(map.id, to: scenarios[2].id)
        #expect(fromDeleted == nil)
        #expect(library.handouts.count == 1)
    }

    @Test("The places are the other scenarios, the handout's own campaign first")
    func places() {
        let shelf = shelf()
        var library = shelf.library
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        library.save(Campaign(name: "Empty", game: .pathfinder))
        #expect(library.copyPlaces(for: map).map(\.campaign.name) == ["Home", "Event"])
        #expect(library.copyPlaces(for: map).map { $0.scenarios.map(\.name) } == [["Vault"], ["Station"]])
        library.deleteScenario(scenarios[1].id)
        #expect(library.copyPlaces(for: map).map(\.campaign.name) == ["Event"])
    }

    @Test("A campaign of the other game is no place, and nothing is copied there")
    func otherGame() {
        let shelf = shelf()
        var library = shelf.library
        let crew = Campaign(name: "Crew", game: .starfinder)
        let signal = Scenario(campaignID: crew.id, name: "Signal")
        library.save(crew)
        library.save(signal)
        #expect(library.copyPlaces(for: shelf.map).map(\.campaign.name) == ["Home", "Event"])
        let copied = library.copyHandout(shelf.map.id, to: signal.id)
        #expect(copied == nil && library.handouts.count == 1)
    }

    @Test("An export with both holds the image once, and reading the file back gives both with it")
    func exportsOnce() throws {
        let shelf = shelf()
        var library = shelf.library
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        library.copyHandout(map.id, to: scenarios[1].id)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("HandoutCopyTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = ArtStore(directory: folder)
        try store.write(Data("picture".utf8), as: "map.png")
        let package = LibraryPackage(picking: .everything(in: home.id, of: library), from: library,
                                     bestiaryRevision: "").addingImages(from: store)
        #expect(Array(package.images.keys) == ["map.png"])
        let opened = try LibraryPackage.decode(package.encoded()).library
        #expect(opened.handouts.map(\.fileName) == ["map.png", "map.png"])
    }

    @MainActor
    @Test("A copy made before the picture arrived waits, and goes with it once it is here")
    func waitsForThePicture() throws {
        let ipad = SyncDevice()
        let shelf = shelf()
        let (map, scenarios) = (shelf.map, shelf.scenarios)
        ipad.host.library = shelf.library
        ipad.host.library.copyHandout(map.id, to: scenarios[1].id)
        #expect(ipad.upload().allSatisfy { !$0.recordID.recordName.hasPrefix("handout-") })
        #expect(ipad.pendingCount == 2)
        try #require(ipad.host.handoutImages).write(Data("picture".utf8), as: "map.png")
        let sent = ipad.upload()
        #expect(sent.count == 2 && sent.allSatisfy { $0["image"] is CKAsset })
    }
}
