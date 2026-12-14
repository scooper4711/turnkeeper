import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// A real library from before sessions and People, as `library.json` held it, with every name, number and note
/// replaced by a stand-in: its events, tables, scenarios and reports, deleted ones included. One table reported
/// one scenario twice on one day, with two GMs; both reports reached paizo.com, so both are live.
enum LibraryBeforeSessions {
    private static func fixture() throws -> URL {
        try #require(Bundle.module.url(forResource: "library-before-sessions", withExtension: "json",
                                       subdirectory: "Fixtures"))
    }

    static func library() throws -> Library { try LibraryFile(url: fixture()).load() }

    /// Gives `body` a copy of the fixture in a folder of its own, which it can save over; the folder is removed
    /// afterward.
    static func withCopy(_ body: (LibraryFile) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let copy = folder.appendingPathComponent("library.json")
        try FileManager.default.copyItem(at: fixture(), to: copy)
        try body(LibraryFile(url: copy))
    }

    /// The fixture after moving in.
    static func movedIn() throws -> Library {
        var moved = try library()
        moved.adoptOrgPlayRecords()
        return moved
    }
}

extension Library {
    var liveReports: [SessionReport] { reports.filter { !$0.isDeleted } }
    var liveOrgPlaySessions: [OrgPlaySession] { orgPlaySessions.filter { !$0.isDeleted } }
    var liveOrgPlayPlayers: [OrgPlayPlayer] { orgPlayPlayers.filter { !$0.isDeleted } }

    /// The live reports that share their table, scenario and day with another: a table reported twice.
    var reportsOfATableReportedTwice: [SessionReport] {
        let runs = Dictionary(grouping: liveReports) { "\($0.partyID) \($0.scenarioID) \($0.day)" }
        return runs.values.filter { $0.count > 1 }.flatMap { $0 }
    }
}

@Suite("Org Play sessions: moving in a real library")
struct OrgPlayMoveInLibraryTests {
    @Test("The fixture reads whole: no record is skipped, and nothing has moved in yet")
    func fixtureReads() throws {
        let before = try LibraryBeforeSessions.library()
        #expect(before.campaigns.count == 9 && before.parties.count == 8)
        #expect(before.scenarios.count == 24 && before.reports.count == 3)
        #expect(before.liveReports.count == 3 && before.reportsOfATableReportedTwice.count == 2)
        #expect(before.orgPlaySessions.isEmpty && before.orgPlayPlayers.isEmpty)
        #expect(StoredFormat.required(for: before) == 5)
    }

