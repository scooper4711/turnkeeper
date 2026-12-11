import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Session reports: what the sheet remembers")
struct ReportDraftStoreTests {
    private let fixture = ReportFixture()

    /// A draft with everything a GM can enter changed.
    private var entered: ReportDraft {
        var draft = fixture.draft
        draft.date = ReportFixture.date.addingTimeInterval(-86_400)
        draft.gmSocietyID = "654321"
        draft.gmCharacterNumber = "2003"
        draft.flags["B"] = true
        draft.tableReputation = 2
        draft.players[0].isSlowTrack = true
        draft.players[1].usesReplay = true
        draft.players[2].died = true
        return draft
    }

    private func temporaryFile() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("report-drafts.json")
    }

    @Test("Everything entered comes back in a fresh draft")
    func restore() {
        var reopened = fixture.draft
        reopened.restore(entered.entry)
        #expect(reopened == entered)
        #expect(fixture.draft.entry != entered.entry)
    }

    @Test("A player who left the table is passed over, and one who joined has a fresh row")
    func restoreAfterTheTableChanged() {
        // The same table as `entered`'s, a week on.
        var fixture = fixture
        let kept = entered.entry
        fixture.party.members.remove(at: 1)
        fixture.party.members.append(PartyMember(name: "Amiri"))
        var reopened = fixture.draft
        reopened.restore(kept)
        #expect(reopened.players.map(\.name) == ["Valeros", "Merisiel", "Amiri"])
        #expect(reopened.players.map(\.isSlowTrack) == [true, false, false])
        #expect(reopened.players.map(\.died) == [false, true, false])
        #expect(reopened.players.allSatisfy { !$0.usesReplay })
        #expect(reopened.gmSocietyID == "654321")
    }

    @Test("An entry is kept by scenario and table, and the newest replaces the one before")
    func remember() throws {
        var store = ReportDraftStore()
        let fresh = fixture.draft.entry
        #expect(store.kept(scenarioID: fresh.scenarioID, partyID: fresh.partyID) == nil)
        try store.remember(entered.entry, unless: fresh, at: ReportFixture.date)
        var later = entered
        later.gmCharacterNumber = "2004"
        try store.remember(later.entry, unless: fresh, at: ReportFixture.date.addingTimeInterval(60))
        let kept = try #require(store.kept(scenarioID: fresh.scenarioID, partyID: fresh.partyID))
        #expect(kept.entry == later.entry && kept.savedAt == ReportFixture.date.addingTimeInterval(60))
        #expect(store.kept(scenarioID: fresh.scenarioID, partyID: UUID()) == nil)
        #expect(store.kept(scenarioID: UUID(), partyID: fresh.partyID) == nil)
    }

    @Test("A sheet that was only looked at keeps nothing, and one put back as it was is forgotten")
    func unchanged() throws {
        var store = ReportDraftStore()
        let fresh = fixture.draft.entry
        try store.remember(fresh, unless: fresh)
        #expect(store.kept(scenarioID: fresh.scenarioID, partyID: fresh.partyID) == nil)
        try store.remember(entered.entry, unless: fresh)
        try store.remember(fresh, unless: fresh)
        #expect(store.kept(scenarioID: fresh.scenarioID, partyID: fresh.partyID) == nil)
    }

    @Test("Each table has its own: looking at a table with something kept leaves the others fresh")
    func tables() throws {
        var sundayFixture = fixture
        sundayFixture.party = Party(campaignID: fixture.campaign.id, name: "Sunday table", level: 1,
                                    members: [PartyMember(name: "Amiri")])
        let friday = fixture.draft, sunday = sundayFixture.draft
        var kept = sunday
        kept.gmSocietyID = "654321"
        kept.date = ReportFixture.date.addingTimeInterval(-7 * 86_400)
        kept.flags["C"] = true
        var store = ReportDraftStore()
        try store.remember(kept.entry, unless: sunday.entry)

        // The sheet opens on Friday's table, the GM looks at Sunday's, and comes back.
        #expect(store.opening(from: friday) == friday)
        #expect(store.opening(from: sunday) == kept)
        let back = store.opening(from: friday)
        #expect(back == friday, "Sunday's GM, date and checkboxes stay with Sunday's table")
        try store.remember(back.entry, unless: friday.entry)
        #expect(store.kept(scenarioID: friday.scenarioID, partyID: friday.partyID) == nil)
        #expect(store.kept(scenarioID: sunday.scenarioID, partyID: sunday.partyID)?.entry == kept.entry)
    }

    @Test("A report that went through forgets its table's entry and no other")
    func forget() throws {
        var store = ReportDraftStore()
        var sunday = entered.entry
        sunday.partyID = UUID()
        try store.remember(entered.entry, unless: fixture.draft.entry)
        try store.remember(sunday, unless: fixture.draft.entry)
        try store.forget(scenarioID: sunday.scenarioID, partyID: fixture.party.id)
        #expect(store.kept(scenarioID: sunday.scenarioID, partyID: fixture.party.id) == nil)
        #expect(store.kept(scenarioID: sunday.scenarioID, partyID: sunday.partyID)?.entry == sunday)
    }

    @Test("What is kept is still there after the app was quit")
    func file() throws {
        let url = try temporaryFile()
        var store = ReportDraftStore(url: url)
        try store.forget(scenarioID: UUID(), partyID: UUID())
        #expect(!FileManager.default.fileExists(atPath: url.path), "nothing to keep writes no file")
        try store.remember(entered.entry, unless: fixture.draft.entry, at: ReportFixture.date)
        let reopened = ReportDraftStore(url: url)
        let kept = try #require(reopened.kept(scenarioID: fixture.scenario.id, partyID: fixture.party.id))
        #expect(kept.entry == entered.entry && kept.savedAt == ReportFixture.date)
        var restored = fixture.draft
        restored.restore(kept.entry)
        #expect(restored == entered)
    }

    @Test("The file is report-drafts.json, beside the library's")
    func standard() throws {
        let url = try temporaryFile()
        let library = LibraryFile(url: url.deletingLastPathComponent().appendingPathComponent("library.json"))
        var store = ReportDraftStore.standard(beside: library)
        try store.remember(entered.entry, unless: fixture.draft.entry)
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test("The leftover file beside the library is deleted, and nothing happens without one")
    func deleteLeftover() throws {
        let url = try temporaryFile()
        let library = LibraryFile(url: url.deletingLastPathComponent().appendingPathComponent("library.json"))
        var store = ReportDraftStore.standard(beside: library)
        try store.remember(entered.entry, unless: fixture.draft.entry)
        #expect(FileManager.default.fileExists(atPath: url.path))
        ReportDraftStore.deleteLeftover(beside: library)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        ReportDraftStore.deleteLeftover(beside: library)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test("A file that can't be read counts as empty, and is written anew")
    func unreadable() throws {
        let url = try temporaryFile()
        try Data("not JSON".utf8).write(to: url)
        var store = ReportDraftStore(url: url)
        #expect(store.kept(scenarioID: fixture.scenario.id, partyID: fixture.party.id) == nil)
        try store.remember(entered.entry, unless: fixture.draft.entry)
        #expect(ReportDraftStore(url: url).kept(scenarioID: fixture.scenario.id, partyID: fixture.party.id) != nil)
    }

    @Test("A file that can't be written says which file and why")
    func unwritable() throws {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        var store = ReportDraftStore(url: missing.appendingPathComponent("report-drafts.json"))
        let entry = entered.entry, fresh = fixture.draft.entry
        #expect {
            try store.remember(entry, unless: fresh)
        } throws: { error in
            guard case .unwritable("report-drafts.json", _) = error as? ReportDraftStoreError else { return false }
            return error.localizedDescription.hasPrefix(
                "Keeping what was entered in the report failed: report-drafts.json can't be written (")
        }
    }

    @Test("Entries of a scenario or a table that is gone are dropped")
    func prune() throws {
        var library = Library()
        library.save(fixture.campaign)
        library.save(fixture.scenario)
        library.save(fixture.party)
        let sunday = Party(campaignID: fixture.campaign.id, name: "Sunday table", level: 1, members: [])
        library.save(sunday)
        var store = ReportDraftStore()
        var other = entered.entry
        other.partyID = sunday.id
        var orphan = entered.entry
        orphan.scenarioID = UUID()
        for entry in [entered.entry, other, orphan] { try store.remember(entry, unless: fixture.draft.entry) }

        try store.prune(to: library)
        #expect(store.kept(scenarioID: fixture.scenario.id, partyID: fixture.party.id) != nil)
        #expect(store.kept(scenarioID: fixture.scenario.id, partyID: sunday.id) != nil)
        #expect(store.kept(scenarioID: orphan.scenarioID, partyID: fixture.party.id) == nil)
        library.deleteParty(sunday.id)
        try store.prune(to: library)
        #expect(store.kept(scenarioID: fixture.scenario.id, partyID: sunday.id) == nil)
        library.deleteScenario(fixture.scenario.id)
        try store.prune(to: library)
        #expect(store.kept(scenarioID: fixture.scenario.id, partyID: fixture.party.id) == nil)
    }
}
