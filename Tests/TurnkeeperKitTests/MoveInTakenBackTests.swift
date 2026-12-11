import Foundation
import Testing
@testable import TurnkeeperKit

/// A library that moved a report in before the session that sent it arrived, and the library that has the session.
struct HalfArrived {
    /// The event, the scenario and the report, moved in: a twin of the session, and a person for each seat.
    var here = Library()
    let elsewhere: Library
    let session: OrgPlaySession
    let report: SessionReport

    /// - Parameter prepare: Changes the half that arrived before it moves in.
    init(prepare: (inout Library) -> Void = { _ in }) throws {
        var fixture = SessionFlowFixture()
        report = try #require(fixture.library.reportDraft(for: fixture.stored)).report()
        fixture.library.markReported(orgPlaySession: fixture.session.id, with: report)
        session = fixture.stored
        elsewhere = fixture.library
        here.campaigns = elsewhere.campaigns
        here.scenarios = elsewhere.scenarios
        here.reports = elsewhere.reports
        prepare(&here)
        here.adoptOrgPlayRecords()
    }

    var twinID: UUID { OrgPlaySession.movedInID(reportID: report.id) }
    var twin: OrgPlaySession? { here.orgPlaySessions.first { $0.id == twinID } }

    /// The rest arrives, and the library moves in again. Returns whether the move-in changed anything.
    @discardableResult
    mutating func arrive() -> Bool {
        LibraryMerger.merge(elsewhere, into: &here)
        return here.adoptOrgPlayRecords()
    }

    /// The rest arrives after the session dropped its report there, with the report's deletion, and the library
    /// moves in again. Returns whether the move-in changed anything.
    @discardableResult
    mutating func arriveForgotten() -> Bool {
        var forgotten = elsewhere
        forgotten.forgetReports(scenarioID: report.scenarioID, partyID: report.partyID)
        LibraryMerger.merge(forgotten, into: &here)
        return here.adoptOrgPlayRecords()
    }

    /// The person the move-in made for the twin's seat of the player with this Org Play ID.
    func person(_ societyID: String) -> OrgPlayPlayer? {
        let id = OrgPlayAdoption.playerID(societyID: societyID, playerName: "", characterName: "")
        return here.orgPlayPlayers.first { $0.id == id }
    }

    /// The people made for the twin's seats that are still live, by Org Play ID; the pregen's has none.
    var livePeopleOfTwin: Set<String> {
        let seated = Set(twin?.seats.map(\.playerID) ?? [])
        return Set(here.liveOrgPlayPlayers.filter { seated.contains($0.id) }.map(\.societyID))
    }
}

@Suite("Org Play sessions: what a move-in takes back (#298)")
struct MoveInTakenBackTests {
    private let takenBackAt = Date(timeIntervalSinceReferenceDate: 1)

    @Test("The people made for a twin's seats are deleted with it, dated just after the move-in, once")
    func peopleGoWithTwin() throws {
        var half = try HalfArrived()
        #expect(half.livePeopleOfTwin == ["200001", "200002", "200003", ""])
        let changed = half.arrive()
        #expect(changed && half.twin?.isDeleted == true)
        #expect(half.livePeopleOfTwin.isEmpty)
        #expect(half.person("200001")?.deletedAt == takenBackAt && half.person("200001")?.modifiedAt == takenBackAt)
        #expect(half.here.liveOrgPlayPlayers.count == half.elsewhere.liveOrgPlayPlayers.count + 1, "and a seeded Me")
        let again = half.here.adoptOrgPlayRecords()
        #expect(!again)
    }

    @Test("Two devices that each moved the report in delete the same people, alike")
    func devicesAgree() throws {
        var half = try HalfArrived()
        var other = half
        half.arrive()
        other.arrive()
        #expect(half.here.orgPlayPlayers == other.here.orgPlayPlayers)
        let stamps = half.here.orgPlayPlayers.map { [$0.modifiedAt, $0.deletedAt] }
        LibraryMerger.merge(other.here, into: &half.here)
        #expect(half.here.orgPlayPlayers.map { [$0.modifiedAt, $0.deletedAt] } == stamps, "a merge changes no one")
    }

    @Test("A person whose other entry was deleted by hand stays: they are the last one for that player")
    func lastOneStays() throws {
        var half = try HalfArrived()
        var tidied = half.elsewhere
        for person in tidied.liveOrgPlayPlayers where person.societyID == "200002" || person.societyID.isEmpty {
            tidied.deleteOrgPlayPlayer(person.id)
        }
        LibraryMerger.merge(tidied, into: &half.here)
        half.here.adoptOrgPlayRecords()
        #expect(half.twin?.isDeleted == true)
        #expect(half.livePeopleOfTwin == ["200002", ""], "Kyra's player, and the pregen's without an Org Play ID")
    }

