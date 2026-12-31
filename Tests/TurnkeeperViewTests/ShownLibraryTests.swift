import CharacterImport
import DemoContent
import Foundation
import PaizoReporting
import SwiftUI
import TablesideAccounts
import TablesideShared
import Testing
import TurnkeeperKit
@testable import TurnkeeperUI

/// Try the Demo and Leave the Demo: the GM's own library is never touched, and goes on being saved behind the demo.
@MainActor
@Suite(.serialized) struct ShownLibraryTests {
    private let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("ShownLibraryTests-\(UUID().uuidString)", isDirectory: true)

    private func shownLibrary() throws -> (shown: ShownLibrary, file: LibraryFile) {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = LibraryFile(url: folder.appendingPathComponent("library.json"))
        var library = Library()
        library.save(OrgPlayPlayer(name: "Anna"))
        let own = AppModel(library: library, file: file)
        return (ShownLibrary(own: own), file)
    }

    /// Every file under a folder with its bytes.
    private func contents(of folder: URL) -> [String: Data] {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects ?? []
        return Dictionary(uniqueKeysWithValues: files.compactMap { $0 as? URL }.compactMap { url in
            (try? Data(contentsOf: url)).map { (url.path, $0) }
        })
    }

    private var standardCovers: [String: Data] {
        contents(of: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Covers"))
    }

    @Test("The demo changes no byte of the GM's own library, covers or last campaign, and its files go with it")
    func ownLibraryIsUntouched() throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.own.saveNow()
        let before = contents(of: folder), covers = standardCovers, last = LastCampaign.id
        #expect(!before.isEmpty)

        shown.startDemo()
        let demo = try #require(shown.demo)
        #expect(shown.model === demo && PlayerDisplay.shared.model === demo && TableSharing.shared.model === demo)
        demo.addCampaign(Campaign(name: "Typed in the demo", game: .pathfinder))
        demo.saveNow()
        let art = try #require(demo.artStore?.url(for: "x").deletingLastPathComponent())
        #expect(FileManager.default.fileExists(atPath: art.path))
        shown.leaveDemo()

        #expect(shown.model === shown.own && PlayerDisplay.shared.model === shown.own)
        #expect(TableSharing.shared.model === shown.own)
        #expect(contents(of: folder) == before)
        #expect(standardCovers == covers)
        #expect(LastCampaign.id == last)
        #expect(!FileManager.default.fileExists(atPath: art.path))
        #expect(shown.own.library.campaigns.isEmpty)
    }

    @Test("With campaigns of its own, the GM's library comes back with the same one selected")
    func selectionComesBack() throws {
        let last = LastCampaign.id
        defer {
            LastCampaign.id = last
            try? FileManager.default.removeItem(at: folder)
        }
        let (shown, _) = try shownLibrary()
        shown.own.addCampaign(Campaign(name: "First", game: .pathfinder))
        let second = shown.own.addCampaign(Campaign(name: "Second", game: .starfinder))
        shown.own.saveNow()
        let before = contents(of: folder)
        shown.startDemo()
        let demo = try #require(shown.demo)
        demo.selectedCampaignID = demo.library.activeCampaigns.last?.id
        demo.deleteCampaign(try #require(demo.selectedCampaignID))
        shown.leaveDemo()
        #expect(shown.model.selectedCampaign?.name == "Second" && LastCampaign.id == second.id)
        #expect(contents(of: folder) == before)
    }

    @Test("Signing out in the demo's Accounts leaves the GM's own Paizo account kept")
    func accountsAreApart() async throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = InMemoryCredentialStore(Credentials(email: "gm@example.com", password: "kept"))
        shown.own.paizoAccount = PaizoOrganizedPlayAccount(
            password: PaizoPassword(store: store, settings: InMemorySettingsStorage())) { DemoReportPage() }
        shown.startDemo()
        let account = try #require(shown.demo).paizoAccount
        #expect(account.state == .signedIn(email: "player@example.com"))
        try await account.signOut()
        #expect(account.state == .signedOut && store.load()?.email == "gm@example.com")
        shown.leaveDemo()
        #expect(shown.model.paizoAccount.state == .signedIn(email: "gm@example.com"))
    }

