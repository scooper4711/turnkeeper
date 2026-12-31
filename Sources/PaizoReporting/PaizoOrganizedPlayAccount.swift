import Foundation
import Observation
import OrganizedPlay
import TablesideAccounts

/// The Paizo Organized Play account in Accounts (Settings on the Mac, Accounts… on the iPad): whether Turnkeeper
/// keeps an email and password for paizo.com, and signing in and out. The account is the one Report to Paizo uses,
/// in the same store, so nobody signs in again for Accounts.
@MainActor
@Observable
public final class PaizoOrganizedPlayAccount: AccountProvider {
    public let serviceName = "Paizo Organized Play"
    public private(set) var state: AccountState = .signedOut
    /// How many times Sign Out forgot the account, so a report sheet drops its page's sign-in then.
    public private(set) var signOuts = 0
    /// The reports sending now: paizo.com gets one call at a time, so a sign-in check waits for none.
    @ObservationIgnored private var reportsSending = 0
    /// The kept password, which reports and lookups send too.
    @ObservationIgnored public let password: PaizoPassword
    /// A page signed in to nothing for each check: a web view of its own in the app, never a report's.
    @ObservationIgnored private let makePage: @MainActor () -> any ReportPage
    @ObservationIgnored private let patience: PaizoReporter.Patience
    /// The app's queue for paizo.com, which a check waits in like any call (R13.15).
    @ObservationIgnored private let calls: PaizoCalls

    /// The demo's own words for `footnote`; nil in the app.
    public let demoFootnote: String?

    public init(password: PaizoPassword, patience: PaizoReporter.Patience = .standard, calls: PaizoCalls = .shared,
                demoFootnote: String? = nil, makePage: @escaping @MainActor () -> any ReportPage) {
        self.password = password
        self.demoFootnote = demoFootnote
        self.makePage = makePage
        self.patience = patience
        self.calls = calls
        refresh()
    }

    public var suggestedEmail: String {
        if case .signedIn(let email?) = state { return email }
        return ""
    }

    /// The account of the demo a GM opens: signed in already, as nobody, on a page that reaches nothing.
    public static func demo() -> PaizoOrganizedPlayAccount {
        PaizoOrganizedPlayAccount(password: .demo(), calls: .immediate(), demoFootnote: demoSignInText) {
            DemoReportPage(asksToSignIn: true)
        }
    }

    /// Said wherever the demo asks for a password, so nobody types a real one.
    public static let demoSignInText = "This is the demo. Its account is made up, any email and password will do, "
        + "and nothing is sent. Please don't type your real password."

    public var footnote: String? {
        demoFootnote ?? "Turnkeeper signs in to paizo.com with this account when you report a session, and to look "
            + "up a character whose numbers you type. The password is kept in your Keychain."
    }

    public var signOutMessage: String {
        guard demoFootnote == nil else { return "This signs the demo out. Report to Paizo then asks for an account." }
        return "Turnkeeper forgets your Paizo Organized Play email and password, kept in your Keychain, on this device "
            + "and on your devices that share its iCloud Keychain. Report to Paizo asks for them again."
    }

    /// Checks the account on a page of its own, signed in to nothing, and keeps it only when paizo.com accepted it
    /// and the form wasn't canceled meanwhile. A kept account stays as it is when the new one isn't accepted.
    public func signIn(_ credentials: Credentials) async throws {
        guard reportsSending == 0 else { throw PaizoSignInError(reason: Self.reportInProgress) }
        let checker = PaizoReporter(page: makePage(), password: .inMemory(), patience: patience,
                                    calls: calls)
        try await checker.checkSignIn(credentials)
        try Task.checkCancellation()
        try await password.keep(credentials)
        refresh()
    }

    /// Forgets the kept account, as the report sheet's Sign Out did. If the Keychain won't, it throws and the
    /// account stays shown, as it is still kept.
    public func signOut() async throws {
        defer { refresh() }
        try await password.forget()
        signOuts += 1
    }

    /// What a sign-in says while a report is being sent.
    public static let reportInProgress = "A report is being sent. Try again when it's done."

    /// Runs a report's step on paizo.com, during which a sign-in check is refused.
    public func sendingReport(_ step: @MainActor () async -> Void) async {
        reportsSending += 1
        defer { reportsSending -= 1 }
        await step()
    }

    /// Reads the kept account again: Report to Paizo keeps one too, and another device may have.
    public func refresh() {
        let new: AccountState = password.email.map { .signedIn(email: $0) } ?? .signedOut
        if new != state { state = new }
    }
}
