import Bestiary
import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

@MainActor
@Suite("A report sheet's run")
struct ReportRunTests {
    var draft: ReportDraft {
        var campaign = Campaign(name: "Otari Game Day", game: .pathfinder)
        campaign.eventID = "7654321"
        campaign.defaultGMID = "123456"
        let scenario = Scenario(campaignID: campaign.id, name: "#6-04: An Enkindled Carnival")
        let members = ["Valeros", "Kyra", "Merisiel"].enumerated().map { index, name in
            var member = PartyMember(name: name)
            member.societyID = "20000\(index)"
            member.characterNumber = "200\(index + 1)"
            return member
        }
        let party = Party(campaignID: campaign.id, name: "Friday table", level: 3, members: members)
        return ReportDraft(campaign: campaign, scenario: scenario, party: party)
    }

    private func run(on page: any ReportPage) -> ReportRun {
        ReportRun(page: page, password: .inMemory(), patience: .none, calls: .immediate())
    }

    @Test("A report that goes through leaves its record, with every character known")
    func reported() async throws {
        let page = ScriptedPage.cooperative()
        page.answers["fillHeader"] = [#"{"filled":true,"problem":"","gmName":"Jane Doe"}"#]
        page.answers["fillPlayer"] = ["Valeros the Bold", "Kyra", "Merisiel"].map(ScriptedPage.row)
        let run = run(on: page)
        #expect(run.phase == .editing && run.record == nil && !run.isWorking && run.webPage == nil)
        await run.submit(draft)
        #expect(run.phase == .reported && !run.needsAttention, "nothing came up over the sheet")
        let record = try #require(run.record)
        #expect(record.players.map(\.name) == ["Valeros", "Kyra", "Merisiel"])
        #expect(record.players.allSatisfy { $0.isKnownToPaizo } && record.gmSocietyID == "123456")
        // What paizo.com called them is kept beside what was sent.
        #expect(record.gmName == "Jane Doe" && record.gmLine == "GM Jane Doe (123456)")
        #expect(record.players.map(\.reportedName) == ["Valeros the Bold", "Kyra", "Merisiel"])
    }

    @Test("Unknown characters are named, and sending anyway records them as unknown")
    func unknown() async throws {
        let page = ScriptedPage.cooperative()
        page.answers["fillPlayer"] = [ScriptedPage.row(name: "Valeros"), ScriptedPage.row(name: ""),
                                      ScriptedPage.row(name: "Merisiel")]
        let run = run(on: page)
        await run.sendAnyway()
        #expect(run.phase == .editing, "nothing waits yet")
        await run.submit(draft)
        #expect(run.phase == .unknownCharacters(["Kyra"]) && run.record == nil)
        await run.sendAnyway()
        #expect(run.phase == .reported)
        let record = try #require(run.record)
        #expect(record.players.map(\.isKnownToPaizo) == [true, false, true])
        // The one paizo.com didn't know has no name of its, and is shown by the name Turnkeeper sent.
        #expect(record.players.map(\.paizoName) == ["Valeros", nil, "Merisiel"])
        #expect(record.players.map(\.reportedName) == ["Valeros", "Kyra", "Merisiel"])
        #expect(record.gmName == nil && record.gmLine == "GM 123456", "the scripted header names no GM")
    }

    @Test("A missing password and a stop are shown, and the GM can go back to the sheet")
    func stops() async {
        let signedOut = ScriptedPage.cooperative()
        signedOut.answers["page"] = [ScriptedPage.signInForm]
        let asking = run(on: signedOut)
        await asking.submit(draft)
        #expect(asking.phase == .needsSignIn(message: ""))
        asking.edit()
        #expect(asking.phase == .editing)
        let refused = ScriptedPage.cooperative()
        refused.answers["findEvent"] = [#"{"found":false,"href":""}"#]
        let stopped = run(on: refused)
        await stopped.submit(draft)
        guard case .stopped(let messages, let mayBeSaved) = stopped.phase else {
            Issue.record("expected a stop, got \(stopped.phase)")
            return
        }
        #expect(messages.first == "This Paizo account can't report event 7654321.")
        #expect(!mayBeSaved && stopped.record == nil && stopped.keychainProblem == nil)
        let complaining = ScriptedPage.cooperative()
        complaining.answers["result"] = [ScriptedPage.saved(messages: ["Player 1: Missing character number."])]
        let unsure = run(on: complaining)
        await unsure.submit(draft)
        guard case .stopped(_, let afterSave) = unsure.phase else {
            Issue.record("expected a stop, got \(unsure.phase)")
            return
        }
        #expect(afterSave && unsure.record == nil, "a session that may be saved isn't recorded by itself")
    }

    @Test("A demo page can ask to sign in and not know the first player, and the sheet stays up throughout")
    func carefulDemo() async throws {
        let page = DemoReportPage(asksToSignIn: true, knowsEveryone: false)
        let run = ReportRun(page: page, password: .inMemory(), patience: .none, calls: .immediate())
        var shown: [Bool] = []
        run.onPhase = { _ in shown.append(run.needsAttention) }
        await run.submit(draft)
        #expect(run.phase == .needsSignIn(message: ""))
        // Work started from the sheet itself keeps the sheet up: every phase from the sign-in on.
        #expect(shown.last == true && shown.first == false)
        shown = []
        await run.submit(draft, signingInWith: Credentials(email: "gm@example.com", password: "any"))
        #expect(run.phase == .unknownCharacters(["Valeros"]))
        await run.sendAnyway()
        #expect(run.phase == .reported && run.needsAttention)
        #expect(!shown.isEmpty && shown.allSatisfy { $0 })
        run.edit()
        #expect(run.phase == .reported, "a report that was taken isn't edited again")
        #expect(try #require(run.record).players.map(\.isKnownToPaizo) == [false, true, true])
    }

    @Test("The demo's page takes a report without leaving the device, and a web page can be shown")
    func demo() async throws {
        let run = run(on: DemoReportPage())
        await run.submit(draft)
        #expect(run.phase == .reported && run.record != nil)
        #expect(ReportRun(page: WebReportPage(), password: .inMemory()).webPage != nil)
    }

    @Test("The demo a GM opens is signed in as nobody: it reports and looks up at once, and asks after signing out")
    func openedDemo() async throws {
        let account = PaizoOrganizedPlayAccount.demo()
        #expect(account.state == .signedIn(email: "player@example.com"))
        #expect(account.footnote == PaizoOrganizedPlayAccount.demoSignInText)
        #expect(!account.signOutMessage.contains("Keychain"))
        let run = ReportRun(page: DemoReportPage(asksToSignIn: true), password: account.password, patience: .none,
                            calls: .immediate())
        await run.submit(draft)
        #expect(run.phase == .reported)
        let lookup = PaizoCharacterLookup(password: account.password, calls: .immediate(), patience: .none) {
            DemoReportPage(findsCharacters: true)
        }
        let numbers = try #require(CharacterNumbers(societyID: "123456", characterNumber: "2001"))
        let found = PaizoCharacter(name: "Demo Character", factionCode: "VS", type: "PFS(2ed)")
        #expect(await lookup.lookUp(numbers) { _ in } == .answered(.found(found)))

        try await account.signOut()
        #expect(account.state == .signedOut)
        let again = ReportRun(page: DemoReportPage(asksToSignIn: true), password: account.password, patience: .none,
                              calls: .immediate())
        await again.submit(draft)
        #expect(again.phase == .needsSignIn(message: ""))
    }

    @Test("The report's web view names the app after the browser's own User-Agent")
    func namesTheApp() {
        let name = WebReportPage().webView.configuration.applicationNameForUserAgent
        #expect(name?.hasPrefix("Turnkeeper/") == true)
        #expect(name?.hasSuffix(" (Tableside Toolkit; +https://www.tablesidetoolkit.com)") == true)
    }
}