    @Test("The demo isn't offered while the players are shown something, or inside the demo")
    func offered() throws {
        let (shown, _) = try shownLibrary()
        defer {
            PlayerDisplay.shared.isPlayerScreenOn = false
            try? FileManager.default.removeItem(at: folder)
        }
        #expect(shown.offersDemo)
        PlayerDisplay.shared.isPlayerScreenOn = true
        #expect(!shown.offersDemo)
        PlayerDisplay.shared.isPlayerScreenOn = false
        shown.startDemo()
        #expect(!shown.offersDemo)
        shown.leaveDemo()
    }

    @Test("What was typed before the demo opens is saved first")
    func savesBeforeTheDemo() throws {
        let (shown, file) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        let anna = try #require(shown.own.library.orgPlayPlayers.first)
        shown.own.showPeople()
        shown.own.selection = .orgPlayPlayer(anna.id)
        shown.own.personDraft?.details.name = "Anna B."
        shown.startDemo()
        #expect(try file.load().orgPlayPlayers.first?.name == "Anna B.")
        shown.leaveDemo()
    }

    @Test("Leaving the app saves and closes the GM's own library, not the demo's")
    func backgroundReachesTheOwnLibrary() throws {
        let (shown, file) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.startDemo()
        shown.own.library.save(OrgPlayPlayer(name: "Ben"))
        shown.follow(.background)
        #expect(shown.own.isInBackground && shown.demo?.isInBackground == false)
        #expect(try file.load().orgPlayPlayers.count == 2)
        shown.follow(.active)
        #expect(!shown.own.isInBackground)
        shown.leaveDemo()
    }