    @Test("A person changed since the move-in stays")
    func changedPersonStays() throws {
        var half = try HalfArrived()
        var kyra = try #require(half.person("200002"))
        kyra.notes = "Brings the snacks"
        half.here.save(kyra)
        half.arrive()
        #expect(half.livePeopleOfTwin == ["200002"])
    }

    @Test("A person with a seat in another session stays, even when that session is deleted", arguments: [true, false])
    func seatedElsewhereStays(isDeleted: Bool) throws {
        var half = try HalfArrived()
        var other = OrgPlaySession(campaignID: half.session.campaignID, scenarioID: half.session.scenarioID,
                                   day: "2026-12-05")
        other.seats = try [#require(half.twin?.seats.first)]
        other.deletedAt = isDeleted ? Date() : nil
        half.here.orgPlaySessions.append(other)
        half.arrive()
        #expect(half.livePeopleOfTwin == ["200001"])
    }

    @Test("A person who is also a table's member stays, even when the table is deleted", arguments: [true, false])
    func tableMemberStays(isDeleted: Bool) throws {
        var half = try HalfArrived { library in
            var member = PartyMember(name: "Merisiel")
            member.societyID = "200003"
            var table = Party(campaignID: library.campaigns[0].id, name: "Friday table", level: 3, members: [member])
            table.deletedAt = isDeleted ? Date() : nil
            library.parties.append(table)
        }
        half.arrive()
        #expect(half.livePeopleOfTwin == ["200003"])
    }

    @Test("Me as GM, made by the move-in and seated by the twin, stays")
    func meStays() throws {
        var half = try HalfArrived { $0.campaigns[0].defaultGMID = "200001" }
        let me = try #require(half.here.orgPlayPlayers.first { $0.id == OrgPlayPlayer.meID })
        #expect(half.twin?.seats.first?.playerID == me.id)
        half.arrive()
        #expect(half.here.orgPlayPlayers.first { $0.id == OrgPlayPlayer.meID }?.isDeleted == false)
    }

    @Test("A session moved in from a report its session then dropped goes, with the people made for it, once")
    func ghostGoes() throws {
        var half = try HalfArrived()
        let changed = half.arriveForgotten()
        #expect(changed && half.twin?.deletedAt == takenBackAt && half.twin?.modifiedAt == takenBackAt)
        #expect(half.here.liveOrgPlaySessions.map(\.id) == [half.session.id])
        #expect(half.livePeopleOfTwin.isEmpty)
        let again = half.here.adoptOrgPlayRecords()
        #expect(!again)
    }

    @Test("A session moved in from a dropped report stays once the GM has changed it")
    func changedGhostStays() throws {
        var half = try HalfArrived()
        var session = try #require(half.twin)
        session.notes = "Table 3"
        half.here.save(session)
        half.arriveForgotten()
        #expect(half.twin?.isDeleted == false)
        #expect(half.livePeopleOfTwin.count == 4)
    }

    @Test("A session moved in from a dropped report stays while it keeps a form")
    func ghostWithFormStays() throws {
        var half = try HalfArrived()
        half.here.keepForm(FormFile(fileName: "form.pdf", pageCount: 1, byteCount: 10), of: half.twinID)
        half.arriveForgotten()
        #expect(half.twin?.isDeleted == false)
        #expect(half.here.liveFormFileNames == ["form.pdf"])
    }

    @Test("A session moved in from a table's report stays when the report is forgotten on an older build")
    func tableReportForgotten() throws {
        var library = MoveInFixture.library()
        library.adoptOrgPlayRecords()
        let report = try #require(library.reports.first)
        library.deleteReports(scenarioID: report.scenarioID, partyID: report.partyID)
        let changed = library.adoptOrgPlayRecords()
        #expect(!changed && library.liveOrgPlaySessions.map(\.reportID) == [report.id])
    }

    @Test("A form on a deleted twin goes with it when no live session stands for the twin")
    func formWithoutSessionGoes() throws {
        var half = try HalfArrived()
        half.here.keepForm(FormFile(fileName: "form.pdf", pageCount: 1, byteCount: 10), of: half.twinID)
        half.arrive()
        #expect(half.here.orgPlayForm(of: half.session.id)?.fileName == "form.pdf")
        half.here.deleteOrgPlaySession(half.session.id)
        #expect(half.here.sessionsStandingForTwins.isEmpty && half.here.liveFormFileNames.isEmpty)

        var late = try HalfArrived()
        late.here.keepForm(FormFile(fileName: "form.pdf", pageCount: 1, byteCount: 10), of: late.twinID)
        late.here.orgPlaySessions[0].deletedAt = Date()
        late.here.retireOrphans(keepingSession: nil)
        #expect(late.here.liveFormFileNames.isEmpty)
    }
}
