import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// What the reporter's tests share: a report of a few players, a reporter on a scripted page, and a stop read out of
/// an outcome.
@MainActor
enum ReporterFixture {
    static let account = Credentials(email: "gm@example.com", password: "correct horse")

    static func submission(players: Int = 3) -> ReportSubmission {
        let names = ["Valeros", "Kyra", "Merisiel", "Ezren", "Amiri", "Harsk", "Lini", "Seoni"]
        return ReportSubmission(
            eventID: "7654321", sessionType: "4", scenarioNeedle: "#6-04:", date: "12/04/2026", gmNumber: "123456",
            gmCharacterNumber: "2001", gmReputation: "4", flags: [true, false, false, false],
            players: names.prefix(players).enumerated().map { index, name in
                .init(number: "20000\(index)", characterNumber: "200\(index + 1)", name: name, reputation: "4",
                      usesReplay: false, died: false)
            })
    }

    static func reporter(_ page: ScriptedPage, keeping kept: Credentials? = nil)
        -> (reporter: PaizoReporter, store: InMemoryCredentialStore) {
        let store = InMemoryCredentialStore(kept)
        return (PaizoReporter(page: page, password: .inMemory(in: store), patience: .none, calls: .immediate()), store)
    }

    static func stop(_ outcome: ReportOutcome) -> ReportStop? {
        if case .stopped(let stop) = outcome { return stop }
        return nil
    }
}

@MainActor
@Suite("Reporting a session, step by step")
struct PaizoReporterTests {
    private let account = ReporterFixture.account

    private func submission(players: Int = 3) -> ReportSubmission { ReporterFixture.submission(players: players) }

    private func reporter(_ page: ScriptedPage, keeping kept: Credentials? = nil)
        -> (reporter: PaizoReporter, store: InMemoryCredentialStore) {
        ReporterFixture.reporter(page, keeping: kept)
    }

    private func stop(_ outcome: ReportOutcome) -> ReportStop? { ReporterFixture.stop(outcome) }

    @Test("A report goes through: event, type, scenario, GM, players, save")
    func reports() async throws {
        let page = ScriptedPage.cooperative()
        let (reporter, _) = reporter(page)
        var steps: [ReportStep] = []
        reporter.onStep = { steps.append($0) }
        #expect(await reporter.report(submission()) == .reported(ScriptedPage.knownReceipt))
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
        // paizo.com's own names for those it knows; none for the two sent with Turnkeeper's.
        let receipt = ReportReceipt(unknownPlayers: [1, 2], playerNames: ["Valeros", "", ""])
        #expect(await reporter.sendAnyway() == .reported(receipt))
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
        #expect(await first.report(submission()) == .reported(ScriptedPage.knownReceipt))
        let alerting = ScriptedPage.cooperative()
        alerting.alertsDuring["fillPlayer"] = ["Player number not found."]
        let alerted = await reporter(alerting).reporter.report(submission(players: 1))
        #expect(alerted == .stopped(.siteMessages(["Player number not found."])))
        #expect(alerting.count(of: "save") == 0)
        let complaining = ScriptedPage.cooperative()
        complaining.answers["result"] = [ScriptedPage.saved(messages: ["Player 2: Has already played this scenario."])]
        let outcome = await reporter(complaining).reporter.report(submission())
        #expect(outcome == .stopped(.afterSave(["Player 2: Has already played this scenario."])))
        #expect(stop(outcome)?.mayBeSaved == true)
        #expect(stop(outcome)?.messages.first?.contains("may have saved this session") == true)
    }

