import Bestiary
import CloudKit
import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("The campaigns' order")
struct CampaignOrderTests {
    /// Pathfinder's B, A and C and Starfinder's Vast, saved in that order.
    private static func library() -> Library {
        var library = Library()
        for name in ["B", "A", "C"] { library.save(Campaign(name: name, game: .pathfinder)) }
        library.save(Campaign(name: "Vast", game: .starfinder))
        return library
    }

    @Test("The record's IDs are part of the stored format")
    func identifiers() {
        #expect(CampaignOrder(game: .pathfinder).id.uuidString == "1DB53D5F-89CE-505C-B449-A8F7DA3CFAB3")
        #expect(CampaignOrder(game: .starfinder).id.uuidString == "3F57C631-3864-5B92-B269-C24CD5CCD432")
    }

    @Test("Until the first move the campaigns are by name within their game, and nothing is stored")
    func byName() throws {
        let library = Self.library()
        #expect(library.names == ["A", "B", "C", "Vast"])
        #expect(library.campaignOrders.isEmpty)
        #expect(try JSONEncoder().encode(library).range(of: Data("campaignOrders".utf8)) == nil)
    }

    @Test("Two campaigns of one name keep their places whatever the order they are stored in")
    func sameName() {
        var library = Library()
        for _ in 1...4 { library.save(Campaign(name: "PFS", game: .pathfinder)) }
        let shown = library.activeCampaigns.map(\.id)
        library.campaigns.reverse()
        #expect(library.activeCampaigns.map(\.id) == shown)
    }

    @Test("A move orders one game and leaves the other")
    func moves() {
        var library = Self.library()
        library.reorder(["C", "A", "B"])
        #expect(library.names == ["C", "A", "B", "Vast"])
        #expect(library.campaignOrders.count == 1)
        library.reorder(["C", "B", "A"])
        #expect(library.names == ["C", "B", "A", "Vast"])
        #expect(library.campaignOrders.count == 1)
    }

    @Test("A new campaign, and one switched to the other game, come last in their group")
    func newcomers() throws {
        var library = Self.library()
        library.reorder(["C", "A", "B"])
        library.reorder(["Vast"], of: .starfinder)
        library.save(Campaign(name: "Aa", game: .pathfinder))
        #expect(library.names == ["C", "A", "B", "Aa", "Vast"])
        var moved = try #require(library.campaigns.first { $0.name == "C" })
        moved.game = .starfinder
        library.save(moved)
        #expect(library.names == ["A", "B", "Aa", "Vast", "C"])
    }

    @Test("Renaming a campaign in the order doesn't move it")
    func renaming() throws {
        var library = Self.library()
        library.reorder(["C", "A", "B"])
        var renamed = try #require(library.campaigns.first { $0.name == "C" })
        renamed.name = "Zz"
        library.save(renamed)
        #expect(library.names == ["Zz", "A", "B", "Vast"])
    }

    @Test("A move keeps the places of campaigns this device doesn't show")
    func keepsUnknown() {
        let (first, second, unknown, new) = (UUID(), UUID(), UUID(), UUID())
        #expect([first, unknown, second].replacingPlaces(of: [second, first]) == [second, unknown, first])
        #expect([first, unknown].replacingPlaces(of: [new, first]) == [new, unknown, first])
        #expect([UUID]().replacingPlaces(of: [first, second]) == [first, second])
    }

    @Test("Moving nothing isn't a change")
    func sameOrder() {
        var library = Self.library()
        library.reorder(["C", "A", "B"])
        let before = library
        library.reorder(["C", "A", "B"])
        #expect(library == before)
    }

    @Test("The saved library brings the order back, in the format it had without one")
    func saved() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("CampaignOrder-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = LibraryFile(url: folder.appendingPathComponent("library.json"))
        var library = Self.library()
        let format = StoredFormat.required(for: library)
        library.reorder(["C", "A", "B"])
        #expect(StoredFormat.required(for: library) == format)
        try file.save(library)
        #expect(try file.load().names == ["C", "A", "B", "Vast"])
    }

