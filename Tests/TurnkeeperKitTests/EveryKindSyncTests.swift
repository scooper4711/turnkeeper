import CloudKit
import Foundation
import Testing
@testable import TurnkeeperKit

/// One record of every kind that syncs. A kind paired with the wrong array of the library compiles, so these tests
/// pair the two on their own.
@MainActor
@Suite("Syncing: every kind of record")
struct EveryKindSyncTests {
    @Test("Every kind has a record in the library these tests use")
    func coversEveryKind() throws {
        let ids = Self.identifiers(in: try fullDevice().host.library)
        #expect(Set(ids.keys) == Set(CampaignRecordKind.allCases))
        for kind in CampaignRecordKind.allCases { #expect(ids[kind]?.count == 1, "\(kind)") }
    }

    @Test("Every record goes up under its kind's name and type, and is found by that name")
    func goesUp() throws {
        let device = try fullDevice()
        let library = device.host.library
        let sent = device.upload()
        #expect(sent.count == CampaignRecordKind.allCases.count)
        for (kind, ids) in Self.identifiers(in: library) {
            let id = try #require(ids.first)
            let reference = CampaignRecordReference(kind: kind, id: id)
            #expect(library.campaignSyncRecord(reference)?.id == id, "\(kind)")
            let record = try #require(sent.first { $0.recordID.recordName == "\(kind.rawValue)-\(id.uuidString)" })
            #expect(record.recordType == kind.recordType)
        }
    }

    @Test("A reference finds nothing under another kind", arguments: CampaignRecordKind.allCases)
    func otherKindFindsNothing(kind: CampaignRecordKind) throws {
        let library = try fullDevice().host.library
        for (other, ids) in Self.identifiers(in: library) where other != kind {
            let reference = CampaignRecordReference(kind: kind, id: try #require(ids.first))
            #expect(library.campaignSyncRecord(reference) == nil, "\(other) found as \(kind)")
        }
    }

    @Test("Every record reaches the same place on the other device, which then has nothing to send")
    func arrives() throws {
        let mac = try fullDevice(), ipad = SyncDevice()
        ipad.download(mac.upload())
        #expect(Self.identifiers(in: ipad.host.library) == Self.identifiers(in: mac.host.library))
        #expect(ipad.pendingCount == 0)
        #expect(ipad.sync.problem == nil)
    }

    /// A device whose library holds one record of every kind, with the kept form's file.
    private func fullDevice() throws -> SyncDevice {
        let device = SyncDevice()
        let report = ReportFixture()
        let session = OrgPlayFixture.session()
        let encounter = Encounter(scenarioID: report.scenario.id, name: "A. Ambush")
        let context = SessionContext(campaignID: report.campaign.id, encounterID: encounter.id, variantLabel: "",
                                     name: encounter.name)
        var library = Library()
        library.campaigns = [report.campaign]
        library.parties = [report.party]
        library.scenarios = [report.scenario]
        library.encounters = [encounter]
        library.sessions = [CombatSession(context: context, state: CombatState())]
        library.handouts = [Handout(scenarioID: report.scenario.id, name: "Map")]
        library.creatureNotes = [CreatureNote(scenarioID: report.scenario.id, subject: "custom.guard", text: "Key")]
        library.reports = [report.draft.report(at: ReportFixture.date, timeZone: ReportFixture.timeZone)]
        library.orgPlaySessions = [session]
        library.orgPlayPlayers = [OrgPlayFixture.player()]
        library.orgPlayForms = [OrgPlayForm(
            sessionID: session.id, file: FormFile(fileName: "form.pdf", pageCount: 1, byteCount: 8))]
        library.campaignOrders = [CampaignOrder(game: .pathfinder)]
        try #require(device.host.formFiles).write(Data("%PDF-1.4".utf8), as: "form.pdf")
        device.host.library = library
        return device
    }

    /// The IDs of the library's records, by the kind each array syncs as.
    private static func identifiers(in library: Library) -> [CampaignRecordKind: [UUID]] {
        [.campaign: library.campaigns.map(\.id), .party: library.parties.map(\.id),
         .scenario: library.scenarios.map(\.id), .encounter: library.encounters.map(\.id),
         .session: library.sessions.map(\.id), .handout: library.handouts.map(\.id),
         .creatureNote: library.creatureNotes.map(\.id), .sessionReport: library.reports.map(\.id),
         .orgPlaySession: library.orgPlaySessions.map(\.id), .orgPlayPlayer: library.orgPlayPlayers.map(\.id),
         .orgPlayForm: library.orgPlayForms.map(\.id), .campaignOrder: library.campaignOrders.map(\.id)]
    }
}