    @Test("Every live report gets one session, moved in from it")
    func oneSessionPerReport() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        #expect(moved.liveOrgPlaySessions.count == moved.liveReports.count)
        for report in moved.liveReports {
            let sessions = moved.liveOrgPlaySessions.filter { $0.reportID == report.id }
            #expect(sessions.map(\.id) == [OrgPlaySession.movedInID(reportID: report.id)])
            #expect(sessions.first?.step == .reported && sessions.first?.day == report.day)
            #expect(sessions.first?.seats.count == report.players.count)
        }
    }

    @Test("A table that reported a scenario twice gets a session for each report, told apart by their GMs")
    func reportedTwice() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        let reports = moved.reportsOfATableReportedTwice
        let sessions = moved.liveOrgPlaySessions.filter { session in reports.contains { $0.id == session.reportID } }
        #expect(sessions.count == 2)
        #expect(Set(sessions.map(\.scenarioID)).count == 1 && Set(sessions.map(\.day)).count == 1)
        #expect(Set(sessions.map(\.createdAt)) == Set(reports.map(\.reportedAt)))
        // One was reported by Me as GM, the other for another GM's Org Play ID.
        #expect(sessions.filter { $0.gmOverride == nil }.count == 1)
        #expect(Set(sessions.compactMap(\.gmOverride?.societyID)).isSubset(of: Set(reports.map(\.gmSocietyID))))
        // The same three people sat at both, each one person in People.
        #expect(Set(sessions.map { Set($0.seats.map(\.playerID)) }).count == 1)
    }

    @Test("People has one person per Org Play ID, and every seat is a live person's")
    func onePersonPerID() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        let people = moved.liveOrgPlayPlayers
        let societyIDs = people.map(\.societyID).filter { !$0.isEmpty }
        #expect(people.count == 9 && societyIDs.count == 8)
        #expect(Set(societyIDs).count == societyIDs.count)
        #expect(Set(people.map(\.id)).count == people.count)
        for seat in moved.liveOrgPlaySessions.flatMap(\.seats) {
            let person = try #require(people.first { $0.id == seat.playerID })
            #expect(person.societyID == seat.societyID)
            #expect(person.characters.contains { $0.id == seat.characterID })
        }
    }

    @Test("Members still named as the app named them, as \"Player 2\", don't become people")
    func standInsLeftOut() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        let society = Set(moved.campaigns.filter { $0.isSociety && !$0.isDeleted }.map(\.id))
        let tables = moved.parties.filter { society.contains($0.campaignID) && !$0.isDeleted }
        #expect(tables.flatMap(\.members).filter(\.isStandIn).count == 7)
        // No live person's only character has a stand-in's name (R14.25.2), and none was made and deleted.
        #expect(!moved.liveOrgPlayPlayers.contains { person in
            person.characters.count == 1 && PartyMember.isStandInName(person.characters[0].name)
        })
        #expect(moved.orgPlayPlayers.count == moved.liveOrgPlayPlayers.count)
        // Three "Player 2" members with a player's name sit at a table outside Society events, which isn't
        // moved in: they aren't people either.
        let outside = moved.parties.filter { !society.contains($0.campaignID) && !$0.isDeleted }.flatMap(\.members)
        let named = outside.filter { PartyMember.isStandInName($0.name) && !$0.playerName.isEmpty }.map(\.playerName)
        #expect(named.count == 3 && !moved.orgPlayPlayers.contains { named.contains($0.name) })
    }

    @Test("Me as GM is made once, from the Default GM ID, and no one else has that ID")
    func oneMe() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        let gmIDs = Set(moved.campaigns.filter { !$0.isDeleted }.map(\.defaultGMID)).subtracting([""])
        let me = try #require(moved.orgPlayPlayers.first { $0.isMe })
        #expect(moved.orgPlayPlayers.filter(\.isMe).count == 1 && me.id == OrgPlayPlayer.meID)
        #expect(gmIDs == [me.societyID])
        #expect(moved.liveOrgPlayPlayers.filter { $0.societyID == me.societyID }.map(\.id) == [me.id])
    }

    @Test("Moving in leaves the events, tables, scenarios and reports as they were")
    func oldRecordsUntouched() throws {
        let before = try LibraryBeforeSessions.library()
        let moved = try LibraryBeforeSessions.movedIn()
        #expect(moved.campaigns == before.campaigns && moved.parties == before.parties)
        #expect(moved.scenarios == before.scenarios && moved.reports == before.reports)
    }

    @Test("Moving in a second time makes nothing and changes nothing")
    func secondRun() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        var again = moved
        let madeMore = again.adoptOrgPlayRecords()
        #expect(!madeMore && again == moved)
    }

    @Test("A moved-in scenario without typed levels is played from level 1: 1–4 in Pathfinder, 1–2 in Starfinder")
    func untypedLevelsStartAtOne() throws {
        let moved = try LibraryBeforeSessions.movedIn()
        for (game, range) in [(Game.pathfinder, "1–4"), (Game.starfinder, "1–2")] {
            let scenario = try #require(moved.scenarios.first { scenario in
                !scenario.isDeleted && scenario.levelRange.isEmpty && moved.isSociety(scenario.campaignID)
                    && moved.game(ofCampaign: scenario.campaignID) == game
            })
            let levels = moved.levels(of: scenario)
            #expect(levels.isAssumed && levels.levelRange == range && levels.lowestLevel == 1)
            #expect(moved.scenarios.first { $0.id == scenario.id }?.levelRange.isEmpty == true)
        }
    }

    @Test("A moved-in library saves in format 6, reads back the same, and moves in nothing more")
    func roundTrip() throws {
        try LibraryBeforeSessions.withCopy { file in
            var moved = try file.load()
            moved.adoptOrgPlayRecords()
            try file.save(moved)
            var loaded = try file.load()
            #expect(loaded == moved && StoredFormat.required(for: loaded) == 6)
            let madeMore = loaded.adoptOrgPlayRecords()
            #expect(!madeMore && loaded == moved)
        }
    }
}

