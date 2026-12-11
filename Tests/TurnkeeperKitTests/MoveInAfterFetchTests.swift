import CloudKit
import Foundation
import TablesideSync
import Testing
@testable import TurnkeeperKit

/// A Mac that ran a session and reported it, and the same GM's iPad, which has none of it yet (#298).
@MainActor
struct ReportedTable {
    let mac = SyncDevice()
    let ipad = SyncDevice()
    /// The session as reported: it points to `report`.
    let session: OrgPlaySession
    let report: SessionReport
    /// Everything the Mac sent: the event, the scenario, the report, the session and its people.
    let records: [CKRecord]

    init() throws {
        var fixture = SessionFlowFixture()
        // Me as the app makes them, under the ID every device gives Me.
        fixture.library.orgPlayPlayers.removeAll(where: \.isMe)
        var me = OrgPlayPlayer(name: "A. Player", societyID: "123456")
        me.id = OrgPlayPlayer.meID
        me.isMe = true
        fixture.library.save(me)
        report = try #require(fixture.library.reportDraft(for: fixture.stored)).report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        session = fixture.stored
        mac.host.library = fixture.library
        records = mac.upload()
    }

    /// The session a move-in builds from the report while the session that sent it isn't here.
    var twinID: UUID { OrgPlaySession.movedInID(reportID: report.id) }
}

extension [CKRecord] {
    /// The sessions, people and kept forms among them.
    var orgPlay: [CKRecord] { filter { $0.recordType.hasPrefix("TurnkeeperOrgPlay") } }
    /// The events, scenarios and reports among them: what a build from before sessions knew.
    var beforeOrgPlay: [CKRecord] { filter { !$0.recordType.hasPrefix("TurnkeeperOrgPlay") } }
    var sessions: [CKRecord] { filter { $0.recordType == "TurnkeeperOrgPlaySession" } }
    var reports: [CKRecord] { filter { $0.recordType == "TurnkeeperSessionReport" } }
}

extension SyncDevice {
    /// Holds records back as if they had arrived while they couldn't be applied.
    func hold(_ records: [CKRecord]) {
        for record in records.compactMap(CampaignRecordCoder.remote(from:)) {
            sync.state.held[record.reference.recordName] = HeldCampaignRecord(
                format: record.format, payload: record.payload, systemFields: record.systemFields)
        }
    }

    var liveSessionIDs: Set<UUID> { Set(host.library.liveOrgPlaySessions.map(\.id)) }
    var livePeopleIDs: Set<UUID> { Set(host.library.liveOrgPlayPlayers.map(\.id)) }
}

@MainActor
@Suite("Org Play sessions: moving in once a fetch has finished (#298)")
struct MoveInAfterFetchTests {
    /// When a move-in takes back what it made: a second after it made it, on every device.
    static let takenBackAt = Date(timeIntervalSinceReferenceDate: 1)

    @Test("A report that arrives a page before its session and people is never moved in")
    func reportBeforeSessionInOneFetch() async throws {
        let table = try ReportedTable()
        await table.ipad.fetch(table.records.beforeOrgPlay, table.records.orgPlay)
        let library = table.ipad.host.library
        #expect(library.orgPlaySessions.map(\.id) == [table.session.id], "no twin, not even a deleted one")
        #expect(Set(library.orgPlayPlayers.map(\.id)) == table.mac.livePeopleIDs, "no second person for anyone")
    }

    @Test("A twin moved in a fetch before its session arrives is deleted with the people made for its seats")
    func reportBeforeSessionAcrossFetches() async throws {
        let table = try ReportedTable()
        let (mac, ipad) = (table.mac, table.ipad)
        await ipad.fetch(table.records.beforeOrgPlay)
        #expect(ipad.liveSessionIDs == [table.twinID])
        #expect(ipad.livePeopleIDs.count == 5, "Me and a person for each of the report's four players")

        await ipad.fetch(table.records.orgPlay)
        #expect(ipad.liveSessionIDs == [table.session.id])
        #expect(ipad.livePeopleIDs == mac.livePeopleIDs, "the people made for the twin are gone")
        let deleted = ipad.host.library.orgPlayPlayers.filter(\.isDeleted)
        #expect(deleted.count == 4 && deleted.allSatisfy { $0.deletedAt == Self.takenBackAt })

        let people = mac.livePeopleIDs
        await mac.fetch(ipad.upload())
        #expect(mac.livePeopleIDs == people && mac.liveSessionIDs == [table.session.id])
        await ipad.fetch(mac.upload())
        #expect(ipad.livePeopleIDs == people && ipad.pendingCount == 0)
    }

    /// How a session stops pointing to its report.
    enum Drop: CaseIterable {
        case forgotten, reportedAgain
    }

    /// Two devices in step on a reported session, and what the Mac sends when the session drops its report: the
    /// session, and the report's deletion (with the new report, when it was reported again).
    private func dropped(_ drop: Drop) async throws -> (table: ReportedTable, changes: [CKRecord]) {
        let table = try ReportedTable()
        await table.ipad.fetch(table.records)
        let session = table.session
        switch drop {
        case .forgotten:
            table.mac.host.library.forgetReports(scenarioID: session.scenarioID, partyID: session.tableID)
        case .reportedAgain:
            let again = try #require(table.mac.host.library.reportDraft(for: session)).report()
            table.mac.host.library.markReported(orgPlaySession: session.id, with: again)
        }
        return (table, table.mac.upload())
    }

