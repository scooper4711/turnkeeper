import Foundation
import Testing
@testable import TurnkeeperKit

@Suite("Org Play sessions: the kept form")
struct OrgPlayFormTests {
    private let onePage = FormFile(fileName: "one.pdf", pageCount: 1, byteCount: 100)
    private let twoPages = FormFile(fileName: "two.pdf", pageCount: 2, byteCount: 200)
    private let satDown = Date(timeIntervalSinceReferenceDate: 100)
    private let later = Date(timeIntervalSinceReferenceDate: 900)

    /// A library with one session, and that session.
    private func libraryWithSession() -> (Library, OrgPlaySession) {
        var library = Library()
        let session = OrgPlayFixture.session()
        library.save(session)
        return (library, session)
    }

    @Test("A form reads back as it was written")
    func coding() throws {
        var form = OrgPlayForm(sessionID: UUID(), file: twoPages, keptAt: satDown)
        form.deletedAt = later
        let decoded = try JSONDecoder().decode(OrgPlayForm.self, from: JSONEncoder().encode(form))
        #expect(decoded == form && decoded.file == twoPages)
    }

    @Test("Each PDF gets a file name of its own")
    func fileNames() {
        let names = Set((0..<5).map { _ in FormFile.newFileName() })
        #expect(names.count == 5 && names.allSatisfy { $0.hasSuffix(".pdf") && !$0.contains("/") })
    }

