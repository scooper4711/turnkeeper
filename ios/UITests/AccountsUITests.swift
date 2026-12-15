import XCTest

/// Accounts on the iPad, from the campaign list's More menu (#341). The demo starts without a Paizo account, and its
/// stand-in sign-in page reaches nothing. Kit 1.41.0 closed the Accounts sheet and the sign-in form by themselves
/// about a second after they opened (tabletop-kit#198): both must stay until they're closed.
final class AccountsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    func testTheSignInFormInTheAccountsSheetStaysOpenUntilCanceled() {
        app.launchArguments = ["--demo", "planner"]
        app.launch()
        openAccounts()
        let signIn = app.buttons["Sign In…"].firstMatch
        XCTAssertTrue(signIn.waitForExistence(timeout: 5), app.debugDescription)
        assertStaysOpen(signIn, "the Accounts sheet")
        signIn.tap()
        let title = app.staticTexts["Sign In to Paizo Organized Play"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), app.debugDescription)
        assertStaysOpen(title, "the sign-in form")
        XCTAssertFalse(app.buttons["Sign In"].isEnabled, "Sign In is enabled with empty fields")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(title.waitForNonExistence(timeout: 5), app.debugDescription)
        // Canceling changes nothing: the Accounts sheet is still there, without an account.
        XCTAssertTrue(signIn.waitForExistence(timeout: 5), app.debugDescription)
    }

    /// Opens Accounts from the campaign list's More menu, which may be hidden on an upright iPad.
    private func openAccounts() {
        let more = app.buttons["More"]
        for _ in 0..<3 where !(more.exists && more.isHittable) {
            app.goBack()
        }
        XCTAssertTrue(more.waitForExistence(timeout: 5), app.debugDescription)
        more.tap()
        app.buttons["Accounts…"].firstMatch.tap()
    }

    private func assertStaysOpen(_ element: XCUIElement, _ what: String) {
        XCTAssertFalse(element.waitForNonExistence(timeout: 3), "\(what) closed by itself")
    }
}
