import CloudKit
import Foundation
import Testing
@testable import TurnkeeperKit

@MainActor
@Suite("Syncing: the files of records held back")
struct HeldFileTests {
    private let pdf = Data("%PDF-1.4 one page".utf8)

    /// A form with its PDF as a later version of the app sends it, its session, and a device that holds it back.
    private func heldForm() throws -> (ipad: SyncDevice, session: OrgPlaySession) {
        let (mac, ipad) = SyncDevice.pair()
        let session = OrgPlayFixture.session()
        mac.host.library.save(session)
        ipad.download(mac.upload())
        try #require(mac.host.formFiles).write(pdf, as: "form.pdf")
        mac.host.library.keepForm(FormFile(fileName: "form.pdf", pageCount: 1, byteCount: pdf.count), of: session.id)
        let records = mac.upload()
        for record in records { record["format"] = StoredFormat.current + 1 }
        ipad.download(records)
        return (ipad, session)
    }

    @Test("A held form's PDF outlives a sweep, so the form has its pages once it is released")
    func heldFormKeepsItsPages() throws {
        let (ipad, session) = try heldForm()
        let forms = try #require(ipad.host.formFiles)
        #expect(ipad.host.library.orgPlayForm(of: session.id) == nil, "the form is held")
        #expect(ipad.sync.heldFileNames == ["form.pdf"])

        forms.sweep(keeping: ipad.host.library.liveFormFileNames.union(ipad.sync.heldFileNames))
        // The update that can read the format arrives.
        for name in ipad.sync.state.held.keys { ipad.sync.state.held[name]?.format = StoredFormat.current }
        ipad.sync.releaseHeldRecords()

        let form = try #require(ipad.host.library.orgPlayForm(of: session.id))
        #expect(forms.data(for: form.fileName) == pdf)
        #expect(ipad.sync.heldFileNames.isEmpty, "the library names the file from now on")
    }

    @Test("A sweep made before syncing runs knows the held files from the saved state")
    func readsTheSavedState() throws {
        let (ipad, _) = try heldForm()
        #expect(CampaignSync.heldFileNames(in: ipad.folder) == ["form.pdf"])
        #expect(CampaignSync.heldFileNames(in: SyncDevice().folder).isEmpty, "a device that never synced holds none")
    }

    @Test("The file is found in a payload that no longer decodes as its record; one without a file names none",
          arguments: [(#"{"fileName":"map.png","pages":["new"]}"#, "map.png"), (#"{"name":"A fight"}"#, nil),
                      ("not JSON", nil)])
    func readsOnlyTheName(payload: String, fileName: String?) {
        let held = HeldCampaignRecord(format: 99, payload: Data(payload.utf8), systemFields: Data())
        #expect(held.fileName == fileName)
    }
}
