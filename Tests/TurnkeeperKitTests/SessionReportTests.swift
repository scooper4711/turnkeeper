import Bestiary
import Foundation
import Testing
@testable import TurnkeeperKit

/// A Society event with a scenario and a table of four, one of them away.
struct ReportFixture {
    var campaign = Campaign(name: "Uppsala Society Play", game: .pathfinder)
    var scenario: Scenario
    var party: Party

    init(game: Game = .pathfinder) {
        campaign.game = game
        campaign.eventID = "7,654,321"
        campaign.defaultGMID = "123456"
        scenario = Scenario(campaignID: campaign.id, name: "#6-04: An Enkindled Carnival")
        var members = ["Valeros", "Kyra", "Merisiel", "Ezren"].enumerated().map { index, name in
            var member = PartyMember(name: name)
            member.societyID = "20000\(index)"
            member.characterNumber = "200\(index + 1)"
            return member
        }
        members[3].isAway = true
        party = Party(campaignID: campaign.id, name: "Friday table", level: 3, members: members)
    }

    var draft: ReportDraft { ReportDraft(campaign: campaign, scenario: scenario, party: party, date: Self.date) }

    /// 4 December 2026, at noon in Stockholm.
    static let date = Date(timeIntervalSince1970: 1_796_382_000)
    static let timeZone = TimeZone(identifier: "Europe/Stockholm") ?? .gmt
}

@Suite("Session reports: the record")
struct SessionReportTests {
    private let fixture = ReportFixture()

    private func report() -> SessionReport {
        var draft = fixture.draft
        draft.gmCharacterNumber = "2001"
        draft.flags["A"] = true
        draft.flags["C"] = true
        draft.players[1].isSlowTrack = true
        return draft.report(unknownPlayers: [draft.players[2].id], at: ReportFixture.date,
                            timeZone: ReportFixture.timeZone)
    }

    @Test("The checkboxes keep their order, however they are checked")
    func flags() {
        var flags = ReportFlags()
        flags["D"] = true
        flags["A"] = true
        #expect(flags.letters == "AD")
        flags["D"] = false
        #expect(flags.letters == "A" && flags["A"] && !flags["D"])
    }

    @Test("A report keeps what was sent, and reads back")
    func coding() throws {
        let report = report()
        #expect(report.day == "2026-12-04")
        #expect(report.scenarioName == "#6-04: An Enkindled Carnival")
        #expect(report.gmSocietyID == "123456" && report.gmCharacterNumber == "2001")
        #expect(report.flags.letters == "AC" && report.tableReputation == 4)
        #expect(report.players.map(\.name) == ["Valeros", "Kyra", "Merisiel"])
        #expect(report.players.map(\.isKnownToPaizo) == [true, true, false])
        #expect(report.players[1].isSlowTrack)
        #expect(try JSONDecoder().decode(SessionReport.self, from: JSONEncoder().encode(report)) == report)
    }

    @Test("The library reads its reports back, and one saved before them has none")
    func library() throws {
        var library = Library()
        library.save(report())
        #expect(try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(library)).reports.count == 1)
        #expect(try JSONDecoder().decode(Library.self, from: Data(#"{"campaigns":[]}"#.utf8)).reports.isEmpty)
    }

    @Test("The last report of a table is the newest live one")
    func lastReport() {
        var library = Library()
        var first = report()
        first.reportedAt = ReportFixture.date.addingTimeInterval(-3600)
        var second = report()
        second.gmCharacterNumber = "2002"
        library.save(first)
        library.save(second)
        let scenarioID = fixture.scenario.id, partyID = fixture.party.id
        #expect(library.lastReport(scenarioID: scenarioID, partyID: partyID)?.gmCharacterNumber == "2002")
        #expect(library.lastReport(scenarioID: scenarioID, partyID: UUID()) == nil)
        #expect(library.reports(of: scenarioID).count == 2)
    }

    @Test("Each table that reported a scenario is listed once, with its newest day, even after it is deleted")
    func reportedTables() {
        var library = Library()
        library.save(fixture.party)
        var first = report()
        first.day = "2026-11-27"
        first.reportedAt = ReportFixture.date.addingTimeInterval(-7 * 86_400)
        library.save(first)
        library.save(report())
        var other = report()
        other.partyID = UUID()
        other.reportedAt = ReportFixture.date.addingTimeInterval(-60)
        library.save(other)
        let tables = library.reportedTables(of: fixture.scenario.id)
        #expect(tables.map(\.line) == ["Friday table, 2026-12-04", "A deleted table, 2026-12-04"])
        #expect(tables.map(\.partyID) == [fixture.party.id, other.partyID])
        #expect(library.reportedTables(of: UUID()).isEmpty)
    }

    @Test("A line names who was reported: paizo.com's names where it gave them, else what Turnkeeper sent")
    func reportedPeople() {
        var library = Library()
        library.save(fixture.party)
        var named = report()
        named.keepNames(gm: "Jane Doe", players: ["Valeros the Bold", "", "Merisiel Sillvari", "one too many"])
        library.save(named)
        var table = library.reportedTables(of: fixture.scenario.id)[0]
        #expect(table.gm == "GM Jane Doe (123456)")
        #expect(table.players == "Valeros the Bold, Kyra, Merisiel Sillvari")
        // The table changes afterward; the line doesn't.
        var later = fixture.party
        later.members.removeFirst()
        later.members[0].name = "Kyra the Renamed"
        library.save(later)
        table = library.reportedTables(of: fixture.scenario.id)[0]
        #expect(table.players == "Valeros the Bold, Kyra, Merisiel Sillvari")
        // A report kept by hand, or from before names were kept, has the ID and the names sent.
        var other = Library()
        other.save(report())
        let plain = other.reportedTables(of: fixture.scenario.id)[0]
        #expect(plain.gm == "GM 123456" && plain.players == "Valeros, Kyra, Merisiel")
    }

