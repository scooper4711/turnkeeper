import Foundation
import Testing
@testable import TurnkeeperKit

/// A library from before sessions and People: the report fixture's event, scenario and Friday table, with one
/// report of it by the default GM.
enum MoveInFixture {
    static func library(gmID: String = "123456") -> Library {
        let fixture = ReportFixture()
        var draft = fixture.draft
        draft.gmSocietyID = gmID
        draft.gmCharacterNumber = "2001"
        draft.flags["B"] = true
        draft.tableReputation = 2
        draft.players[1].usesReplay = true
        var library = Library()
        library.save(fixture.campaign)
        library.save(fixture.scenario)
        library.save(fixture.party)
        library.save(draft.report(at: ReportFixture.date, timeZone: ReportFixture.timeZone))
        return library
    }

    /// A library moved in on another device, with the moved-in session's notes edited and Kyra's person deleted
    /// there afterward, at ordinary times.
    static func editedElsewhere(_ library: Library) throws -> Library {
        var other = library
        other.adoptOrgPlayRecords()
        var session = try #require(other.orgPlaySessions.first)
        session.notes = "Table 3"
        other.save(session)
        let kyra = try #require(other.orgPlayPlayers.first { $0.societyID == "200001" })
        other.deleteOrgPlayPlayer(kyra.id)
        return other
    }
}

@MainActor
@Suite("Org Play sessions: moving in while a sync arrives")
struct OrgPlayMoveInSyncTests {
    @Test("Moved-in records carry one old time, the same on every device, never now")
    func movedInStamp() {
        var library = MoveInFixture.library()
        library.adoptOrgPlayRecords()
        #expect(!library.orgPlaySessions.isEmpty && !library.orgPlayPlayers.isEmpty)
        #expect(library.orgPlaySessions.allSatisfy { $0.modifiedAt == Date(timeIntervalSinceReferenceDate: 0) })
        #expect(library.orgPlayPlayers.allSatisfy { $0.modifiedAt == Date(timeIntervalSinceReferenceDate: 0) })
    }

    @Test("An edit and a deletion made elsewhere beat what this device moved in, in a merge")
    func editsWinMerge() throws {
        let original = MoveInFixture.library()
        let other = try MoveInFixture.editedElsewhere(original)
        var library = original
        library.adoptOrgPlayRecords()
        LibraryMerger.merge(other, into: &library)
        try expectEditsKept(in: library)
    }

    @Test("An edit and a deletion that sync in after the old tables and reports beat the move-in they caused")
    func editsWinSync() throws {
        let (mac, ipad) = SyncDevice.pair()
        mac.host.library = try MoveInFixture.editedElsewhere(MoveInFixture.library())
        let records = mac.upload()
        let isOrgPlay = { (type: String) in type.hasPrefix("TurnkeeperOrgPlay") }
        ipad.download(records.filter { !isOrgPlay($0.recordType) })
        #expect(!ipad.host.library.orgPlaySessions.isEmpty)
        ipad.download(records.filter { isOrgPlay($0.recordType) })
        try expectEditsKept(in: ipad.host.library)
    }

    @Test("A table saved under a session's table ID is never moved into People")
    func sessionTableSkipped() {
        var library = MoveInFixture.library()
        let bert = OrgPlayPlayer(name: "Bert", societyID: "654321")
        let session = OrgPlaySession(campaignID: library.campaigns[0].id, scenarioID: library.scenarios[0].id,
                                     day: "2026-12-10").seating(bert, OrgPlayCharacter(name: "Lem", level: 3))
        library.save(session)
        library.save(library.table(for: session))
        library.adoptOrgPlayRecords()
        #expect(!library.orgPlayPlayers.isEmpty)
        #expect(!library.orgPlayPlayers.contains { $0.societyID == "654321" })
    }

    private func expectEditsKept(in library: Library) throws {
        #expect(library.orgPlaySessions.count == 1)
        #expect(library.orgPlaySessions.first?.notes == "Table 3")
        let kyra = try #require(library.orgPlayPlayers.first { $0.societyID == "200001" })
        #expect(kyra.isDeleted)
    }
}
