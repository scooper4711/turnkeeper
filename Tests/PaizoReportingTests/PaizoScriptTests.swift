import Foundation
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

@MainActor
@Suite("paizo.com's pages, read and filled in by the script", .timeLimit(.minutes(1)))
struct PaizoScriptTests {
    private let site = PaizoSite()

    private func player(_ index: Int, _ number: String, _ character: String, reputation: String = "4",
                        replay: Bool = false, died: Bool = false) -> PlayerInput {
        var input = PlayerInput(index: index, player: .init(number: number, characterNumber: character, name: "",
                                                            reputation: reputation, usesReplay: replay, died: died))
        input.index = index
        return input
    }

    @Test("Each page is told apart: the sign-in, the form, anything else")
    func pageKinds() async throws {
        try await site.show(.signIn)
        let signIn: PageState = try await site.page.call("page", NoInput())
        #expect(signIn.kind == .signIn && !signIn.captcha)
        try await site.show(.coordinator)
        let coordinator: PageState = try await site.page.call("page", NoInput())
        #expect(coordinator.kind == .other && coordinator.title.contains("My Organized Play"))
        try await site.show(.formNew)
        let form: PageState = try await site.page.call("page", NoInput())
        #expect(form.kind == .form)
        try await site.show(.signIn) {
            $0.replacingOccurrences(of: "<form", with: "<div class=\"g-recaptcha\"></div><form")
        }
        let guarded: PageState = try await site.page.call("page", NoInput())
        #expect(guarded.captcha)
    }

    @Test("Signing in fills paizo.com's own form and presses its button")
    func signIn() async throws {
        try await site.show(.signIn)
        let input = SignInInput(email: "gm@example.com", password: "correct horse")
        let pressed: SignInPressed = try await site.page.call("signIn", input)
        #expect(pressed.pressed)
        #expect(try await site.read("document.querySelector('input[name=e]').value") == "gm@example.com")
        #expect(try await site.read("document.querySelector('input[name=zzz]').value") == "correct horse")
        #expect(try await site.read("window.fixtureSignInPressed") == "true")
        let quiet: SignInMessage = try await site.page.call("signInMessage", NoInput())
        #expect(quiet.message.isEmpty)
        try await site.show(.coordinator)
        let absent: SignInPressed = try await site.page.call("signIn", input)
        #expect(!absent.pressed)
    }