    @Test("Names from paizo.com's page are kept as one short line, and an empty one not at all")
    func cleanedNames() {
        var report = report()
        let long = String(repeating: "x", count: 200)
        report.keepNames(gm: "  Jane\n\tDoe\u{0} ", players: [long, " \n "])
        #expect(report.gmName == "Jane Doe")
        #expect(report.players[0].paizoName?.count == SessionReport.nameLimit)
        #expect(report.players[1].paizoName == nil && report.players[2].paizoName == nil)
        report.keepNames(gm: "", players: [])
        #expect(report.gmName == nil && report.gmLine == "GM 123456")
    }

    @Test("A report without paizo.com's names is written as before, and one from before reads back")
    func namesAreLeftOutWhenThereAreNone() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        func keys(_ value: some Encodable) throws -> [String] {
            let object = try JSONSerialization.jsonObject(with: encoder.encode(value)) as? [String: Any]
            return (object ?? [:]).keys.sorted()
        }
        // The keys every report has had since format 5: a new one here changes each report's bytes and digest.
        let plain = report()
        #expect(try keys(plain) == ["day", "flags", "gmCharacterNumber", "gmSocietyID", "id", "modifiedAt", "partyID",
                                    "players", "reportedAt", "scenarioID", "scenarioName", "tableReputation"])
        #expect(try keys(plain.players[0]) == ["characterNumber", "died", "id", "isKnownToPaizo", "isSlowTrack",
                                               "name", "societyID", "usesReplay"])
        var named = plain
        named.keepNames(gm: "Jane Doe", players: ["Valeros the Bold"])
        #expect(try keys(named).contains("gmName") && keys(named.players[0]).contains("paizoName"))
        #expect(try !keys(named.players[1]).contains("paizoName"))
        #expect(try JSONDecoder().decode(SessionReport.self, from: encoder.encode(named)) == named)
        let before = try JSONDecoder().decode(SessionReport.self, from: encoder.encode(plain))
        #expect(before == plain && before.gmName == nil && before.players.allSatisfy { $0.paizoName == nil })
    }

    @Test("Removing a table's line forgets every report of it, and leaves other tables and scenarios alone")
    func deleteReports() {
        var library = Library()
        library.save(fixture.party)
        var older = report()
        older.day = "2026-11-27"
        older.reportedAt = ReportFixture.date.addingTimeInterval(-7 * 86_400)
        var other = report()
        other.partyID = UUID()
        var elsewhere = report()
        elsewhere.scenarioID = UUID()
        let newer = report()
        for report in [older, newer, other, elsewhere] { library.save(report) }
        let scenarioID = fixture.scenario.id, partyID = fixture.party.id
        // Another device, which has the reports as they were before the line was removed.
        var device = library

        library.deleteReports(scenarioID: scenarioID, partyID: partyID)
        #expect(library.lastReport(scenarioID: scenarioID, partyID: partyID) == nil, "no older report takes its place")
        #expect(library.reportedTables(of: scenarioID).map(\.line) == ["A deleted table, 2026-12-04"])
        #expect(library.lastReport(scenarioID: elsewhere.scenarioID, partyID: partyID) != nil)
        // They are marked, not dropped, so the removal reaches the GM's other devices.
        let removed = library.reports.filter { $0.scenarioID == scenarioID && $0.partyID == partyID }
        #expect(removed.count == 2 && removed.allSatisfy { $0.isDeleted && $0.modifiedAt == $0.deletedAt })
        LibraryMerger.merge(library.sending(), into: &device)
        #expect(device.reportedTables(of: scenarioID).map(\.line) == ["A deleted table, 2026-12-04"])
    }

    @Test("Reports go with their scenario, deleted here or on another device")
    func deletedWithScenario() {
        var library = Library()
        library.save(fixture.campaign)
        library.save(fixture.scenario)
        library.save(report())
        var elsewhere = library
        library.deleteScenario(fixture.scenario.id)
        #expect(library.reports(of: fixture.scenario.id).isEmpty)
        var gone = fixture.scenario
        gone.deletedAt = Date()
        elsewhere.scenarios = [gone]
        let retired = elsewhere.retireOrphans(keepingSession: nil)
        #expect(retired)
        #expect(elsewhere.reports.allSatisfy { $0.isDeleted })
        var whole = Library()
        whole.save(fixture.campaign)
        whole.save(fixture.scenario)
        whole.save(report())
        whole.deleteCampaign(fixture.campaign.id)
        #expect(whole.reports.allSatisfy { $0.isDeleted })
    }

    @Test("A report needs format 5, and so does an event with a default GM; any other event stays at 2")
    func format() {
        #expect(StoredFormat.required(for: report()) == 5)
        #expect(StoredFormat.required(for: fixture.campaign) == 5)
        let plain = Campaign(name: "Home", game: .pathfinder, isSociety: false)
        #expect(StoredFormat.required(for: plain) == 2)
        var library = Library()
        library.save(plain)
        #expect(StoredFormat.required(for: library) == 2)
        library.save(report())
        #expect(StoredFormat.required(for: library) == 5)
        #expect(StoredFormat.reporting == 5)
    }

    @Test("A file import brings a report across")
    func merge() {
        var incoming = Library(), local = Library()
        incoming.save(report())
        let summary = LibraryMerger.merge(incoming.sending(), into: &local)
        #expect(local.reports.count == 1 && summary.added == 1)
    }
}