@Suite("Org Play sessions: two devices moving in a real library")
struct OrgPlayMoveInTwoDeviceTests {
    @Test("Two devices that move in on their own and then sync have one session per report, the same ones")
    func sameLibrary() throws {
        var mac = try LibraryBeforeSessions.movedIn()
        var ipad = try LibraryBeforeSessions.movedIn()
        let alone = mac
        sync(&mac, &ipad)
        expectOneSessionPerReport(in: mac)
        expectOneSessionPerReport(in: ipad)
        expectSameRecords(mac, ipad)
        expectSameRecords(mac, alone)
    }

    @Test("A device that moves in before the second of a table's two reports arrives ends like the other")
    func reportArrivesLater() throws {
        var mac = try LibraryBeforeSessions.movedIn()
        var ipad = try LibraryBeforeSessions.library()
        let second = try #require(ipad.reportsOfATableReportedTwice.max { $0.reportedAt < $1.reportedAt })
        ipad.reports.removeAll { $0.id == second.id }
        ipad.adoptOrgPlayRecords()
        #expect(ipad.liveOrgPlaySessions.count == 2)
        sync(&mac, &ipad)
        expectOneSessionPerReport(in: mac)
        expectOneSessionPerReport(in: ipad)
        expectSameRecords(mac, ipad)
    }

    @Test("A device that hasn't moved in takes the other's sessions and people, and makes none of its own")
    func oneMovedIn() throws {
        var mac = try LibraryBeforeSessions.movedIn()
        var ipad = try LibraryBeforeSessions.library()
        sync(&mac, &ipad)
        expectOneSessionPerReport(in: ipad)
        expectSameRecords(mac, ipad)
    }

    /// Merges each library into the other, then moves in again, as the app does after a sync.
    private func sync(_ first: inout Library, _ second: inout Library) {
        let (sentByFirst, sentBySecond) = (first, second)
        _ = LibraryMerger.merge(sentBySecond, into: &first)
        _ = LibraryMerger.merge(sentByFirst, into: &second)
        first.adoptOrgPlayRecords()
        second.adoptOrgPlayRecords()
    }

    private func expectOneSessionPerReport(in library: Library) {
        #expect(library.liveOrgPlaySessions.count == library.liveReports.count)
        for report in library.liveReports {
            #expect(library.liveOrgPlaySessions.filter { $0.reportID == report.id }.count == 1)
        }
        #expect(library.orgPlayPlayers.filter(\.isMe).count == 1)
        let societyIDs = library.liveOrgPlayPlayers.map(\.societyID).filter { !$0.isEmpty }
        #expect(Set(societyIDs).count == societyIDs.count)
    }

    /// The same sessions and people, deleted or not, on both devices.
    private func expectSameRecords(_ first: Library, _ second: Library) {
        #expect(Set(first.orgPlaySessions.map(\.id)) == Set(second.orgPlaySessions.map(\.id)))
        #expect(Set(first.liveOrgPlaySessions.map(\.id)) == Set(second.liveOrgPlaySessions.map(\.id)))
        #expect(Set(first.orgPlayPlayers.map(\.id)) == Set(second.orgPlayPlayers.map(\.id)))
        #expect(Set(first.liveOrgPlayPlayers.map(\.id)) == Set(second.liveOrgPlayPlayers.map(\.id)))
        #expect(Set(first.liveReports.map(\.id)) == Set(second.liveReports.map(\.id)))
    }
}