    @Test("The script itself won't type a password on a page that isn't paizo.com's own, over https")
    func signInElsewhere() async throws {
        let input = SignInInput(email: "gm@example.com", password: "correct horse")
        for address in ["https://paizo.com.example.net/signIn", "http://paizo.com/signIn"] {
            try await site.show(.signIn, from: try #require(URL(string: address)))
            let pressed: SignInPressed = try await site.page.call("signIn", input)
            #expect(!pressed.pressed, "\(address)")
            #expect(try await site.read("document.querySelector('input[name=zzz]').value").isEmpty, "\(address)")
            #expect(try await site.read("window.fixtureSignInPressed") != "true", "\(address)")
        }
    }

    @Test("A refused sign-in's message is read from beside the form")
    func signInMessage() async throws {
        try await site.show(.signIn) {
            $0.replacingOccurrences(of: "<form", with: "<div class=\"error\">That password is not right.</div><form")
        }
        let said: SignInMessage = try await site.page.call("signInMessage", NoInput())
        #expect(said.message == "That password is not right.")
    }

    @Test("An event is found by its number, with or without commas, and only if the account may report it")
    func findEvent() async throws {
        try await site.show(.coordinator)
        let reporter: EventLink = try await site.page.call("findEvent", EventInput(eventID: "1234567"))
        #expect(reporter.found && reporter.href.contains("reportEvent?event=v5748fixture01"))
        #expect(reporter.href.hasPrefix("https://paizo.com/"))
        let organizer: EventLink = try await site.page.call("findEvent", EventInput(eventID: "7654321"))
        #expect(organizer.found && organizer.href.contains("event=v5748fixture02"))
        let other: EventLink = try await site.page.call("findEvent", EventInput(eventID: "765432"))
        #expect(!other.found && other.href.isEmpty)
    }

    @Test("The form's state is read at each stage")
    func formState() async throws {
        try await site.show(.coordinator)
        let none: FormState = try await site.page.call("formState", NoInput())
        #expect(!none.hasForm)
        try await site.show(.formNew)
        let new: FormState = try await site.page.call("formState", NoInput())
        #expect(new.hasForm && new.heading == "Otari Game Day New Session" && new.sessionType == "0")
        #expect(new.sessionTypes.contains("4") && new.sessionTypes.contains("5") && new.rows == 6)
        #expect(new.scenario.isEmpty && new.canAddRow && new.canSave)
        try await site.show(.formType)
        let typed: FormState = try await site.page.call("formState", NoInput())
        #expect(typed.sessionType == "4" && typed.scenario.isEmpty)
        try await site.show(.formScenario)
        let chosen: FormState = try await site.page.call("formState", NoInput())
        #expect(chosen.scenario.hasPrefix("#7-02: Shipyard Sabotage"))
    }

    @Test("A scenario is matched by what its entry contains: code first, code inside, or the whole name")
    func matchScenario() async throws {
        try await site.show(.formType)
        func match(_ needle: String) async throws -> ScenarioMatch {
            try await site.page.call("matchScenario", NeedleInput(needle: needle))
        }
        #expect(try await match("#6-04:").matches == 1)
        #expect(try await match("#6-04:").value == "137")
        #expect(try await match("#8-02:").matches == 1, "the newest entries don't start with the code")
        #expect(try await match("#2-24:").matches == 2, "listed as Special and Non-Special")
        #expect(try await match("#2-24:").value.isEmpty)
        #expect(try await match("intro: year of boundless wonder").matches == 1)
        #expect(try await match("#99-99:").matches == 0)
    }

    @Test("Choosing the session type and the scenario posts the form back")
    func postsBack() async throws {
        site.answer = { method, _, count in
            guard method == "POST" else { return nil }
            return try? (count == 1 ? Fixture.formType : Fixture.formScenario).html
        }
        try await site.show(.formNew)
        let _: Done = try await site.page.call("chooseSessionType", ValueInput(value: "4"), loads: true)
        let typed: FormState = try await site.page.call("formState", NoInput())
        #expect(typed.sessionType == "4")
        let _: Done = try await site.page.call("chooseScenario", ValueInput(value: "0"), loads: true)
        let chosen: FormState = try await site.page.call("formState", NoInput())
        #expect(!chosen.scenario.isEmpty)
        #expect(site.requests.count == 2 && site.requests.allSatisfy { $0.hasPrefix("POST /cgi-bin/WebObjects") })
    }

    @Test("The date, the checkboxes and the GM are filled in, and the GM is looked up")
    func fillHeader() async throws {
        try await site.show(.formScenario)
        var input = HeaderInput(.init(eventID: "", sessionType: "4", scenarioNeedle: "", date: "12/04/2026",
                                      gmNumber: "123456", gmCharacterNumber: "2001", gmReputation: "4",
                                      flags: [true, false, true, false], players: []))
        let filled: HeaderFilled = try await site.page.call("fillHeader", input)
        #expect(filled.filled && filled.gmName == "Game Master", "the GM's name comes back with the header")
        #expect(try await site.read("document.getElementById('sessionDate').value") == "12/04/2026")
        #expect(try await site.read("document.getElementById('gameMasterName').value") == "Game Master")
        #expect(try await site.read("document.querySelector('[name*=\"35.15.5\"]').value") == "4")
        let boxes = "['27.1','27.3','27.5','27.7']"
            + ".map(n => document.querySelector('[name=\"17.2.1.3.1.1.1.' + n + '\"]').checked)"
        #expect(try await site.read(boxes) == "true,false,true,false")
        input.flags = [false, false, false, true]
        let _: HeaderFilled = try await site.page.call("fillHeader", input)
        #expect(try await site.read(boxes) == "false,false,false,true")
    }

    @Test("A player paizo.com knows gets a name and faction; one it doesn't know gets neither")
    func fillPlayers() async throws {
        try await site.show(.formScenario)
        let known: PlayerFilled = try await site.page.call("fillPlayer", player(0, "200000", "2001"))
        #expect(known.filled && known.name == "Valeros")
        #expect(try await site.read("document.getElementById('0FactionSelect').value") == "1")
        #expect(try await site.read("document.getElementById('0prestigePoints').value") == "4")
        let unknown: PlayerFilled = try await site.page.call("fillPlayer", player(1, "999999", "2001", reputation: "2"))
        #expect(unknown.filled && unknown.name.isEmpty)
        #expect(try await site.read("document.getElementById('1playerNumber').value") == "999999")
        let named: Done = try await site.page.call("setName", NameInput(index: 1, name: "Seelah"))
        _ = named
        #expect(try await site.read("document.getElementById('1characterName').value") == "Seelah")
        let missing: PlayerFilled = try await site.page.call("fillPlayer", player(9, "200000", "2001"))
        #expect(!missing.filled)
    }

    @Test("Replay and Died check paizo.com's boxes, and a death blanks the reputation as the page does")
    func replayAndDied() async throws {
        try await site.show(.formScenario)
        let _: PlayerFilled = try await site.page.call(
            "fillPlayer", player(0, "200000", "2001", reputation: "", replay: true, died: true))
        #expect(try await site.read("document.querySelector('[name$=\"43.0.1.7\"]').checked") == "true")
        #expect(try await site.read("document.querySelector('[name$=\"43.0.1.9.1.1\"]').checked") == "true")
        #expect(try await site.read("document.getElementById('0prestigePoints').disabled") == "true")
        let _: PlayerFilled = try await site.page.call("fillPlayer", player(1, "200001", "2002"))
        #expect(try await site.read("document.querySelector('[name$=\"43.1.1.7\"]').checked") == "false")
        #expect(try await site.read("document.querySelector('[name$=\"43.1.1.9.1.1\"]').checked") == "false")
        #expect(try await site.read("document.getElementById('1prestigePoints').value") == "4")
    }

    @Test("A control the report needs and the form lacks is named, and nothing more is filled in")
    func missingControls() async throws {
        let header = HeaderInput(.init(eventID: "", sessionType: "4", scenarioNeedle: "", date: "12/04/2026",
                                       gmNumber: "123456", gmCharacterNumber: "2001", gmReputation: "4",
                                       flags: [true, false, false, false], players: []))
        let headerCases = [("id=\"sessionDate\"", "the date"), ("name=\"17.2.1.3.1.1.1.27.5\"", "checkbox C"),
                           ("id=\"gameMasterNumber\"", "the GM"),
                           ("name=\"17.2.1.3.1.1.1.35.15.5\"", "the GM's reputation")]
        for (control, problem) in headerCases {
            try await site.show(.formScenario) { $0.replacingOccurrences(of: control, with: "data-gone") }
            let filled: HeaderFilled = try await site.page.call("fillHeader", header)
            #expect(!filled.filled && filled.problem == problem, "\(control)")
        }
        let rowCases = [("id=\"0prestigePoints\"", "reputation"), ("name=\"17.2.1.3.1.1.1.43.0.1.7\"", "Died"),
                        ("name=\"17.2.1.3.1.1.1.43.0.1.9.1.1\"", "Replay"), ("id=\"0characterNumber\"", "a row")]
        for (control, problem) in rowCases {
            try await site.show(.formScenario) { $0.replacingOccurrences(of: control, with: "data-gone") }
            let died = problem == "Died"
            let filled: PlayerFilled = try await site.page.call(
                "fillPlayer", player(0, "200000", "2001", reputation: died ? "" : "4", replay: true, died: died))
            #expect(!filled.filled && filled.problem.hasPrefix(problem), "\(control)")
        }
        // A row without a Replay box is fine when no replay is asked for: a scenario that can be replayed has none.
        try await site.show(.formScenario) {
            $0.replacingOccurrences(of: "name=\"17.2.1.3.1.1.1.43.0.1.9.1.1\"", with: "data-gone")
        }
        let plain: PlayerFilled = try await site.page.call("fillPlayer", player(0, "200000", "2001"))
        #expect(plain.filled && plain.problem.isEmpty && plain.name == "Valeros")
    }

    @Test("After a save, only the filled rows' messages count, and the heading has the session's number")
    func result() async throws {
        try await site.show(.formSaved)
        let clean: SaveResult = try await site.page.call("result", RowsInput(rows: 3))
        #expect(clean.hasForm && clean.messages.isEmpty && clean.heading.contains("Session # 8"))
        let withEmptyRows: SaveResult = try await site.page.call("result", RowsInput(rows: 4))
        #expect(withEmptyRows.messages == ["Player 4: Missing character number."])
        try await site.show(.formSaved) {
            $0.replacingOccurrences(of: "<h1>", with: "<p class=\"error\">The session date is required.</p><h1>")
        }
        let flagged: SaveResult = try await site.page.call("result", RowsInput(rows: 3))
        #expect(flagged.messages == ["The session date is required."])
        try await site.show(.coordinator)
        let gone: SaveResult = try await site.page.call("result", RowsInput(rows: 3))
        #expect(!gone.hasForm)
    }

    @Test("An alert the page opens is recorded and dismissed, and a question is answered no")
    func alerts() async throws {
        try await site.show(.formNew)
        #expect(try await site.read("(alert('Player number not found'), 'went on')") == "went on")
        #expect(try await site.read("confirm('Delete this session?')") == "false")
        #expect(site.page.takeAlerts() == ["Player number not found", "Delete this session?"])
        #expect(site.page.takeAlerts().isEmpty)
    }

    @Test("A page that never comes is given up on, and a function the script lacks is an error")
    func failures() async throws {
        let impatient = WebReportPage(loadLimit: .milliseconds(200))
        impatient.allowsLoad = { _ in false }
        await #expect(throws: ReportPageError.self) { try await impatient.load(PaizoReporter.coordinatorPage) }
        try await site.show(.formNew)
        await #expect(throws: ReportPageError.self) {
            let _: Done = try await site.page.call("noSuchFunction", NoInput())
        }
    }
}
