import Foundation
import SwiftUI
import Testing
import TurnkeeperKit
@testable import TurnkeeperUI

/// What is typed on a person's page is the model's, so it is saved however the page is left (#419, R14.13.6).
@MainActor
@Suite struct PersonPageSavingTests {
    private let anna = OrgPlayPlayer(name: "Anna")
    private let ben = OrgPlayPlayer(name: "Ben")

    /// A model with Anna and Ben in People, and Anna's page open.
    private func modelShowingAnna() -> AppModel {
        var library = Library()
        library.save(anna)
        library.save(ben)
        let model = AppModel(library: library)
        model.showPeople()
        model.selection = .orgPlayPlayer(anna.id)
        return model
    }

    @Test func goingBackToTheListSavesWhatWasTyped() {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        model.personDraft?.details.societyID = "123456"
        model.personDraft?.details.notes = "Left-handed"
        #expect(model.orgPlayPlayer(anna.id)?.name == "Anna", "Typing alone saves nothing")

        model.selection = nil
        let saved = model.orgPlayPlayer(anna.id)
        #expect(saved?.name == "Anna B." && saved?.societyID == "123456" && saved?.notes == "Left-handed")
        #expect(model.personDraft == nil, "A draft kept would overwrite what another device changes later")
    }

    @Test func anotherPersonsPageSavesToTheOneItWasTypedFor() {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        model.selection = .orgPlayPlayer(ben.id)
        #expect(model.orgPlayPlayer(anna.id)?.name == "Anna B.")
        #expect(model.orgPlayPlayer(ben.id)?.name == "Ben")
        #expect(model.personDraft?.playerID == ben.id && model.personDraft?.details.name == "Ben")
    }

    @Test func leavingPeopleSavesToo() {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        model.sidebarItem = nil
        #expect(model.orgPlayPlayer(anna.id)?.name == "Anna B.")
    }

    @Test func leavingTheAppSavesAndKeepsThePage() {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        model.saveAndCloseSharedLibrary()
        #expect(model.orgPlayPlayer(anna.id)?.name == "Anna B.")
        #expect(model.personDraft?.playerID == anna.id)
    }

    #if os(macOS)
    /// Quitting changes no scene phase, and a finished change waits a moment for its save: both are on the disk by the
    /// time the app is gone.
    @Test func quittingTheMacAppSavesWhatIsTypedAndWhatWaits() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "quitting-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = LibraryFile(url: folder.appending(path: "library.json"))
        var library = Library()
        library.save(anna)
        let model = AppModel(library: library, file: file)
        let notices = NotificationCenter()
        model.saveWhenQuitting(notices: notices)
        model.selection = .orgPlayPlayer(anna.id)
        model.library.save(ben)
        model.personDraft?.details.name = "Anna B."
        #expect(!FileManager.default.fileExists(atPath: file.url.path), "The save still waits")

        notices.post(name: NSApplication.willTerminateNotification, object: nil)
        #expect(try Set(file.load().orgPlayPlayers.map(\.name)) == ["Anna B.", "Ben"])
    }
    #endif

    @Test func theFieldBeingTypedInWaits() {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        model.personDraft?.details.societyID = "12"
        model.savePersonDraft(except: .societyID)
        #expect(model.orgPlayPlayer(anna.id)?.name == "Anna B.")
        #expect(model.orgPlayPlayer(anna.id)?.societyID.isEmpty == true)
        #expect(model.personDraft?.details.societyID == "12")
    }

    @Test func aDeletedPersonDoesNotComeBack() {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        model.library.deleteOrgPlayPlayer(anna.id)
        model.leavePage(ofDeleted: anna.id)
        #expect(model.selection == nil)
        #expect(!model.library.orgPlayPlayers.contains { $0.id == anna.id && !$0.isDeleted })
        #expect(!model.library.orgPlayPlayers.contains { $0.name == "Anna B." })
    }

    @Test func aPersonMergedAwayDoesNotComeBack() throws {
        let model = modelShowingAnna()
        model.personDraft?.details.name = "Anna B."
        let merge = model.library.merge(keep: ben.id, other: anna.id)
        model.showKept(try #require(merge), insteadOf: anna.id)
        #expect(model.selection == .orgPlayPlayer(ben.id) && model.personDraft?.playerID == ben.id)
        #expect(model.library.activeOrgPlayPlayers.map(\.id) == [ben.id])
    }

    @Test func myCardMakesMeOnlyOnceSomethingIsTyped() {
        let model = AppModel(library: Library())
        let page = PlannerSelection.orgPlayPlayer(model.library.myCard.id)
        model.selection = page
        #expect(model.personDraft != nil)
        model.selection = nil
        #expect(model.library.orgPlayPlayers.isEmpty)

        model.selection = page
        model.personDraft?.details.societyID = "123456"
        model.selection = nil
        #expect(model.library.me?.societyID == "123456")
    }

    @Test func anUnnamedNewCharacterIsGoneAfterLeaving() {
        let model = modelShowingAnna()
        model.personDraft?.addCharacter()
        model.selection = nil
        model.selection = .orgPlayPlayer(anna.id)
        #expect(model.personDraft?.details.characters.isEmpty == true)
        #expect(model.orgPlayPlayer(anna.id)?.characters.isEmpty == true)
    }
}
