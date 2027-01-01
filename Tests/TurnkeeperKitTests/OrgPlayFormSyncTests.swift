import CloudKit
import Foundation
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("Org Play sessions: syncing the kept form")
struct OrgPlayFormSyncTests {
    private let pdf = Data("%PDF-1.4 one page".utf8)

    /// Two devices in step that hold one session, and that session.
    private struct Table {
        let mac: SyncDevice
        let ipad: SyncDevice
        let session: OrgPlaySession
    }

    private func devices() -> Table {
        let (mac, ipad) = SyncDevice.pair()
        let session = OrgPlayFixture.session()
        mac.host.library.save(session)
        ipad.download(mac.upload())
        return Table(mac: mac, ipad: ipad, session: session)
    }

    /// Writes a PDF into the device's form store and keeps it as the session's form.
    @discardableResult
    private func keepForm(
        _ data: Data, named name: String, of session: OrgPlaySession, on device: SyncDevice
    ) throws -> OrgPlayForm {
        try #require(device.host.formFiles).write(data, as: name)
        let file = FormFile(fileName: name, pageCount: 1, byteCount: data.count)
        device.host.library.keepForm(file, of: session.id)
        return try #require(device.host.library.orgPlayForm(of: session.id))
    }

    @Test("A form goes up as its own record type in format 7 with its PDF, and reaches the other device")
    func syncs() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        let form = try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        let records = mac.upload()
        #expect(records.map(\.recordID.recordName) == ["orgPlayForm-\(form.id.uuidString)"],
                "the session's own record isn't sent again")
        let sent = try #require(records.first)
        #expect(sent.recordType == "TurnkeeperOrgPlayForm")
        #expect(sent["format"] as? Int64 == 7)
        #expect(sent["payload"] is Data && sent["payloadAsset"] == nil)
        #expect(sent["imageName"] as? String == "form.pdf")
        #expect((sent["image"] as? CKAsset)?.fileURL == mac.host.formFiles?.url(for: "form.pdf"))
        ipad.download(records)
        #expect(ipad.host.library.orgPlayForm(of: session.id)?.file == form.file)
        #expect(ipad.host.formFiles?.data(for: "form.pdf") == pdf)
        #expect(ipad.host.handoutImages?.contains("form.pdf") == false, "forms keep out of the handouts' folder")
        #expect(ipad.pendingCount == 0 && mac.pendingCount == 0)
    }

    @Test("The payload names the session, the file and its pages")
    func payload() throws {
        let table = devices()
        let (mac, session) = (table.mac, table.session)
        let form = try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        let payload = try #require(mac.upload().first?["payload"] as? Data)
        let object = try #require(JSONSerialization.jsonObject(with: payload) as? [String: Any])
        #expect(Set(object.keys) == ["id", "sessionID", "fileName", "pageCount", "byteCount", "keptAt", "modifiedAt"])
        #expect(object["sessionID"] as? String == session.id.uuidString)
        #expect(try JSONDecoder().decode(OrgPlayForm.self, from: payload).file == form.file)
    }

    /// The kinds the first build with sessions syncs (format 6): what it can name, it reads; the rest it drops
    /// before looking at them, and it deletes only records of its own state.
    private static let kindsBeforeForms = ["campaign", "party", "scenario", "encounter", "session", "handout",
                                           "creatureNote", "sessionReport", "orgPlaySession", "orgPlayPlayer"]

    @Test("A build from before kept forms can't name a form's record, so it skips it and deletes nothing")
    func olderBuildSkips() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        let sent = try #require(mac.upload().first)
        let kind = try #require(sent.recordID.recordName.split(separator: "-").first.map(String.init))
        #expect(kind == "orgPlayForm" && !Self.kindsBeforeForms.contains(kind))
        #expect(Set(CampaignRecordKind.allCases.map(\.rawValue))
            == Set(Self.kindsBeforeForms + [kind, "campaignOrder"]))
        // What such a build does with a record it can't name, with this build as the stand-in.
        let unknown = CKRecord(recordType: "TurnkeeperLaterThing", recordID: CKRecord.ID(
            recordName: "laterThing-\(UUID().uuidString)", zoneID: CampaignRecordCoder.zone))
        unknown["format"] = sent["format"]
        unknown["payload"] = sent["payload"]
        let before = ipad.host.library
        ipad.download([unknown])
        #expect(ipad.host.library == before && ipad.pendingCount == 0)
    }

    @Test("A session saved again on a device leaves the form and its PDF as they were")
    func sessionEditLeavesForm() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        ipad.download(mac.upload())
        var edited = try #require(ipad.host.library.orgPlaySessions.first)
        edited.notes = "Slot 2"
        ipad.host.library.save(edited)
        let records = ipad.upload()
        #expect(records.map(\.recordType) == ["TurnkeeperOrgPlaySession"])
        #expect(records[0]["image"] == nil && records[0]["imageName"] == nil)
        mac.download(records)
        #expect(mac.host.library.orgPlayForm(of: session.id)?.fileName == "form.pdf")
        #expect(mac.host.formFiles?.data(for: "form.pdf") == pdf)
        #expect(mac.pendingCount == 0)
    }

    @Test("A live form whose PDF isn't on the device isn't sent, so the server keeps the PDF")
    func missingFileIsNotSent() throws {
        let table = devices()
        let (mac, session) = (table.mac, table.session)
        mac.host.library.keepForm(FormFile(fileName: "missing.pdf", pageCount: 1, byteCount: 9), of: session.id)
        #expect(mac.upload().isEmpty)
    }

    @Test("Replacing the form sends the new PDF under its new name")
    func replaces() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        let first = try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        ipad.download(mac.upload())
        let rescan = Data("%PDF-1.4 two pages".utf8)
        let second = try keepForm(rescan, named: "rescan.pdf", of: session, on: ipad)
        #expect(second.id == first.id)
        mac.download(ipad.upload())
        #expect(mac.host.library.orgPlayForm(of: session.id)?.fileName == "rescan.pdf")
        #expect(mac.host.formFiles?.data(for: "rescan.pdf") == rescan)
        #expect(mac.host.library.liveFormFileNames == ["rescan.pdf"])
        #expect(mac.pendingCount == 0)
    }

    @Test("A removed form goes up without its PDF and is gone on the other device")
    func removes() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        ipad.download(mac.upload())
        ipad.host.library.removeForm(of: session.id)
        let records = ipad.upload()
        #expect(records.count == 1 && records[0]["image"] == nil && records[0]["imageName"] == nil)
        mac.download(records)
        #expect(mac.host.library.orgPlayForm(of: session.id) == nil)
        #expect(mac.host.library.liveFormFileNames.isEmpty)
    }

    @Test("Deleting the session on one device deletes its form on the other")
    func sessionDeletion() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        ipad.download(mac.upload())
        ipad.host.library.deleteOrgPlaySessionAndFights(session.id)
        mac.download(ipad.upload())
        #expect(mac.host.library.orgPlayForms.map(\.isDeleted) == [true])
        #expect(mac.pendingCount == 0)
    }

    @Test("A form kept on one device while the other deleted the session is deleted on both")
    func lateForm() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        ipad.host.library.deleteOrgPlaySession(session.id)
        try keepForm(pdf, named: "form.pdf", of: session, on: mac)
        let fromMac = mac.upload()
        mac.download(ipad.upload())
        ipad.download(fromMac)
        mac.download(ipad.upload())
        ipad.download(mac.upload())
        for device in [mac, ipad] {
            #expect(device.host.library.orgPlayForms.map(\.isDeleted) == [true])
            #expect(device.pendingCount == 0)
        }
    }

    @Test("Two devices that each kept a form before syncing agree on the one that shows")
    func bothKept() throws {
        let table = devices()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        try keepForm(pdf, named: "mac.pdf", of: session, on: mac)
        let onPad = try keepForm(Data("%PDF-1.4 ipad".utf8), named: "ipad.pdf", of: session, on: ipad)
        let fromMac = mac.upload()
        mac.download(ipad.upload())
        ipad.download(fromMac)
        for device in [mac, ipad] {
            #expect(device.host.library.orgPlayForm(of: session.id)?.id == onPad.id)
            #expect(device.host.formFiles?.contains("mac.pdf") == true)
            #expect(device.host.formFiles?.contains("ipad.pdf") == true)
        }
    }

    @Test("A form comes along when another device's library is merged in, and is sent as shared")
    func merges() throws {
        var theirs = Library()
        let session = OrgPlayFixture.session()
        theirs.save(session)
        let onePage = FormFile(fileName: "one.pdf", pageCount: 1, byteCount: 100)
        theirs.keepForm(onePage, of: session.id)
        var ours = Library()
        let summary = LibraryMerger.merge(theirs.sending(), into: &ours)
        #expect(summary.added == 2)
        let form = try #require(ours.orgPlayForm(of: session.id))
        #expect(form.file == onePage && form.hasShared(theirs.orgPlayForms[0].modifiedAt))
    }
}