    @Test("The demo's model has nothing that saves, syncs or reaches the internet")
    func demoReachesNothing() async throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.startDemo()
        let demo = try #require(shown.demo)
        #expect(demo.file == nil && demo.librarySync == nil && demo.campaignSync == nil)
        #expect(demo.sharedCreatures == nil && demo.creatureArt == nil)
        #expect(demo.demiplane is DemoNetwork && demo.adventureSearch is DemoAdventures)
        #expect(demo.pasteboard is InMemoryImagePasteboard)
        #expect(demo.makeReportPage() is DemoReportPage)
        let cover = try #require(URL(string: "https://paizo.com/another-cover.png"))
        #expect(await demo.covers.data(for: cover) == nil)
        shown.leaveDemo()
    }

    @Test("A file opened from outside goes to the GM's own library and leaves the demo")
    func openedFileGoesToTheOwnLibrary() throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        var library = Library()
        library.save(Campaign(name: "From a friend", game: .pathfinder))
        let file = folder.appendingPathComponent("friend.turnkeeper")
        try LibraryPackage(library: library, bestiaryRevision: "").encoded().write(to: file)
        shown.startDemo()
        shown.open(file)
        #expect(shown.demo == nil && shown.own.library.campaigns.map(\.name) == ["From a friend"])
    }

    @Test("The demo opens on a session that can be run and reported, with both games and a home game beside it")
    func demoIsReady() throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.startDemo()
        let demo = try #require(shown.demo)
        #expect(Set(demo.library.activeCampaigns.map(\.game)) == [.pathfinder, .starfinder])
        #expect(demo.library.activeCampaigns.contains { !$0.isSociety })
        guard case .orgPlaySession(let id) = demo.selection else {
            Issue.record("The demo opened on \(String(describing: demo.selection))")
            return
        }
        let session = try #require(demo.orgPlaySession(id))
        let draft = try #require(demo.library.reportDraft(for: session))
        #expect(session.seats.count == 4 && draft.canSubmit, "\(draft.problems)")
        let numbers = Set(demo.library.orgPlayPlayers.map(\.societyID)).subtracting([""])
        #expect(numbers == ["123456", "200000", "200001", "200002", "200003"])
        #expect(demo.cloudSyncStatusText == "iCloud: Not in the Demo")
        #expect(demo.library.orgPlayPlayers.allSatisfy { $0.isMe || !$0.name.isEmpty })
        let kinds = Set(demo.library.encounters(in: session.scenarioID).map(\.subsystemKind))
        #expect(kinds.count == 6, "a fight and all five kinds of encounter")
        shown.leaveDemo()
    }

    @Test("Every fight in the demo has creatures at each difficulty the planner can open it on")
    func everyDifficultyHasCreatures() throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.startDemo()
        let library = try #require(shown.demo).library
        let fights = library.encounters.filter { $0.subsystemKind == nil }
        #expect(fights.count >= 3)
        for fight in fights {
            let scenario = try #require(library.scenarios.first { $0.id == fight.scenarioID })
            for label in scenario.variantLabels {
                #expect(!fight.variant(label).slots.isEmpty, "\(scenario.name), \(fight.name), \(label)")
            }
        }
        shown.leaveDemo()
    }

    @Test("On the Mac the demo's bar is in the title bar while the demo is open, also in a window opened during it")
    func barInTitle() throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 500), styleMask: [.titled],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let anchor = DemoBarInTitle.Anchor(shown: shown)
        window.contentView?.addSubview(anchor)
        #expect(window.titlebarAccessoryViewControllers.isEmpty)
        anchor.isBarShown = true
        anchor.isBarShown = true
        #expect(window.titlebarAccessoryViewControllers.map(\.layoutAttribute) == [.bottom])
        #expect(window.titlebarAccessoryViewControllers.first?.fullScreenMinHeight == DemoBarInTitle.height)
        anchor.isBarShown = false
        #expect(window.titlebarAccessoryViewControllers.isEmpty)

        let late = DemoBarInTitle.Anchor(shown: shown)
        late.isBarShown = true
        window.contentView?.addSubview(late)
        #expect(window.titlebarAccessoryViewControllers.count == 1)
    }

    @Test("The bar's whole sentence fits its strip in the title bar, also in a narrow window", arguments: [460, 960])
    func barFitsItsStrip(width: CGFloat) throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.startDemo()
        let bar = NSHostingController(rootView: DemoBar(margin: 2).environment(shown))
        let needed = bar.sizeThatFits(in: CGSize(width: width, height: 1_000)).height
        #expect(needed > 20 && needed <= DemoBarInTitle.height, "\(needed)")

        let strip = DemoBarInTitle.Anchor(shown: shown).bar.view
        strip.setFrameSize(NSSize(width: width, height: DemoBarInTitle.height))
        strip.layoutSubtreeIfNeeded()
        let picture = try #require(strip.bitmapImageRepForCachingDisplay(in: strip.bounds))
        strip.cacheDisplay(in: strip.bounds, to: picture)
        for row in [0, picture.pixelsHigh - 1] {
            let color = try #require(picture.colorAt(x: 3, y: row)?.usingColorSpace(.sRGB))
            #expect(color.alphaComponent > 0.99 && color.redComponent > 0.9 && color.blueComponent < 0.5,
                    "The strip isn't yellow in row \(row): \(color)")
        }
        shown.leaveDemo()
    }

    @Test("Starting twice and leaving without a demo change nothing")
    func repeats() throws {
        let (shown, _) = try shownLibrary()
        defer { try? FileManager.default.removeItem(at: folder) }
        shown.leaveDemo()
        #expect(shown.model === shown.own)
        shown.startDemo()
        let demo = shown.demo
        shown.startDemo()
        #expect(shown.demo === demo)
        shown.leaveDemo()
    }
}
