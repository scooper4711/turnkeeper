import Foundation
import OrganizedPlay
import Testing
@testable import PaizoReporting
@testable import TurnkeeperKit

/// A whole report through a real web view, with the saved pages standing in for paizo.com: the reporter, the script
/// and the page together, as in the app.
@MainActor
@Suite("A whole report against saved pages", .timeLimit(.minutes(1)))
struct WholeReportTests {
    private let site = PaizoSite()
    private let account = Credentials(email: "gm@example.com", password: "correct horse")

    private func submission(third: String) -> ReportSubmission {
        func player(_ number: String, _ character: String, _ name: String) -> ReportSubmission.Player {
            .init(number: number, characterNumber: character, name: name, reputation: "4", usesReplay: false,
                  died: false)
        }
        return ReportSubmission(
            eventID: "7654321", sessionType: "4", scenarioNeedle: "#7-02:", date: "12/04/2026", gmNumber: "123456",
            gmCharacterNumber: "2001", gmReputation: "4", flags: [false, true, false, false],
            players: [player("200000", "2001", "Valeros"), player("200001", "2002", "Kyra"),
                      player(third, "2003", "Merisiel")])
    }

    /// Serves the pages a report asks for: the Coordinator tab (the sign-in form first, when `signedOut`), the new
    /// form, then the form after each post.
    private func serve(signedOut: Bool = false) {
        var posts = 0, coordinatorLoads = 0
        site.answer = { method, url, _ in
            if method == "POST" {
                posts += 1
                return try? [Fixture.formType, .formScenario, .formSaved][min(posts, 3) - 1].html
            }
            if url.path().hasSuffix("reportEvent") { return try? Fixture.formNew.html }
            coordinatorLoads += 1
            return try? (signedOut && coordinatorLoads == 1 ? Fixture.signIn : Fixture.coordinator).html
        }
    }

    @Test("Known players: signed in, found, filled in and saved")
    func reports() async throws {
        serve(signedOut: true)
        let store = InMemoryCredentialStore()
        let reporter = PaizoReporter(page: site.page, credentials: store,
                                     patience: .init(signInChecks: 1, formChecks: 10, interval: .milliseconds(50)),
                                     calls: .immediate())
        let outcome = await reporter.report(submission(third: "200000"), signingInWith: account)
        // The third player's character number isn't one the stand-in knows.
        #expect(outcome == .unknownCharacters([2]))
        #expect(store.load() == account)
        #expect(try await site.read("document.getElementById('0characterName').value") == "Valeros")
        #expect(try await site.read("document.getElementById('gameMasterName').value") == "Game Master")
        #expect(try await site.read("document.getElementById('sessionDate').value") == "12/04/2026")
        guard case .reported(let receipt) = await reporter.sendAnyway() else {
            Issue.record("Submit Anyway didn't report")
            return
        }
        // What the form showed when it was filled in: the GM and the two characters the stand-in knows.
        #expect(receipt.unknownPlayers == [2] && receipt.gmName == "Game Master")
        #expect(receipt.playerNames.count == 3 && receipt.playerNames[0] == "Valeros" && receipt.playerNames[2].isEmpty)
        // The Coordinator tab twice (signed out, then in), the event's form, and a post each for the type, the
        // scenario and the save.
        #expect(site.requests.map { String($0.prefix(4)) } == ["GET ", "GET ", "GET ", "POST", "POST", "POST"])
        #expect(site.requests[2] == "GET /cgi-bin/WebObjects/Store.woa/wa/PathfinderSociety/reportEvent")
        let heading: FormState = try await site.page.call("formState", NoInput())
        #expect(heading.heading.contains("Session # 8"))
    }

    @Test("An event the account doesn't have stops before any form is opened")
    func notAuthorized() async {
        serve()
        let reporter = PaizoReporter(page: site.page, credentials: InMemoryCredentialStore(), patience: .none,
                                     calls: .immediate())
        var other = submission(third: "200001")
        other.eventID = "1111111"
        #expect(await reporter.report(other) == .stopped(.notAuthorized(eventID: "1111111")))
        #expect(site.requests == ["GET /cgi-bin/WebObjects/Store.woa/wa/browse"])
    }
}
