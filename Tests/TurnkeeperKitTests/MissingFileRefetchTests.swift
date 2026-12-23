import CloudKit
import Foundation
import TablesideSync
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("A file whose download failed is fetched again (#275)")
struct MissingFileRefetchTests {
    private let zone = CampaignRecordCoder.zone
    private let pdf = Data("%PDF-1.4 one page".utf8)

    /// A device that has a form's record but not its PDF, and the form's record as the server holds it.
    private struct Missing {
        let mac: SyncDevice
        let ipad: SyncDevice
        let record: CKRecord
        let session: OrgPlaySession
        @MainActor var hasFile: Bool { ipad.host.formFiles?.contains("form.pdf") == true }

        /// A refetch that brings `records` and, unless it is cut short, finishes.
        @MainActor
        func refetch(_ records: [CKRecord], finishes: Bool = true) {
            _ = ipad.sync.zonesToRefetch()
            ipad.sync.refetched(FetchedChanges(modifications: records))
            if finishes { ipad.sync.refetchFinished(CampaignRecordCoder.zone) }
        }
    }

    private func missingForm() throws -> Missing {
        let (mac, ipad) = SyncDevice.pair()
        let session = OrgPlayFixture.session()
        mac.host.library.save(session)
        ipad.download(mac.upload())
        ipad.sync.refetchFinished(zone)
        #expect(ipad.sync.zonesToRefetch().isEmpty, "nothing is missing yet")
        try #require(mac.host.formFiles).write(pdf, as: "form.pdf")
        mac.host.library.keepForm(FormFile(fileName: "form.pdf", pageCount: 1, byteCount: pdf.count), of: session.id)
        let record = try #require(mac.upload().first)
        ipad.download([try Self.failedDownload(of: record)])
        #expect(ipad.host.library.orgPlayForm(of: session.id) != nil)
        return Missing(mac: mac, ipad: ipad, record: record, session: session)
    }

    /// The record with a file that is on the server but isn't where the download should be.
    private static func failedDownload(of record: CKRecord) throws -> CKRecord {
        let copy = try #require(record.copy() as? CKRecord)
        copy["image"] = CKAsset(fileURL: URL(fileURLWithPath: "/nowhere/\(UUID().uuidString)"))
        return copy
    }

    private static func withoutFile(_ record: CKRecord) throws -> CKRecord {
        let copy = try #require(record.copy() as? CKRecord)
        copy["image"] = nil
        return copy
    }

    @Test("The refetch brings the missing PDF, tells the views, and changes nothing else")
    func bringsTheFile() throws {
        let missing = try missingForm()
        #expect(missing.ipad.sync.zonesToRefetch() == [zone])
        let before = missing.ipad.host.library

        missing.refetch([missing.record])

        #expect(missing.ipad.host.formFiles?.data(for: "form.pdf") == pdf)
        #expect(missing.ipad.host.fileArrivals == 1)
        #expect(missing.ipad.host.library == before)
        #expect(missing.ipad.sync.zonesToRefetch().isEmpty)
        #expect(missing.ipad.pendingCount == 0)
    }

    @Test("A handout's picture is fetched again too")
    func bringsAPicture() throws {
        let (mac, ipad) = SyncDevice.pair()
        try #require(mac.host.handoutImages).write(pdf, as: "map.png")
        var handout = Handout(scenarioID: UUID(), name: "Map")
        handout.fileName = "map.png"
        mac.host.library.save(handout)
        let record = try #require(mac.upload().first)
        ipad.download([try Self.failedDownload(of: record)])
        #expect(ipad.sync.zonesToRefetch() == [zone])
        ipad.sync.refetched(FetchedChanges(modifications: [record]))
        #expect(ipad.host.handoutImages?.data(for: "map.png") == pdf)
    }

    @Test("A file the server doesn't have either is asked for once, also after a restart")
    func serverLacksTheFile() throws {
        let missing = try missingForm()
        missing.refetch([try Self.withoutFile(missing.record)])
        #expect(missing.ipad.sync.zonesToRefetch().isEmpty)
        #expect(CampaignSync(host: missing.ipad.host, folder: missing.ipad.folder).zonesToRefetch().isEmpty)
        #expect(missing.ipad.host.fileArrivals == 0)
    }

    @Test("A refetch that was cut short, or whose download failed again, leaves the file to ask for")
    func failedRefetchAsksAgain() throws {
        let missing = try missingForm()
        missing.refetch([try Self.withoutFile(missing.record)], finishes: false)
        #expect(missing.ipad.sync.zonesToRefetch() == [zone])
        // What the refetch that was cut short had seen isn't counted by the next one.
        missing.refetch([try Self.failedDownload(of: missing.record)])
        #expect(missing.ipad.sync.zonesToRefetch() == [zone])
        #expect(missing.ipad.sync.state.filesServerLacks == nil)
        #expect(!missing.hasFile)
    }

    @Test("A name leaves the list when its file arrives by the engine's own fetch")
    func arrivedFileLeavesTheList() throws {
        let missing = try missingForm()
        missing.refetch([try Self.withoutFile(missing.record)])
        #expect(missing.ipad.sync.state.filesServerLacks == ["form.pdf"])
        missing.ipad.download([missing.record])
        #expect(missing.hasFile)
        #expect(missing.ipad.sync.state.filesServerLacks == nil)
    }

    @Test("A name leaves the list when no live record names it anymore")
    func removedFormLeavesTheList() throws {
        let missing = try missingForm()
        missing.refetch([try Self.withoutFile(missing.record)])
        missing.mac.host.library.removeForm(of: missing.session.id)
        missing.ipad.download(missing.mac.upload())
        #expect(missing.ipad.sync.state.filesServerLacks == nil)
        #expect(missing.ipad.sync.zonesToRefetch().isEmpty)
    }

    @Test("A record that names another file than the live one brings nothing")
    func otherFileIsLeft() throws {
        let missing = try missingForm()
        let older = try #require(missing.record.copy() as? CKRecord)
        older["imageName"] = "older.pdf"
        missing.refetch([older])
        #expect(!missing.hasFile)
        #expect(missing.ipad.host.formFiles?.contains("older.pdf") == false)
        #expect(missing.ipad.sync.zonesToRefetch() == [zone])
    }
}
