import XCTest

/// Try the Demo from the screen of a new user, without any launch argument deciding what it shows: a session that can
/// be run and reported, the way out always in sight, and the empty app again afterward.
final class TryDemoUITests: XCTestCase {
    func testTheDemoRunsAFightReportsASessionAndIsLeft() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        app.deleteTheOnlyCampaign()
        keepPicture("1-first-screen")
        app.buttons["tryDemo"].firstMatch.tap()

        let leave = app.buttons["Leave the Demo"]
        XCTAssertTrue(leave.appears(within: 10), "The demo didn't open: \(app.debugDescription)")
        XCTAssertTrue(app.buttons["sessionScenario"].appears(within: 10), "Not on its session: \(app.debugDescription)")
        keepPicture("2-session")
        runTheFirstFight(in: app)
        reportTheSession(in: app)

        leave.tap()
        XCTAssertTrue(app.buttons["addFirstCampaign"].appears(within: 10), "The app isn't empty again")
        XCTAssertFalse(leave.exists)
    }

    private func runTheFirstFight(in app: XCUIApplication) {
        let run = app.buttons["runFight.A: Ambush on the Docks.16–18 CP"]
        scrollThePage(to: run, in: app)
        run.tap()
        XCTAssertTrue(app.buttons["Begin Combat"].appears(within: 10), "The board didn't open: \(app.debugDescription)")
        XCTAssertTrue(app.buttons["Leave the Demo"].isHittable, "The board covers the way out")
        app.buttons["Begin Combat"].tap()
        let anyway = app.alerts.buttons["Begin Anyway"]
        if anyway.appears(within: 5) { anyway.tap() }
        let next = app.buttons["Next"].firstMatch
        XCTAssertTrue(next.appears(within: 10), "The combat didn't begin: \(app.debugDescription)")
        next.tap()
        keepPicture("3-board")
        app.buttons["Close"].firstMatch.tap()
    }

    private func reportTheSession(in app: XCUIApplication) {
        let report = app.buttons["sessionReportToPaizo"]
        scrollThePage(to: report, in: app)
        report.tap()
        let submit = app.buttons["reportSubmit"]
        XCTAssertTrue(submit.appears(within: 10), "No report sheet: \(app.debugDescription)")
        keepPicture("4-report")
        submit.tap()
        let nothingSent = app.staticTexts["Reported in the demo only. Nothing was sent to Paizo."]
        XCTAssertTrue(nothingSent.appears(within: 10), "It doesn't say so: \(app.debugDescription)")
        _ = holds(within: 3) { !submit.exists }
        keepPicture("5-reported")
    }

    /// Drags the page up, by its place on the right: on an 11-inch iPad the session's page has no element of its own in
    /// view to find it by (`sessionPage`).
    private func scrollThePage(to element: XCUIElement, in app: XCUIApplication) {
        element.bringIntoView {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.75))
            start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.4)))
        }
    }

    /// With a campaign in the library, as on a device that was used before, the demo is in the ⋯ menu. Its Accounts
    /// has the made-up account, and asks for another without wanting a real password.
    func testTheMenuOpensTheDemoAndItsAccountIsMadeUp() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        XCTAssertTrue(app.navigationBars.firstMatch.appears(within: 20))
        openTheMenu(in: app)
        keepPicture("6-menu")
        app.buttons["Try the Demo"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Leave the Demo"].appears(within: 10), "The demo didn't open")

        openTheMenu(in: app)
        XCTAssertFalse(app.buttons["Try the Demo"].exists, "The demo offers itself")
        XCTAssertTrue(app.buttons["iCloud: Not in the Demo"].exists, "What the menu says of iCloud isn't true")
        keepPicture("8-demo-menu")
        app.buttons["Accounts…"].firstMatch.tap()
        let account = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'player@example.com'")).firstMatch
        XCTAssertTrue(account.appears(within: 10), "No made-up account: \(app.debugDescription)")
        let words = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'any email and password will do'")).firstMatch
        XCTAssertTrue(words.exists, "It doesn't say that the account is made up")
        keepPicture("7-accounts")
        app.buttons["Sign Out…"].firstMatch.tap()
        app.buttons["Sign Out"].firstMatch.tap()
        let signIn = app.buttons["Sign In…"].firstMatch
        XCTAssertTrue(signIn.appears(within: 5), "Sign Out left it signed in")
        signIn.tap()
        signInWithAnyWords(in: app)
    }

    private func signInWithAnyWords(in app: XCUIApplication) {
        let email = app.textFields["Email Address"].firstMatch
        XCTAssertTrue(email.appears(within: 10), "No sign-in: \(app.debugDescription)")
        email.tap()
        email.typeText("reviewer@example.com")
        let password = app.secureTextFields.firstMatch
        password.tap()
        password.typeText("anything")
        app.buttons["Sign In"].firstMatch.tap()
        let signedIn = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS 'reviewer@example.com'")).firstMatch
        XCTAssertTrue(signedIn.appears(within: 10), "Any words don't do: \(app.debugDescription)")
    }

    private func openTheMenu(in app: XCUIApplication) {
        let more = app.buttons["More"].firstMatch
        for _ in 0..<3 where !(more.appears(within: 2) && more.isHittable) { app.goBack() }
        more.tap()
        XCTAssertTrue(app.buttons["Import…"].firstMatch.appears(within: 5), "The menu didn't open")
    }

    private func keepPicture(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
