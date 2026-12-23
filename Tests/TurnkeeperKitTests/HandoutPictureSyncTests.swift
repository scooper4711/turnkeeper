import CloudKit
import Foundation
import TablesideSync
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("A handout changed where its picture is missing keeps the picture on the server (#388)")
struct HandoutPictureSyncTests {
    private let zone = CampaignRecordCoder.zone
    private let picture = Data("a map".utf8)

    /// A device that has a handout but not its picture, renamed there, and the handout as the server holds it.
    private func renamedWithoutPicture() throws -> (ipad: SyncDevice, record: CKRecord) {
        let (mac, ipad) = SyncDevice.pair()
        try #require(mac.host.handoutImages).write(picture, as: "map.png")
        mac.host.library.save(Self.handout())
        let record = try #require(mac.upload().first)
        ipad.download([try Self.failedDownload(of: record)])
        rename(on: ipad)
        return (ipad, record)
    }

    private static func handout() -> Handout {
        var handout = Handout(scenarioID: UUID(), name: "Map")
        handout.fileName = "map.png"
        return handout
    }

    private func rename(on device: SyncDevice) {
        var handout = device.host.library.handouts[0]
        handout.name = "Map of the Docks"
        device.host.library.save(handout)
    }

    private static func failedDownload(of record: CKRecord) throws -> CKRecord {
        let copy = try #require(record.copy() as? CKRecord)
        copy["image"] = CKAsset(fileURL: URL(fileURLWithPath: "/nowhere/\(UUID().uuidString)"))
        return copy
    }

    /// What the engine does at a start: it asks for the zone, hands the records over, and finishes.
    private func refetch(_ records: [CKRecord], on sync: CampaignSync) {
        #expect(sync.zonesToRefetch() == [zone])
        sync.refetched(FetchedChanges(modifications: records))
        sync.refetchFinished(zone)
    }

    @Test("The rename waits, and goes with the picture once a refetch brought it")
    func goesWithThePicture() throws {
        let (ipad, record) = try renamedWithoutPicture()
        #expect(ipad.upload().isEmpty)
        #expect(ipad.pendingCount == 1, "the rename still waits after the engine asked for it in vain")

        refetch([record], on: ipad.sync)

        let sent = try #require(ipad.upload().first)
        #expect((sent["image"] as? CKAsset)?.fileURL == ipad.host.handoutImages?.url(for: "map.png"))
        let payload = try #require(sent["payload"] as? Data)
        #expect(try JSONDecoder().decode(Handout.self, from: payload).name == "Map of the Docks")
        #expect(ipad.pendingCount == 0)
    }

    @Test("The rename still waits after a restart, and after a refetch whose download failed again")
    func waitsAcrossARestart() throws {
        let (ipad, record) = try renamedWithoutPicture()
        #expect(ipad.upload().isEmpty)
        let restarted = CampaignSync(host: ipad.host, folder: ipad.folder)
        #expect(restarted.pendingChanges().count == 1)
        refetch([try Self.failedDownload(of: record)], on: restarted)
        let id = CampaignRecordCoder.recordID(
            of: CampaignRecordReference(kind: .handout, id: ipad.host.library.handouts[0].id))
        #expect(restarted.record(for: id) == nil)
        #expect(restarted.pendingChanges().count == 1)
    }

    @Test("The rename waits while the server has the picture, also when the rest of its record can't be read")
    func waitsForAnUnreadableRecord() throws {
        let (ipad, record) = try renamedWithoutPicture()
        let unreadable = try #require(record.copy() as? CKRecord)
        unreadable["payload"] = nil
        #expect(CampaignRecordCoder.remote(from: unreadable)?.reference == nil)
        refetch([unreadable], on: ipad.sync)
        #expect(ipad.upload().isEmpty)
        #expect(ipad.sync.zonesToRefetch() == [zone])
    }

    @Test("The rename goes without a picture when the server lacks it too")
    func goesWhenTheServerLacksIt() throws {
        let (ipad, record) = try renamedWithoutPicture()
        #expect(ipad.upload().isEmpty)
        let bare = try #require(record.copy() as? CKRecord)
        bare["image"] = nil
        refetch([bare], on: ipad.sync)
        #expect(ipad.upload().count == 1)
        #expect(ipad.pendingCount == 0)
    }

    @Test("A handout the server never had goes after one refetch, and the zone isn't asked for again")
    func neverOnTheServer() throws {
        let (_, ipad) = SyncDevice.pair()
        ipad.sync.refetchFinished(zone)
        ipad.host.library.save(Self.handout())
        #expect(ipad.upload().isEmpty)
        refetch([], on: ipad.sync)
        #expect(ipad.upload().count == 1)
        #expect(ipad.sync.zonesToRefetch().isEmpty)
    }

    @Test("Deleting the handout goes at once")
    func deletionGoes() throws {
        let (ipad, _) = try renamedWithoutPicture()
        let id = ipad.host.library.handouts[0].id
        ipad.host.library.handouts[0].deletedAt = Date()
        ipad.host.library.handouts[0].modifiedAt = Date()
        #expect(ipad.upload().map(\.recordID.recordName) == ["handout-\(id.uuidString)"])
    }

    @Test("A picture that goes missing while a refetch runs isn't taken for one the server lacks")
    func missingDuringTheRefetch() throws {
        let (mac, ipad) = SyncDevice.pair()
        #expect(ipad.sync.zonesToRefetch() == [zone])
        try #require(mac.host.handoutImages).write(picture, as: "map.png")
        mac.host.library.save(Self.handout())
        ipad.download([try Self.failedDownload(of: try #require(mac.upload().first))])
        ipad.sync.refetchFinished(zone)
        #expect(ipad.sync.zonesToRefetch() == [zone])
    }
}
