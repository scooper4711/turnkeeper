import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

@MainActor
@Suite("Reporting a session, step by step")
struct PaizoReporterTests {
    private let account = Credentials(email: "gm@example.com", password: "correct horse")

    private func submission(players: Int = 3) -> ReportSubmission {
        let names = ["Valeros", "Kyra", "Merisiel", "Ezren", "Amiri", "Harsk", "Lini", "Seoni"]
        return ReportSubmission(
            eventID: "7654321", sessionType: "4", scenarioNeedle: "#6-04:", date: "12/04/2026", gmNumber: "123456",
            gmCharacterNumber: "2001", gmReputation: "4", flags: [true, false, false, false],
            players: names.prefix(players).enumerated().map { index, name in
                .init(number: "20000\(index)", characterNumber: "200\(index + 1)", name: name, reputation: "4",
                      usesReplay: false, died: false)
            })
    }

    private func reporter(_ page: ScriptedPage, keeping kept: Credentials? = nil)
        -> (reporter: PaizoReporter, store: InMemoryCredentialStore) {
        let store = InMemoryCredentialStore(kept)
        return (PaizoReporter(page: page, credentials: store, patience: .none), store)
    }

    private func stop(_ outcome: ReportOutcome) -> ReportStop? {
        if case .stopped(let stop) = outcome { return stop }
        return nil
    }