    @Test("A shared form is named after its scenario and day, without what a file name can't hold")
    func shareName() {
        #expect(FormFile.shareName(scenarioName: "#7-99: The Goblin Docks", day: "2026-12-12")
                == "#7-99 The Goblin Docks 2026-12-12 form.pdf")
        #expect(FormFile.shareName(scenarioName: "Either/Or\\Both", day: "") == "Either Or Both form.pdf")
        #expect(FormFile.shareName(scenarioName: "", day: "") == "Reporting form.pdf")
    }

    @Test("A session's first scan is kept with it, and the session itself isn't changed")
    func keeps() throws {
        var (library, session) = libraryWithSession()
        let before = library.orgPlaySessions
        let isKept = library.keepForm(onePage, of: session.id, at: satDown)
        let form = try #require(library.orgPlayForm(of: session.id))
        #expect(isKept && form.file == onePage && form.keptAt == satDown)
        #expect(library.orgPlaySessions == before, "an older build saving the session can't drop the form")
        #expect(library.orgPlaySessionIDsWithForm == [session.id])
        #expect(library.liveFormFileNames == ["one.pdf"])
    }

    @Test("Scanning again and replacing keeps the new pages only, from now, as the same record")
    func replaces() throws {
        var (library, session) = libraryWithSession()
        library.keepForm(onePage, of: session.id, at: satDown)
        let first = try #require(library.orgPlayForm(of: session.id))
        library.keepForm(twoPages, of: session.id, at: later)
        let form = try #require(library.orgPlayForm(of: session.id))
        #expect(form.id == first.id && form.file == twoPages && form.keptAt == later)
        #expect(form.modifiedAt > first.modifiedAt)
        #expect(library.orgPlayForms.count == 1 && library.liveFormFileNames == ["two.pdf"])
    }

    @Test("Adding pages keeps the form's first day and points it at the longer file")
    func addsPages() throws {
        var (library, session) = libraryWithSession()
        library.keepForm(onePage, of: session.id, at: satDown)
        let combined = FormFile(fileName: "three.pdf", pageCount: 3, byteCount: 300)
        let isKept = library.addFormPages(combined, of: session.id, at: later)
        let form = try #require(library.orgPlayForm(of: session.id))
        #expect(isKept && form.file == combined && form.keptAt == satDown)
        #expect(library.orgPlayForms.count == 1)
    }

    @Test("Adding pages to a session without a form keeps them as its form")
    func addsPagesToNone() throws {
        var (library, session) = libraryWithSession()
        let isKept = library.addFormPages(onePage, of: session.id, at: later)
        #expect(isKept && library.orgPlayForm(of: session.id)?.keptAt == later)
    }

    @Test("A removed form is gone, and a new scan is a new form")
    func removes() throws {
        var (library, session) = libraryWithSession()
        library.keepForm(onePage, of: session.id, at: satDown)
        let removed = try #require(library.orgPlayForm(of: session.id))
        library.removeForm(of: session.id)
        #expect(library.orgPlayForm(of: session.id) == nil)
        #expect(library.orgPlaySessionIDsWithForm.isEmpty && library.liveFormFileNames.isEmpty)
        #expect(library.orgPlaySessions.allSatisfy { !$0.isDeleted })
        library.keepForm(twoPages, of: session.id, at: later)
        let form = try #require(library.orgPlayForm(of: session.id))
        #expect(form.id != removed.id && form.file == twoPages)
    }

    @Test("A session that is gone keeps no form")
    func goneSession() {
        var (library, session) = libraryWithSession()
        let keptForUnknown = library.keepForm(onePage, of: UUID())
        library.deleteOrgPlaySession(session.id)
        let keptForDeleted = library.keepForm(onePage, of: session.id)
        let addedToDeleted = library.addFormPages(onePage, of: session.id)
        #expect(!keptForUnknown && !keptForDeleted && !addedToDeleted)
        #expect(library.orgPlayForms.isEmpty)
    }

    @Test("Forms two devices kept for one session show as the one changed last, and a new scan leaves one")
    func twins() throws {
        var (library, session) = libraryWithSession()
        var older = OrgPlayForm(sessionID: session.id, file: onePage, keptAt: satDown)
        older.modifiedAt = satDown
        var newer = OrgPlayForm(sessionID: session.id, file: twoPages, keptAt: later)
        newer.modifiedAt = later
        library.orgPlayForms = [newer, older]
        #expect(library.orgPlayForm(of: session.id)?.id == newer.id)
        library.orgPlayForms = [older, newer]
        #expect(library.orgPlayForm(of: session.id)?.id == newer.id)
        let rescanned = FormFile(fileName: "rescan.pdf", pageCount: 1, byteCount: 50)
        library.keepForm(rescanned, of: session.id)
        #expect(library.orgPlayForms.filter { !$0.isDeleted }.map(\.fileName) == ["rescan.pdf"])
        #expect(library.orgPlayForm(of: session.id)?.id == newer.id)
    }

    @Test("Deleting a session deletes its form, and leaves other sessions' forms", arguments: [true, false])
    func sessionDeletion(withFights: Bool) {
        var (library, session) = libraryWithSession()
        let other = OrgPlayFixture.session()
        library.save(other)
        library.keepForm(onePage, of: session.id)
        library.keepForm(twoPages, of: other.id)
        if withFights {
            library.deleteOrgPlaySessionAndFights(session.id)
        } else {
            library.deleteOrgPlaySession(session.id)
        }
        #expect(library.orgPlayForm(of: session.id) == nil)
        #expect(library.orgPlayForms.first { $0.sessionID == session.id }?.isDeleted == true)
        #expect(library.orgPlayForm(of: other.id)?.file == twoPages)
        #expect(library.liveFormFileNames == ["two.pdf"])
    }

    @Test("A form goes with its session's event and with its scenario")
    func parentDeletion() {
        var library = Library()
        let (first, second, third) = (OrgPlayFixture.session(), OrgPlayFixture.session(), OrgPlayFixture.session())
        for session in [first, second, third] {
            library.save(session)
            library.keepForm(onePage, of: session.id)
        }
        library.deleteCampaign(first.campaignID)
        library.deleteScenario(second.scenarioID)
        #expect(library.orgPlaySessionIDsWithForm == [third.id])
    }

    @Test("A form left under a deleted session is retired at the session's time")
    func orphans() {
        var library = Library()
        var session = OrgPlayFixture.session()
        session.deletedAt = Date(timeIntervalSinceReferenceDate: 70)
        var campaign = Campaign(name: "PFS", game: .pathfinder)
        campaign.deletedAt = Date(timeIntervalSinceReferenceDate: 50)
        let inEvent = OrgPlaySession(campaignID: campaign.id, scenarioID: UUID(), day: "2026-12-10")
        let live = OrgPlayFixture.session()
        library.campaigns = [campaign]
        library.orgPlaySessions = [session, inEvent, live]
        library.orgPlayForms = [session, inEvent, live].map { OrgPlayForm(sessionID: $0.id, file: onePage) }
        let hasChanged = library.retireOrphans(keepingSession: nil)
        #expect(hasChanged)
        #expect(library.orgPlayForms.map(\.deletedAt) == [session.deletedAt, campaign.deletedAt, nil])
        let hasChangedAgain = library.retireOrphans(keepingSession: nil)
        #expect(!hasChangedAgain)
    }

    @Test("A library without forms is written without their key; one with a form needs format 7")
    func format() throws {
        var (library, session) = libraryWithSession()
        let plain = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(library)) as? [String: Any])
        #expect(plain["orgPlayForms"] == nil)
        #expect(StoredFormat.required(for: library) == 6)
        library.keepForm(onePage, of: session.id)
        #expect(StoredFormat.required(for: library.orgPlayForms[0]) == 7)
        #expect(StoredFormat.required(for: library) == 7)
        library.removeForm(of: session.id)
        #expect(StoredFormat.required(for: library) == 7, "a build that would drop the tombstone refuses the file")
        let decoded = try JSONDecoder().decode(Library.self, from: JSONEncoder().encode(library))
        #expect(decoded.orgPlayForms == library.orgPlayForms)
    }

    @Test("library.json with a form says format 7, which a build from before kept forms refuses")
    func file() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = LibraryFile(url: folder.appendingPathComponent("library.json"))
        var (library, session) = libraryWithSession()
        library.keepForm(onePage, of: session.id)
        try file.save(library)
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any]
        #expect(object?["format"] as? Int64 == 7)
        #expect(try file.load().orgPlayForm(of: session.id)?.file == onePage)
    }
}