    @Test("An exported file has no order, and an import leaves the order here")
    func files() throws {
        var library = Self.library()
        library.reorder(["C", "A", "B"])
        let exported = library.exporting(ExportSelection(campaignID: library.activeCampaigns[0].id))
        #expect(exported.campaigns.count == 1 && exported.campaignOrders.isEmpty)
        var incoming = library
        incoming.reorder(["B", "A", "C"])
        _ = LibraryMerger.merge(incoming, into: &library)
        #expect(library.names == ["C", "A", "B", "Vast"])
    }
}

@MainActor
@Suite("The campaigns' order: syncing")
struct CampaignOrderSyncTests {
    /// Two devices in step with the campaigns A, B and C, in no order yet.
    private func devices() -> (mac: SyncDevice, ipad: SyncDevice) {
        let (mac, ipad) = SyncDevice.pair()
        for name in ["A", "B", "C"] { mac.host.library.save(Campaign(name: name, game: .pathfinder)) }
        ipad.download(mac.upload())
        return (mac, ipad)
    }

    @Test("The order goes up alone, as its own type in the lowest format, and reaches the other device")
    func syncs() throws {
        let (mac, ipad) = devices()
        mac.host.library.reorder(["C", "A", "B"])
        let records = mac.upload()
        #expect(records.map(\.recordID.recordName) == ["campaignOrder-1DB53D5F-89CE-505C-B449-A8F7DA3CFAB3"])
        let sent = try #require(records.first)
        #expect(sent.recordType == "TurnkeeperCampaignOrder" && sent["format"] as? Int64 == 2)
        ipad.download(records)
        #expect(ipad.host.library.names == ["C", "A", "B"])
        #expect(ipad.pendingCount == 0 && !ipad.host.needsUpdateToSync)
    }

    @Test("Both devices make their first order before syncing: the newer wins whole on both", arguments: [true, false])
    func firstOrdersMeet(newerIsFirst: Bool) throws {
        let (mac, ipad) = devices()
        try expectNewerOrder(on: mac, ipad, newerIsFirst: newerIsFirst)
    }

    @Test("Both devices change an order they shared: the newer wins whole on both", arguments: [true, false])
    func laterOrdersMeet(newerIsFirst: Bool) throws {
        let (mac, ipad) = devices()
        mac.host.library.reorder(["A", "C", "B"])
        ipad.download(mac.upload())
        try expectNewerOrder(on: mac, ipad, newerIsFirst: newerIsFirst)
    }

    /// Both devices reorder, the second one later. The one that reaches the server first is saved; the other's save is
    /// refused with the server's version, which it merges, and it sends what is left.
    private func expectNewerOrder(on older: SyncDevice, _ newer: SyncDevice, newerIsFirst: Bool) throws {
        older.host.library.reorder(["C", "A", "B"])
        newer.host.library.reorder(["B", "C", "A"])
        let (first, second) = newerIsFirst ? (newer, older) : (older, newer)
        let attempt = try second.nextAttempt()
        let server = try #require(first.upload().first)
        let refusal = CKError(.serverRecordChanged, userInfo: [CKRecordChangedErrorServerRecordKey: server])
        #expect(!second.sync.settle([(record: attempt, error: refusal)]))
        first.download(second.upload())
        for device in [older, newer] {
            #expect(device.host.library.names == ["B", "C", "A"])
            #expect(device.host.library.campaignOrders.count == 1 && device.pendingCount == 0)
        }
    }

    @Test("An order that arrives before its campaigns holds their places")
    func orderFirst() {
        let mac = SyncDevice(), ipad = SyncDevice()
        for name in ["A", "B", "C"] { mac.host.library.save(Campaign(name: name, game: .pathfinder)) }
        mac.host.library.reorder(["C", "B", "A"])
        let records = mac.upload()
        let orders = records.filter { $0.recordType == "TurnkeeperCampaignOrder" }
        ipad.download(orders)
        #expect(ipad.host.library.names.isEmpty)
        ipad.download(records.filter { !orders.contains($0) })
        #expect(ipad.host.library.names == ["C", "B", "A"])
    }
}

private extension Library {
    var names: [String] { activeCampaigns.map(\.name) }

    /// Puts a game's campaigns in the order of these names.
    mutating func reorder(_ names: [String], of game: Game = .pathfinder) {
        let shown = activeCampaigns.filter { $0.game == game }
        reorderCampaigns(names.compactMap { name in shown.first { $0.name == name }?.id }, of: game)
    }
}