    @Test("A report its session dropped isn't moved in when its deletion arrives a page later",
          arguments: Drop.allCases)
    func droppedReportInOneFetch(_ drop: Drop) async throws {
        let (table, changes) = try await dropped(drop)
        #expect(changes.sessions.count == 1 && !changes.reports.isEmpty)
        await table.ipad.fetch(changes.sessions, changes.reports)
        #expect(table.ipad.host.library.orgPlaySessions.map(\.id) == [table.session.id], "no ghost session")
        #expect(table.ipad.livePeopleIDs == table.mac.livePeopleIDs)
    }

    @Test("A session moved in from a report whose deletion arrives a fetch later is deleted, with its people",
          arguments: Drop.allCases)
    func droppedReportAcrossFetches(_ drop: Drop) async throws {
        let (table, changes) = try await dropped(drop)
        let (mac, ipad) = (table.mac, table.ipad)
        await ipad.fetch(changes.sessions)
        #expect(ipad.liveSessionIDs == [table.session.id, table.twinID], "the report is still live here")

        await ipad.fetch(changes.reports)
        #expect(ipad.liveSessionIDs == [table.session.id])
        let ghost = try #require(ipad.host.library.orgPlaySessions.first { $0.id == table.twinID })
        #expect(ghost.deletedAt == Self.takenBackAt)
        #expect(ipad.livePeopleIDs == mac.livePeopleIDs, "the pregen's person made for the ghost is gone")

        await mac.fetch(ipad.upload())
        #expect(mac.liveSessionIDs == [table.session.id])
        await ipad.fetch(mac.upload())
        #expect(ipad.pendingCount == 0)
    }

    @Test("A fetch that failed moves nothing in, and the next one that finishes does")
    func failedFetchWaits() async throws {
        let table = try ReportedTable()
        let ipad = table.ipad
        let handler: any SyncZoneHandler = ipad.sync
        await handler.phaseChanged(.willFetch)
        await handler.received(FetchedChanges(modifications: table.records.beforeOrgPlay))
        await handler.phaseChanged(.fetchFailed)
        await handler.phaseChanged(.didFetch)
        #expect(ipad.host.library.orgPlaySessions.isEmpty && ipad.host.library.orgPlayPlayers.isEmpty)

        await ipad.fetch(table.records.orgPlay)
        #expect(ipad.host.library.orgPlaySessions.map(\.id) == [table.session.id])
    }

    @Test("Records merged outside a fetch are moved in when the next fetch finishes, saved and ready to send")
    func mergedOutsideAFetch() async throws {
        let table = try ReportedTable()
        let ipad = table.ipad
        let handler: any SyncZoneHandler = ipad.sync
        ipad.download(table.records.beforeOrgPlay)
        await handler.phaseChanged(.didSend)
        #expect(ipad.host.library.orgPlaySessions.isEmpty)
        await ipad.fetch()
        #expect(ipad.liveSessionIDs == [table.twinID])
        #expect(ipad.host.savedLibrary == ipad.host.library)
        #expect(ipad.pendingCount == 6, "the twin, Me and a person for each of its four seats")
        let movedIn = ipad.host.library
        await ipad.fetch()
        #expect(ipad.host.library == movedIn, "a fetch that brought nothing moves nothing in")
    }

    @Test("Records held back are moved in when they are released, unless a fetch is under way")
    func heldRecordsMoveIn() async throws {
        let table = try ReportedTable()
        let ipad = table.ipad
        let handler: any SyncZoneHandler = ipad.sync
        ipad.hold(table.records.beforeOrgPlay)
        ipad.sync.releaseHeldRecords()
        #expect(ipad.liveSessionIDs == [table.twinID])

        ipad.hold(table.records.orgPlay)
        await handler.phaseChanged(.willFetch)
        ipad.sync.releaseHeldRecords()
        #expect(ipad.liveSessionIDs == [table.session.id, table.twinID], "the fetch under way may hold the rest")
        await handler.phaseChanged(.didFetch)
        #expect(ipad.liveSessionIDs == [table.session.id])
    }

    @Test("A refetch's pages are moved in when the refetch finishes, not while a fetch is under way")
    func refetchWaits() async throws {
        let table = try ReportedTable()
        let ipad = table.ipad
        let handler: any SyncZoneHandler = ipad.sync
        await handler.refetched(FetchedChanges(modifications: table.records.beforeOrgPlay))
        #expect(ipad.host.library.orgPlaySessions.isEmpty)
        await handler.phaseChanged(.willFetch)
        await handler.refetchFinished(CampaignRecordCoder.zone)
        #expect(ipad.host.library.orgPlaySessions.isEmpty, "the fetch under way may hold the rest")
        await handler.phaseChanged(.didFetch)
        #expect(ipad.liveSessionIDs == [table.twinID])

        await handler.refetched(FetchedChanges(modifications: table.records.orgPlay))
        await handler.refetchFinished(CampaignRecordCoder.zone)
        #expect(ipad.liveSessionIDs == [table.session.id])
    }
}