    @Test("After Save is pressed nothing is tried again, and whatever follows says the session may be saved")
    func afterSave() async {
        // paizo.com asks to sign in right after the save: no second report.
        let signedOut = ScriptedPage.cooperative()
        let chosen = ScriptedPage.form(type: "4", scenario: "#6-04: An Enkindled Carnival")
        signedOut.answers["formState"] = [ScriptedPage.form(), ScriptedPage.form(), ScriptedPage.form(type: "4"),
                                          chosen, chosen, chosen, ScriptedPage.noForm]
        signedOut.answers["page"] = [ScriptedPage.signedIn, ScriptedPage.signInForm]
        let first = await reporter(signedOut).reporter.report(submission())
        #expect(first == .stopped(.afterSave(["paizo.com asked to sign in again right after the save."])))
        #expect(signedOut.count(of: "save") == 1 && signedOut.count(of: "findEvent") == 1)
        #expect(signedOut.loaded.filter { $0 == PaizoReporter.coordinatorPage }.count == 1)
        // The page after the save never loads.
        let timedOut = ScriptedPage.cooperative()
        timedOut.failing["save"] = ReportPageError(operation: "Waiting for paizo.com (save)",
                                                   reason: "paizo.com didn't answer")
        let second = await reporter(timedOut).reporter.report(submission())
        #expect(stop(second)?.mayBeSaved == true && timedOut.count(of: "save") == 1)
        #expect(stop(second)?.messages.last?.contains("didn't answer") == true)
        // No message, but no session number either.
        let silent = ScriptedPage.cooperative()
        silent.answers["result"] = [ScriptedPage.saved(heading: "Otari Game Day New Session")]
        let third = await reporter(silent).reporter.report(submission())
        #expect(stop(third)?.mayBeSaved == true)
        #expect(stop(third)?.messages.last?.contains("no number") == true)
        // Something else where the form should be.
        let elsewhere = ScriptedPage.cooperative()
        elsewhere.answers["formState"] = [ScriptedPage.form(), ScriptedPage.form(), ScriptedPage.form(type: "4"),
                                          chosen, chosen, chosen, ScriptedPage.noForm]
        let fourth = await reporter(elsewhere).reporter.report(submission())
        #expect(stop(fourth)?.mayBeSaved == true)
        #expect(stop(fourth)?.messages.last?.contains("where its reporting form should be") == true)
        // A stop before the save says nothing of the kind.
        #expect(ReportStop.notAuthorized(eventID: "1").mayBeSaved == false)
    }

    @Test("A value the form has no place for, or didn't keep, stops the report before the save")
    func failsClosed() async {
        let noDate = ScriptedPage.cooperative()
        noDate.answers["fillHeader"] = [#"{"filled":false,"problem":"the date"}"#]
        let first = await reporter(noDate).reporter.report(submission())
        #expect(stop(first)?.messages == ["paizo.com's form didn't take the date. " + PaizoReporter.sessionKept])
        #expect(noDate.count(of: "fillPlayer") == 0 && noDate.count(of: "save") == 0)
        let noDied = ScriptedPage.cooperative()
        noDied.answers["fillPlayer"] = [ScriptedPage.row(name: "Valeros"),
                                        #"{"filled":false,"problem":"Died","name":""}"#]
        let second = await reporter(noDied).reporter.report(submission())
        let untaken = "paizo.com's form didn't take Died for player 2. "
        #expect(stop(second)?.messages == [untaken + PaizoReporter.sessionKept])
        #expect(noDied.count(of: "save") == 0)
        let noName = ScriptedPage.cooperative()
        noName.answers["fillPlayer"] = [ScriptedPage.row(name: "")]
        noName.answers["setName"] = [#"{"set":false}"#]
        let (third, _) = reporter(noName)
        #expect(await third.report(submission(players: 1)) == .unknownCharacters([0]))
        #expect(stop(await third.sendAnyway())?.messages.first?.contains("no name field for player 1") == true)
        #expect(noName.count(of: "save") == 0)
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
        guard case .reported(let receipt) = await reporter(page).reporter.report(submission(players: 8)) else {
            Issue.record("a report of eight players didn't go through")
            return
        }
        #expect(receipt.unknownPlayers.isEmpty && receipt.playerNames.count == 8)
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
        noGM.answers["fillHeader"] = [#"{"filled":false,"problem":"the GM"}"#]
        #expect(stop(await reporter(noGM).reporter.report(submission()))?.messages.first?
            .contains("didn't take the GM") == true)
    }

    /// A form that stops a report after its scenario was sent, and what the stop says first.
    private struct LateStop {
        let form: String
        var players = 3
        let problem: String
    }

    @Test("Once the scenario is sent, a stop says that paizo.com keeps the session")
    func stopsThatLeaveASession() async {
        let chosen = ScriptedPage.form(type: "4", scenario: "#6-04: An Enkindled Carnival")
        let full = chosen.replacingOccurrences(of: #""canAddRow":true"#, with: #""canAddRow":false"#)
        let unsavable = chosen.replacingOccurrences(of: #""canSave":true"#, with: #""canSave":false"#)
        let stops = [
            LateStop(form: ScriptedPage.form(type: "4"), problem: "paizo.com didn't take the scenario. "),
            LateStop(form: full, players: 7, problem: "paizo.com's form has room for 6 players, not 7. "),
            LateStop(form: chosen, players: 7, problem: "paizo.com's form didn't add a row for player 7. "),
            LateStop(form: unsavable, problem: "paizo.com's form has no Save This Session button. ")
        ]
        for expected in stops {
            let page = ScriptedPage.cooperative()
            page.answers["formState"]?[3] = expected.form
            let outcome = await reporter(page).reporter.report(submission(players: expected.players))
            #expect(stop(outcome)?.messages == [expected.problem + PaizoReporter.sessionKept])
            #expect(page.count(of: "chooseScenario") == 1 && page.count(of: "save") == 0)
        }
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
