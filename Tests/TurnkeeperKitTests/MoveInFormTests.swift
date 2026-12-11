import CloudKit
import Foundation
import TablesideSync
import Testing
@testable import TurnkeeperKit

extension SyncDevice {
    /// Writes a PDF into the device's form store and keeps it as the session's form.
    @discardableResult
    func keepForm(_ data: Data, named name: String, of sessionID: UUID) throws -> OrgPlayForm {
        try #require(host.formFiles).write(data, as: name)
        host.library.keepForm(FormFile(fileName: name, pageCount: 1, byteCount: data.count), of: sessionID)
        return try #require(host.library.orgPlayForm(of: sessionID))
    }

    var liveForms: [OrgPlayForm] { host.library.orgPlayForms.filter { !$0.isDeleted } }
}

@MainActor
@Suite("Org Play sessions: a form kept on a moved-in twin (#298)")
struct MoveInFormTests {
    private let pdf = Data("%PDF-1.4 the twin's page".utf8)
    private let otherPDF = Data("%PDF-1.4 the session's page".utf8)

    /// An iPad that moved the report in before its session arrived, with a form kept on the twin.
    private func twinWithForm() async throws -> (table: ReportedTable, form: OrgPlayForm) {
        let table = try ReportedTable()
        await table.ipad.fetch(table.records.beforeOrgPlay)
        return (table, try table.ipad.keepForm(pdf, named: "twin.pdf", of: table.twinID))
    }

    @Test("The twin's form moves to the session that reported, and reaches the other device with its PDF")
    func formMoves() async throws {
        let (table, form) = try await twinWithForm()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        await ipad.fetch(table.records.orgPlay)
        #expect(ipad.liveSessionIDs == [session.id])
        let moved = try #require(ipad.host.library.orgPlayForm(of: session.id))
        #expect(moved.id == form.id && moved.file == form.file && moved.keptAt == form.keptAt)
        #expect(moved.modifiedAt == form.modifiedAt.addingTimeInterval(0.001), "the same on every device")
        #expect(ipad.host.library.liveFormFileNames == ["twin.pdf"])

        await mac.fetch(ipad.upload())
        #expect(mac.host.library.orgPlayForm(of: session.id)?.file == form.file)
        #expect(mac.host.formFiles?.data(for: "twin.pdf") == pdf)
        await ipad.fetch(mac.upload())
        #expect(ipad.pendingCount == 0 && ipad.liveForms.map(\.id) == [form.id])
    }

    @Test("A twin deleted on another device leaves its form to move, however its deletion arrives")
    func twinDeletedElsewhere() async throws {
        let (table, form) = try await twinWithForm()
        let (ipad, phone) = (table.ipad, SyncDevice())
        await phone.fetch(table.records.beforeOrgPlay)
        await phone.fetch(table.records.orgPlay)
        let deletedTwin = phone.upload().sessions
        #expect(deletedTwin.map(\.recordID.recordName) == ["orgPlaySession-\(table.twinID.uuidString)"])

        await ipad.fetch(table.records.orgPlay + deletedTwin)
        #expect(ipad.liveSessionIDs == [table.session.id])
        #expect(ipad.host.library.orgPlayForm(of: table.session.id)?.id == form.id)
        #expect(ipad.host.library.liveFormFileNames == ["twin.pdf"])
    }

    @Test("Of the twin's form and the session's own, the one changed last is the session's, and neither is deleted",
          arguments: [true, false])
    func sessionHasAForm(isNewer: Bool) async throws {
        let (table, form) = try await twinWithForm()
        let (mac, ipad, session) = (table.mac, table.ipad, table.session)
        var own = try mac.keepForm(otherPDF, named: "session.pdf", of: session.id)
        own.modifiedAt = form.modifiedAt.addingTimeInterval(isNewer ? 60 : -60)
        mac.host.library.orgPlayForms = [own]

        await ipad.fetch(table.records.orgPlay + mac.upload())
        #expect(ipad.host.library.orgPlayForm(of: session.id)?.id == (isNewer ? own.id : form.id))
        #expect(ipad.liveForms.count == 2 && ipad.liveForms.allSatisfy { $0.sessionID == session.id })
        #expect(ipad.host.library.liveFormFileNames == ["twin.pdf", "session.pdf"])

        await mac.fetch(ipad.upload())
        #expect(mac.host.library.orgPlayForm(of: session.id)?.id == (isNewer ? own.id : form.id))
        #expect(mac.host.formFiles?.data(for: "twin.pdf") == pdf)
        #expect(mac.host.formFiles?.data(for: "session.pdf") == otherPDF)
    }

    @Test("A form on a session that was moved in and deleted by hand still goes with it")
    func deletedByHand() async throws {
        let (table, _) = try await twinWithForm()
        let ipad = table.ipad
        ipad.host.library.deleteOrgPlaySession(table.twinID)
        #expect(ipad.liveForms.isEmpty)
        await ipad.fetch(table.records.orgPlay)
        #expect(ipad.liveForms.isEmpty && ipad.liveSessionIDs == [table.session.id])
    }
}