    @Test("A report goes through: event, type, scenario, GM, players, save")
    func reports() async throws {
        let page = ScriptedPage.cooperative()
        let (reporter, _) = reporter(page)
        var steps: [ReportStep] = []
        reporter.onStep = { steps.append($0) }
        #expect(await reporter.report(submission()) == .reported(unknownPlayers: []))
        #expect(page.loaded.map(\.absoluteString) == [
            PaizoReporter.coordinatorPage.absoluteString, "https://paizo.com/cgi-bin/report?event=abc"
        ])
        let acted = page.calls.filter { !["page", "formState"].contains($0) }
        #expect(acted == ["findEvent", "chooseSessionType", "matchScenario", "chooseScenario", "fillHeader",
                          "fillPlayer", "fillPlayer", "fillPlayer", "save", "result"])
        #expect(steps == [.signingIn, .findingEvent("7654321"), .choosingScenario, .fillingIn, .saving])
        #expect(page.inputs["findEvent"] == [#"{"eventID":"7654321"}"#])
        #expect(page.inputs["chooseScenario"] == [#"{"value":"137"}"#])
        let second = try #require(page.inputs["fillPlayer"]?[1])
        #expect(second.contains(#""number":"200001""#) && second.contains(#""index":1"#))
        #expect(second.contains(#""characterNumber":"2002""#) && second.contains(#""reputation":"4""#))
        #expect(page.inputs["result"] == [#"{"rows":3}"#])
        #expect(page.count(of: "signIn") == 0, "already signed in")
    }

    @Test("Without a kept password, the report asks for one before anything is typed")
    func needsCredentials() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        #expect(await reporter(page).reporter.report(submission()) == .needsCredentials(message: ""))
        #expect(page.count(of: "signIn") == 0)
    }

    @Test("A new password paizo.com accepts is kept, and the report goes on")
    func signsIn() async throws {
        let page = ScriptedPage.cooperative()
        // The sign-in form, still there while paizo.com answers, then gone.
        page.answers["page"] = [ScriptedPage.signInForm, ScriptedPage.signInForm, ScriptedPage.signedIn]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":""}"#]
        let (reporter, store) = reporter(page)
        #expect(await reporter.report(submission(), signingInWith: account) == .reported(unknownPlayers: []))
        #expect(store.load() == account)
        let typed = try #require(page.inputs["signIn"]?.first)
        #expect(typed.contains("gm@example.com") && typed.contains("correct horse"))
        #expect(page.loaded.prefix(2).allSatisfy { $0 == PaizoReporter.coordinatorPage })
    }

    @Test("A kept password paizo.com refuses is forgotten, with what paizo.com said")
    func refused() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":true}"#]
        page.answers["signInMessage"] = [#"{"message":"That password is not right."}"#]
        let (reporter, store) = reporter(page, keeping: account)
        #expect(await reporter.report(submission()) == .needsCredentials(message: "That password is not right."))
        #expect(store.load() == nil)
        // A new one that is refused too was never kept, and paizo.com's silence gets words of its own.
        page.answers["signInMessage"] = [#"{"message":""}"#]
        let again = await reporter.report(submission(), signingInWith: account)
        #expect(again == .needsCredentials(message: "paizo.com didn't accept the email and password."))
        #expect(store.load() == nil)
    }

    @Test("The password is typed only on paizo.com's own https page, and never past a CAPTCHA")
    func guardsThePassword() async throws {
        for address in ["https://paizo.com.example.net/signIn", "http://paizo.com/signIn", "https://example.com/"] {
            let page = ScriptedPage.cooperative()
            page.answers["page"] = [ScriptedPage.signInForm]
            page.redirect = URL(string: address)
            let outcome = await reporter(page, keeping: account).reporter.report(submission())
            #expect(stop(outcome)?.messages.first?.contains("doesn't know") == true, "\(address)")
            #expect(page.count(of: "signIn") == 0, "\(address)")
        }
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [#"{"kind":"signIn","captcha":true,"title":"Sign In"}"#]
        let outcome = await reporter(page, keeping: account).reporter.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("CAPTCHA") == true)
        #expect(page.count(of: "signIn") == 0)
        #expect(PaizoReporter.isPaizo(URL(string: "https://secure.paizo.com/x")))
        #expect(!PaizoReporter.isPaizo(nil))
    }

    @Test("A sign-in page without the form the app knows stops the report")
    func signInChanged() async {
        let page = ScriptedPage.cooperative()
        page.answers["page"] = [ScriptedPage.signInForm]
        page.answers["signIn"] = [#"{"pressed":false}"#]
        let outcome = await reporter(page, keeping: account).reporter.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("has changed") == true)
    }

    @Test("An event the account can't report stops the report, as does a Report link that leaves paizo.com")
    func notAuthorized() async {
        let page = ScriptedPage.cooperative()
        page.answers["findEvent"] = [#"{"found":false,"href":"","events":2}"#]
        let outcome = await reporter(page).reporter.report(submission())
        #expect(outcome == .stopped(.notAuthorized(eventID: "7654321")))
        #expect(stop(outcome)?.messages.joined().contains("completely reported") == true)
        page.answers["findEvent"] = [#"{"found":true,"href":"https://example.com/reportEvent","events":1}"#]
        #expect(await reporter(page).reporter.report(submission()) == .stopped(.notAuthorized(eventID: "7654321")))
        #expect(page.loaded.allSatisfy { $0 == PaizoReporter.coordinatorPage })
    }

    @Test("A scenario paizo.com doesn't list, or lists twice, is left for the GM to pick")
    func scenarioNotListed() async {
        for (matches, words) in [(0, "doesn't list"), (2, "lists 2 scenarios")] {
            let page = ScriptedPage.cooperative()
            page.answers["matchScenario"] = [#"{"matches":\#(matches),"value":"","entry":""}"#]
            let outcome = await reporter(page).reporter.report(submission())
            #expect(outcome == .stopped(.scenarioNotListed(needle: "#6-04:", matches: matches)))
            #expect(stop(outcome)?.messages.first?.contains(words) == true)
            #expect(page.count(of: "chooseScenario") == 0 && page.count(of: "save") == 0)
        }
    }

    @Test("Characters paizo.com doesn't know wait for the GM, and Submit Anyway sends Turnkeeper's names")
    func unknownCharacters() async throws {
        let page = ScriptedPage.cooperative()
        page.answers["fillPlayer"] = [ScriptedPage.row(name: "Valeros"), ScriptedPage.row(name: ""),
                                      ScriptedPage.row(name: "")]
        let (reporter, _) = reporter(page)
        #expect(await reporter.report(submission()) == .unknownCharacters([1, 2]))
        #expect(page.count(of: "save") == 0, "nothing is saved until the GM says so")
        #expect(await reporter.sendAnyway() == .reported(unknownPlayers: [1, 2]))
        #expect(page.inputs["setName"] == [#"{"index":1,"name":"Kyra"}"#, #"{"index":2,"name":"Merisiel"}"#])
        #expect(page.count(of: "save") == 1)
        let nothingWaits = await reporter.sendAnyway()
        #expect(stop(nothingWaits)?.messages == ["There is no report waiting to be sent."])
    }

    @Test("What paizo.com says stops the report: an alert while filling in, a message after saving")
    func siteMessages() async {
        // An alert left over from before the form is filled in is dropped.
        let leftover = ScriptedPage.cooperative()
        let (first, _) = reporter(leftover)
        first.onStep = { if $0 == .fillingIn { leftover.alerts = ["An earlier page said this."] } }
        #expect(await first.report(submission()) == .reported(unknownPlayers: []))
        let alerting = ScriptedPage.cooperative()
        alerting.alertsDuring["fillPlayer"] = ["Player number not found."]
        let alerted = await reporter(alerting).reporter.report(submission(players: 1))
        #expect(alerted == .stopped(.siteMessages(["Player number not found."])))
        #expect(alerting.count(of: "save") == 0)
        let complaining = ScriptedPage.cooperative()
        complaining.answers["result"] = [ScriptedPage.saved(messages: ["Player 2: Has already played this scenario."])]
        let outcome = await reporter(complaining).reporter.report(submission())
        #expect(outcome == .stopped(.siteMessages(["Player 2: Has already played this scenario."])))
        let silent = ScriptedPage.cooperative()
        silent.answers["result"] = [ScriptedPage.saved(heading: "Otari Game Day New Session")]
        let unnumbered = await reporter(silent).reporter.report(submission())
        #expect(stop(unnumbered)?.messages.first?.contains("no number") == true)
    }

    @Test("More than six players add rows first")
    func extraRows() async {
        let page = ScriptedPage.cooperative()
        let chosen = ScriptedPage.form(type: "4", scenario: "#6-04", rows: 6)
        let seven = ScriptedPage.form(type: "4", scenario: "#6-04", rows: 7)
        let eight = ScriptedPage.form(type: "4", scenario: "#6-04", rows: 8)
        page.answers["formState"] = [ScriptedPage.form(), ScriptedPage.form(), ScriptedPage.form(type: "4"),
                                     chosen, chosen, seven, eight]
        page.answers["fillPlayer"] = [ScriptedPage.row(name: "Known")]
        #expect(await reporter(page).reporter.report(submission(players: 8)) == .reported(unknownPlayers: []))
        #expect(page.count(of: "addRow") == 2 && page.count(of: "fillPlayer") == 8)
    }

    @Test("A form that isn't what the step needs stops the report")
    func unexpectedForms() async {
        let existing = ScriptedPage.cooperative()
        existing.answers["formState"] = [ScriptedPage.form(heading: "Otari Game Day Session # 3")]
        #expect(stop(await reporter(existing).reporter.report(submission()))?.messages.first?
            .contains("not a new session") == true)
        let noType = ScriptedPage.cooperative()
        noType.answers["formState"] = [ScriptedPage.form()]
        var wrong = submission()
        wrong.sessionType = "9"
        #expect(stop(await reporter(noType).reporter.report(wrong))?.messages.first?
            .contains("session type") == true)
        let stuck = ScriptedPage.cooperative()
        stuck.answers["formState"] = [ScriptedPage.form()]
        #expect(stop(await reporter(stuck).reporter.report(submission()))?.messages.first?
            .contains("didn't take the session type") == true)
        let noGM = ScriptedPage.cooperative()
        noGM.answers["fillHeader"] = [#"{"filled":false,"gmName":""}"#]
        #expect(stop(await reporter(noGM).reporter.report(submission()))?.messages.first?
            .contains("no place for the GM") == true)
    }

    @Test("A sign-in that runs out partway starts the report again, once")
    func signedOutPartway() async {
        let page = ScriptedPage.cooperative()
        page.answers["formState"] = [ScriptedPage.noForm]
        // Signed in, then the form's page asks to sign in; the second try finds the sign-in form at once.
        page.answers["page"] = [ScriptedPage.signedIn, ScriptedPage.signInForm]
        #expect(await reporter(page).reporter.report(submission()) == .needsCredentials(message: ""))
        #expect(page.loaded.filter { $0 == PaizoReporter.coordinatorPage }.count == 2)
        let lost = ScriptedPage.cooperative()
        lost.answers["formState"] = [ScriptedPage.noForm]
        let outcome = await reporter(lost).reporter.report(submission())
        #expect(stop(outcome)?.messages.first?.contains("where its reporting form should be") == true)
    }

    @Test("paizo.com out of reach, or a page that answers oddly, is said plainly")
    func failures() async {
        let offline = ScriptedPage.cooperative()
        offline.loadError = URLError(.notConnectedToInternet)
        let outcome = await reporter(offline).reporter.report(submission())
        #expect(stop(outcome)?.messages.first == "paizo.com couldn't be reached.")
        let odd = ScriptedPage.cooperative()
        odd.answers["findEvent"] = ["not json"]
        #expect(stop(await reporter(odd).reporter.report(submission()))?.messages.first?
            .contains("a form Turnkeeper doesn't know") == true)
        #expect(ReportStep.findingEvent("7").title == "Finding event 7…")
        #expect(ReportStep.saving.title == "Saving…")
    }
}
